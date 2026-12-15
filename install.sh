#!/bin/zsh
set -euo pipefail
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$REPO_DIR"

./build.sh

INSTALL_APP="$HOME/Applications/MCToast.app"
BIN_DIR="$HOME/.local/bin"
PLIST_PATH="$HOME/Library/LaunchAgents/com.mc-toast.agent.plist"

mkdir -p "$HOME/Applications" "$BIN_DIR" "$HOME/Library/LaunchAgents"
rm -rf "$INSTALL_APP"
cp -R "$REPO_DIR/MCToast.app" "$INSTALL_APP"
cp "$REPO_DIR/mc-run" "$BIN_DIR/mc-run"
chmod +x "$BIN_DIR/mc-run"
ln -sf "$INSTALL_APP/Contents/MacOS/MCToast" "$BIN_DIR/mc-toast"

cat > "$PLIST_PATH" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.mc-toast.agent</string>
    <key>ProgramArguments</key>
    <array>
        <string>$INSTALL_APP/Contents/MacOS/MCToast</string>
        <string>--daemon</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ProcessType</key>
    <string>Interactive</string>
</dict>
</plist>
EOF

UID_NUM="$(id -u)"
launchctl bootout "gui/$UID_NUM" "$PLIST_PATH" 2>/dev/null || true
launchctl bootstrap "gui/$UID_NUM" "$PLIST_PATH"

if [[ "${1:-}" == "--with-git-hook" ]]; then
  HOOKS_DIR="$HOME/.config/mc-toast/git-hooks"
  mkdir -p "$HOOKS_DIR"
  cp "$REPO_DIR/git-hooks/post-commit" "$HOOKS_DIR/post-commit"
  chmod +x "$HOOKS_DIR/post-commit"
  git config --global core.hooksPath "$HOOKS_DIR"
  echo "Installed global git post-commit hook at $HOOKS_DIR"
fi

echo ""
echo "Installed MCToast!"
echo "  App         : $INSTALL_APP"
echo "  CLI         : $BIN_DIR/mc-toast, $BIN_DIR/mc-run"
echo "  LaunchAgent : $PLIST_PATH"
echo ""
echo "Make sure $BIN_DIR is in your PATH, then try:"
echo "  mc-toast \"Hello World\" \"Pixel-exact Minecraft HUD is live!\" --epic"
