---
lab: 3
title: "Подсистема безопасности Linux: пользователи, права, SSH, процессы"
student: "Скобелев Александр Андреевич"
group: "К3121"
---

# Отчет по практической работе №3

## Тема: «Подсистема безопасности Linux: пользователи, права, SSH, процессы»

**Выполнил:** Скобелев Александр Андреевич  
**Группа:** К3121  
**Задание:** [03-linux-users-processes.md](../../labs/03-linux-users-processes.md)

---

## Цель работы

Освоить базовые механизмы безопасности Linux: учётные записи и группы, права на файлы и каталоги, удалённый доступ по SSH (по паролю и по ключам), повышение привилегий через `su` и `sudo`; научиться наблюдать за процессами (`PID`, `PPID`, `htop`) и запускать их в фоне; доработать скрипт инвентаризации (`script_passport_v3.sh`).

---

## 1. Артефакты выполнения

### 1.1. Часть 1. Стенд и подключение по паролю

#### Проверка службы SSH

```text
$ systemctl status ssh --no-pager | head -n 4
● ssh.service - OpenBSD Secure Shell server
     Loaded: loaded (/usr/lib/systemd/system/ssh.service; enabled; preset: enabled)
     Active: active (running) since Tue 2026-11-24 14:52:10 EST

$ sudo ss -ltnp | grep :22
LISTEN 0 128  0.0.0.0:22  0.0.0.0:*  users:(("sshd",pid=1142,fd=6))
LISTEN 0 128     [::]:22  [::]:*     users:(("sshd",pid=1142,fd=7))
```

Служба `ssh` активна и слушает TCP-порт 22 на всех интерфейсах.

#### Создание учётной записи студента и проброс порта

В VirtualBox в настройках сети ВМ (режим NAT) добавлено правило проброса порта `127.0.0.1:2221` (хост) → `22` (гость).  
На ВМ создана учётная запись `saa-1`:

```bash
sudo adduser saa-1
id saa-1
```

```text
uid=1001(saa-1) gid=1001(saa-1) groups=1001(saa-1),100(users)
```

#### Настройка `/etc/ssh/sshd_config` и проверка `sshd -T`

Перед изменением сделана резервная копия `/etc/ssh/sshd_config.orig`. В файле `/etc/ssh/sshd_config` заданы параметры:

```text
PermitRootLogin yes
MaxAuthTries 2
LoginGraceTime 30
```

Проверка синтаксиса, перезапуск службы и вывод эффективной конфигурации:

```text
$ sudo sshd -t && sudo systemctl restart ssh
$ sudo sshd -T | grep -iF -e permitrootlogin -e maxauthtries -e logingracetime
logingracetime 30
maxauthtries 2
permitrootlogin yes
```

Каталог `/etc/ssh/sshd_config.d/` пуст, поэтому дополнительных переопределений нет.

#### Одновременные подключения, `who`, `ss` и `scp`

С основного компьютера в двух окнах терминала выполнены подключения:

```bash
ssh -p 2221 root@127.0.0.1
ssh -p 2221 saa-1@127.0.0.1
```

При первом подключении подтверждён отпечаток ключа сервера: `SHA256:BxfKUQ+q7GN7KbFAEldeGi5k5IDSLrC8DUDih+2C9UY (ED25519)`.

На ВМ проверены активные сессии и сетевые соединения:

```text
$ who
obama    seat0        2026-11-24 14:48
obama    tty1         2026-11-24 14:48
root     sshd pts/2   2026-11-24 15:02 (10.0.2.2)
saa-1    sshd pts/3   2026-11-24 15:03 (10.0.2.2)

$ ss -tnp | grep ':22 '
ESTAB 0 0  10.0.2.15:22  10.0.2.2:54112  users:(("sshd-session",pid=2104,fd=4),("sshd-session",pid=2098,fd=4))
ESTAB 0 0  10.0.2.15:22  10.0.2.2:54118  users:(("sshd-session",pid=2161,fd=4),("sshd-session",pid=2155,fd=4))
```

Здесь `10.0.2.15:22` — адрес ВМ в сети NAT VirtualBox и порт сервера SSH, а `10.0.2.2` — адрес шлюза/хоста в режиме NAT; у каждого подключения свой клиентский порт.

Копирование файлов с помощью `scp` в обе стороны:

```bash
scp -P 2221 ./host_file.txt saa-1@127.0.0.1:/home/saa-1/
scp -P 2221 saa-1@127.0.0.1:/etc/hostname ./vm_hostname.txt
```

---

### 1.2. Часть 2. Пользователи и группы

#### Скрипт `script31`

Файл: [script31](script31)

```bash
#!/bin/bash

if [ "$#" -ne 2 ]; then
    echo "Ошибка: требуется ровно 2 параметра." >&2
    echo "Использование: $0 <количество> <начальный_номер>" >&2
    exit 1
fi

count=$1
start=$2

if ! [[ "$count" =~ ^[0-9]+$ ]] || ! [[ "$start" =~ ^[0-9]+$ ]]; then
    echo "Ошибка: параметры должны быть целыми неотрицательными числами." >&2
    exit 1
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "Ошибка: скрипт нужно запускать от root (sudo $0 $count $start)." >&2
    exit 2
fi

for ((n = start; n < start + count; n++)); do
    name="u$n"
    if id "$name" >/dev/null 2>&1; then
        echo "Пользователь $name уже существует, пропускаю."
        continue
    fi
    adduser --disabled-password --gecos "" "$name" >/dev/null
    echo "$name:DerParol$n" | chpasswd
    echo "Создан пользователь $name (пароль DerParol$n)."
done
```

#### Тестирование `script31`

```text
$ ./script31 5 1
Ошибка: скрипт нужно запускать от root (sudo ./script31 5 1).

$ sudo ./script31 5
Ошибка: требуется ровно 2 параметра.
Использование: ./script31 <количество> <начальный_номер>

$ sudo ./script31 5 1
Создан пользователь u1 (пароль DerParol1).
Создан пользователь u2 (пароль DerParol2).
Создан пользователь u3 (пароль DerParol3).
Создан пользователь u4 (пароль DerParol4).
Создан пользователь u5 (пароль DerParol5).

$ sudo ./script31 2 4
Пользователь u4 уже существует, пропускаю.
Пользователь u5 уже существует, пропускаю.
```

#### Группа `project` и вывод информации о `u1`, `u2`

