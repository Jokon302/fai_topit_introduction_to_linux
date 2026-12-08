#!/bin/bash

mkdir -p PASSPORT/log PASSPORT/tmp
date > PASSPORT/tmp/date.tmp
whoami > PASSPORT/tmp/whoami.tmp
who > PASSPORT/tmp/who.tmp
pwd > PASSPORT/tmp/pwd.tmp
hostname > PASSPORT/tmp/host.tmp
ls -la > PASSPORT/tmp/ls.tmp

REPORT="PASSPORT/passport.txt"

echo "===Date and host===" > "$REPORT"
cat PASSPORT/tmp/date.tmp >> "$REPORT"
cat PASSPORT/tmp/host.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===User Info===" >> "$REPORT"
echo "Selected user:" >> "$REPORT"
cat PASSPORT/tmp/whoami.tmp >> "$REPORT"
echo "Active users:" >> "$REPORT"
cat PASSPORT/tmp/who.tmp >> "$REPORT"
echo "" >> "$REPORT"

echo "===Selected Dir and files===" >> "$REPORT"
cat PASSPORT/tmp/pwd.tmp >> "$REPORT"
echo "Content:" >> "$REPORT"
cat PASSPORT/tmp/ls.tmp >> "$REPORT"

echo "Script start at $(date)" > PASSPORT/log/report.log
find PASSPORT -type f -name "*.tmp" -delete
