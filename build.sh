#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

APP_DIR="MCToast.app/Contents"
mkdir -p "$APP_DIR/MacOS"

cat > "$APP_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>MCToast</string>
    <key>CFBundleIdentifier</key>
    <string>com.mc-toast.agent</string>
    <key>CFBundleName</key>
    <string>MCToast</string>
    <key>CFBundleVersion</key>
    <string>1.0.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>MCToast optionally checks Google Chrome's active tab URL when you configure ~/.config/mc-toast/sites.json.</string>
</dict>
</plist>
EOF

echo "Building MCToast.app (native macOS AppKit)..."
swiftc -swift-version 5 -O \
  -framework AppKit \
  -framework CoreGraphics \
  -framework QuartzCore \
  -framework Network \
  -framework IOKit \
  -framework CoreAudio \
  Sources/SpritesData.swift \
  Sources/PixelRenderer.swift \
  Sources/ChimePlayer.swift \
  Sources/ToastPanel.swift \
  Sources/NetworkWatcher.swift \
  Sources/SystemWatcher.swift \
  Sources/DailyWatcher.swift \
  Sources/BrowserWatcher.swift \
  Sources/ExtraWatcher.swift \
  Sources/main.swift \
  -o "$APP_DIR/MacOS/MCToast"

ln -sf "MCToast.app/Contents/MacOS/MCToast" mc-toast
chmod +x mc-run git-hooks/post-commit
echo "Built: $(pwd)/MCToast.app"
