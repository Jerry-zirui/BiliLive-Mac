import Foundation
import CryptoKit

enum BiliSigner {
    static let appKey = "aae92bc66f3edfab"
    static let appSec = "af125a0d5279fd576c1b4418a3e8276d"

    private static let mixinKeyEncTab: [Int] = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5, 49,
        33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13, 37, 48, 7, 16, 24, 55, 40,
        61, 26, 17, 0, 1, 60, 51, 30, 4, 22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11,
        36, 20, 34, 44, 52
    ]

    static func md5Hex(_ string: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(string.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Strict RFC 3986 percent-encoding matching Python's urllib.parse.urlencode behavior.
    static func urlEncodeComponent(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    static func encodeQuery(_ items: [(String, String)]) -> String {
        items.map { "\(urlEncodeComponent($0.0))=\(urlEncodeComponent($0.1))" }
            .joined(separator: "&")
    }

    /// App-signs parameters for Bilibili PC Link / Live姬 APIs.
    /// Returns both the signed dictionary and the exact encoded query string used for signing.
    static func appSign(_ params: [String: String]) -> (params: [(String, String)], query: String) {
        var mutable = params
        mutable["appkey"] = appKey
        let sorted = mutable.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        let baseQuery = encodeQuery(sorted)
        let sign = md5Hex(baseQuery + appSec)
        let finalPairs = sorted + [("sign", sign)]
        let finalQuery = baseQuery + "&sign=" + sign
        return (finalPairs, finalQuery)
    }

    static func mixinKey(imgKey: String, subKey: String) -> String {
        let combined = Array(imgKey + subKey)
        var result = ""
        result.reserveCapacity(32)
        for idx in mixinKeyEncTab {
            if idx < combined.count {
                result.append(combined[idx])
                if result.count == 32 { break }
            }
        }
        return result
    }

    /// WBI-signs parameters for Bilibili Web APIs (send danmu, getDanmuInfo).
    static func wbiSign(_ params: [String: String], imgKey: String, subKey: String) -> (params: [(String, String)], query: String) {
        let mKey = mixinKey(imgKey: imgKey, subKey: subKey)
        let forbidden = CharacterSet(charactersIn: "!'()*")
        var mutable = params
        mutable["wts"] = String(Int(Date().timeIntervalSince1970))

        let sorted = mutable
            .sorted { $0.key < $1.key }
            .map { key, val -> (String, String) in
                let filtered = String(val.unicodeScalars.filter { !forbidden.contains($0) })
                return (key, filtered)
            }

        let baseQuery = encodeQuery(sorted)
        let wRid = md5Hex(baseQuery + mKey)
        let finalPairs = sorted + [("w_rid", wRid)]
        let finalQuery = baseQuery + "&w_rid=" + wRid
        return (finalPairs, finalQuery)
    }

    static func extractKey(from urlString: String) -> String {
        let last = urlString.split(separator: "/").last.map(String.init) ?? ""
        return last.split(separator: ".").first.map(String.init) ?? ""
    }
}
