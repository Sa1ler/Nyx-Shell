#!/usr/bin/env bash
# ui.sh: оформление вывода

if [ -t 1 ]; then
    C_OK=$'\e[32m'; C_BAD=$'\e[31m'; C_WARN=$'\e[33m'; C_ACC=$'\e[36m'
    C_DIM=$'\e[2m'; C_B=$'\e[1m'; C_0=$'\e[0m'
else
    C_OK=""; C_BAD=""; C_WARN=""; C_ACC=""; C_DIM=""; C_B=""; C_0=""
fi

NYX_LOG="${NYX_LOG:-/tmp/nyx-$(date +%Y%m%d-%H%M%S).log}"

banner() {
    printf '%s' "$C_ACC"
    cat <<'EOF'
  _ __  _   ___  __
 | '_ \| | | \ \/ /
 | | | | |_| |>  <
 |_| |_|\__, /_/\_\
        |___/
EOF
    printf '%s  система одной командой%s\n' "$C_DIM" "$C_0"
}

step() { printf '\n%s▌ %s%s\n' "$C_ACC$C_B" "$*" "$C_0"; }
ok()   { printf '  %s✓%s %s\n' "$C_OK" "$C_0" "$*"; }
warn() { printf '  %s!%s %s\n' "$C_WARN" "$C_0" "$*"; }
err()  { printf '  %s✗%s %s\n' "$C_BAD" "$C_0" "$*" >&2; }
info() { printf '  %s·%s %s\n' "$C_DIM" "$C_0" "$*"; }

# run "описание" команда...   вывод идёт в лог, на экране только результат
run() {
    local msg=$1; shift
    printf '  %s…%s %s' "$C_DIM" "$C_0" "$msg"
    if "$@" >>"$NYX_LOG" 2>&1; then
        printf '\r\e[K  %s✓%s %s\n' "$C_OK" "$C_0" "$msg"
    else
        printf '\r\e[K  %s✗%s %s\n' "$C_BAD" "$C_0" "$msg"
        tail -n 8 "$NYX_LOG" | sed 's/^/      /'
        return 1
    fi
}