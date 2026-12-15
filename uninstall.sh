#!/bin/zsh
set -euo pipefail

PLIST_PATH="$HOME/Library/LaunchAgents/com.mc-toast.agent.plist"
UID_NUM="$(id -u)"

launchctl bootout "gui/$UID_NUM" "$PLIST_PATH" 2>/dev/null || true
rm -f "$PLIST_PATH"
rm -rf "$HOME/Applications/MCToast.app"
rm -f "$HOME/.local/bin/mc-toast" "$HOME/.local/bin/mc-run"
rm -f /tmp/mc-toast.sock /tmp/mc-toast.pid /tmp/mc-toast.log
rm -rf /tmp/mc-toast-drop

echo "Uninstalled MCToast."
