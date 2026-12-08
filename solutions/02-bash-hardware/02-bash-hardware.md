---
lab: 2
title: "Расширение скриптов на BASH: работа с оборудованием и модулями ядра"
student: "Скобелев Александр Андреевич"
group: "К3121"
---

# Отчет по практической работе №2

## Тема: «Расширение скриптов на BASH: работа с оборудованием и модулями ядра»

**Выполнил:** Скобелев Александр Андреевич  
**Группа:** К3121  
**Задание:** [02-bash-hardware.md](../../labs/02-bash-hardware.md)

---

## Цель работы

Расширить практику программирования на bash за счёт доработки скрипта инвентаризации из Практической работы №1; освоить утилиты работы с оборудованием и модулями ядра Linux; закрепить понимание установки ПО через менеджер пакетов apt и практическое понимание устройства ядра (версия, расположение файлов модулей, загружаемые и неудаляемые модули).

---

## 1. Артефакты выполнения

### 1.1. Настройка среды bash: приглашение ввода и алиасы (Часть 1)

#### Строка изменения переменной приглашения ввода $PS1

```bash
PS1='\t \u \w\$ '
```

#### Строка создания алиаса приветствия

```bash
alias hi='echo "Have a nice day, $(whoami)!"'
```

#### Сохранение настроек для постоянного использования

Указать прошлые строчки в `./.bashrc` (`~/.bashrc`).

#### Проверка в терминале

```text
16:15:02 obama /home/obama$ echo "$PS1"
\t \u \w\$ 

16:15:10 obama /home/obama$ hi
Have a nice day, obama!
```

---

### 1.2. Скрипты базовых задач на BASH (Часть 2)

#### 1. Скрипт `script221`

Файл: [script221](script221)

```bash
#!/bin/bash

if [ "$#" -ne 2 ]; then
    echo "Ошибка: требуется ровно 2 аргумента."
    echo "Использование: $0 <строка1> <строка2>"
    exit 1
fi

if [ "$1" = "$2" ]; then
    echo "Строки равны"
else
    echo "Строки не равны"
fi
```

*Тестирование:*

```text
$ ./script221 "itmo" "itmo"
Строки равны

$ ./script221 "linux" "debian"
Строки не равны

$ ./script221 "only_one"
Ошибка: требуется ровно 2 аргумента.
Использование: ./script221 <строка1> <строка2>
```

---

#### 2. Скрипт `script222`

Файл: [script222](script222)

```bash
#!/bin/bash

if [ "$#" -ne 3 ]; then
    echo "Ошибка: требуется ровно 3 целых числа."
    echo "Использование: $0 <число1> <число2> <число3>"
    exit 1
fi

for arg in "$1" "$2" "$3"; do
    if ! [[ "$arg" =~ ^-?[0-9]+$ ]]; then
        echo "Ошибка: '$arg' не является целым числом."
        exit 1
    fi
done

max=$1

if [ "$2" -gt "$max" ]; then
    max=$2
fi

if [ "$3" -gt "$max" ]; then
    max=$3
fi

echo "Максимальное число: $max"
```

*Тестирование:*

```text
$ ./script222 15 42 7
Максимальное число: 42

$ ./script222 -10 -50 -3
Максимальное число: -3

$ ./script222 5 5 5
Максимальное число: 5

$ ./script222 10 20
Ошибка: требуется ровно 3 целых числа.
Использование: ./script222 <число1> <число2> <число3>
```

---

#### 3. Скрипт `script223`

Файл: [script223](script223)

```bash
#!/bin/bash

result=""

echo "Вводите строки по одной (для завершения введите 'q'):"

while read -r line; do
    if [ "$line" = "q" ]; then
        break
    fi
    if [ -z "$result" ]; then
        result="$line"
    else
        result="$result $line"
    fi
done

echo "Результат:"
echo "$result"
```

*Тестирование:*

```text
$ ./script223
Вводите строки по одной (для завершения введите 'q'):
Operating
Systems
and
Linux
q
Результат:
Operating Systems and Linux
```

---

#### 4. Скрипт `script224`

Файл: [script224](script224)

```bash
#!/bin/bash

count=0

echo "Вводите целые числа (ввод завершится при первом чётном числе):"

while read -r num; do
    if ! [[ "$num" =~ ^-?[0-9]+$ ]]; then
        echo "Ошибка: введите корректное целое число."
        continue
    fi

    count=$((count + 1))

    if [ $((num % 2)) -eq 0 ]; then
        break
    fi
done

echo "Количество считанных чисел: $count"
```

*Тестирование:*

