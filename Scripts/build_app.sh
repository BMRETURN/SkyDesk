#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="SkyDesk"
BUNDLE_DIR="$PROJECT_DIR/${APP_NAME}.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "[1/4] Building Release binary via SwiftPM..."
cd "$PROJECT_DIR"
swift build -c release

BIN_PATH="$PROJECT_DIR/.build/release/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: Binary not found at $BIN_PATH"
  exit 1
fi

echo "[2/4] Assembling ${APP_NAME}.app bundle..."
rm -rf "$BUNDLE_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/${APP_NAME}"
chmod +x "$MACOS_DIR/${APP_NAME}"

echo "[3/4] Generating App Icon (.icns)..."
ICON_SWIFT=$(mktemp /tmp/skydesk_icon_XXXX.swift)
ICONSET_DIR=$(mktemp -d /tmp/skydesk_iconset_XXXX)/SkyDesk.iconset
mkdir -p "$ICONSET_DIR"

cat > "$ICON_SWIFT" << 'SWIFT'
import AppKit
import CoreGraphics

let outDir = CommandLine.arguments[1]

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext

    let rect = CGRect(x: 0, y: 0, width: s, height: s)
    let corner = s * 0.22
    let clipPath = CGPath(roundedRect: rect.insetBy(dx: s * 0.04, dy: s * 0.04), cornerWidth: corner, cornerHeight: corner, transform: nil)
    ctx.addPath(clipPath)
    ctx.clip()

    let cs = CGColorSpaceCreateDeviceRGB()
    let colors = [
        NSColor(calibratedRed: 0.14, green: 0.44, blue: 0.94, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.34, green: 0.76, blue: 0.98, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
    }

    let sunCenter = CGPoint(x: s * 0.64, y: s * 0.64)
    let sunR = s * 0.18
    ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.87, blue: 0.34, alpha: 0.96).cgColor)
    ctx.fillEllipse(in: CGRect(x: sunCenter.x - sunR, y: sunCenter.y - sunR, width: sunR * 2, height: sunR * 2))

    ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.95).cgColor)
    ctx.fillEllipse(in: CGRect(x: s * 0.20, y: s * 0.34, width: s * 0.32, height: s * 0.28))
    ctx.fillEllipse(in: CGRect(x: s * 0.34, y: s * 0.40, width: s * 0.34, height: s * 0.32))
    ctx.fillEllipse(in: CGRect(x: s * 0.48, y: s * 0.34, width: s * 0.30, height: s * 0.26))
    ctx.fill(CGRect(x: s * 0.28, y: s * 0.34, width: s * 0.40, height: s * 0.16))

    ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.92).cgColor)
    for (fx, fy, fr) in [(0.30, 0.22, 0.036), (0.48, 0.18, 0.044), (0.65, 0.24, 0.034)] {
        let r = s * CGFloat(fr)
        ctx.fillEllipse(in: CGRect(x: s * CGFloat(fx) - r, y: s * CGFloat(fy) - r, width: r * 2, height: r * 2))
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let mapping: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, sz) in mapping {
    if let data = renderIcon(size: sz) {
        try? data.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
    }
}
SWIFT

swift "$ICON_SWIFT" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns" || true
rm -f "$ICON_SWIFT"
rm -rf "$(dirname "$ICONSET_DIR")"

echo "[4/4] Writing Info.plist, PrivacyInfo & ad-hoc codesign..."
if [[ -f "$PROJECT_DIR/AppStore/PrivacyInfo.xcprivacy" ]]; then
  cp "$PROJECT_DIR/AppStore/PrivacyInfo.xcprivacy" "$RESOURCES_DIR/PrivacyInfo.xcprivacy"
fi

cat > "$CONTENTS_DIR/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>SkyDesk</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.skydesk.desktopweather</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>SkyDesk</string>
    <key>CFBundleDisplayName</key>
    <string>SkyDesk 晴窗</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.weather</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>ITSAppUsesNonExemptEncryption</key>
    <false/>
    <key>NSLocationUsageDescription</key>
    <string>SkyDesk 仅在您点击定位时获取所在城市坐标，用于实时呈现当地天气特效。</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 SkyDesk. All rights reserved.</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$BUNDLE_DIR" >/dev/null 2>&1 || true

echo "Done! App bundle ready at: $BUNDLE_DIR"
ls -lh "$MACOS_DIR/${APP_NAME}"
