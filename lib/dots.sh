#!/usr/bin/env bash
# dots.sh: install / restore / sync / pkgs

DOTS="$NYX_HOME/home"
MANIFEST="$NYX_HOME/manifest.conf"
PKG_DIR="$NYX_HOME/packages"

SECRET_RE='-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9]{32,}'
MAX_FILE_MB=5
MAX_WALL_MB=50

# ---------- манифест ----------

manifest_paths()    { grep -vE '^\s*(#|!|$)' "$MANIFEST"; }
manifest_excludes() { grep -E '^\s*!' "$MANIFEST" | sed 's/^\s*!//'; }

# ---------- установка ----------

ensure_sudo() {
    sudo -v || return 1
    ( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) &
    SUDO_KEEP=$!
    trap 'kill "$SUDO_KEEP" 2>/dev/null' EXIT
}

install_yay() {
    if command -v yay >/dev/null; then ok "yay уже установлен"; return 0; fi
    run "base-devel и git" sudo pacman -S --needed --noconfirm base-devel git || return 1
    local tmp; tmp=$(mktemp -d)
    run "скачиваю yay" git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin" || return 1
    run "собираю yay" bash -c "cd '$tmp/yay-bin' && makepkg -si --noconfirm" || return 1
    rm -rf "$tmp"
}

# pkg_install <файл> <команда установки...>
# Сначала пробует всё сразу, при ошибке ставит по одному и показывает, что не вышло
pkg_install() {
    local file=$1; shift
    [ -s "$file" ] || { info "список пуст: $(basename "$file")"; return 0; }
    local clean; clean=$(mktemp)
    grep -vE '^\s*(#|$)' "$file" > "$clean"
    local count; count=$(wc -l < "$clean")

    if run "пакетов: $count" xargs -a "$clean" "$@"; then rm -f "$clean"; return 0; fi

    warn "общая установка не удалась, пробую по одному"
    local p failed=()
    while read -r p; do
        run "$p" "$@" "$p" || failed+=("$p")
    done < "$clean"
    rm -f "$clean"
    if [ "${#failed[@]}" -gt 0 ]; then
        warn "не установлены: ${failed[*]}"
        return 1
    fi
}

enable_services() {
    local f="$NYX_HOME/services.txt" u
    [ -s "$f" ] || return 0
    while read -r u; do
        case "$u" in ""|\#*) continue ;; esac
        if [[ $u == user:* ]]; then
            run "user: ${u#user:}" systemctl --user enable "${u#user:}" || true
        else
            run "$u" sudo systemctl enable --now "$u" || true
        fi
    done < "$f"
}

link_nyx() {
    mkdir -p "$HOME/.local/bin"
    chmod +x "$NYX_HOME/bin/nyx"
    ln -sfn "$NYX_HOME/bin/nyx" "$HOME/.local/bin/nyx"
    ok "nyx → ~/.local/bin/nyx"
    setup_starship
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) warn "~/.local/bin нет в PATH: добавь в ~/.zshrc или ~/.bashrc" ;;
    esac
}

restore_configs() {
    [ -d "$DOTS" ] || { warn "в репозитории нет home/, нечего разворачивать"; return 0; }
    local bdir="$HOME/.nyx-backup/$(date +%Y%m%d-%H%M%S)"
    run "раскладываю конфиги" rsync -a --backup --backup-dir="$bdir" "$DOTS/" "$HOME/" || return 1
    [ -d "$bdir" ] && info "заменённые файлы сохранены в $bdir"
    return 0
}

cmd_restore() { step "Конфиги"; restore_configs; }

cmd_update() {
    step "Обновление из GitHub"
    git -C "$NYX_HOME" pull --ff-only || return 1
    warn "несинхронизированные правки в ~ будут заменены (копия в ~/.nyx-backup)"
    restore_configs
}

cmd_install() {
    local do_pkgs=1 do_restore=1 yes=0
    while [ $# -gt 0 ]; do
        case "$1" in
            -y|--yes) yes=1 ;;
            --no-pkgs) do_pkgs=0 ;;
            --no-restore) do_restore=0 ;;
        esac
        shift
    done

    banner
    info "репозиторий: $NYX_HOME"
    info "лог: $NYX_LOG"
    if ! ((yes)); then
        printf '\n  Развернуть систему? [Y/n] '
        read -r a; case "${a:-y}" in [Yy]*) ;; *) echo "  отменено"; return 0 ;; esac
    fi

    ensure_sudo || { err "нужен sudo"; return 1; }

    if ((do_pkgs)); then
        step "Система"
        run "обновление системы" sudo pacman -Syu --noconfirm || return 1
        run "git, rsync, jq, base-devel" sudo pacman -S --needed --noconfirm git rsync jq base-devel starship || return 1

        step "AUR-хелпер"
        install_yay || return 1

        step "Пакеты pacman"
        pkg_install "$PKG_DIR/pacman.txt" sudo pacman -S --needed --noconfirm || true

        step "Пакеты AUR"
        pkg_install "$PKG_DIR/aur.txt" yay -S --needed --noconfirm --answerdiff None --answerclean None || true
    else
        run "rsync" sudo pacman -S --needed --noconfirm rsync || return 1
    fi

    if ((do_restore)); then
        step "Конфиги"
        restore_configs
    fi

    step "Сервисы"
    enable_services

    step "nyx"
    link_nyx

    printf '\n%s▌ Готово.%s Перезагрузись и запусти Hyprland. Статус: %snyx status%s\n' \
        "$C_OK$C_B" "$C_0" "$C_B" "$C_0"
    info "лог установки: $NYX_LOG"
}

