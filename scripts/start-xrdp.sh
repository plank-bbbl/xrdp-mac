#!/bin/bash
# PlankHot xrdp-mac: true RDP server (3389) for macOS Intel.
# Frontend protocol is RDP; backend is macOS Screen Sharing (implementation detail).
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"

# Install payload if xrdp not in place
if [ ! -x /usr/local/sbin/xrdp ]; then
  echo "Installing xrdp to /usr/local (sudo)..."
  sudo mkdir -p /usr/local /etc/xrdp
  sudo cp -R "$DIR/payload/usr/local/"* /usr/local/
  sudo cp -R "$DIR/payload/etc/xrdp/"* /etc/xrdp/ 2>/dev/null || true
fi
sudo mkdir -p /etc/xrdp /var/run/xrdp
# Config: point module name at whatever was built (.so or .dylib)
if [ -f "$DIR/xrdp.ini" ]; then
  MOD="libvnc.so"
  [ -f /usr/local/lib/xrdp/libvnc.dylib ] && MOD="libvnc.dylib"
  sed "s/__LIBVNC__/$MOD/" "$DIR/xrdp.ini" | sudo tee /etc/xrdp/xrdp.ini >/dev/null
fi
# RSA keys + TLS cert if missing
[ -f /etc/xrdp/rsakeys.ini ] || sudo /usr/local/bin/xrdp-keygen xrdp /etc/xrdp/rsakeys.ini || true
if [ ! -f /etc/xrdp/cert.pem ]; then
  sudo openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout /etc/xrdp/key.pem -out /etc/xrdp/cert.pem -days 3650 \
    -subj "/CN=plankhot-xrdp-mac" >/dev/null 2>&1 || true
fi

# Backend: enable macOS Screen Sharing with a legacy VNC password.
# The password you set here is what you type in the RDP login screen.
if [ -z "$XRDP_MAC_PASSWORD" ]; then
  read -r -s -p "Set RDP login password: " XRDP_MAC_PASSWORD; echo
fi
KICKSTART=/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart
sudo "$KICKSTART" -activate -configure -access -on \
  -clientopts -setvnclegacy -vnclegacy yes -setvncpw -vncpw "$XRDP_MAC_PASSWORD" \
  -restart -agent -privs -all || true

echo "Starting xrdp RDP server on 3389 (Ctrl+C to stop)..."
echo "Connect with any RDP client to this Mac's IP:3389, or via plank tunnel rdp mode."
exec sudo /usr/local/sbin/xrdp --nodaemon