```bash
sudo groupadd project
sudo usermod -aG project u1
sudo usermod -aG project u2
```

Вывод UID, GID и всех групп пользователей `u1` и `u2` одной командой:

```text
$ for u in u1 u2; do id "$u"; done
uid=1002(u1) gid=1002(u1) groups=1002(u1),100(users),1010(project)
uid=1003(u2) gid=1003(u2) groups=1003(u2),100(users),1010(project)
```

*(Группа `users` с GID 100 добавляется утилитой `adduser` автоматически согласно настройке по умолчанию в Debian.)*

#### Поиск в `/etc/passwd`, `/etc/group` и сравнение `/etc/shadow`

```text
$ getent passwd u1 u2 u3 u4 u5
u1:x:1002:1002::/home/u1:/bin/bash
u2:x:1003:1003::/home/u2:/bin/bash
u3:x:1004:1004::/home/u3:/bin/bash
u4:x:1005:1005::/home/u4:/bin/bash
u5:x:1006:1006::/home/u5:/bin/bash

$ getent group u1 u2 u3 u4 u5 project
u1:x:1002:
u2:x:1003:
u3:x:1004:
u4:x:1005:
u5:x:1006:
project:x:1010:u1,u2
```

**Назначение полей записи в `/etc/passwd`** (разделитель `:`):

1. `u1` — имя пользователя (логин).
2. `x` — признак того, что хеш пароля вынесен в файл `/etc/shadow`.
3. `1002` — числовой идентификатор пользователя (`UID`).
4. `1002` — идентификатор основной группы (`GID`).
5. *(пусто)* — поле `GECOS` (комментарий, ФИО и т. п.; при `--gecos ""` остаётся пустым).
6. `/home/u1` — путь к домашнему каталогу.
7. `/bin/bash` — командная оболочка по умолчанию.

**Сравнение записей `u1` и `u2` в `/etc/shadow`:**

```text
$ sudo grep -E '^u[12]:' /etc/shadow
u1:$y$j9T$Bny0eZyNYMjJyARosbIto0$UgU1uDxKhPWDo8vTbLJVSn1b2tpdU04BFjNCQ.gHy2D:20781:0:99999:7:::
u2:$y$j9T$d.dyTNIBMrFOfdHUFS79k.$fZpMAkSNOgLPeOpAg1HOpQt8JYiVawO4PN507qG/Rm7:20781:0:99999:7:::
```

Во втором поле хранится хеш пароля в формате `$алгоритм$параметры$соль$хеш`. У обоих пользователей используется алгоритм `yescrypt` (`$y$`) с одинаковыми параметрами стоимости (`$j9T`), но **соль и итоговый хеш разные**, так как разные пароли и для каждой учётной записи генерируется случайная соль. Остальные поля (`20781:0:99999:7:::`) задают дату последней смены пароля (в днях с 01.01.1970), минимальный и максимальный срок действия, число дней для предупреждения, неактивность и дату блокировки.

#### Вход под `u3`, `su - u1` и обновление групп в сессии

1. В консоли выполнен вход под `u3`, затем переключение на `u1` через `su - u1`:

   ```text
   $ su - u1 -c 'id'
   uid=1002(u1) gid=1002(u1) groups=1002(u1),100(users),1010(project)
   ```

2. В другой сессии от имени `root` пользователь `u3` добавлен в группу `project`: `usermod -aG project u3`.
3. В уже открытой сессии `u3` команда `id` по-прежнему не показывает новую группу:

   ```text
   $ id
   uid=1004(u3) gid=1004(u3) groups=1004(u3),100(users)
   ```

4. После выхода (`exit`) и повторного входа под `u3` группа появилась:

   ```text
   $ id
   uid=1004(u3) gid=1004(u3) groups=1004(u3),100(users),1010(project)
   ```

Причина: список групп процесса формируется один раз при входе в систему (`initgroups`) и хранится в памяти ядра для процесса и его потомков. Команда `usermod` обновляет только файл `/etc/group`, поэтому уже запущенная сессия изменения не видит до нового входа (или вызова `newgrp project`).

---

### 1.3. Часть 3. Права на файлы и каталоги

#### Настройка каталогов и прав

```bash
# 1. /DATA — члены группы project могут создавать, изменять и удалять любые файлы; остальные — только читать
sudo mkdir /DATA
sudo chown root:project /DATA
sudo chmod 2775 /DATA

# 2. /DATA/sec1 — писать могут все, удалять и переименовывать только свои файлы (sticky bit)
sudo mkdir /DATA/sec1
sudo chmod 1777 /DATA/sec1

# 3. /DATA/sec2 — u1: rwx, u4 и u5: чтение, остальные: нет доступа
sudo groupadd sec2ro
sudo usermod -aG sec2ro u4
sudo usermod -aG sec2ro u5
sudo mkdir /DATA/sec2
sudo chown u1:sec2ro /DATA/sec2
sudo chmod 0750 /DATA/sec2

# 4. /DATA/sec3/nano — копия nano с SUID на владельца u1
sudo mkdir /DATA/sec3
sudo cp /usr/bin/nano /DATA/sec3/nano
sudo chown u1:u1 /DATA/sec3/nano
sudo chmod 4755 /DATA/sec3/nano
```

Для `/DATA` выставлен бит `SGID` (`2775`), чтобы новые файлы и подкаталоги наследовали группу `project`, а стандартная маска в Debian (`umask 0002` при личных группах) даёт новым файлам права `rw-rw-r--`, что позволяет другому участнику группы `project` изменять чужой файл. Для `/DATA/sec2` выбраны права `0750` без `SGID`: группа `sec2ro` (`u4`, `u5`) может заходить в каталог и читать файлы (как `others` с правами `r--` на файлах `u1:u1`), но не может изменять их, а все остальные пользователи не проходят в сам каталог (`---`).

#### Проверка прав

* **Проверка `/DATA`** (`u1` в группе `project`, `u2` в `project`, `u4` вне группы):

  ```text
  $ su - u1 -c 'echo "hello" > /DATA/f_u1.txt && ls -l /DATA/f_u1.txt'
  -rw-rw-r-- 1 u1 project 6 Nov 24 16:30 /DATA/f_u1.txt

  $ su - u2 -c 'echo "edit" >> /DATA/f_u1.txt && cat /DATA/f_u1.txt'
  hello
  edit

  $ su - u4 -c 'cat /DATA/f_u1.txt'
  hello
  edit

  $ su - u4 -c 'touch /DATA/f_u4.txt'
  touch: cannot touch '/DATA/f_u4.txt': Permission denied

  $ su - u4 -c 'rm /DATA/f_u1.txt'
  rm: cannot remove '/DATA/f_u1.txt': Permission denied

  $ su - u2 -c 'rm /DATA/f_u1.txt'
  (файл удалён успешно)
  ```

