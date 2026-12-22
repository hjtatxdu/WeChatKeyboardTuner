#!/bin/sh
# 定位 wxkb_plugin.appex 与备份目录（rootless / rootful 兼容）
BACKUP_DIR="/var/mobile/Library/WeChatKeyboardTuner/backup"

find_plugin_dir() {
    for base in /var/containers/Bundle/Application /private/var/containers/Bundle/Application /var/jb/var/containers/Bundle/Application; do
        [ -d "$base" ] || continue
        for uuid in "$base"/*; do
            candidate="$uuid/wxkb.app/PlugIns/wxkb_plugin.appex"
            if [ -d "$candidate" ]; then
                echo "$candidate"
                return 0
            fi
        done
    done
    return 1
}

resign_plugin() {
    for ldid in /var/jb/usr/bin/ldid /usr/bin/ldid; do
        if [ -x "$ldid" ]; then
            "$ldid" -S "$1" >/dev/null 2>&1 || true
            return 0
        fi
    done
}

restart_keyboard() {
    for killall in /var/jb/usr/bin/killall /usr/bin/killall; do
        if [ -x "$killall" ]; then
            "$killall" wxkb >/dev/null 2>&1 || true
            return 0
        fi
    done
}

# 首次安装时备份全部 ini 与图片资源，并生成 filelist.txt 供卸载时精确还原
backup_originals() {
    PLUGIN="$1"
    mkdir -p "$BACKUP_DIR" || return 1
    LIST="$BACKUP_DIR/filelist.txt"
    [ -f "$LIST" ] && return 0

    TMPLIST="$LIST.tmp"
    : > "$TMPLIST" || return 1

    for ini in "$PLUGIN"/*.ini; do
        [ -f "$ini" ] || continue
        name="$(basename "$ini")"
        mkdir -p "$BACKUP_DIR"
        cp -p "$ini" "$BACKUP_DIR/$name"
        echo "$name" >> "$TMPLIST"
    done

    for img in "$PLUGIN"/*.png "$PLUGIN"/*.jpg "$PLUGIN"/*.jpeg "$PLUGIN"/*.webp; do
        [ -f "$img" ] || continue
        name="$(basename "$img")"
        cp -p "$img" "$BACKUP_DIR/$name"
        echo "$name" >> "$TMPLIST"
    done

    if [ -d "$PLUGIN/Background_Files" ]; then
        mkdir -p "$BACKUP_DIR/Background_Files"
        for img in "$PLUGIN/Background_Files"/*; do
            [ -f "$img" ] || continue
            name="$(basename "$img")"
            cp -p "$img" "$BACKUP_DIR/Background_Files/$name"
            echo "Background_Files/$name" >> "$TMPLIST"
        done
    fi

    mv "$TMPLIST" "$LIST"
    touch "$BACKUP_DIR/.backup_done"
}
