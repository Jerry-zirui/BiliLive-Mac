import Foundation
import Compression

// MARK: - Native Streaming Decompression (Zlib + Brotli)
enum PacketDecompressor {
    static func decompressZlib(_ data: Data) -> Data? {
        guard data.count > 2 else { return nil }
        // Standard zlib format starts with 2-byte header (e.g. 0x78 0x9c).
        // Apple's COMPRESSION_ZLIB expects raw RFC 1951 deflate stream.
        let payload: Data
        if (data[data.startIndex] & 0x0F) == 8 {
            payload = data.subdata(in: (data.startIndex + 2)..<data.endIndex)
        } else {
            payload = data
        }
        return decompress(payload, algorithm: COMPRESSION_ZLIB)
    }

    static func decompressBrotli(_ data: Data) -> Data? {
        decompress(data, algorithm: COMPRESSION_BROTLI)
    }

    private static func decompress(_ data: Data, algorithm: compression_algorithm) -> Data? {
        guard !data.isEmpty else { return Data() }
        var stream = compression_stream(
            dst_ptr: UnsafeMutablePointer<UInt8>.allocate(capacity: 1),
            dst_size: 0,
            src_ptr: UnsafePointer<UInt8>(bitPattern: 1)!,
            src_size: 0,
            state: nil
        )
        stream.dst_ptr.deallocate()

        let status = compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, algorithm)
        guard status != COMPRESSION_STATUS_ERROR else { return nil }
        defer { compression_stream_destroy(&stream) }

        let bufferSize = 64 * 1024
        let dstBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { dstBuffer.deallocate() }

        var output = Data()

        let ok: Bool = data.withUnsafeBytes { rawBuf in
            guard let srcBase = rawBuf.bindMemory(to: UInt8.self).baseAddress else { return false }
            stream.src_ptr = srcBase
            stream.src_size = data.count

            while true {
                stream.dst_ptr = dstBuffer
                stream.dst_size = bufferSize

                let result = compression_stream_process(&stream, Int32(COMPRESSION_STREAM_FINALIZE.rawValue))
                let produced = bufferSize - stream.dst_size
                if produced > 0 {
                    output.append(dstBuffer, count: produced)
                }

                if result == COMPRESSION_STATUS_END {
                    return true
                } else if result == COMPRESSION_STATUS_ERROR {
                    return false
                } else if produced == 0 && stream.src_size == 0 {
                    return true
                }
            }
        }

        return ok ? output : nil
    }
}

// MARK: - Lightweight Protobuf Decoder for Bilibili InteractWordV2
struct InteractWordV2 {
    var uid: UInt64 = 0
    var uname: String = ""
    var msgType: UInt64 = 0

    static func decode(from data: Data) -> InteractWordV2 {
        var result = InteractWordV2()
        var idx = 0
        let bytes = [UInt8](data)
        let count = bytes.count

        func readVarint() -> UInt64? {
            var value: UInt64 = 0
            var shift: UInt64 = 0
            while idx < count {
                let b = bytes[idx]
                idx += 1
                value |= UInt64(b & 0x7F) << shift
                if (b & 0x80) == 0 {
                    return value
                }
                shift += 7
                if shift >= 64 { return nil }
            }
            return nil
        }

        while idx < count {
            guard let tag = readVarint() else { break }
            let fieldNumber = tag >> 3
            let wireType = tag & 0x07

            switch wireType {
            case 0: // Varint
                guard let val = readVarint() else { return result }
                if fieldNumber == 1 {
                    result.uid = val
                } else if fieldNumber == 5 {
                    result.msgType = val
                }
            case 1: // 64-bit fixed
                idx += 8
            case 2: // Length-delimited
                guard let len = readVarint() else { return result }
                let length = Int(len)
                guard idx + length <= count else { return result }
                if fieldNumber == 2 {
                    let sub = Data(bytes[idx..<(idx + length)])
                    if let s = String(data: sub, encoding: .utf8) {
                        result.uname = s
                    }
                }
                idx += length
            case 5: // 32-bit fixed
                idx += 4
            default:
                return result
            }
        }
        return result
    }
}