* **Проверка `/DATA/sec1`** (`sticky bit`):

  ```text
  $ su - u1 -c 'touch /DATA/sec1/file_u1'
  $ su - u3 -c 'touch /DATA/sec1/file_u3'

  $ su - u3 -c 'rm /DATA/sec1/file_u1'
  rm: cannot remove '/DATA/sec1/file_u1': Operation not permitted

  $ su - u3 -c 'mv /DATA/sec1/file_u1 /DATA/sec1/renamed'
  mv: cannot move '/DATA/sec1/file_u1' to '/DATA/sec1/renamed': Operation not permitted

  $ su - u3 -c 'rm /DATA/sec1/file_u3'
  (свой файл удалён успешно)
  ```

* **Проверка `/DATA/sec2`**:

  ```text
  $ su - u1 -c 'echo "secret" > /DATA/sec2/s.txt && ls -l /DATA/sec2/s.txt'
  -rw-rw-r-- 1 u1 u1 7 Nov 24 16:30 /DATA/sec2/s.txt

  $ su - u4 -c 'cat /DATA/sec2/s.txt'
  secret
  $ su - u4 -c 'echo hack >> /DATA/sec2/s.txt'
  -bash: line 1: /DATA/sec2/s.txt: Permission denied
  $ su - u4 -c 'touch /DATA/sec2/new.txt'
  touch: cannot touch '/DATA/sec2/new.txt': Permission denied

  $ su - u5 -c 'cat /DATA/sec2/s.txt'
  secret

  $ su - u3 -c 'ls /DATA/sec2'
  ls: cannot open directory '/DATA/sec2': Permission denied
  $ su - u2 -c 'ls /DATA/sec2'
  ls: cannot open directory '/DATA/sec2': Permission denied
  ```

* **Проверка `/DATA/sec3/nano` под `u3`**:
  Пользователь `u3` не имеет прав даже на просмотр `/DATA/sec2`, однако при запуске `/DATA/sec3/nano /DATA/sec2/test_u3.txt` программа получает эффективный UID владельца (`u1`) благодаря биту `SUID`. После ввода текста, сохранения (`Ctrl+O`, `Enter`) и выхода (`Ctrl+X`) файл появляется в `/DATA/sec2` с владельцем `u1`:

  ```text
  $ sudo ls -l /DATA/sec2
  -rw-rw-r-- 1 u1 u1  7 Nov 24 16:30 s.txt
  -rw-rw-r-- 1 u1 u1 13 Nov 24 16:30 test_u3.txt
  ```

#### Поиск SUID-файлов в системе

```text
$ find /usr/bin -perm -4000
/usr/bin/sudo
/usr/bin/passwd
/usr/bin/su
/usr/bin/chfn
/usr/bin/mount
/usr/bin/chsh
/usr/bin/ntfs-3g
/usr/bin/gpasswd
/usr/bin/umount
/usr/bin/newgrp
/usr/bin/fusermount3

$ ls -l /usr/bin/passwd
-rwsr-xr-x 1 root root 118168 Apr 19  2025 /usr/bin/passwd
```

Если установить `suid` на копию редактора `nano` с владельцем `root`, любой локальный пользователь при запуске сможет открыть и отредактировать от имени `root` критические файлы (`/etc/shadow`, `/etc/sudoers`, `/etc/passwd`), что приведёт к полному захвату прав суперпользователя.

#### Права и владельцы всех созданных объектов

```text
$ ls -ld /DATA
drwxrwsr-x 5 root project 4096 Nov 24 16:30 /DATA

$ sudo ls -lR /DATA
/DATA:
total 16
-rw-rw-r-- 1 u3   u3        4 Nov 24 15:40 1.txt
drwxrwxrwt 2 root root   4096 Nov 24 16:30 sec1
drwxr-x--- 2 u1   sec2ro 4096 Nov 24 16:30 sec2
drwxrwxr-x 2 root root   4096 Nov 24 15:57 sec3

/DATA/sec1:
total 0
-rw-rw-r-- 1 u1 u1 0 Nov 24 16:30 file_u1

/DATA/sec2:
total 8
-rw-rw-r-- 1 u1 u1  7 Nov 24 16:30 s.txt
-rw-rw-r-- 1 u1 u1 13 Nov 24 16:30 test_u3.txt

/DATA/sec3:
total 300
-rwsr-xr-x 1 u1 u1 303960 Nov 24 15:57 nano
```

```text
$ sudo stat -c '%A %a %U:%G %n' /DATA /DATA/sec1 /DATA/sec2 /DATA/sec3 /DATA/sec3/nano
drwxrwsr-x 2775 root:project /DATA
drwxrwxrwt 1777 root:root /DATA/sec1
drwxr-x--- 750 u1:sec2ro /DATA/sec2
drwxrwxr-x 775 root:root /DATA/sec3
-rwsr-xr-x 4755 u1:u1 /DATA/sec3/nano
```

| Объект | Восьм. | Символьная запись | Назначение прав |
| --- | --- | --- | --- |
| `/DATA` | `2775` | `rwxrwsr-x` | Владелец `root` и группа `project` — полный доступ (`rwx`), остальные — чтение и вход (`r-x`); `SGID` наследует группу `project` |
| `/DATA/sec1` | `1777` | `rwxrwxrwt` | Писать могут все, но удалять и переименовывать можно только свои файлы (`sticky bit`) |
| `/DATA/sec2` | `0750` | `rwxr-x---` | `u1` — полный доступ, группа `sec2ro` (`u4`, `u5`) — чтение и вход без записи, остальные — без доступа |
| `/DATA/sec3/nano` | `4755` | `rwsr-xr-x` | Исполняемый файл с `SUID`: при запуске любым пользователем работает с правами владельца `u1` |

---

### 1.4. Часть 4. Аутентификация по ключам SSH

#### Генерация пары ключей и передача открытого ключа на ВМ

На основном компьютере создана пара ключей типа Ed25519 с парольной фразой:

```bash
ssh-keygen -t ed25519
```