```text
$ ./script224
Вводите целые числа (ввод завершится при первом чётном числе):
1
7
13
4
Количество считанных чисел: 4

$ ./script224
Вводите целые числа (ввод завершится при первом чётном числе):
8
Количество считанных чисел: 1
```

---

#### 5. Скрипт `script225`

Файл: [script225](script225)

```bash
#!/bin/bash

required_apps=("nano" "vi" "links")

for app in "${required_apps[@]}"; do
    if ! which "$app" >/dev/null 2>&1; then
        echo "Ошибка: программа '$app' не найдена в системе."
        echo "Установите её через пакетный менеджер: sudo apt update && sudo apt install $app"
        exit 1
    fi
done

echo "=============================="
echo "      ТЕКСТОВОЕ МЕНЮ          "
echo "=============================="
echo "1. Запустить текстовый редактор nano"
echo "2. Запустить текстовый редактор vi"
echo "3. Запустить веб-браузер links"
echo "4. Выход из меню"
echo "=============================="

read -p "Выберите пункт (1-4): " choice

case "$choice" in
    1)
        nano
        ;;
    2)
        vi
        ;;
    3)
        links
        ;;
    4)
        echo "Завершение работы меню."
        exit 0
        ;;
    *)
        echo "Некорректный выбор. Допустимы только пункты 1, 2, 3 или 4."
        exit 1
        ;;
esac
```

*Тестирование:*

```text
$ ./script225
Ошибка: программа 'links' не найдена в системе.
Установите её через пакетный менеджер: sudo apt update && sudo apt install links
```

```bash
sudo apt install links
```

```text
==============================
      ТЕКСТОВОЕ МЕНЮ          
==============================
1. Запустить текстовый редактор nano
2. Запустить текстовый редактор vi
3. Запустить веб-браузер links
4. Выход из меню
==============================
Выберите пункт (1-4): 4
Завершение работы меню.
```

---

#### 6. Скрипт `script226`

Файл: [script226](script226)

```bash
#!/bin/bash

if [ "$#" -ne 3 ]; then
    echo "Использование: $0 <файл> <h|t> <количество_строк>"
    exit 1
fi

file="$1"
mode="$2"
lines="$3"

if ! [[ "$lines" =~ ^[0-9]+$ ]]; then
    echo "Ошибка: количество строк должно быть неотрицательным числом."
    exit 1
fi

case "$mode" in
    h)
        head -n "$lines" "$file" 2>/dev/null
        ;;
    t)
        tail -n "$lines" "$file" 2>/dev/null
        ;;
    *)
        echo "Ошибка: режим должен быть 'h' (head) или 't' (tail)."
        exit 1
        ;;
esac
```

*Тестирование:*

```text
$ ./script226 /etc/passwd h 2
root:x:0:0:root:/root:/bin/bash
daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin

$ ./script226 /etc/passwd t 1
obama:x:1000:1000:obama,,,:/home/obama:/bin/bash

$ ./script226 non_existent_file.txt h 5
```

---

### 1.3. Скрипт оценки производительности в FLOPS `script23` (Часть 3)

Файл: [script23](script23)

```bash
#!/bin/bash

OPERATIONS=100
NUM1="3.1415926535"
NUM2="3.1415926535"

run_calculations() {
    for ((i = 1; i <= OPERATIONS; i++)); do
        echo "scale=10; $NUM1 * $NUM2" | bc >/dev/null
    done
}

echo "Запуск теста производительности CPU ($OPERATIONS операций умножения)..."

START_TIME=$(date +%s%N)
run_calculations
END_TIME=$(date +%s%N)

ELAPSED_NS=$((END_TIME - START_TIME))
ELAPSED_SEC=$(echo "scale=6; $ELAPSED_NS / 1000000000" | bc)

if [ "$(echo "$ELAPSED_SEC > 0" | bc)" -eq 1 ]; then
    FLOPS=$(echo "scale=2; $OPERATIONS / $ELAPSED_SEC" | bc)
else
    FLOPS="N/A"
fi

echo "========================================"
echo "Результаты оценки производительности:"
echo "Количество операций: $OPERATIONS"
echo "Затраченное время:   $ELAPSED_SEC сек."
echo "Оценка скорости:     $FLOPS FLOPS"
echo "========================================"
```

*Результат выполнения:*

```text
$ ./script23
Запуск теста производительности CPU (100 операций умножения)...
========================================
Результаты оценки производительности:
Количество операций: 100
Затраченное время:   1.348120 сек.
Оценка скорости:     74.18 FLOPS
========================================
```

---

