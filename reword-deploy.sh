#!/usr/bin/env bash
set -e
export PATH="/root/.local/share/swiftly/toolchains/6.4.4/usr/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

echo "[3/4] Checking Apple login..."
AUTH_OUT="$(xtool auth status 2>&1 || true)"
echo "$AUTH_OUT"
if ! echo "$AUTH_OUT" | grep -qi "logged in"; then
    echo ""
    echo ">>> Pick mode 1 (Password) if you use a free Apple ID (throwaway Apple ID recommended)."
    echo ""
    xtool auth login
fi

echo ""
echo "[4/4] Starting usbmuxd and checking iPhone connection..."
pkill usbmuxd 2>/dev/null || true
usbmuxd -z 2>/dev/null || service usbmuxd start 2>/dev/null || true
sleep 2
ideviceinfo -s 2>/dev/null | head -n 5 || echo "Waiting for iPhone Trust prompt (unlock iPhone and tap Trust if shown)..."

echo ""
echo "Building and installing Reword on your iPhone..."
cd "/mnt/d/AI GENRATION/MY WEB APPS/AI TOOLS PC/App Ideas/Reword"
xtool dev