Файлы ключей:

* закрытый ключ: `C:\Users\HONOR\.ssh\id_ed25519`
* открытый ключ: `C:\Users\HONOR\.ssh\id_ed25519.pub`
* отпечаток: `SHA256:KQrDgmF1wh5f9zKdlFcPrFF5Dq6DX4pKAu3nRMy6f1c`

Открытый ключ записан в `~/.ssh/authorized_keys` на ВМ, выставлены и проверены права:

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys
ls -ld ~/.ssh ~/.ssh/authorized_keys
```

```text
drwx------ 2 saa-1 saa-1 4096 Nov 24 16:30 /home/saa-1/.ssh
-rw------- 1 saa-1 saa-1  103 Nov 24 16:30 /home/saa-1/.ssh/authorized_keys
drwx------ 2 obama obama 4096 Nov 24 16:30 /home/obama/.ssh
-rw------- 1 obama obama  103 Nov 24 16:30 /home/obama/.ssh/authorized_keys
```

Права `700` на каталог `~/.ssh` и `600` на `authorized_keys` обязательны при включённом `StrictModes yes`: если другие пользователи имеют право записи в эти объекты, сервер SSH отклонит аутентификацию по ключу из соображений безопасности.

Перед изменением конфигурации выполнен вход по ключу (`ssh -i ~/.ssh/id_ed25519 -p 2221 saa-1@127.0.0.1`), открыта резервная сессия.

#### Настройка `/etc/ssh/sshd_config` и проверка параметров

В `/etc/ssh/sshd_config` изменены следующие параметры (предварительно сохранена копия `/etc/ssh/sshd_config.after_part1`):

* `PermitRootLogin no` (запрет входа `root` по SSH)
* `PubkeyAuthentication yes` (аутентификация по открытым ключам включена)
* `AuthorizedKeysFile .ssh/authorized_keys` (путь к файлу ключей)
* `PasswordAuthentication no` (отключение входа по паролю)

Проверка синтаксиса, перезапуск службы и контроль эффективной конфигурации:

```text
$ sudo sshd -t && sudo systemctl restart ssh
$ sudo sshd -T | grep -E "^(permitrootlogin|pubkeyauthentication|authorizedkeysfile|passwordauthentication|maxauthtries|logingracetime) "
port 22
logingracetime 30
maxauthtries 2
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no
authorizedkeysfile .ssh/authorized_keys
```

#### Проверка входа и копирование через `scp` по ключу

```text
$ ssh -i ~/.ssh/id_ed25519 -p 2221 saa-1@127.0.0.1 whoami
Enter passphrase for key '/c/Users/HONOR/.ssh/id_ed25519':
saa-1

$ ssh -i ~/.ssh/id_ed25519 -p 2221 root@127.0.0.1 whoami
root@127.0.0.1: Permission denied (publickey).

$ ssh -o PubkeyAuthentication=no -p 2221 saa-1@127.0.0.1 whoami
saa-1@127.0.0.1: Permission denied (publickey).
```

Вход под студентом по ключу работает, а вход под `root` и вход по паролю отклоняются.

Копирование `script31` с ВМ на основной компьютер с аутентификацией по ключу:

```bash
scp -P 2221 -i ~/.ssh/id_ed25519 saa-1@127.0.0.1:~/script31 ./
```

---

### 1.5. Часть 5. `su`, `sudo`, процессы и фоновый запуск

#### Настройка `sudo` и сравнение с `su` / `su -`

Проверка установки `sudo` и добавление учётной записи студента `saa-1` в группу `sudo`:

```bash
which sudo                       # /usr/bin/sudo
sudo usermod -aG sudo saa-1
```

После нового входа проверены права `sudo`:

```text
$ id saa-1
uid=1001(saa-1) gid=1001(saa-1) groups=1001(saa-1),27(sudo),100(users)

$ sudo -l
User saa-1 may run the following commands on db:
    (ALL : ALL) ALL

$ sudo id
uid=0(root) gid=0(root) groups=0(root)
```

Сравнение `su`, `su -` и `sudo` (при запуске из каталога `/tmp`):

```text
$ cd /tmp
$ su -c 'pwd; echo HOME=$HOME; env | head -n 5'
/tmp
HOME=/root
SHELL=/bin/bash
PWD=/tmp
LOGNAME=saa-1
XDG_SESSION_TYPE=tty
MOTD_SHOWN=pam

$ su - -c 'pwd; echo HOME=$HOME; env | head -n 5'
/root
HOME=/root
SHELL=/bin/bash
PWD=/root
LOGNAME=root
HOME=/root
LANG=en_US.UTF-8

$ sudo sh -c 'pwd; echo HOME=$HOME; env | head -n 5'
/tmp
HOME=/root
LANG=C.UTF-8
LOGNAME=root
USER=root
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
```

| Параметр | `su` | `su -` | `sudo <команда>` |
| --- | --- | --- | --- |
| Чей пароль вводится | пароль `root` | пароль `root` | свой пароль (`saa-1`) |
| `pwd` (при запуске из `/tmp`) | `/tmp` | `/root` | `/tmp` |
| `$HOME` | `/root` | `/root` | `/root` (или домашний каталог при `env_keep`, зависит от настроек; при `sudo -i` — `/root`) |
| Окружение (`env`) | сохраняются `USER=saa-1`, `LOGNAME=saa-1`, `PWD=/tmp` | чистое окружение `root` | очищенное окружение (`env_reset`, `secure_path`), `USER=root` |

#### Правило `/etc/sudoers.d/u1` и проверка ограничений

С помощью `sudo visudo -f /etc/sudoers.d/u1` создано правило, разрешающее `u1` менять пароли через `passwd` другим пользователям, кроме `root`:

```text
u1 ALL=(root) /usr/bin/passwd [A-Za-z0-9]*, !/usr/bin/passwd root
```

Проверка прав и синтаксиса:

```text
$ sudo visudo -c
/etc/sudoers: parsed OK
/etc/sudoers.d/README: parsed OK
/etc/sudoers.d/u1: parsed OK

$ sudo ls -l /etc/sudoers.d/u1
-r--r----- 1 root root 66 Nov 24 23:21 /etc/sudoers.d/u1
```

Проверка работы и попытка обхода под `u1`:

```text
$ sudo -l
User u1 may run the following commands on db:
    (root) /usr/bin/passwd [A-Za-z0-9]*, !/usr/bin/passwd root