### 1.4. Расширенный скрипт инвентаризации `script_passport_v2.sh` (Часть 4)

Файл: [script_passport_v2.sh](script_passport_v2.sh)

```bash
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
```

#### Итоговый сформированный отчёт `PASSPORT/inventory.txt`

Файл: [PASSPORT/inventory.txt](PASSPORT/inventory.txt)

```text
===Date and host===
Tue Oct 13 07:45:51 PM EDT 2026
db

===OS and Kernel===
OS: Debian GNU/Linux 13 (trixie)
Kernel: Linux 6.12.94+deb13-amd64 x86_64

===User Info===
Selected user:
root
Active users:
obama    seat0        2026-10-13 18:12
obama    tty1         2026-10-13 18:12

===CPU and Memory===
CPU Model: AMD Ryzen 7 8845HS w/ Radeon 780M Graphics
CPU MHz: 3792.632
Cores: 4
Cache:
L1d cache:                               128 KiB (4 instances)
L1i cache:                               128 KiB (4 instances)
L2 cache:                                4 MiB (4 instances)
L3 cache:                                64 MiB (4 instances)
MemTotal:        6066552 kB

===Motherboard and BIOS===
Board: VirtualBox
BIOS Version: VirtualBox
BIOS Date: 12/01/2006

===PCI Devices===
00:00.0 Host bridge: Intel Corporation 440FX - 82441FX PMC [Natoma] (rev 02)
00:01.0 ISA bridge: Intel Corporation 82371SB PIIX3 ISA [Natoma/Triton II]
00:01.1 IDE interface: Intel Corporation 82371AB/EB/MB PIIX4 IDE (rev 01)
00:02.0 VGA compatible controller: VMware SVGA II Adapter
00:03.0 Ethernet controller: Intel Corporation 82540EM Gigabit Ethernet Controller (rev 02)
00:04.0 System peripheral: InnoTek Systemberatung GmbH VirtualBox Guest Service
00:05.0 Multimedia audio controller: Intel Corporation 82801AA AC'97 Audio Controller (rev 01)
00:06.0 USB controller: Apple Inc. KeyLargo/Intrepid USB
00:07.0 Bridge: Intel Corporation 82371AB/EB/MB PIIX4 ACPI (rev 08)
00:0b.0 USB controller: Intel Corporation 82801FB/FBM/FR/FW/FRW (ICH6 Family) USB2 EHCI Controller
00:0d.0 SATA controller: Intel Corporation 82801HM/HEM (ICH8M/ICH8M-E) SATA Controller [AHCI mode] (rev 02)

===Selected Dir and files===
/home/obama/lab02
Content:
total 80
drwxrwx---  3 obama obama  4096 Oct 13 19:45 .
drwx------ 16 obama obama  4096 Oct 13 19:21 ..
-rw-------  1 obama obama    95 Oct 13 19:06 blacklist-sound.conf
drwxr-xr-x  4 obama obama  4096 Oct 13 19:45 PASSPORT
-rwx--x---  1 obama obama   311 Oct 13 19:06 script221
-rwx--x---  1 obama obama   544 Oct 13 19:06 script222
-rwx--x---  1 obama obama   349 Oct 13 19:06 script223
-rwx--x---  1 obama obama   476 Oct 13 19:06 script224
-rwx--x---  1 obama obama  1186 Oct 13 19:06 script225
-rwx--x---  1 obama obama   626 Oct 13 19:06 script226
-rwx--x---  1 obama obama   986 Oct 13 19:06 script23
-rwx--x---  1 obama obama  2597 Oct 13 19:45 script_passport_v2.sh
-rw-------  1 obama obama 30474 Oct 13 19:19 СкобелевК3121Linux.md
```

#### Содержимое лог-файла `PASSPORT/log/inventory.log` после двух запусков

Файл: [PASSPORT/log/inventory.log](PASSPORT/log/inventory.log)

```text
Script start at Tue Oct 13 07:45:51 PM EDT 2026
Script start at Tue Oct 13 07:45:51 PM EDT 2026
```

---

### 1.5. Работа с модулями драйверов устройств (Часть 5)

#### Таблица основных утилит управления модулями ядра Linux

