#!/bin/bash

export PATH="$PATH:/usr/sbin:/sbin"

PASSPORT_DIR="PASSPORT"
TMP_DIR="$PASSPORT_DIR/tmp"
LOG_FILE="$PASSPORT_DIR/log/inventory.log"
REPORT="$PASSPORT_DIR/inventory.txt"
FORMAT_VERSION="v5"
SUDO=""

usage() {
    echo "Использование: $0 [-o файл_отчёта] [-h]"
    echo "  -o файл   имя итогового отчёта (по умолчанию $PASSPORT_DIR/inventory.txt)"
    echo "  -h        показать эту справку"
}

die() {
    echo "Ошибка: $1" >&2
    exit "${2:-1}"
}

cleanup() {
    rm -f "$TMP_DIR"/*.tmp 2>/dev/null
}
trap cleanup EXIT
trap 'echo "Прервано пользователем" >&2; exit 130' INT TERM

check_privileges() {
    if [ "$(id -u)" -eq 0 ]; then
        SUDO=""
        RUN_MODE="root"
    elif id -nG | grep -qw "sudo" && sudo -v; then
        SUDO="sudo"
        RUN_MODE="sudo"
    else
        die "нужны права root или группа sudo." 3
    fi
}

check_tool() {
    if command -v "$1" >/dev/null 2>&1; then
        return 0
    fi
    echo "Предупреждение: '$1' не найдена. Установите пакет: apt install $2" >&2
    return 1
}

write_section() {
    echo "===$1===" >> "$REPORT"
    if [ -s "$2" ]; then
        cat "$2" >> "$REPORT"
    else
        echo "нет данных" >> "$REPORT"
    fi
    echo "" >> "$REPORT"
}

log_run() {
    echo "Script start at $(date) report-format=$FORMAT_VERSION mode=$RUN_MODE user=$(whoami) report=$REPORT" >> "$LOG_FILE"
}

# ---------- разбор параметров ----------
if [ "$1" = "-h" ]; then
    usage
    exit 0
elif [ "$1" = "-o" ]; then
    [ -z "$2" ] && die "после -o укажите имя файла" 2
    REPORT="$2"
elif [ -n "$1" ]; then
    echo "Ошибка: неизвестный параметр $1" >&2
    usage >&2
    exit 2
fi

check_privileges
mkdir -p "$PASSPORT_DIR/log" "$TMP_DIR" "$(dirname "$REPORT")" || die "не удалось создать каталоги отчёта" 1

# ---------- Этап 1. Сбор сырых данных ----------
date > "$TMP_DIR/date.tmp"
hostname > "$TMP_DIR/host.tmp"
whoami > "$TMP_DIR/whoami.tmp"
who > "$TMP_DIR/who.tmp"
pwd > "$TMP_DIR/pwd.tmp"
ls -la > "$TMP_DIR/ls.tmp"
uname -srm > "$TMP_DIR/kernel.tmp"
grep "PRETTY_NAME" /etc/os-release | cut -d= -f2 | tr -d '"' > "$TMP_DIR/os.tmp"
grep -m1 "model name" /proc/cpuinfo | cut -d: -f2 | sed 's/^[ \t]*//' > "$TMP_DIR/cpu_model.tmp"
grep -m1 "cpu MHz" /proc/cpuinfo | cut -d: -f2 | sed 's/^[ \t]*//' > "$TMP_DIR/cpu_mhz.tmp"
nproc > "$TMP_DIR/cpu_cores.tmp"
lscpu | grep -i "cache:" > "$TMP_DIR/cpu_cache.tmp"
grep "MemTotal" /proc/meminfo > "$TMP_DIR/mem.tmp"

if check_tool dmidecode dmidecode; then
    $SUDO dmidecode -s baseboard-product-name > "$TMP_DIR/board.tmp" 2>/dev/null
    $SUDO dmidecode -s bios-version > "$TMP_DIR/bios_ver.tmp" 2>/dev/null
    $SUDO dmidecode -s bios-release-date > "$TMP_DIR/bios_date.tmp" 2>/dev/null
fi
check_tool lspci pciutils && lspci > "$TMP_DIR/pci.tmp"

# --- пользователи ---
HAVE_LL2=0
check_tool lastlog2 lastlog2 && HAVE_LL2=1
{
    printf "%-12s %-6s %-40s %-28s %s\n" "USER" "UID" "GROUPS" "LAST LOGIN" "PASSWORD CHANGED"
    getent passwd | awk -F: '($3>=1000 && $3<65534) || $3==0 {print $1":"$3}' | sort -t: -k2 -n | while IFS=: read -r name uid; do
        groups=$(id -nG "$name" 2>/dev/null | tr ' ' ',')
        last="нет данных"
        if [ "$HAVE_LL2" -eq 1 ]; then
            l=$($SUDO lastlog2 -u "$name" 2>/dev/null | awk 'NR>1 {$1=""; sub(/^ +/,""); print}')
            [ -n "$l" ] && last="$l"
        fi
        pwchg=$($SUDO env LC_ALL=C chage -l "$name" 2>/dev/null | awk -F': ' '/Last password change/ {print $2}')
        [ -z "$pwchg" ] && pwchg="нет данных"
        printf "%-12s %-6s %-40s %-28s %s\n" "$name" "$uid" "$groups" "$last" "$pwchg"
    done
} > "$TMP_DIR/users.tmp"

if check_tool lslogins util-linux; then
    $SUDO lslogins -u -o USER,UID,LAST-LOGIN,PWD-CHANGE 2>/dev/null > "$TMP_DIR/lslogins.tmp"
fi

# --- параметры sshd ---
if check_tool sshd openssh-server; then
    $SUDO sshd -T 2>/dev/null | grep -E "^(permitrootlogin|port|logingracetime|maxauthtries|passwordauthentication|pubkeyauthentication) " > "$TMP_DIR/sshd_eff.tmp"
    while read -r key val; do
        if grep -qiE "^[[:space:]]*$key[[:space:]]" /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null; then
            src="задан явно в конфигурации"
        else
            src="значение по умолчанию"
        fi
        printf "%-24s %-14s %s\n" "$key" "$val" "($src)"
    done < "$TMP_DIR/sshd_eff.tmp" > "$TMP_DIR/sshd.tmp"
fi

# --- топ-5 процессов по памяти ---
ps -eo pid,ppid,user,%mem,cmd --sort=-%mem | head -n 6 > "$TMP_DIR/top5.tmp"

# --- подозрительные учётные записи ---
{
    echo "Пользователи с пустым паролем в /etc/shadow:"
    empty=$($SUDO awk -F: '$2=="" {print $1}' /etc/shadow 2>/dev/null)
    [ -n "$empty" ] && echo "$empty" || echo "  (нет)"
    echo "Пользователи с UID 0, кроме root:"
    uid0=$(getent passwd | awk -F: '$3==0 && $1!="root" {print $1}')
    [ -n "$uid0" ] && echo "$uid0" || echo "  (нет)"
} > "$TMP_DIR/suspicious.tmp"

# --- файлы с suid ---
find /usr/bin /usr/sbin -type f -perm -4000 -exec ls -l {} \; 2>/dev/null > "$TMP_DIR/suid.tmp"

# --- диски ---
if check_tool lsblk util-linux; then
    {
        lsblk -dn -e7 -o NAME,SIZE,MODEL
        echo ""
        lsblk -dn -e7 -o NAME,TYPE | while read -r dev dtype; do
            [ "$dtype" != "disk" ] && continue
            ss=$($SUDO blockdev --getss "/dev/$dev" 2>/dev/null)
            sz=$($SUDO blockdev --getsz "/dev/$dev" 2>/dev/null)
            echo "/dev/$dev: сектор=$ss байт, секторов=$sz"
        done
    } > "$TMP_DIR/disks.tmp"

    # --- разделы ---
    {
        lsblk -e7 -o NAME,PKNAME,TYPE,SIZE,PTTYPE,PARTUUID
        echo ""
        $SUDO blkid 2>/dev/null
    } > "$TMP_DIR/parts.tmp"

    # --- файловые системы ---
    {
        $SUDO lsblk -f -e7
        echo ""
        df -hT -x tmpfs -x devtmpfs
    } > "$TMP_DIR/filesystems.tmp"
fi

# --- точки монтирования ---
if check_tool findmnt util-linux; then
    {
        findmnt -l -o SOURCE,TARGET,FSTYPE,OPTIONS | grep -E '^(SOURCE|/dev/)'
        echo ""
        echo "Не смонтировано из /etc/fstab:"
        not_mounted=0
        while read -r dev mnt fs opts rest; do
            case "$dev" in
                ""|\#*) continue ;;
            esac
            [ "$fs" = "swap" ] || [ "$mnt" = "none" ] && continue
            if ! findmnt -M "$mnt" >/dev/null 2>&1; then
                echo "  $dev -> $mnt ($fs)"
                not_mounted=1
            fi
        done < /etc/fstab
        [ "$not_mounted" -eq 0 ] && echo "  (нет)"
    } > "$TMP_DIR/mounts.tmp"
fi

# --- LVM ---
if command -v pvs >/dev/null 2>&1 && [ -n "$($SUDO pvs --noheadings 2>/dev/null)" ]; then
    {
        echo "--- PV ---"
        $SUDO pvs 2>/dev/null
        echo ""
        echo "--- VG ---"
        $SUDO vgs 2>/dev/null
        echo ""
        echo "--- LV ---"
        $SUDO lvs -a -o +segtype,devices 2>/dev/null
    } > "$TMP_DIR/lvm.tmp"
else
    echo "LVM не используется" > "$TMP_DIR/lvm.tmp"
fi

# --- Docker ---
if ! command -v docker >/dev/null 2>&1; then
    echo "Docker не установлен" > "$TMP_DIR/docker.tmp"
elif ! systemctl is-active --quiet docker; then
    echo "Docker установлен, служба не запущена" > "$TMP_DIR/docker.tmp"
else
    {
        echo "Версия клиента: $($SUDO docker version --format '{{.Client.Version}}' 2>/dev/null)"
        echo "Версия сервера: $($SUDO docker version --format '{{.Server.Version}}' 2>/dev/null)"
        echo ""
        echo "--- Образы ---"
        if [ -n "$($SUDO docker images -q 2>/dev/null)" ]; then
            $SUDO docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.ID}}\t{{.Size}}" 2>/dev/null
        else
            echo "Образов нет"
        fi
        echo ""
        echo "--- Запущенные контейнеры ---"
        if [ -n "$($SUDO docker ps -q 2>/dev/null)" ]; then
            $SUDO docker ps --format "table {{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null
        else
            echo "Запущенных контейнеров нет"
        fi
    } > "$TMP_DIR/docker.tmp"
