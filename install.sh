#!/usr/bin/env bash
# bash <(curl -fsSL https://raw.githubusercontent.com/Sa1ler/Nyx-Shell/main/install.sh)
set -euo pipefail

REPO_URL="${NYX_REPO:-https://github.com/Sa1ler/Nyx-Shell.git}"
NYX_HOME="${NYX_HOME:-$HOME/.nyx}"

[ "$EUID" -ne 0 ] || { echo "Не запускай от root"; exit 1; }
command -v pacman >/dev/null || { echo "Нужен Arch Linux"; exit 1; }

echo "→ git"
sudo pacman -S --needed --noconfirm git

if [ -d "$NYX_HOME/.git" ]; then
    git -C "$NYX_HOME" pull --ff-only
else
    git clone "$REPO_URL" "$NYX_HOME"
fi

exec bash "$NYX_HOME/bin/nyx" install "$@"