#!/bin/bash

export PATH="$PATH:/usr/sbin:/sbin"

PASSPORT_DIR="PASSPORT"
TMP_DIR="$PASSPORT_DIR/tmp"
LOG_FILE="$PASSPORT_DIR/log/inventory.log"
REPORT="$PASSPORT_DIR/inventory.txt"
FORMAT_VERSION="v4"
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
while getopts ":o:h" opt; do
    case "$opt" in
        h)
            usage
            exit 0
            ;;
        o)
            [ -z "$OPTARG" ] && die "после -o укажите имя файла" 2
            REPORT="$OPTARG"
            ;;
        :)
            die "после -$OPTARG укажите имя файла" 2
            ;;
        \?)
            echo "Ошибка: неизвестный параметр -$OPTARG" >&2
            usage >&2
            exit 2
            ;;
    esac
done
shift $((OPTIND - 1))
if [ "$#" -gt 0 ]; then
    echo "Ошибка: лишний параметр $1" >&2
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
HAVE_LSBLK=0
HAVE_BLKID=0
HAVE_BLOCKDEV=0
HAVE_FINDMNT=0
check_tool lsblk util-linux && HAVE_LSBLK=1
check_tool blkid util-linux && HAVE_BLKID=1
check_tool blockdev util-linux && HAVE_BLOCKDEV=1
check_tool findmnt util-linux && HAVE_FINDMNT=1

if [ "$HAVE_LSBLK" -eq 1 ]; then
    {
        printf "%-12s %-8s %-10s %-12s %s\n" "DEVICE" "SIZE" "SECTOR_B" "SECTORS" "MODEL"
        $SUDO env LC_ALL=C lsblk -dn -e7 -p -P -o NAME,SIZE,MODEL,TYPE 2>/dev/null | \
            awk -F'"' '$8 == "disk" {print $2 "|" $4 "|" $6}' | while IFS='|' read -r dev size model; do
            ss="-"
            sz="-"
            if [ "$HAVE_BLOCKDEV" -eq 1 ]; then
                ss=$($SUDO env LC_ALL=C blockdev --getss "$dev" 2>/dev/null)
                sz=$($SUDO env LC_ALL=C blockdev --getsz "$dev" 2>/dev/null)
                [ -z "$ss" ] && ss="-"
                [ -z "$sz" ] && sz="-"
            fi
            [ -z "$size" ] && size="-"
            [ -z "$model" ] && model="-"
            printf "%-12s %-8s %-10s %-12s %s\n" "$dev" "$size" "$ss" "$sz" "$model"
        done
    } > "$TMP_DIR/disks.tmp"
fi

# --- разделы ---
if [ "$HAVE_LSBLK" -eq 1 ]; then
    $SUDO env LC_ALL=C lsblk -n -e7 -p -P -o NAME,PKNAME,TYPE,SIZE,PTTYPE,PARTUUID 2>/dev/null | \
        awk -F'"' '{print $2 "|" $4 "|" $6 "|" $8 "|" $10 "|" $12}' > "$TMP_DIR/parts_raw.tmp"
    {
        printf "%-14s %-12s %-8s %-8s %s\n" "PARTITION" "DISK" "SIZE" "PTTYPE" "PARTUUID"
        awk -F'|' '
        $3 == "disk" { disk_pt[$1] = $5; disks[++n] = $1 }
        $3 == "part" { has_part[$2] = 1; print $1 "|" $2 "|" $4 "|" $5 "|" $6 }
        END {
            for (i = 1; i <= n; i++) {
                d = disks[i]
                if (!has_part[d]) print "-|" d "|-|" disk_pt[d] "|-"
            }
        }' "$TMP_DIR/parts_raw.tmp" | while IFS='|' read -r part disk size pt pu; do
            if [ "$HAVE_BLKID" -eq 1 ] && [ "$part" != "-" ]; then
                [ -z "$pu" ] && pu=$($SUDO env LC_ALL=C blkid -s PARTUUID -o value "$part" 2>/dev/null)
                [ -z "$pt" ] && pt=$($SUDO env LC_ALL=C blkid -s PTTYPE -o value "$disk" 2>/dev/null)
            fi
            [ -z "$part" ] && part="-"
            [ -z "$disk" ] && disk="-"
            [ -z "$size" ] && size="-"
            [ -z "$pt" ] && pt="-"
            [ -z "$pu" ] && pu="-"
            printf "%-14s %-12s %-8s %-8s %s\n" "$part" "$disk" "$size" "$pt" "$pu"
        done
    } > "$TMP_DIR/parts.tmp"
