#!/bin/bash

export PATH="$PATH:/usr/sbin:/sbin"

mkdir -p PASSPORT/log PASSPORT/tmp

date > PASSPORT/tmp/date.tmp
hostname > PASSPORT/tmp/host.tmp
whoami > PASSPORT/tmp/whoami.tmp
who > PASSPORT/tmp/who.tmp
pwd > PASSPORT/tmp/pwd.tmp
ls -la > PASSPORT/tmp/ls.tmp
uname -srm > PASSPORT/tmp/kernel.tmp
grep "PRETTY_NAME" /etc/os-release | cut -d= -f2 | tr -d '"' > PASSPORT/tmp/os.tmp
grep -m1 "model name" /proc/cpuinfo | cut -d: -f2 | sed 's/^[ \t]*//' > PASSPORT/tmp/cpu_model.tmp
grep -m1 "cpu MHz" /proc/cpuinfo | cut -d: -f2 | sed 's/^[ \t]*//' > PASSPORT/tmp/cpu_mhz.tmp
nproc > PASSPORT/tmp/cpu_cores.tmp
lscpu | grep -i "cache:" > PASSPORT/tmp/cpu_cache.tmp
grep "MemTotal" /proc/meminfo > PASSPORT/tmp/mem.tmp
dmidecode -s baseboard-product-name > PASSPORT/tmp/board.tmp 2>/dev/null
dmidecode -s bios-version > PASSPORT/tmp/bios_ver.tmp 2>/dev/null
dmidecode -s bios-release-date > PASSPORT/tmp/bios_date.tmp 2>/dev/null
lspci > PASSPORT/tmp/pci.tmp

REPORT="PASSPORT/inventory.txt"

echo "===Date and host===" > "$REPORT"
cat PASSPORT/tmp/date.tmp >> "$REPORT"
cat PASSPORT/tmp/host.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===OS and Kernel===" >> "$REPORT"
echo -n "OS: " >> "$REPORT"
cat PASSPORT/tmp/os.tmp >> "$REPORT"
echo -n "Kernel: " >> "$REPORT"
cat PASSPORT/tmp/kernel.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===User Info===" >> "$REPORT"
echo "Selected user:" >> "$REPORT"
cat PASSPORT/tmp/whoami.tmp >> "$REPORT"
echo "Active users:" >> "$REPORT"
cat PASSPORT/tmp/who.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===CPU and Memory===" >> "$REPORT"
echo -n "CPU Model: " >> "$REPORT"
cat PASSPORT/tmp/cpu_model.tmp >> "$REPORT"
echo -n "CPU MHz: " >> "$REPORT"
cat PASSPORT/tmp/cpu_mhz.tmp >> "$REPORT"
echo -n "Cores: " >> "$REPORT"
cat PASSPORT/tmp/cpu_cores.tmp >> "$REPORT"
echo "Cache:" >> "$REPORT"
cat PASSPORT/tmp/cpu_cache.tmp >> "$REPORT"
cat PASSPORT/tmp/mem.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===Motherboard and BIOS===" >> "$REPORT"
echo -n "Board: " >> "$REPORT"
cat PASSPORT/tmp/board.tmp >> "$REPORT"
echo -n "BIOS Version: " >> "$REPORT"
cat PASSPORT/tmp/bios_ver.tmp >> "$REPORT"
echo -n "BIOS Date: " >> "$REPORT"
cat PASSPORT/tmp/bios_date.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===PCI Devices===" >> "$REPORT"
cat PASSPORT/tmp/pci.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===Selected Dir and files===" >> "$REPORT"
cat PASSPORT/tmp/pwd.tmp >> "$REPORT"
echo "Content:" >> "$REPORT"
cat PASSPORT/tmp/ls.tmp >> "$REPORT"

echo "Script start at $(date)" >> PASSPORT/log/inventory.log
find PASSPORT -type f -name "*.tmp" -delete

if [ -n "$SUDO_USER" ]; then
    chown -R "$SUDO_USER:$SUDO_USER" PASSPORT
fi
chmod -R a+rX PASSPORT