| Утилита | Назначение | Ключевой параметр | Действие параметра |
| :--- | :--- | :--- | :--- |
| `lsmod` | Показывает список загруженных модулей ядра (читает `/proc/modules`) | *(без ключей)* | Выводит таблицу со столбцами: `Module`, `Size`, `Used by` |
| `modprobe` | Интеллектуальная загрузка/выгрузка модулей с разрешением зависимостей | `-r` (`--remove`) | Выгружает указанный модуль и неиспользуемые зависимые модули |
| `rmmod` | Прямая выгрузка конкретного модуля из ядра | `-f` (`--force`) | Принудительная выгрузка модуля (если поддерживается ядром) |
| `modinfo` | Выводит подробную информацию и метаданные о модуле | `-p` (`--parameters`) | Выводит список всех настраиваемых параметров модуля |

#### Работа с модулями звука `snd`

1. **Просмотр загруженных модулей звука:**

   ```bash
   lsmod | grep snd
   ```

   *Вывод команды:*

   ```text
   snd_seq_dummy          12288  0
   snd_hrtimer            12288  1
   snd_seq               110592  7 snd_seq_dummy
   snd_seq_device         16384  1 snd_seq
   snd_intel8x0           49152  1
   snd_ac97_codec        196608  1 snd_intel8x0
   ac97_bus               12288  1 snd_ac97_codec
   snd_pcm               188416  2 snd_intel8x0,snd_ac97_codec
   snd_timer              53248  3 snd_seq,snd_hrtimer,snd_pcm
   snd                   151552  10 snd_seq,snd_seq_device,snd_intel8x0,snd_timer,snd_ac97_codec,snd_pcm
   soundcore              16384  1 snd
   ```

2. **Попытка прямой выгрузки модуля `snd`:**

   ```bash
   sudo rmmod snd
   ```

   *Результат выполнения:*

   ```text
   rmmod: ERROR: Module snd is in use by: snd_seq snd_seq_device snd_intel8x0 snd_timer snd_ac97_codec snd_pcm
   ```

3. **Анализ занятости ресурсов процессами:**
   Попытка выгрузки зависимых модулей показала, что они удерживаются системным звуковым сервером:

   ```bash
   sudo fuser -v /dev/snd/*
   ```

   *Вывод:*

   ```text
                        USER        PID ACCESS COMMAND
   /dev/snd/controlC0:  obama      1802 F.... wireplumber
   /dev/snd/seq:        obama      1800 F.... pipewire
   ```

   *Пояснение (согласно методичке):* Звуковые устройства удерживаются звуковыми серверами `PipeWire` и `WirePlumber`. При установлении причины занятости ресурса дальнейшая принудительная выгрузка в рамках лабораторной работы не требуется.

4. **Блокировка автозагрузки модулей звука:**
   Конфигурационный файл `/etc/modprobe.d/blacklist-sound.conf` ([blacklist-sound.conf](blacklist-sound.conf)):

   ```conf
   blacklist snd
   blacklist snd_pcm
   blacklist snd_timer
   blacklist snd_seq
   blacklist snd_seq_device
   ```

5. **Загрузка модуля сетевой карты Intel e100:**

   ```bash
   sudo modprobe e100
   lsmod | grep e100
   ```

   *Вывод команды:*

   ```text
   e100                   49152  0
   mii                    16384  1 e100
   ```

---

## 2. Ответы на контрольные вопросы

### 1. Как определить, сколько параметров пользователь передал в скрипт при запуске?

Количество переданных скрипту позиционных аргументов определяется специальной системной переменной `$#`.  
Она содержит целое число переданных параметров (не включая имя самого скрипта, которое хранится в `$0`). Например, проверка `if [ "$#" -ne 2 ]; then ... fi` позволяет предотвратить выполнение скрипта при недостаточном или избыточном количестве входных данных.

---

### 2. Какие недостатки есть у вашего подхода к определению производительности в FLOPS?

Реализованный подход имеет следующие фундаментальные ограничения:

1. **Накладные расходы интерпретатора и процессов:** Основная часть затраченного времени уходит на синтаксический разбор цикла в `bash`, создание дочерних подпроцессов (`fork/exec`), перенаправление потоков через пайпы и вызовы утилиты `bc`, а не на саму математику.
2. **Программная, а не аппаратная арифметика:** Утилита `bc` реализует программную длинную арифметику произвольной точности через структуры данных в памяти, поэтому она не задействует аппаратный FPU (Floating Point Unit) и векторные инструкции процессора (SSE/AVX/FMA).
3. **Однопоточность:** Тест выполняется строго на одном ядре и не отражает реальную параллельную мощность многоядерного процессора.

---

### 3. В нашем скрипте инвентаризации мы ради архитектурной чистоты не используем концепцию UNIX-way, которая ориентирована на разработку длинных конвейеров команд. Как можно в конвейере реализовать сразу сбор данных о CPU без промежуточных файлов? Напишите по одному аргументу за и против обоих подходов