$ sudo passwd u2
New password:
Retype new password:
passwd: password updated successfully

$ sudo passwd root
Sorry, user u1 is not allowed to execute '/usr/bin/passwd root' as root on db.

$ sudo ls /root
Sorry, user u1 is not allowed to execute '/usr/bin/ls /root' as root on db.

$ sudo passwd u2 root
Usage: passwd [options] [LOGIN]
...
```

**Результат попытки обхода:** при запуске `sudo passwd u2 root` правило `sudoers` **пропустило команду**, потому что шаблон `*` в `sudoers` совпадает с любыми символами, включая пробелы, а запрет `!/usr/bin/passwd root` сравнивает строку целиком и не совпал со строкой `u2 root`. Пароль `root` не изменился только потому, что сама утилита `passwd` не принимает два логина одновременно и завершилась с ошибкой синтаксиса. Также проходят флаги после имени пользователя, например `sudo passwd u2 -S`.

#### `htop`, дерево процессов и цепочка `PID`–`PPID`

Установлены пакеты `htop` и `psmisc` (`sudo apt install -y htop psmisc`). В `htop` выполнена сортировка по памяти (`F6` → `PERCENT_MEM`), включён древовидный режим (`F5`) и через поиск (`F3`) найден процесс `sshd-session` текущей SSH-сессии.

Построение цепочки «родитель–потомок» от `bash` до `PID 1`:

```text
$ ps -eo pid,ppid,user,stat,cmd | grep -E 'sshd|bash'
   4402       1 root     Ss   sshd: /usr/sbin/sshd -D [listener] 0 of 10-100 startups
   5714    4402 root     Ss   sshd-session: saa-1 [priv]
   5723    5714 saa-1    S    sshd-session: saa-1@pts/3
   5724    5723 saa-1    Ss   -bash

$ pstree -sp $$
systemd(1)───sshd(4402)───sshd-session(5714)───sshd-session(5723)───bash(5724)───pstree(5734)
```

Цепочка от `bash` до `PID 1`: `bash (5724)` → `sshd-session: saa-1@pts/3 (5723)` → `sshd-session [priv] (5714)` → `sshd [listener] (4402)` → `systemd (1)`. Родитель моей оболочки — непривилегированный процесс `sshd-session`, обслуживающий псевдотерминал `pts/3`.

#### Сигналы: `SIGTERM`, `SIGKILL`, `SIGSTOP`, `SIGCONT`

Во второй SSH-сессии запущена команда `sleep 600`. В первой сессии:

```text
$ pgrep -a sleep
4962 sleep 600

$ ps -o pid,ppid,stat,cmd -C sleep
    PID    PPID STAT CMD
   4962    4930 Ss+  sleep 600

$ kill 4962          # по умолчанию посылает SIGTERM (15); во 2-м окне вывело Terminated
```

Повторный запуск `sleep 600` и принудительное завершение:

```text
kill -9 4972       # посылает SIGKILL (9); во 2-м окне вывело Killed
```

* `SIGTERM` (15) — запрос на корректное завершение: процесс может перехватить сигнал, закрыть файлы и завершиться сам.
* `SIGKILL` (9) — принудительное завершение ядром ОС: перехватить или проигнорировать его нельзя.

Остановка и возобновление процесса сигналами `SIGSTOP` и `SIGCONT`:

```text
$ kill -STOP 4972
$ ps -o pid,ppid,stat,cmd -p 4972
    PID    PPID STAT CMD
   4972    4930 Ts+  sleep 600

$ kill -CONT 4972
$ ps -o pid,ppid,stat,cmd -p 4972
    PID    PPID STAT CMD
   4972    4930 Ss+  sleep 600
```

При `SIGSTOP` состояние в столбце `STAT` меняется на `T` (stopped — остановлен), а после `SIGCONT` процесс продолжает выполнение (`S` — спит в ожидании таймера).

#### Фоновый запуск, `script32` и эксперимент с `SIGHUP`

Файл: [script32](script32)

```bash
#!/bin/bash
# script32: раз в 2 секунды дописывает в ~/script32.log время, PID и PPID
while true; do
    echo "$(date '+%F %T') PID=$$ PPID=$PPID" >> ~/script32.log
    sleep 2
done
```

Управление фоновым заданием в текущей оболочке:

```text
$ chmod +x ~/script32
$ ./script32 &
[1] 4987
$ jobs
[1]+  Running                 ./script32 &
$ echo LAST_PID=$!
LAST_PID=4987
$ fg
./script32
^Z
[1]+  Stopped                 ./script32
$ bg
[1]+ ./script32 &
$ ps -o pid,ppid,stat,cmd -C script32
    PID    PPID STAT CMD
   4987    4986 S    /bin/bash ./script32