fi

# ---------- Этап 2. Формирование отчёта ----------
echo "Отчёт сформирован в режиме: $RUN_MODE (для чтения /etc/shadow, sshd -T, chage, blockdev, blkid, LVM и Docker нужны root или sudo)" > "$REPORT"
echo "Версия формата отчёта: $FORMAT_VERSION" >> "$REPORT"
echo "" >> "$REPORT"

{ cat "$TMP_DIR/date.tmp"; cat "$TMP_DIR/host.tmp"; } > "$TMP_DIR/s_date.tmp"
write_section "Date and host" "$TMP_DIR/s_date.tmp"

{ echo -n "OS: "; cat "$TMP_DIR/os.tmp"; echo -n "Kernel: "; cat "$TMP_DIR/kernel.tmp"; } > "$TMP_DIR/s_os.tmp"
write_section "OS and Kernel" "$TMP_DIR/s_os.tmp"

{ echo "Selected user:"; cat "$TMP_DIR/whoami.tmp"; echo "Active users:"; cat "$TMP_DIR/who.tmp"; } > "$TMP_DIR/s_user.tmp"
write_section "User Info" "$TMP_DIR/s_user.tmp"

{
    echo -n "CPU Model: "; cat "$TMP_DIR/cpu_model.tmp"
    echo -n "CPU MHz: "; cat "$TMP_DIR/cpu_mhz.tmp"
    echo -n "Cores: "; cat "$TMP_DIR/cpu_cores.tmp"
    echo "Cache:"; cat "$TMP_DIR/cpu_cache.tmp"
    cat "$TMP_DIR/mem.tmp"
} > "$TMP_DIR/s_cpu.tmp"
write_section "CPU and Memory" "$TMP_DIR/s_cpu.tmp"

