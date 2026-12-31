#!/bin/bash
# PlankHot xrdp-mac v2: true RDP server (3389) for macOS Intel.
# Frontend protocol is RDP; backend is macOS Screen Sharing via
# Apple Remote Desktop (ARD, RFB security type 30) authentication.
# The legacy VNC password is dead on current macOS, so you log in
# with your real Mac username + Mac login password in the RDP client.
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
BACKGROUND=0
[ "$1" = "--background" ] && BACKGROUND=1

# Install / upgrade payload (always overwrite so old versions are replaced)
if [ -d "$DIR/payload" ]; then
  echo "Installing xrdp to /usr/local (sudo)..."
  sudo mkdir -p /usr/local /etc/xrdp
  sudo cp -R "$DIR/payload/usr/local/"* /usr/local/
  sudo cp -R "$DIR/payload/etc/xrdp/"* /etc/xrdp/ 2>/dev/null || true
fi
sudo mkdir -p /etc/xrdp /var/run/xrdp /var/log
if [ -f "$DIR/xrdp.ini" ]; then
  MOD="libvnc.so"
  [ -f /usr/local/lib/xrdp/libvnc.dylib ] && MOD="libvnc.dylib"
  sed "s/__LIBVNC__/$MOD/" "$DIR/xrdp.ini" | sudo tee /etc/xrdp/xrdp.ini >/dev/null
fi
[ -f /etc/xrdp/rsakeys.ini ] || sudo /usr/local/bin/xrdp-keygen xrdp /etc/xrdp/rsakeys.ini || true
if [ ! -f /etc/xrdp/cert.pem ]; then
  sudo /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout /etc/xrdp/key.pem -out /etc/xrdp/cert.pem -days 3650 \
    -subj "/CN=plankhot-xrdp-mac" >/dev/null 2>&1 || true
fi

# Console owner is the account whose desktop Screen Sharing serves.
MAC_USER="$(stat -f %Su /dev/console 2>/dev/null || whoami)"
[ -z "$MAC_USER" ] || [ "$MAC_USER" = "root" ] && MAC_USER="$(whoami)"
echo "Mac user: $MAC_USER"

# ARD privileges attribute: without naprivs, ARD auth is rejected even
# with the right password on machines where it was never assigned.
sudo dscl . -create "/Users/$MAC_USER" naprivs -2147483393 2>/dev/null || true

# ScreenCapture / PostEvent TCC grants for the Screen Sharing agent.
# Writing TCC.db only works with SIP disabled (e.g. GitHub-hosted
# runners); on a normal Mac this silently fails and you must allow
# Screen Recording for Screen Sharing in System Settings if the
# desktop comes up black.
TCC_DB="/Library/Application Support/com.apple.TCC/TCC.db"
for svc in kTCCServiceScreenCapture kTCCServicePostEvent; do
  sudo sqlite3 "$TCC_DB" "INSERT OR REPLACE INTO access
    (service, client, client_type, auth_value, auth_reason, auth_version, flags, last_modified)
    VALUES ('$svc', 'com.apple.screensharing.agent', 0, 2, 4, 1, 0, $(date +%s))" 2>/dev/null || true
done
sudo killall tccd 2>/dev/null || true

# Enable Remote Management / Screen Sharing for the console user.
# No legacy VNC password: current macOS ignores it and demands ARD.
KICKSTART=/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart
sudo "$KICKSTART" -activate -configure -access -on \
  -users "$MAC_USER" -privs -all -restart -agent || true

# Keep the display awake so the framebuffer is not blank.
nohup caffeinate -d -i -u >/dev/null 2>&1 &

echo "Starting xrdp RDP server on 3389..."
echo "RDP login: username = $MAC_USER, password = your Mac login password"
echo "Connect with any RDP client to this Mac's IP:3389, or via plank tunnel rdp mode."
if [ "$BACKGROUND" = "1" ]; then
  sudo nohup /usr/local/sbin/xrdp --nodaemon >/tmp/xrdp-mac.log 2>&1 &
  sleep 2
  echo "xrdp running in background, log: /tmp/xrdp-mac.log"
  exit 0
fi
echo "(Ctrl+C to stop; use --background to run in background)"
exec sudo /usr/local/sbin/xrdp --nodaemon
