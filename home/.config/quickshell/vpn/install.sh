#!/usr/bin/env bash
# Один раз: ставит службу и разрешает вашему пользователю включать её без пароля
set -eu
DIR="$(cd "$(dirname "$0")" && pwd)"
XRAY="$(command -v xray)" || { echo "нет xray: yay -S xray-bin"; exit 1; }
SB="$(command -v sing-box)" || { echo "нет sing-box: sudo pacman -S sing-box"; exit 1; }

sudo tee /etc/systemd/system/nyx-vpn-xray.service >/dev/null <<UNIT
[Unit]
PartOf=nyx-vpn.service
[Service]
DynamicUser=yes
LoadCredential=c.json:$DIR/run/xray.json
ExecStart=$XRAY run -c \${CREDENTIALS_DIRECTORY}/c.json
UNIT

sudo tee /etc/systemd/system/nyx-vpn.service >/dev/null <<UNIT
[Unit]
Description=Nyx VPN
BindsTo=nyx-vpn-xray.service
After=nyx-vpn-xray.service
[Service]
DynamicUser=yes
LoadCredential=c.json:$DIR/run/sing-box.json
ExecStart=$SB run -c \${CREDENTIALS_DIRECTORY}/c.json
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_RAW CAP_NET_BIND_SERVICE
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX AF_NETLINK
UNIT

sudo tee /etc/polkit-1/rules.d/49-nyx-vpn.rules >/dev/null <<RULE
polkit.addRule(function(action, subject) {
    if (action.id == "org.freedesktop.systemd1.manage-units" &&
        action.lookup("unit") == "nyx-vpn.service" && subject.user == "$(id -un)")
        return polkit.Result.YES;
});
RULE
sudo systemctl daemon-reload
echo "готово (автозапуск не включён)"