fi

# --- файловые системы ---
if [ "$HAVE_LSBLK" -eq 1 ]; then
    LC_ALL=C df -hT -P 2>/dev/null > "$TMP_DIR/df_ht.tmp"
    {
        printf "%-28s %-12s %-38s %-16s %-8s %-8s %-6s %s\n" "DEVICE" "FSTYPE" "UUID" "LABEL" "SIZE" "USED" "USE%" "MOUNTPOINT"
        $SUDO env LC_ALL=C lsblk -fn -e7 -p -P -o NAME,TYPE,FSTYPE,UUID,LABEL,MOUNTPOINT,SIZE 2>/dev/null | \
            awk -F'"' '!seen[$2]++ {
                if ($4 == "lvm" && $2 ~ /_(rmeta|rimage|mlog|mimage)_[0-9]+$/) next
                if ($4 == "disk" && $6 == "") next
                print $2 "|" $6 "|" $8 "|" $10 "|" $12 "|" $14
            }' | while IFS='|' read -r dev fstype uuid label mnt lsize; do
            if [ "$HAVE_BLKID" -eq 1 ] && [ -z "$fstype" ]; then
                fstype=$($SUDO env LC_ALL=C blkid -s TYPE -o value "$dev" 2>/dev/null)
                [ -z "$uuid" ] && uuid=$($SUDO env LC_ALL=C blkid -s UUID -o value "$dev" 2>/dev/null)
                [ -z "$label" ] && label=$($SUDO env LC_ALL=C blkid -s LABEL -o value "$dev" 2>/dev/null)
            fi

            df_line=$(awk -v d="$dev" '$1 == d {print $3 "|" $4 "|" $6; exit}' "$TMP_DIR/df_ht.tmp")
            if [ -n "$df_line" ]; then
                fs_size=$(echo "$df_line" | cut -d'|' -f1)
                fs_used=$(echo "$df_line" | cut -d'|' -f2)
                fs_usep=$(echo "$df_line" | cut -d'|' -f3)
            else
                fs_size="-"
                [ -n "$fstype" ] && fs_size="$lsize"
                fs_used="-"
                fs_usep="-"
            fi

            [ -z "$fstype" ] && fstype="-"
            [ -z "$uuid" ] && uuid="-"
            [ -z "$label" ] && label="-"
            [ -z "$fs_size" ] && fs_size="-"
            [ -z "$mnt" ] && mnt="-"
            printf "%-28s %-12s %-38s %-16s %-8s %-8s %-6s %s\n" "$dev" "$fstype" "$uuid" "$label" "$fs_size" "$fs_used" "$fs_usep" "$mnt"
        done
    } > "$TMP_DIR/filesystems.tmp"
fi

# --- точки монтирования ---
if [ "$HAVE_FINDMNT" -eq 1 ]; then
    {
        printf "%-28s %-20s %-10s %s\n" "SOURCE" "TARGET" "FSTYPE" "OPTIONS"
        LC_ALL=C findmnt -rn -o SOURCE,TARGET,FSTYPE,OPTIONS 2>/dev/null | \
            awk '$1 ~ /^\/dev\// {printf "%-28s %-20s %-10s %s\n", $1, $2, $3, $4}'
        echo ""
        echo "Сверка с /etc/fstab (не смонтировано):"
        not_mounted=0
        if [ -r /etc/fstab ]; then
            while read -r spec tgt fstype opts dump pass; do
                case "$spec" in
                    ""|\#*) continue ;;
                esac
                if [ "$fstype" = "swap" ] || [ "$tgt" = "none" ]; then
                    continue
                fi
                if ! LC_ALL=C findmnt -rn -M "$tgt" >/dev/null 2>&1; then
                    echo "  [НЕ СМОНТИРОВАНО] $spec -> $tgt ($fstype, $opts)"
                    not_mounted=1
                fi
            done < /etc/fstab
        fi
        [ "$not_mounted" -eq 0 ] && echo "  (все записи из /etc/fstab смонтированы)"
    } > "$TMP_DIR/mounts.tmp"