# ---------- синхронизация ----------

dump_packages() {
    mkdir -p "$PKG_DIR"
    pacman -Qqent | grep -v -- '-debug$' | sort > "$PKG_DIR/pacman.txt"
    pacman -Qqem  | grep -v -- '-debug$' | sort > "$PKG_DIR/aur.txt"
    ok "пакеты: pacman $(wc -l < "$PKG_DIR/pacman.txt"), AUR $(wc -l < "$PKG_DIR/aur.txt")"
}

collect_configs() {
    local p n=0 EXCL=() e
    while read -r e; do [ -n "$e" ] && EXCL+=("--exclude=$e"); done < <(manifest_excludes)
    mkdir -p "$DOTS"
    cd "$HOME" || return 1
    while read -r p; do
        if [ -e "$p" ]; then
            rsync -aR --delete --delete-excluded "${EXCL[@]}" "./$p" "$DOTS/" >>"$NYX_LOG" 2>&1 && n=$((n + 1))
        else
            warn "нет $p, пропускаю"
        fi
    done < <(manifest_paths)
    ok "собрано путей: $n"
}

cmd_sync() {
    local msg="" push=1 force=0
    while [ $# -gt 0 ]; do
        case "$1" in
            -m|--message) msg=${2:-}; shift ;;
            --no-push) push=0 ;;
            -f|--force) force=1 ;;
        esac
        shift
    done

    command -v rsync >/dev/null || { err "нужен rsync: sudo pacman -S rsync"; return 1; }
    [ -f "$MANIFEST" ] || { err "нет $MANIFEST"; return 1; }
    git -C "$NYX_HOME" rev-parse --git-dir >/dev/null 2>&1 || { err "$NYX_HOME не git-репозиторий"; return 1; }
    git -C "$NYX_HOME" config user.email >/dev/null || { err "git config --global user.name / user.email не заданы"; return 1; }

    step "Сбор"
    collect_configs
    dump_packages

    cd "$NYX_HOME" || return 1

    # большие файлы (обои, архивы) в репозиторий не нужны
    local big; big=$(find "$DOTS" -type f \( -size +"${MAX_FILE_MB}"M ! -path "*/walls/*" -o -size +"${MAX_WALL_MB}"M \) 2>/dev/null)
    if [ -n "$big" ] && ! ((force)); then
        err "файлы больше ${MAX_FILE_MB} МБ, добавь их в исключения (!) в manifest.conf:"
        echo "$big" | sed "s|^$DOTS/|      |"
        return 1
    fi

    git add -A

    # защита от случайной публикации ключей и токенов
    local hits; hits=$(git grep --cached -lIE "$SECRET_RE" -- home 2>/dev/null || true)
    if [ -n "$hits" ] && ! ((force)); then
        git reset -q
        err "похоже на секреты (ключи, токены), синхронизация остановлена:"
        echo "$hits" | sed 's/^/      /'
        info "убери путь из manifest.conf или повтори с --force, если это ложное срабатывание"
        return 1
    fi

    if git diff --cached --quiet; then
        ok "изменений с прошлой синхронизации нет"
        return 0
    fi

    step "Изменения с прошлой синхронизации"
    local total shown=0 s f c
    total=$(git diff --cached --name-status | wc -l)
    while read -r s f; do
        case "$s" in A*) c=$C_OK ;; D*) c=$C_BAD ;; *) c=$C_WARN ;; esac
        printf '  %s%-2s%s %s\n' "$c" "${s:0:1}" "$C_0" "$f"
        shown=$((shown + 1)); [ "$shown" -ge 40 ] && break
    done < <(git diff --cached --name-status)
    [ "$total" -gt 40 ] && info "… и ещё $((total - 40))"
    info "$(git diff --cached --shortstat)"

    step "Фиксация"
    [ -n "$msg" ] || msg="sync: $(hostname) $(date '+%F %H:%M')"
    run "коммит: $msg" git commit -q -m "$msg" || return 1

    if ((push)); then
        run "push на GitHub" git push -q origin HEAD || {
            warn "push не удался: проверь доступ (gh auth login или SSH-ключ)"
            return 1
        }
    else
        info "push пропущен (--no-push)"
    fi
}
# ---------- starship ----------

setup_starship() {
    command -v starship >/dev/null || { warn "starship не установлен, пропускаю"; return 0; }
    local sh rc line
    sh=$(basename "${SHELL:-bash}")
    case "$sh" in
        zsh)  rc="$HOME/.zshrc";                   line='eval "$(starship init zsh)"' ;;
        fish) rc="$HOME/.config/fish/config.fish"; line='starship init fish | source' ;;
        *)    rc="$HOME/.bashrc";                  line='eval "$(starship init bash)"' ;;
    esac
    mkdir -p "$(dirname "$rc")"; touch "$rc"
    if grep -q 'starship init' "$rc"; then
        ok "starship уже подключён в $(basename "$rc")"
    else
        printf '\n# starship\n%s\n' "$line" >> "$rc"
        ok "starship подключён в $(basename "$rc")"
    fi
}
