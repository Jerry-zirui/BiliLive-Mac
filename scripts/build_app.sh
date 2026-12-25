#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="BiliLive"
BUNDLE_ID="com.local.BiliLive"
DIST_DIR="$ROOT_DIR/dist"
BUILD_DIR="$ROOT_DIR/.build"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICON_SOURCE="$ROOT_DIR/Assets/AppIconSource.jpg"

mkdir -p "$BUILD_DIR"

echo "🔨 Compiling $APP_NAME (native SwiftUI release)..."
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx14.0"
SDK_PATH="$(xcrun --show-sdk-path)"
BIN_PATH="$BUILD_DIR/$APP_NAME"

SOURCES=()
while IFS= read -r file; do
  SOURCES+=("$file")
done < <(find "$ROOT_DIR/Sources/BiliLive" -name '*.swift' | sort)

swiftc \
  -O \
  -parse-as-library \
  -swift-version 5 \
  -target "$TARGET" \
  -sdk "$SDK_PATH" \
  -framework SwiftUI \
  -framework AppKit \
  -framework Foundation \
  -framework CryptoKit \
  -framework CoreImage \
  "${SOURCES[@]}" \
  -o "$BIN_PATH"

echo "📦 Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

echo "🎨 Generating macOS App Icon from AI artwork..."
swift - "$ICON_SOURCE" "$RESOURCES_DIR/AppIcon.icns" << 'SWIFT'
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let srcPath = CommandLine.arguments[1]
let outPath = CommandLine.arguments[2]

guard let imgSource = CGImageSourceCreateWithURL(URL(fileURLWithPath: srcPath) as CFURL, nil),
      let baseImage = CGImageSourceCreateImageAtIndex(imgSource, 0, nil) else {
    fputs("❌ Failed to load source icon image at \(srcPath)\n", stderr)
    exit(1)
}

func renderPNG(size: Int) -> Data? {
    let s = CGFloat(size)
    let space = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // Standard Apple macOS HIG icon canvas margin (~9.7%) + squircle radius (~22.37%)
    let inset = s * 0.097
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.2237
    let squircle = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Soft macOS Dock drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.015),
        blur: s * 0.032,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.28)
    )
    ctx.setFillColor(CGColor(red: 1, green: 0.45, blue: 0.60, alpha: 1.0))
    ctx.addPath(squircle)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle and draw AI icon artwork
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()
    ctx.draw(baseImage, in: rect)

    // Subtle glossy glass inner rim border
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    ctx.setLineWidth(max(1.0, s * 0.008))
    ctx.addPath(squircle)
    ctx.strokePath()
    ctx.restoreGState()

    guard let image = ctx.makeImage() else { return nil }
    let data = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { return nil }
    return data as Data
}

func bigEndianUInt32(_ v: UInt32) -> Data {
    var be = v.bigEndian
    return Data(bytes: &be, count: 4)
}

let entries: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("icp6", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024)
]

var chunks = Data()
for (fourCC, size) in entries {
    if let png = renderPNG(size: size) {
        chunks.append(Data(fourCC.utf8))
        chunks.append(bigEndianUInt32(UInt32(8 + png.count)))
        chunks.append(png)
    }
}

var icns = Data("icns".utf8)
icns.append(bigEndianUInt32(UInt32(8 + chunks.count)))
icns.append(chunks)
try icns.write(to: URL(fileURLWithPath: outPath))
SWIFT

cat > "$CONTENTS_DIR/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
touch "$APP_BUNDLE"

echo "✅ Built native macOS app at: $APP_BUNDLE"