fi

# --- LVM ---
{
    has_lvm=0
    if command -v pvs >/dev/null 2>&1 && command -v vgs >/dev/null 2>&1 && command -v lvs >/dev/null 2>&1; then
        $SUDO env LC_ALL=C pvs --noheadings --separator='|' -o pv_name,vg_name,pv_fmt,pv_attr,pv_size,pv_free 2>/dev/null > "$TMP_DIR/lvm_pvs.tmp"
        $SUDO env LC_ALL=C vgs --noheadings --separator='|' -o vg_name,pv_count,lv_count,snap_count,vg_attr,vg_size,vg_free,vg_extent_size 2>/dev/null > "$TMP_DIR/lvm_vgs.tmp"
        $SUDO env LC_ALL=C lvs -a --noheadings --separator='|' -o lv_name,vg_name,lv_attr,lv_size,segtype,stripes,stripe_size,copy_percent,devices 2>/dev/null > "$TMP_DIR/lvm_lvs.tmp"
        if [ -s "$TMP_DIR/lvm_pvs.tmp" ] || [ -s "$TMP_DIR/lvm_vgs.tmp" ] || [ -s "$TMP_DIR/lvm_lvs.tmp" ]; then
            has_lvm=1
        fi
    fi

    if [ "$has_lvm" -eq 0 ]; then
        echo "LVM не используется"
    else
        echo "--- Физические тома (PV) ---"
        printf "%-14s %-8s %-6s %-6s %-10s %s\n" "PV" "VG" "FMT" "ATTR" "PSIZE" "PFREE"
        awk -F'|' '{
            for (i=1; i<=NF; i++) { gsub(/^[ \t]+|[ \t]+$/, "", $i); if ($i == "") $i = "-" }
            printf "%-14s %-8s %-6s %-6s %-10s %s\n", $1, $2, $3, $4, $5, $6
        }' "$TMP_DIR/lvm_pvs.tmp"

        echo ""
        echo "--- Группы томов (VG) ---"
        printf "%-10s %-4s %-4s %-4s %-8s %-10s %-10s %s\n" "VG" "#PV" "#LV" "#SN" "ATTR" "VSIZE" "VFREE" "PE_SIZE"
        awk -F'|' '{
            for (i=1; i<=NF; i++) { gsub(/^[ \t]+|[ \t]+$/, "", $i); if ($i == "") $i = "-" }
            printf "%-10s %-4s %-4s %-4s %-8s %-10s %-10s %s\n", $1, $2, $3, $4, $5, $6, $7, $8
        }' "$TMP_DIR/lvm_vgs.tmp"

        echo ""
        echo "--- Логические тома (LV) ---"
        printf "%-22s %-8s %-12s %-8s %-8s %-4s %-8s %-8s %s\n" "LV" "VG" "ATTR" "LSIZE" "TYPE" "STR" "STRSIZE" "CPY%" "DEVICES"
        awk -F'|' '{
            for (i=1; i<=NF; i++) { gsub(/^[ \t]+|[ \t]+$/, "", $i); if ($i == "") $i = "-" }
            printf "%-22s %-8s %-12s %-8s %-8s %-4s %-8s %-8s %s\n", $1, $2, $3, $4, $5, $6, $7, $8, $9
        }' "$TMP_DIR/lvm_lvs.tmp"
    fi
} > "$TMP_DIR/lvm.tmp"

# ---------- Этап 2. Формирование отчёта ----------
echo "Отчёт сформирован в режиме: $RUN_MODE (для чтения /etc/shadow, sshd -T, chage, blockdev, blkid и LVM нужны root или sudo)" > "$REPORT"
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

# ---------- Этап 3. Лог ----------
log_run

if [ -n "$SUDO_USER" ]; then
    chown -R "$SUDO_USER:$SUDO_USER" "$PASSPORT_DIR"
    chown "$SUDO_USER:$SUDO_USER" "$REPORT" 2>/dev/null
fi
chmod -R a+rX "$PASSPORT_DIR"
chmod a+r "$REPORT" 2>/dev/null
echo "Готово: отчёт $REPORT"