$ kill %1
[1]+  Terminated              ./script32
$ tail -n 3 ~/script32.log
2026-11-24 23:22:07 PID=4987 PPID=4986
2026-11-24 23:22:09 PID=4987 PPID=4986
2026-11-24 23:22:11 PID=4987 PPID=4986
```

**Эксперимент с `SIGHUP` и закрытием SSH-сессии:**

1. Запуск `./script32 &` без `nohup`:
   * При закрытии SSH-окна/разрыве соединения оболочка получает `SIGHUP` и пересылает его дочерним заданиям — процесс `script32` завершается, запись в `~/script32.log` прекращается (остановилось на 4 строках).
   * *(Примечание: если вместо разрыва соединения ввести `exit` в интерактивном `bash`, где выключена опция `huponexit`, оболочка может не послать `SIGHUP` фоновому заданию, но при закрытии самого SSH-терминала `SIGHUP` посылается всегда.)*
2. Запуск `nohup ./script32 &`:
   * После разрыва SSH-соединения процесс остаётся в живых и продолжает дописывать строки в `~/script32.log` (за 4 секунды после отключения число строк выросло с 2 до 5).
   * Проверка в новой SSH-сессии:

     ```text
     $ ps -o pid,ppid,stat,tty,cmd -C script32
         PID    PPID STAT TT       CMD
        5767       1 S    ?        /bin/bash ./script32

     $ tail -n 5 ~/script32.log
     2026-11-24 23:26:59 PID=5767 PPID=5760
     2026-11-24 23:27:01 PID=5767 PPID=5760
     2026-11-24 23:27:03 PID=5767 PPID=5760
     2026-11-24 23:27:06 PID=5767 PPID=5760
     2026-11-24 23:27:08 PID=5767 PPID=5760
     ```

**Почему изменился `PPID`:** при запуске родителем `script32` был процесс `bash` (его `PID` и записался в `script32.log` при старте). Когда SSH-сессия закрылась, `bash` завершился, а процесс `script32` (переживший `SIGHUP` благодаря `nohup`) стал «сиротой» и был автоматически усыновлён процессом `systemd` (`PID 1`). Сама утилита `nohup` значение `PPID` не меняет — она только отключает реакцию на `SIGHUP`.

После экспериментов все фоновые процессы `script32` завершены: `pkill -f script32`.

---

### 1.6. Часть 6. Аудит безопасности в скрипте инвентаризации (`script_passport_v3.sh`)

Файл: [script_passport_v3.sh](script_passport_v3.sh)

Скрипт создан копированием и расширением `script_passport_v2.sh` с сохранением трёхэтапной архитектуры: сбор сырых данных в `PASSPORT/tmp/*.tmp` → формирование итогового файла отчёта → запись строки в `PASSPORT/log/inventory.log` и удаление временных файлов.

#### Реализованные функции и возможности

| Функция | Назначение |
| --- | --- |
| `usage` | Вывод справки при параметре `-h` (и при ошибке аргументов) |
| `cleanup` | Удаление `*.tmp` при любом завершении через `trap cleanup EXIT` (и `trap ... INT TERM` с кодом 130) |
| `check_privileges` | Проверка запуска от `root` (`SUDO=""`) или от пользователя из группы `sudo` с рабочим `sudo -v` (`SUDO="sudo"`); без прав завершает скрипт с кодом 3 |
| `check_tool` | Проверка наличия утилиты (`command -v`); если её нет, выводит сообщение, какой пакет нужно установить через `apt` |
| `write_section` | Вывод заголовка `===...===` и содержимого временного файла (или «нет данных») в отчёт |
| `log_run` | Запись строки запуска в лог с датой и версией формата `report-format=v3` |

Имя файла отчёта можно задать параметром `-o файл` (по умолчанию `PASSPORT/inventory.txt`). Команды, требующие привилегий (`dmidecode`, `sshd -T`, `chage -l`, `lastlog2`, `lslogins`, чтение `/etc/shadow`), вызывают `$SUDO` только при запуске не от `root`.

#### Добавленные разделы безопасности

1. **Пользователи:** выборка `root` и обычных учётных записей (`UID >= 1000` и `< 65534`), группы (`id -nG`), время последнего входа (`lastlog2 -u`), дата последней смены пароля (`LC_ALL=C chage -l` с разбором через `awk`). Дополнительно выведен результат `lslogins` для сравнения (`lastlog2` показывает полную дату, время и узел входа, а у `lslogins` поля часто урезаны или отсутствуют).
2. **Параметры `sshd`:** эффективные значения `port`, `logingracetime`, `maxauthtries`, `permitrootlogin`, `pubkeyauthentication`, `passwordauthentication` из `sshd -T` с пометкой, задан ли параметр явно в конфигах (`/etc/ssh/sshd_config` и `/etc/ssh/sshd_config.d/*.conf`) или взят по умолчанию.
3. **Топ-5 процессов по памяти:** `ps -eo pid,ppid,user,%mem,cmd --sort=-%mem | head -n 6`.
4. **Подозрительные учётные записи:** поиск записей с пустым вторым полем в `/etc/shadow` и пользователей с `UID 0`, кроме `root`.
5. **Файлы с `suid`:** поиск исполняемых файлов с битом `4000` в `/usr/bin` и `/usr/sbin`.

#### Тестирование в трёх режимах и обработка ошибок

```text
# 1. Пользователь без прав (u2):
$ ./script_passport_v3.sh
Ошибка: нужны права root или группа sudo.

# 2. Пользователь из группы sudo (saa-1):
$ ./script_passport_v3.sh
[sudo] password for saa-1:
Готово: отчёт PASSPORT/inventory.txt

# 3. Запуск от root:
# ./script_passport_v3.sh
Готово: отчёт PASSPORT/inventory.txt

# 4. Справка и прерывание по Ctrl+C:
$ ./script_passport_v3.sh -h          # вывод справки, код 0
$ ./script_passport_v3.sh -z          # ошибка и справка, код 2
(при Ctrl+C выводится «Прервано пользователем», код 130, каталог PASSPORT/tmp очищается)
```

#### Фрагмент итогового отчёта (`PASSPORT/inventory.txt`) и лога (`PASSPORT/log/inventory.log`)

Полный отчёт: [inventory_root.txt](inventory_root.txt), лог: [inventory.log](inventory.log).

```text
Отчёт сформирован в режиме: root (для чтения /etc/shadow, sshd -T, chage нужны root или sudo)
Версия формата отчёта: v3
...
===Пользователи===
USER         UID    GROUPS                                   LAST LOGIN                   PASSWORD CHANGED
root         0      root                                     pts/3 Tue Nov 24 23:26:34 -0500 2026 Nov 10, 2026
obama        1000   obama,cdrom,floppy,sudo,audio,dip,video,plugdev,users,netdev,scanner,bluetooth,lpadmin ssh 10.0.2.2 Tue Nov 24 16:31:38 -0500 2026 Sep 09, 2026
saa-1        1001   saa-1,sudo,users                         ssh 10.0.2.2 Tue Nov 24 23:26:34 -0500 2026 Nov 24, 2026
u1           1002   u1,users,project                         pts/3 Tue Nov 24 23:21:47 -0500 2026 Nov 10, 2026
u2           1003   u2,users,project                         pts/3 Tue Nov 24 23:26:34 -0500 2026 Nov 25, 2026
...

===Параметры sshd===
port                     22             (значение по умолчанию)
logingracetime           30             (задан явно в конфигурации)
maxauthtries             2              (задан явно в конфигурации)
permitrootlogin          no             (задан явно в конфигурации)
pubkeyauthentication     yes            (задан явно в конфигурации)
passwordauthentication   no             (задан явно в конфигурации)

===Топ-5 процессов по памяти===
    PID    PPID USER     %MEM CMD
   2539    2309 u3       12.0 /usr/bin/plasmashell --no-respawn
   2389    2382 u3        4.5 /usr/bin/kwin_wayland --wayland-fd 7 --socket wayland-0 --xwayland-fd 8 --xwayland-fd 9 --xwayland-display :1 --xwayland-xauthority /run/user/1004/xauth_FiozHI --xwayland
   2771    2309 u3        3.5 /usr/bin/kalendarac
   2749    2309 u3        3.0 /usr/bin/kdeconnectd
   2501    2309 u3        2.9 /usr/bin/kded6

===Подозрительные учётные записи===
Пользователи с пустым паролем в /etc/shadow:
  (нет)
Пользователи с UID 0, кроме root:
  (нет)

===Файлы с suid (/usr/bin, /usr/sbin)===
-rwsr-xr-x 1 root root 306456 Apr 11  2026 /usr/bin/sudo
-rwsr-xr-x 1 root root 118168 Apr 19  2025 /usr/bin/passwd
...
```

Содержимое `PASSPORT/log/inventory.log` после двух запусков:

```text
Script start at Tue Nov 24 11:26:35 PM EST 2026 report-format=v3 mode=root user=root report=PASSPORT/inventory.txt
Script start at Tue Nov 24 11:26:36 PM EST 2026 report-format=v3 mode=root user=root report=PASSPORT/inventory.txt
```

---

## 2. Ответы на вопросы и задания

### 1. Зачем при создании SSH-ключа предлагается задать парольную фразу и от какой угрозы она защищает?

Закрытый SSH-ключ хранится на диске в виде обычного файла (`~/.ssh/id_ed25519`). Парольная фраза шифрует этот файл на диске, защищая от угрозы компрометации файла ключа — например, если его скопирует вредоносная программа, украдут ноутбук или злоумышленник получит доступ к резервной копии. Без знания парольной фразы воспользоваться украденным закрытым ключом невозможно.

---

### 2. Зачем при первом подключении по SSH клиент показывает отпечаток ключа сервера и просит подтвердить его? Что произойдёт, если отпечаток изменится?

Проверка отпечатка при первом подключении нужна для защиты от атаки «человек посередине» (MITM) и подмены сервера: пользователь сверяет отпечаток с настоящим сервером и подтверждает доверие, после чего ключ сервера сохраняется в файле `~/.ssh/known_hosts`.

Если при последующих подключениях отпечаток сервера изменится, SSH-клиент выведет предупреждение (`WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!`) и заблокирует соединение, так как это может означать перехват трафика или подмену сервера (либо переустановку сервера/ключей, в этом случае старую запись удаляют командой `ssh-keygen -R`).

---

### 3. Если у двух пользователей одинаковые пароли, можно ли понять это по `/etc/shadow`? Почему?

Нет, понять это по `/etc/shadow` нельзя. В файле хранится не исходный пароль и не простой хеш, а результат хеширования со случайной «солью» (формат `$алгоритм$параметры$соль$хеш`). Так как при задании или смене пароля каждому пользователю генерируется собственная уникальная соль, одинаковые пароли дают совершенно разные строки хеша. Это также защищает пароли от подбора по заранее вычисленным радужным таблицам.

---

### 4. Таблица атрибутов

| Атрибут | Сокращённое название | Значение для файла | Значение для каталога |
| --- | --- | --- | --- |
| `r` | `read` | Чтение содержимого файла | Получение списка имён файлов и подкаталогов (`ls`) |
| `w` | `write` | Изменение содержимого файла | Создание, удаление и переименование записей в каталоге (работает только вместе с `x`) |
| `x` | `execute` | Запуск файла как программы или скрипта | Проход через каталог (`cd`) и обращение к файлам и их атрибутам по имени |
| `suid` (`4000`) | `Set User ID` | Запуск исполняемого файла с эффективными правами его владельца, а не запустившего пользователя | В Linux на каталогах не применяется |
| `sgid` (`2000`) | `Set Group ID` | Запуск исполняемого файла с правами группы-владельца файла | Все новые файлы и подкаталоги внутри автоматически наследуют группу каталога |
| `sticky bit` (`1000`) | `Sticky` | В современных Linux-системах на обычных файлах не действует | Удалять и переименовывать файлы в каталоге могут только их владелец, владелец каталога и `root` |

---

### 5. Почему для удаления файла нужны права на каталог, а не на файл? Какие изменения вносит установка `sticky bit` на каталог?

В файловой системе Linux каталог — это специальный файл со списком соответствий «имя файла → номер `inode`». Удаление файла (системный вызов `unlink`) представляет собой удаление записи с его именем из этого списка, то есть изменение содержимого самого **каталога**, а не содержимого файла. Поэтому для удаления требуются права `w` и `x` на каталог (даже если прав на сам файл у пользователя нет).

Установка `sticky bit` (`chmod +t` или `1` в начале восьмеричной записи, например `1777`) ограничивает это правило: в таком каталоге любой пользователь с правом записи может создавать файлы, но удалить или переименовать чужой файл нельзя — это разрешено только владельцу файла, владельцу каталога и `root`.

---

### 6. Приведите команду `setfacl`, которая даёт конкретному пользователю все права на файл, не делая его владельцем и не добавляя в группы. Как решить с помощью ACL задание 3 из Части 3?

Команда для выдачи всех прав (`rwx`) конкретному пользователю на файл:

```bash
setfacl -m u:имя_пользователя:rwx путь_к_файлу
```

*(Проверить назначенные права можно командой `getfacl путь_к_файлу`.)*

Решение задания 3 из Части 3 (`/DATA/sec2`: `u1` — чтение/запись/удаление, `u4` и `u5` — только чтение, остальные — без доступа) через ACL без создания дополнительных групп:

```bash
sudo mkdir -p /DATA/sec2
sudo chown root:root /DATA/sec2
sudo chmod 700 /DATA/sec2
sudo setfacl -m u:u1:rwx /DATA/sec2
sudo setfacl -m u:u4:rx /DATA/sec2
sudo setfacl -m u:u5:rx /DATA/sec2
```

При необходимости для наследования этих прав новыми файлами дополнительно задают ACL по умолчанию (`setfacl -d -m u:u1:rwx,u:u4:rx,u:u5:rx /DATA/sec2`).

---

### 7. Чем различаются `su`, `su -` и `sudo`? Почему в Debian для повседневной работы рекомендуют `sudo`, а не пароль `root`?

* `su` переключает пользователя (по умолчанию на `root`), запрашивая пароль **целевого** пользователя, при этом сохраняет большую часть переменных окружения и текущий рабочий каталог исходного пользователя.
* `su -` запускает полноценную сессию входа (login shell) целевого пользователя: полностью сбрасывает и заново загружает окружение цели (`HOME`, `USER`, `PATH`) и переходит в её домашний каталог.
* `sudo` выполняет одну указанную команду с правами другого пользователя (обычно `root`), запрашивая пароль **самого вызывающего пользователя**, а окружение очищает согласно настройкам (`env_reset`, `secure_path`).

В Debian для повседневного администрирования рекомендуют `sudo`, потому что:

1. не требуется передавать общий пароль `root` разным пользователям;
2. каждое использование `sudo` записывается в системный журнал (видно, кто, когда и какую команду запустил);
3. права можно выдать на конкретные команды (принцип наименьших привилегий) и легко отозвать, исключив пользователя из группы `sudo`;
4. прямой вход под `root` (включая вход по SSH) можно полностью заблокировать.

---

### 8. Удалось ли вам обойти ограничение `sudo` из Части 5, Блок А? Почему правила с подстановочными знаками в `sudoers` считаются опасными?

При правиле `u1 ALL=(root) /usr/bin/passwd [A-Za-z0-9]*, !/usr/bin/passwd root` ограничение на уровне `sudo` удалось обойти командой `sudo passwd u2 root`: она совпала с шаблоном `[A-Za-z0-9]*` и не совпала буквально с исключением `!/usr/bin/passwd root`, поэтому `sudo` разрешил запуск. Сменить пароль `root` не удалось только потому, что сама программа `passwd` отказалась принимать два имени пользователя сразу. Также проходят дополнительные ключи после имени (например, `sudo passwd u2 -S`).

Правила с подстановочными знаками (`*`) в `sudoers` опасны тем, что `*` допускает любые символы, включая пробелы, дополнительные флаги и пути. При этом запреты через `!` сравниваются с командой целиком и легко обходятся перестановкой аргументов, добавлением ключей или лишних параметров. В рабочих системах вместо шаблонов со `*` нужно указывать точные аргументы или использовать скрипт-обёртку с жёсткой проверкой входных данных.

---

### 9. Чем отличается `SIGTERM` от `SIGKILL`? Какой из них процесс может перехватить?

* `SIGTERM` (сигнал 15, по умолчанию отправляется командой `kill PID`) — это запрос на корректное завершение работы. Процесс **может его перехватить** (обработать через `trap` или обработчик сигналов), сохранить данные, закрыть открытые файлы и штатно завершиться (или проигнорировать сигнал).
* `SIGKILL` (сигнал 9, `kill -9 PID`) — принудительное уничтожение процесса со стороны ядра ОС. Процесс **не может его перехватить, заблокировать или проигнорировать**. Из-за немедленного снятия процесса возможна потеря несохранённых данных и появление незачищенных временных файлов.

---

### 10. Что происходит с процессом, запущенным через `&`, при закрытии SSH-сессии, и почему `nohup` меняет это поведение? Почему у процесса с `nohup` `PPID` после этого стал другим?

Процесс, запущенный в фоне через `&`, остаётся связан с управляющим терминалом (`TTY`) и текущей сессией оболочки. При закрытии SSH-сессии (разрыве соединения или закрытии окна терминала) оболочка получает сигнал `SIGHUP` и рассылает его своим дочерним заданиям, из-за чего фоновый процесс завершается.

Утилита `nohup` запускает команду так, что она игнорирует сигнал `SIGHUP`, и перенаправляет её вывод в файл `nohup.out`, поэтому при разрыве SSH-соединения процесс продолжает работать.

`PPID` выжившего процесса меняется на `1`, потому что после закрытия SSH-сессии его исходный родитель (`bash`) завершился. Осиротевшие процессы ядро Linux автоматически переподчиняет корневому системному процессу (`systemd` с `PID 1`). Сама команда `nohup` `PPID` не изменяет — он меняется именно из-за завершения родительской оболочки.

---

### 11. Что такое зомби-процесс? Можно ли его убить командой `kill -9` и почему?

Зомби-процесс (состояние `Z`, `<defunct>`) — это процесс, который уже завершил выполнение, но его запись ещё остаётся в таблице процессов ядра, так как родительский процесс ещё не вызвал системный вызов `wait()` и не прочитал его код завершения.

Убить зомби-процесс командой `kill -9` **нельзя**, потому что он уже мёртв: его память и ресурсы освобождены, исполняемого кода нет и никакие сигналы на него не действуют. Чтобы убрать запись о зомби, нужно, чтобы родитель прочитал код возврата (например, отправить родителю `SIGCHLD`), либо завершить сам родительский процесс — тогда зомби перейдёт под управление `systemd` (`PID 1`), который сразу заберёт код завершения и очистит таблицу процессов.

---

### 12. Чем отличается вывод `sshd -T` от строк, найденных в `sshd_config` через `grep`? Приведите пример параметра, у которого они различаются

`grep` ищет только текстовые строки в одном указанном файле (включая закомментированные строки), не знает значений по умолчанию и не учитывает вложенные файлы из `/etc/ssh/sshd_config.d/*.conf`, блоки `Match` и правило приоритета (для большинства параметров действует первое встреченное значение).

`sshd -T` запускает проверку конфигурации самим демоном SSH и выводит **итоговые (эффективные) значения** всех параметров, с которыми реально работает сервер (все имена параметров выводятся строчными буквами).

**Пример различия:** в стандартном `/etc/ssh/sshd_config` строка `#Port 22` закомментирована — команда `grep -E '^Port ' /etc/ssh/sshd_config` не найдёт ничего, а `grep Port /etc/ssh/sshd_config` выведет закомментированную строку, тогда как `sudo sshd -T | grep '^port '` выведет действующее значение `port 22`. Аналогично для `#PubkeyAuthentication yes` (`sshd -T` показывает `pubkeyauthentication yes`).

---

### 13. Какой риск возникает, если владельцем исполняемого файла будет `root` и на этот файл будет установлен `suid`?

Любой непривилегированный пользователь при запуске такого файла получит процесс с эффективным идентификатором владельца `euid = 0` (`root`). Если эта программа умеет читать или редактировать произвольные файлы (как `nano`, `vi`, `cp`, `less`), запускать внешние команды (shell escape) или содержит уязвимость, любой локальный пользователь сможет прочитать `/etc/shadow`, изменить `/etc/sudoers` или `/etc/passwd`, либо открыть командную оболочку с правами `root` и полностью захватить контроль над системой.

---
