---
lab: 1
title: "Основы работы с VirtualBox и Linux"
student: "Скобелев Александр Андреевич"
group: "К3121"
---

# Отчет по практической работе №1

## Тема: «Основы работы с VirtualBox и Linux»

**Выполнил:** Скобелев Александр Андреевич  
**Группа:** К3121  
**Задание:** [01-virtualbox-linux.md](../../labs/01-virtualbox-linux.md)

---

## Цель работы

Настроить виртуальный стенд для лабораторных работ. Получить практические навыки работы с системой виртуализации VirtualBox и с консолью Linux.

---

## 1. Артефакты выполнения

### 1.1. Таблица команд терминала Linux (Часть 3, п. 2)

| Команда | Назначение | Пример 1 | Пример 2 |
| :--- | :--- | :--- | :--- |
| `hostname` | Выводит или временно настраивает имя хоста в сети | `hostname` | `hostname -I` |
| `tty` | Выводит имя терминала, подключенного к стандартному вводу | `tty` | `tty -s` |
| `pwd` | Выводит полный абсолютный путь текущей рабочей директории | `pwd` | `pwd -P` |
| `whoami` | Выводит имя учетной записи текущего пользователя | `whoami` | `whoami --help` |
| `who` | Отображает список пользователей, авторизованных в системе | `who` | `who -b` |
| `date` | Отображает текущую дату и время или задает их | `date` | `date +"%Y-%m-%d %H:%M:%S"` |
| `ls` | Выводит список файлов и папок в директории | `ls -la` | `ls -lh /var/log` |
| `mkdir` | Создает новые каталоги | `mkdir PASSPORT` | `mkdir -p dir1/dir2/dir3` |
| `touch` | Создает пустой файл или обновляет временные метки существующего | `touch file.tmp` | `touch -t 202609011200 old.txt` |
| `cd` | Переходит в указанный каталог файловой системы | `cd PASSPORT` | `cd ..` |
| `cp` | Копирует файлы или директории | `cp file.txt copy.txt` | `cp -r /source /dest` |
| `mv` | Перемещает или переименовывает файлы и каталоги | `mv old_name.txt new_name.txt` | `mv file.tmp PASSPORT/tmp/` |
| `rm` | Удаляет файлы или директории | `rm file.tmp` | `rm -rf /tmp/test_dir` |
| `rmdir` | Удаляет пустые директории | `rmdir empty_dir` | `rmdir -p parent/child` |
| `find` | Выполняет поиск файлов и папок по заданным критериям | `find . -name "*.tmp"` | `find PASSPORT -type f -name "*.tmp" -delete` |
| `grep` | Осуществляет поиск строк по шаблону/регулярному выражению | `grep "bash" /etc/passwd` | `ps aux \| grep ssh` |
| `cat` | Считывает файлы и объединяет/выводит их поток в терминал | `cat /etc/hostname` | `cat file1.txt file2.txt > full.txt` |
| `echo` | Выводит переданную строку текста на экран или перенаправляет в поток | `echo "Hello, Linux!"` | `echo $USER` |

---

### 1.2. Скрипт диагностики `script_passport.sh`

Файл: [script_passport.sh](script_passport.sh)

```bash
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
```

### 1.3. Отчёт скрипта и лог

Файлы: [PASSPORT/passport.txt](PASSPORT/passport.txt), [PASSPORT/log/report.log](PASSPORT/log/report.log)

```text
===Date and host===
Mon Sep 28 03:17:55 PM EDT 2026
db

===User Info===
Selected user:
root
Active users:
root     pts/1        2026-09-28 14:35
obama    seat0        2026-09-28 13:47
obama    tty1         2026-09-28 13:47

===Selected Dir and files===
/home/obama/Downloads
Content:
total 24
drwxr-xr-x  5 obama obama 4096 Sep 28 15:17 .
drwx------ 14 obama obama 4096 Sep 28 14:39 ..
drwxr-xr-x  4 root  root  4096 Sep 28 15:11 PASSPORT
drwxrwxr-x  2 obama obama 4096 Sep 28 14:40 s
drwxrwxr-x  2 obama obama 4096 Sep 28 14:43 s1
-rwxrwxr-x  1 obama obama  859 Sep 28 15:17 scipt_pass.sh
```

Лог:

```text
Script start at Mon Sep 28 03:17:55 PM EDT 2026
```

---

## 2. Ответы на контрольные вопросы

### 1. Что произошло, когда вы применяли команду `chmod`, чтобы сделать файл исполняемым?

У файла изменились права доступа в файловой системе — ему добавился флаг `x` (execute). До этого Linux считал его обычным текстовым файлом и при попытке запуска выдавал ошибку «Permission denied». После добавления права на выполнение система понимает, что файл можно запускать напрямую как программу или скрипт через интерпретатор (`bash`).

---

### 2. Для каких процессорных архитектур есть готовые дистрибутивы Debian?

Debian собран под большинство распространенных архитектур:
* `amd64` — стандартные 64-битные ПК и серверы (Intel / AMD);
* `arm64` — 64-битные ARM-процессоры (серверы, Raspberry Pi 4/5, Mac на Apple Silicon);
* `i386` — старые 32-битные процессоры x86;
* `armel` и `armhf` — 32-битные ARM-платы и микрокомпьютеры;
* `ppc64el` — серверы на базе архитектуры IBM POWER;
* `mips64el`, `s390x` (мейнфреймы IBM) и `riscv64` (открытая архитектура RISC-V).

---

### 3. Разница вариантов поставки Debian, сценарии применения и источники пакетов

#### В чем разница и где какой удобнее применять:

* **Netinstall**:
  * *В чем суть:* Минимальный установочный образ (весит около 300–700 МБ), где есть только установщик и базовое ядро.
  * *Где удобно:* Лучший выбор для дома и серверов, если есть нормальный интернет. Быстро скачивается, а в процессе установки сам выкачивает только свежие версии нужных программ.
* **Live-image**:
  * *В чем суть:* Система запускается прямо с флешки в оперативную память, ставить её на диск не обязательно.
  * *Где удобно:* Потестировать дистрибутив перед установкой или использовать как «реаниматор», чтобы восстановить упавшую систему или скинуть нужные файлы со сломанного диска.
* **Образ DVD**:
  * *В чем суть:* Большой автономный образ (от 4 ГБ), в который сразу вшита куча программ, рабочих столов и библиотек.
  * *Где удобно:* Когда на машине вообще нет интернета (закрытый контур, серверная без сети) и всё приходится ставить чисто офлайн.
* **Cloud**:
  * *В чем суть:* Готовый файл виртуального диска (`.qcow2`, `.raw`) без классического установщика.
  * *Где удобно:* Для быстрого создания виртуалок в облаках (OpenStack, AWS, Proxmox). Разворачивается за пару секунд через автоматические скрипты настройки (`cloud-init`).

#### Откуда берутся пакеты при установке?

* В **Netinstall** и **Cloud** пакеты качаются напрямую из интернета с официальных зеркал Debian (`deb.debian.org`) по HTTP/HTTPS.
* В **DVD-образах** пакеты берутся локально прямо с самого диска/образа (из источника `cdrom://`) без подключения к интернету.