{
    echo -n "Board: "; cat "$TMP_DIR/board.tmp"
    echo -n "BIOS Version: "; cat "$TMP_DIR/bios_ver.tmp"
    echo -n "BIOS Date: "; cat "$TMP_DIR/bios_date.tmp"
} > "$TMP_DIR/s_board.tmp"
write_section "Motherboard and BIOS" "$TMP_DIR/s_board.tmp"

write_section "PCI Devices" "$TMP_DIR/pci.tmp"

{ cat "$TMP_DIR/pwd.tmp"; echo "Content:"; cat "$TMP_DIR/ls.tmp"; } > "$TMP_DIR/s_dir.tmp"
write_section "Selected Dir and files" "$TMP_DIR/s_dir.tmp"

# --- разделы безопасности ---
{ cat "$TMP_DIR/users.tmp"; echo ""; echo "--- lslogins (для сравнения) ---"; cat "$TMP_DIR/lslogins.tmp" 2>/dev/null; } > "$TMP_DIR/s_users.tmp"
write_section "Пользователи" "$TMP_DIR/s_users.tmp"
write_section "Параметры sshd" "$TMP_DIR/sshd.tmp"
write_section "Топ-5 процессов по памяти" "$TMP_DIR/top5.tmp"
write_section "Подозрительные учётные записи" "$TMP_DIR/suspicious.tmp"
write_section "Файлы с suid (/usr/bin, /usr/sbin)" "$TMP_DIR/suid.tmp"

# --- разделы дисковой подсистемы ---
write_section "Диски" "$TMP_DIR/disks.tmp"
write_section "Разделы" "$TMP_DIR/parts.tmp"
write_section "Файловые системы" "$TMP_DIR/filesystems.tmp"
write_section "Точки монтирования" "$TMP_DIR/mounts.tmp"
write_section "LVM" "$TMP_DIR/lvm.tmp"

# --- раздел Docker ---
write_section "Docker" "$TMP_DIR/docker.tmp"

# ---------- Этап 3. Лог ----------
log_run

if [ -n "$SUDO_USER" ]; then
    chown -R "$SUDO_USER:$SUDO_USER" "$PASSPORT_DIR"
    chown "$SUDO_USER:$SUDO_USER" "$REPORT" 2>/dev/null
fi
chmod -R a+rX "$PASSPORT_DIR"
chmod a+r "$REPORT" 2>/dev/null
echo "Готово: отчёт $REPORT"
