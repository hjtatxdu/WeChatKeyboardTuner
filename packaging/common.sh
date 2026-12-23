#!/bin/sh
# 定位 wxkb_plugin.appex 与备份目录（rootless / rootful 兼容）
# 说明：维护脚本必须尽量轻量，Sileo 进度条末尾会同步等待 postinst 返回；
# 因此不逐文件 cp/stat/chmod，全部改为批量操作，图片由 App 覆盖前增量备份。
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

# 批量收集 appex 内可写资源路径（ini 与图片），一次 glob 展开
plugin_files() {
    PLUGIN="$1"
    set -- "$PLUGIN"/*.ini "$PLUGIN"/*.png "$PLUGIN"/*.jpg \
           "$PLUGIN"/*.jpeg "$PLUGIN"/*.webp \
           "$PLUGIN"/Background_Files/* "$PLUGIN"/Background_Files/*/*.png
    for item in "$@"; do
        [ -f "$item" ] && printf '%s\n' "$item"
    done
}

plugin_dirs() {
    PLUGIN="$1"
    set -- "$PLUGIN" "$PLUGIN"/Background_Files "$PLUGIN"/Background_Files/*
    for item in "$@"; do
        [ -d "$item" ] && printf '%s\n' "$item"
    done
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
    for killall in /var/jb/usr/bin/killall /usr/bin/killall /bin/killall; do
        if [ -x "$killall" ]; then
            "$killall" -9 wxkb >/dev/null 2>&1 || true
            "$killall" -9 wxkb_plugin >/dev/null 2>&1 || true
            "$killall" -9 WeChatKeyboard >/dev/null 2>&1 || true
            return 0
        fi
    done
}

# 仅备份体积很小的 ini（12 个文件，合计 < 20KB）；图片由 App 覆盖前增量备份
backup_originals() {
    PLUGIN="$1"
    mkdir -p "$BACKUP_DIR" || return 1
    LIST="$BACKUP_DIR/filelist.txt"
    [ -f "$LIST" ] && return 0

    set -- "$PLUGIN"/*.ini
    if [ -f "$1" ]; then
        cp -p "$@" "$BACKUP_DIR/" || return 1
        for ini in "$@"; do
            basename "$ini"
        done > "$LIST"
    else
        : > "$LIST"
    fi
    touch "$BACKUP_DIR/.backup_done"
}

# 批量放宽 appex 目录与资源权限，记录权限模板供卸载还原
relax_plugin_permissions() {
    PLUGIN="$1"
    PERM="$BACKUP_DIR/permissions.txt"
    if [ ! -f "$PERM" ]; then
        DIR_MODE="$(stat -f '%Lp' "$PLUGIN" 2>/dev/null || printf '755')"
        DIR_OWNER="$(stat -f '%Su:%Sg' "$PLUGIN" 2>/dev/null || printf 'mobile:mobile')"
        FILE_MODE="644"
        FILE_OWNER="$DIR_OWNER"
        set -- "$PLUGIN"/*.ini
        if [ -f "$1" ]; then
            FILE_MODE="$(stat -f '%Lp' "$1" 2>/dev/null || printf '644')"
            FILE_OWNER="$(stat -f '%Su:%Sg' "$1" 2>/dev/null || printf 'mobile:mobile')"
        fi
        printf 'DIR|%s|%s\nFILE|%s|%s\n' "$DIR_MODE" "$DIR_OWNER" "$FILE_MODE" "$FILE_OWNER" > "$PERM"
    fi

    # 每次安装/升级都重新放宽：微信输入法升级会重置 appex 权限，
    # 旧版只在 PERM 不存在时执行一次，导致升级后 App 无写入权限。
    # 用两次 find -exec + 批量处理，覆盖全部深层子目录，耗时约 1 秒。
    find "$PLUGIN" -type d -exec chmod 0777 {} + 2>/dev/null || true
    find "$PLUGIN" -type f ! -perm -0111 -exec chmod 0666 {} + 2>/dev/null || true
}

# 按 permissions.txt 还原 appex 权限与属主（兼容旧版逐行清单与新模板）
# 注意：iOS /bin/sh 不支持 `< "$(cmd)"` 这种重定向，必须单次遍历解析
restore_plugin_permissions() {
    PLUGIN="$1"
    PERM="$BACKUP_DIR/permissions.txt"
    [ -f "$PERM" ] || return 0

    dmode=""; downer=""; fmode=""; fowner=""; is_template=0
    while IFS='|' read -r rel mode owner; do
        [ -z "$rel" ] && continue
        if [ "$rel" = "DIR" ] || [ "$rel" = "FILE" ]; then
            is_template=1
            if [ "$rel" = "DIR" ]; then dmode="$mode"; downer="$owner"; fi
            if [ "$rel" = "FILE" ]; then fmode="$mode"; fowner="$owner"; fi
            continue
        fi
        # 旧版逐行清单：rel|mode|owner
        item="$PLUGIN/$rel"
        [ -e "$item" ] || continue
        chown "$owner" "$item" 2>/dev/null || true
        chmod "$mode" "$item" 2>/dev/null || true
    done < "$PERM"

    [ "$is_template" -eq 1 ] || return 0
    set -- $(plugin_dirs "$PLUGIN")
    if [ "$#" -gt 0 ]; then
        [ -n "$downer" ] && chown "$downer" "$@" 2>/dev/null || true
        [ -n "$dmode" ] && chmod "$dmode" "$@" 2>/dev/null || true
    fi
    set -- $(plugin_files "$PLUGIN")
    if [ "$#" -gt 0 ]; then
        [ -n "$fowner" ] && chown "$fowner" "$@" 2>/dev/null || true
        [ -n "$fmode" ] && chmod "$fmode" "$@" 2>/dev/null || true
    fi
}