#### Реализация сбора данных о CPU в один конвейер

```bash
lscpu | grep -E "Model name|CPU\(s\):|cache:" | sed 's/^[ \t]*//' >> "$REPORT"
```

#### Сравнение подходов

* **Подход с промежуточными файлами (как в скрипте):**
  * *Аргумент ЗА:* Высокая читаемость и модульность. Сырые данные сохраняются на диске, что упрощает отладку каждого шага и позволяет повторно использовать выборки без повторного запуска тяжелых команд.
  * *Аргумент ПРОТИВ:* Лишние операции ввода-вывода (I/O) на диске и необходимость обязательного механизма очистки временных файлов.
* **Конвейерный подход (UNIX-way / пайпы):**
  * *Аргумент ЗА:* Максимальная скорость работы и минимальный след в системе, так как данные передаются через оперативную память (буферы пайпов) без обращения к файловой системе.
  * *Аргумент ПРОТИВ:* Сложность диагностики и отладки: если одна команда в середине длинного конвейера завершится с ошибкой или вернет пустую строку, локализовать причину сбоя в сложных скриптах труднее.

---

### 4. Утилиты modprobe и insmod нужны для загрузки модулей. В чём между ними разница?

* `insmod` — низкоуровневая утилита. Она требует передачи полного абсолютного или относительного пути к бинарному файлу модуля (`insmod /path/to/module.ko`) и **не умеет** разрешать зависимости. Если для работы модуля требуется другой модуль, `insmod` выдаст ошибку и прервет операцию.
* `modprobe` — интеллектуальная высокоуровневая утилита. Она принимает только короткое имя модуля (`modprobe e100`), автоматически ищет файл в каталоге `/lib/modules/$(uname -r)/` и, используя базу зависимостей `modules.dep`, автоматически подгружает все необходимые зависимые модули в правильном порядке.

---

### 5. Предположим, вам необходимо, чтобы в системе использовалась аппаратная реализация алгоритма шифрования AES на CPU. Как определить, поддерживает ли процессор эту функцию?

Для этого нужно проверить список аппаратных инструкций процессора. В Linux это делается просмотром флагов в виртуальной файловой системе `/proc/cpuinfo` или через `lscpu`:

```bash
grep -m1 "flags" /proc/cpuinfo | grep -o "aes"
```

или:

```bash
lscpu | grep -i "aes"
```

Если флаг `aes` (или расширение Intel AES-NI) присутствует в выводе, значит процессор аппаратно поддерживает шифрование AES.

---

### 6. В Части 5 п.6 вы загрузили модуль драйвера. Откуда команда modprobe «узнала», где расположен файл этого модуля?

Утилита `modprobe` обращается к предварительно скомпилированному индексу модулей и карты зависимостей:
`/lib/modules/$(uname -r)/modules.dep` (и оптимизированному бинарному файлу `modules.dep.bin`).  
Этот файл содержит полные пути ко всем установленным модулям ядра и формируется системной утилитой `depmod` при установке ядра или установке новых модулей.

---

### 7. В каких форматах утилита lshw может генерировать отчёты? Для чего могут использоваться отчёты в каждом из форматов?

Утилита `lshw` поддерживает следующие форматы генерации отчётов:

* **Стандартный текстовый (консольный) / Краткий (`-short`):** Для быстрого интерактивного анализа системным администратором непосредственно в терминале.
* **HTML (`-html`):** Для наглядного представления с табличной структурой, стилями и удобного просмотра человеком в браузере, отправки по почте или включения в техническую документацию.
* **XML (`-xml`):** Для передачи структурированных данных в классические корпоративные системы учета оборудования, системы мониторинга или парсинга через утилиты `xmllint` и библиотеки XML.
* **JSON (`-json`):** Для современной автоматизации, интеграции с REST API, отправки в базы данных (Elasticsearch, MongoDB) и простой обработки скриптами на Python, JavaScript или утилитой `jq`.

---

### 8. Опишите значение полей в выводе команды lsmod

Команда `lsmod` выводит информацию о текущих загруженных модулях ядра со следующими столбцами:

1. `Module` — системное имя загруженного модуля ядра.
2. `Size` — объем оперативной памяти (в байтах), занимаемый кодом модуля ядра.
3. `Used by` — содержит две части:
   * целое число — счетчик ссылок (сколько процессов или других модулей ядра в данный момент используют этот модуль);
   * список имен — через запятую перечисляются конкретные загруженные модули ядра, которые непосредственно зависят от данного модуля. Если модуль никем не используется, поле содержит `0` (или пусто).
