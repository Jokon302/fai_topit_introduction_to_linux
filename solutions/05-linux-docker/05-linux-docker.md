---
lab: 5
title: "Основы контейнеризации в Linux: Docker"
student: "Скобелев Александр Андреевич"
group: "К3121"
---

# Отчет по практической работе №5

## Тема: «Основы контейнеризации в Linux: Docker»

**Выполнил:** Скобелев Александр Андреевич  
**Группа:** К3121  
**Задание:** [05-linux-docker.md](../../labs/05-linux-docker.md)

---

## Цель работы

Получить практические навыки работы с Docker: установить Docker Engine, научиться запускать контейнеры и управлять ими, разобраться в отличиях образа от контейнера, собрать свой образ из `Dockerfile`, поработать с томами и сетями, развернуть связку WordPress + MySQL и доработать скрипт инвентаризации (`script_passport_v5.sh`) для проверки Docker.

---

## 1. Артефакты выполнения

### 1.1. Часть 1. Установка и проверка Docker

Перед началом работы в настройках сети ВМ `DebLin` (режим NAT VirtualBox) добавлен проброс порта `127.0.0.1:8080` → `8080` для будущего сайта WordPress (проброс SSH `127.0.0.1:2221` → `22` уже остался с прошлых работ), после чего сделан снимок ВМ `Lab5_BeforeDocker`. Подключался с основного компьютера по SSH (`obama@127.0.0.1` и `saa-1@127.0.0.1`).

Docker Engine поставил из официального репозитория Docker по инструкции для Debian (`docs.docker.com/engine/install/debian/`), на Debian 13 (`trixie`) конфиг источника прописывается в формате `deb822` (`/etc/apt/sources.list.d/docker.sources`):

```bash
sudo apt-get -o Acquire::ForceIPv4=true update
sudo apt-get -o Acquire::ForceIPv4=true install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -4 -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

cat <<EOF | sudo tee /etc/apt/sources.list.d/docker.sources
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

sudo apt-get -o Acquire::ForceIPv4=true update
sudo apt-get -o Acquire::ForceIPv4=true install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

*(На ВМ в режиме NAT скачивание ключа с `download.docker.com` по IPv6 сбрасывалось с ошибкой TLS, поэтому для `curl` и `apt-get` явно включил IPv4.)*

Проверка службы (`systemctl status docker`):

```text
$ sudo systemctl status docker --no-pager
● docker.service - Docker Application Container Engine
     Loaded: loaded (/usr/lib/systemd/system/docker.service; enabled; preset: enabled)
     Active: active (running) since Tue 2026-12-22 18:24:10 EST; 3s ago
 Invocation: 8443800bbb234f68b36e07391a305d6a
TriggeredBy: ● docker.socket
       Docs: https://docs.docker.com
   Main PID: 9188 (dockerd)
      Tasks: 10
     Memory: 33.7M (peak: 34.7M)
        CPU: 2.047s
     CGroup: /system.slice/docker.service
             └─9188 /usr/bin/dockerd -H fd:// --containerd=/run/containerd/containerd.sock
```

Запуск тестового контейнера (`docker run hello-world`):

```text
$ sudo docker run hello-world
Unable to find image 'hello-world:latest' locally
latest: Pulling from library/hello-world
4f55086f7dd0: Pulling fs layer
4f55086f7dd0: Download complete
d5e71e642bf5: Download complete
4f55086f7dd0: Pull complete
Digest: sha256:8c1bdbe92e92a6c632bd8ece95b3547a40c7607df1e44fd91f649a030a4abdd1
Status: Downloaded newer image for hello-world:latest

Hello from Docker!
This message shows that your installation appears to be working correctly.

To generate this message, Docker took the following steps:
 1. The Docker client contacted the Docker daemon.
 2. The Docker daemon pulled the "hello-world" image from the Docker Hub.
    (amd64)
 3. The Docker daemon created a new container from that image which runs the
    executable that produces the output you are currently reading.
 4. The Docker daemon streamed that output to the Docker client, which sent it
    to your terminal.
```

Что сделал Docker при запуске `hello-world`: клиент `docker` отправил запрос демону `dockerd` через `/var/run/docker.sock`; демон не нашёл образ `hello-world:latest` на диске, скачал его с Docker Hub (`amd64`), создал из него контейнер, запустил программу `/hello`, передал её вывод в терминал и остановил контейнер.

Версии клиента/сервера (`docker version`) и фрагмент `docker system info`:

```text
$ sudo docker version
Client: Docker Engine - Community
 Version:           29.10.2
 API version:       1.57
 Go version:        go1.27.5
 Git commit:        57d3ebd
 Built:             Thu Dec 10 20:26:19 2026
 OS/Arch:           linux/amd64
 Context:           default

Server: Docker Engine - Community
 Engine:
  Version:          29.10.2
  API version:      1.57 (minimum version 1.40)
  Go version:       go1.27.5
  Git commit:       d47b472
  Built:            Thu Dec 10 20:26:11 2026
  OS/Arch:          linux/amd64
  Experimental:     false
 containerd:
  Version:          v2.4.3
  GitCommit:        4c315d1b6e22360ebab31214e9e4302f503988df
 runc:
  Version:          1.5.3
  GitCommit:        v1.5.3-0-g46365c62
 docker-init:
  Version:          0.19.0
  GitCommit:        de40ad0

$ sudo docker system info
Client: Docker Engine - Community
 Version:    29.10.2
...
Server:
 Containers: 1
  Running: 0
  Paused: 0
  Stopped: 1
 Images: 1
 Server Version: 29.10.2
 Storage Driver: overlayfs
  driver-type: io.containerd.snapshotter.v1
 Logging Driver: json-file
 Cgroup Driver: systemd
 Cgroup Version: 2
...
 Kernel Version: 6.12.94+deb13-amd64
 Operating System: Debian GNU/Linux 13 (trixie)
 OSType: linux
 Architecture: x86_64
 CPUs: 4
 Total Memory: 5.786GiB
 Name: db
 Docker Root Dir: /var/lib/docker
```

По выводу `docker system info`: версия Docker Engine — `29.10.2`, драйвер хранения (`Storage Driver`) — `overlayfs` (`io.containerd.snapshotter.v1`), `Cgroup Driver` — `systemd` (v2), на этот момент в системе `1` образ и `1` остановленный контейнер.

---

### 1.2. Часть 2. Первые контейнеры

Скачал образы `nginx` и `ubuntu` (`docker pull`), проверил список образов (`docker images`):

```text
$ sudo docker images
IMAGE                ID             DISK USAGE   CONTENT SIZE   EXTRA
hello-world:latest   8c1bdbe92e92       25.9kB         9.49kB        
nginx:latest         d7651a0bea49        244MB         66.9MB        
ubuntu:latest        a8417def3fc3        163MB         45.9MB        
```

Без явного тега подтянулся тег `latest`; размер на диске у `ubuntu` — `163MB`, у `nginx` — `244MB`.

Создание, запуск и остановка контейнера `web1` (`docker create`, `docker start`, `docker stop`):

```text
$ sudo docker create --name web1 nginx
a508e50eb9727b9d70d5143a3b8d19dc3468c64fe8b6770e28294c9b1de8cfb9

$ sudo docker ps
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES

$ sudo docker ps -a
CONTAINER ID   IMAGE         COMMAND                  CREATED          STATUS                      PORTS     NAMES
a508e50eb972   nginx         "/docker-entrypoint.…"   2 seconds ago    Created                               web1
3e8db3110c9a   hello-world   "/hello"                 40 seconds ago   Exited (0) 38 seconds ago             silly_engelbart

$ sudo docker start web1 && sudo docker ps
CONTAINER ID   IMAGE     COMMAND                  CREATED         STATUS                  PORTS     NAMES
a508e50eb972   nginx     "/docker-entrypoint.…"   2 seconds ago   Up Less than a second   80/tcp    web1

$ sudo docker stop web1 && sudo docker ps -a
CONTAINER ID   IMAGE         COMMAND                  CREATED          STATUS                              PORTS     NAMES
a508e50eb972   nginx         "/docker-entrypoint.…"   3 seconds ago    Exited (0) Less than a second ago             web1
3e8db3110c9a   hello-world   "/hello"                 41 seconds ago   Exited (0) 40 seconds ago                     silly_engelbart
```

`docker create` только подготавливает контейнер (статус `Created`, в `docker ps` он не виден), а `docker run` сразу создаёт и запускает его (`create` + `start`).

Запуск контейнеров в фоне (`web2`), интерактивно (`u1`), одноразово (`--rm`) и с ограничениями (`web3`):

```text
$ sudo docker run -d --name web2 nginx
f9d31f5c1f24a3273c2b6504fa04a04ed745b17edee2fc7bbee635541b2632b6

$ sudo docker run -it --name u1 ubuntu bash
root@56097f10277c:/# cat /etc/os-release | head -n 2
PRETTY_NAME="Ubuntu 26.04.1 LTS"
NAME="Ubuntu"
root@56097f10277c:/# exit

$ sudo docker run --rm ubuntu echo "Hello, Docker!"
Hello, Docker!

$ sudo docker run -d --name web3 --memory=256m --cpus=0.5 nginx
0c139d23d4233084a6d0c3bb913ce9759b7eeb1d23655285772b30b15b359e31

$ sudo docker ps -a
CONTAINER ID   IMAGE         COMMAND                  CREATED              STATUS                          PORTS     NAMES
0c139d23d423   nginx         "/docker-entrypoint.…"   1 second ago         Up Less than a second           80/tcp    web3
56097f10277c   ubuntu        "bash"                   4 seconds ago        Exited (0) 2 seconds ago                  u1
f9d31f5c1f24   nginx         "/docker-entrypoint.…"   17 seconds ago       Up 17 seconds                   80/tcp    web2
a508e50eb972   nginx         "/docker-entrypoint.…"   21 seconds ago       Exited (0) 18 seconds ago                 web1
3e8db3110c9a   hello-world   "/hello"                 59 seconds ago       Exited (0) 58 seconds ago                 silly_engelbart
```

Контейнер с `--rm` удалился сразу после вывода строки, поэтому в `docker ps -a` его нет, а `u1` остался в состоянии `Exited (0)`.

Логи `web2`, список процессов (`docker top`, `ps -ef`), `NSpid` и дерево родителей (`pstree`):

```text
$ sudo docker logs web2 | tail -n 8
2026/12/22 23:24:59 [notice] 1#1: OS: Linux 6.12.94+deb13-amd64
2026/12/22 23:24:59 [notice] 1#1: getrlimit(RLIMIT_NOFILE): 1024:524288
2026/12/22 23:24:59 [notice] 1#1: start worker processes
2026/12/22 23:24:59 [notice] 1#1: start worker process 30
2026/12/22 23:24:59 [notice] 1#1: start worker process 31
2026/12/22 23:24:59 [notice] 1#1: start worker process 32
2026/12/22 23:24:59 [notice] 1#1: start worker process 33

$ sudo docker top web2
UID                 PID                 PPID                C                   STIME               TTY                 TIME                CMD
root                9923                9899                0                   18:24               ?                   00:00:00            nginx: master process nginx -g daemon off;
tss                 9973                9923                0                   18:24               ?                   00:00:00            nginx: worker process
tss                 9975                9923                0                   18:24               ?                   00:00:00            nginx: worker process
tss                 9976                9923                0                   18:24               ?                   00:00:00            nginx: worker process
tss                 9977                9923                0                   18:24               ?                   00:00:00            nginx: worker process

$ ps -ef | grep '[n]ginx'
root        9923    9899  0 18:24 ?        00:00:00 nginx: master process nginx -g daemon off;
tss         9973    9923  0 18:24 ?        00:00:00 nginx: worker process
tss         9975    9923  0 18:24 ?        00:00:00 nginx: worker process
tss         9976    9923  0 18:24 ?        00:00:00 nginx: worker process
tss         9977    9923  0 18:24 ?        00:00:00 nginx: worker process
...

$ sudo docker inspect -f '{{.State.Pid}}' web2
9923

$ grep NSpid /proc/9923/status
NSpid:	9923	1

$ pstree -sp 9923
systemd(1)───containerd-shim(9899)───nginx(9923)─┬─nginx(9973)
                                                 ├─nginx(9975)
                                                 ├─nginx(9976)
                                                 └─nginx(9977)
```

PID главного процесса `nginx` (`9923`) совпадает и в `docker top web2`, и в `ps -ef` на хосте. При этом в `/proc/9923/status` строка `NSpid: 9923 1` показывает два идентификатора одного процесса: `9923` — в пространстве имён хоста, `1` — внутри пространства имён PID контейнера. Так получается потому, что контейнер использует общее ядро хоста: хост видит вообще все процессы (в том числе контейнерные под `containerd-shim`), а контейнер — только своё дерево процессов с PID `1`.

Команды внутри работающего контейнера `web2` (`docker exec`):

```text
$ sudo docker exec web2 ls /
bin  boot  dev  docker-entrypoint.d  docker-entrypoint.sh  etc  home  lib  lib64
media  mnt  opt  proc  root  run  sbin  srv  sys  tmp  usr  var

$ sudo docker exec -it web2 bash
root@f9d31f5c1f24:/# whoami; hostname; exit
root
f9d31f5c1f24
```

Статистика `docker stats --no-stream` и свойства `web3` из `docker inspect`:

```text
$ sudo docker stats --no-stream
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT    MEM %     NET I/O         BLOCK I/O     PIDS
0c139d23d423   web3      0.00%     4.75MiB / 256MiB     1.86%     1.95kB / 126B   0B / 8.19kB   5
f9d31f5c1f24   web2      0.00%     4.75MiB / 5.786GiB   0.08%     3.16kB / 126B   0B / 12.3kB   5

$ sudo docker inspect web3 | grep -E '"IPAddress"|"Memory"|"NanoCpus"|"MemorySwap"'
            "Memory": 268435456,
            "NanoCpus": 500000000,
            "MemorySwap": 536870912,
                    "IPAddress": "172.17.0.3",
```

У `web3` видны лимит памяти `268435456` байт (`256 MiB`), `NanoCpus: 500000000` (`0.5` CPU) и IP-адрес `172.17.0.3`.

Уборка: проверил `hostname` (`db`) и список контейнеров, удалил все контейнеры и убедился, что список пуст:

```text
$ hostname
db

$ sudo docker rm -f $(sudo docker ps -aq)
0c139d23d423
56097f10277c
f9d31f5c1f24
a508e50eb972
3e8db3110c9a

$ sudo docker ps -a
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

#### Задание 8. Однострочник с подтверждением `I AM SURE`

```bash
read -rp "Type 'I AM SURE' to delete all containers: " ans; if [ "$ans" = "I AM SURE" ]; then docker ps -aq | xargs -r docker rm -f; else echo "CANCELED"; fi
```

Проверка на трёх контейнерах `nginx` (выполнялось в root-оболочке):

```text
# 1. Неверный ввод:
root@db:~# read -rp "Type 'I AM SURE' to delete all containers: " ans; if [ "$ans" = "I AM SURE" ]; then docker ps -aq | xargs -r docker rm -f; else echo "CANCELED"; fi
Type 'I AM SURE' to delete all containers: i am sure
CANCELED
root@db:~# docker ps -a
CONTAINER ID   IMAGE     COMMAND                  CREATED         STATUS                  PORTS     NAMES
51e410897eb7   nginx     "/docker-entrypoint.…"   1 second ago    Up Less than a second   80/tcp    stoic_bhabha
bcc1100b6fd6   nginx     "/docker-entrypoint.…"   2 seconds ago   Up 1 second             80/tcp    hopeful_volhard
7c6e7df2013a   nginx     "/docker-entrypoint.…"   3 seconds ago   Up 2 seconds            80/tcp    bold_lamarr

# 2. Точный ввод:
root@db:~# read -rp "Type 'I AM SURE' to delete all containers: " ans; if [ "$ans" = "I AM SURE" ]; then docker ps -aq | xargs -r docker rm -f; else echo "CANCELED"; fi
Type 'I AM SURE' to delete all containers: I AM SURE
51e410897eb7
bcc1100b6fd6
7c6e7df2013a
root@db:~# docker ps -a
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES

# 3. Пустой список контейнеров + I AM SURE:
root@db:~# read -rp "Type 'I AM SURE' to delete all containers: " ans; if [ "$ans" = "I AM SURE" ]; then docker ps -aq | xargs -r docker rm -f; else echo "CANCELED"; fi
Type 'I AM SURE' to delete all containers: I AM SURE
root@db:~# echo $?
0
```

За счёт `xargs -r` при пустом списке `docker ps -aq` команда `docker rm -f` даже не вызывается, поэтому ошибки нет и код возврата `0`.

---

### 1.3. Часть 3. Образ и контейнер: `commit` и `Dockerfile`

Запустил контейнер `base` из `ubuntu`, зашёл в него, поставил `nano` (`apt-get update && apt-get install -y nano`) и вышел. Проверил изменения в контейнере (`docker diff base`):

```text
$ sudo docker diff base | head -n 20
C /usr
C /usr/share
C /usr/share/lintian
C /usr/share/lintian/overrides
A /usr/share/lintian/overrides/nano
A /usr/share/nano
A /usr/share/nano/nanorc.nanorc
A /usr/share/nano/awk.nanorc
A /usr/share/nano/javascript.nanorc
A /usr/share/nano/man.nanorc
A /usr/share/nano/markdown.nanorc
A /usr/share/nano/patch.nanorc
A /usr/share/nano/php.nanorc
A /usr/share/nano/xml.nanorc
A /usr/share/nano/debian
A /usr/share/nano/debian/debian.nanorc
A /usr/share/nano/go.nanorc
A /usr/share/nano/java.nanorc
A /usr/share/nano/po.nanorc
A /usr/share/nano/python.nanorc

$ sudo docker diff base | grep -E 'nano$'
A /usr/share/doc-base/nano.nano
A /usr/share/nano
A /usr/share/doc/nano
A /usr/share/lintian/overrides/nano
A /usr/bin/nano
A /usr/bin/rnano
```

В выводе `docker diff`: `A` — добавленный объект, `C` — изменённый, `D` — удалённый.

Проверка `nano` в исходном образе `ubuntu`, затем `docker commit` и проверка после удаления `base`:

```text
$ sudo docker run --rm ubuntu which nano || echo "EXIT=$?"
EXIT=1

$ sudo docker commit base my_ubuntu_nano
sha256:a05b60605a3a46bda5edfef4e6efc98b682afcc672d45563315f2aec6028e7fe

$ sudo docker run --rm my_ubuntu_nano which nano
/usr/bin/nano

$ sudo docker rm -f base
base

$ sudo docker run --rm my_ubuntu_nano which nano
/usr/bin/nano
```

Исходный образ `ubuntu` не изменился (в новом контейнере из `ubuntu` редактора нет), так как слои образа доступны только на чтение. При `docker commit` изменяемый слой контейнера `base` записался в новый образ `my_ubuntu_nano`, поэтому после удаления `base` программа `nano` никуда не пропала.

Сборка образа из [Dockerfile](Dockerfile) в отдельной пустой папке:

```dockerfile
FROM ubuntu:24.04

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends nano iputils-ping && \
    rm -rf /var/lib/apt/lists/*

CMD ["/bin/bash"]
```

```text
$ sudo docker build -t my-ubuntu:1.0 .
...
#5 [2/2] RUN apt-get update &&     DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends nano iputils-ping &&     rm -rf /var/lib/apt/lists/*
#5 DONE 15.1s
#6 naming to docker.io/library/my-ubuntu:1.0 0.0s done

$ sudo docker run --rm my-ubuntu:1.0 sh -c "which nano; nano --version | head -n 1; ping -c 2 127.0.0.1"
/usr/bin/nano
 GNU nano, version 7.2
PING 127.0.0.1 (127.0.0.1) 56(84) bytes of data.
64 bytes from 127.0.0.1: icmp_seq=1 ttl=64 time=0.089 ms
64 bytes from 127.0.0.1: icmp_seq=2 ttl=64 time=0.078 ms

--- 127.0.0.1 ping statistics ---
2 packets transmitted, 2 received, 0% packet loss, time 1019ms
```

Сравнение обоих образов (`docker images` и `docker image history`):

```text
$ sudo docker images
IMAGE                   ID             DISK USAGE   CONTENT SIZE   EXTRA
hello-world:latest      8c1bdbe92e92       25.9kB         9.49kB        
my-ubuntu:1.0           889b9a4645a5        119MB         30.1MB        
my_ubuntu_nano:latest   a05b60605a3a        242MB         76.4MB        
nginx:latest            d7651a0bea49        244MB         66.9MB        
ubuntu:latest           a8417def3fc3        163MB         45.9MB        

$ sudo docker image history my_ubuntu_nano
IMAGE          CREATED          CREATED BY                                      SIZE      COMMENT
a05b60605a3a   36 seconds ago   /bin/bash                                       48.8MB    
a8417def3fc3   4 weeks ago      umoci raw add-layer --image /home/buildd/roc…   12.3kB    Add rock control metadata
...

$ sudo docker image history my-ubuntu:1.0
IMAGE          CREATED         CREATED BY                                      SIZE      COMMENT
889b9a4645a5   5 seconds ago   CMD ["/bin/bash"]                               0B        buildkit.dockerfile.v0
<missing>      5 seconds ago   RUN /bin/sh -c apt-get update &&     DEBIAN_…   1.33MB    buildkit.dockerfile.v0
<missing>      8 days ago      /bin/sh -c #(nop)  CMD ["/bin/bash"]            0B        
<missing>      8 days ago      /bin/sh -c #(nop) ADD file:386e8095830c34a79…   87.7MB    
...
```

Разница видна сразу: `my_ubuntu_nano` занимает `242MB`, а его верхний слой (`48.8MB`) подписан просто `/bin/bash` — внутрь попали индексы и кеши `apt`, и по истории непонятно, что в нём делали. У `my-ubuntu:1.0` из `Dockerfile` (с удалением `/var/lib/apt/lists/*`) общий размер `119MB`, добавленный слой — всего `1.33MB`, а в `CREATED BY` видны конкретные инструкции `RUN` и `CMD` с пометкой `buildkit.dockerfile.v0`.

Образ `my_ubuntu_nano` удалил (`docker rmi my_ubuntu_nano`), `my-ubuntu:1.0` оставил для следующей части.

---

### 1.4. Часть 4. Данные и сеть

1. **Монтирование каталога хоста (bind mount):**

   ```text
   $ mkdir -p /tmp/realdir && echo "Created on host" > /tmp/realdir/host.txt
   $ sudo docker run -d --name d1 -v /tmp/realdir:/app ubuntu sleep infinity
   $ sudo docker exec d1 ls -la /app && sudo docker exec d1 cat /app/host.txt
   total 8
   drwxr-xr-x 2 root root   60 Dec 22 23:31 .
   drwxr-xr-x 1 root root 4096 Dec 22 23:31 ..
   -rw-r--r-- 1 root root   16 Dec 22 23:31 host.txt
   Created on host

   $ sudo docker exec d1 sh -c 'echo "Created inside container d1" > /app/container.txt'
   $ ls -la /tmp/realdir && cat /tmp/realdir/container.txt
   total 8
   drwxr-xr-x  2 root root  80 Dec 22 18:31 .
   drwxrwxrwt 15 root root 460 Dec 22 18:31 ..
   -rw-r--r--  1 root root  28 Dec 22 18:31 container.txt
   -rw-r--r--  1 root root  16 Dec 22 18:31 host.txt
   Created inside container d1
   ```

2. **Именованный том (`my_data`):**

   ```text
   $ sudo docker volume create my_data
   $ sudo docker run -d --name d2 -v my_data:/data ubuntu sleep infinity
   $ sudo docker exec d2 sh -c 'echo "Persistent data in named volume" > /data/vol_file.txt'
   $ sudo docker rm -f d2
   d2

   $ sudo docker run --rm --name d2_check -v my_data:/data ubuntu cat /data/vol_file.txt
   Persistent data in named volume

   $ sudo docker volume ls
   DRIVER    VOLUME NAME
   local     my_data

   $ sudo docker volume inspect my_data
   [
       {
           "CreatedAt": "2026-12-22T18:31:58-05:00",
           "Driver": "local",
           "Labels": null,
           "Mountpoint": "/var/lib/docker/volumes/my_data/_data",
           "Name": "my_data",
           "Options": null,
           "Scope": "local"
       }
   ]
   ```

3. **Копирование файлов (`docker cp`):**

   ```text
   $ echo "Copy test file content" > /tmp/cp_test.txt
   $ sudo docker cp /tmp/cp_test.txt d1:/tmp/cp_in_container.txt
   $ sudo docker exec d1 sh -c 'echo "Added inside container" >> /tmp/cp_in_container.txt'
   $ sudo docker cp d1:/tmp/cp_in_container.txt /tmp/cp_from_container.txt
   $ cat /tmp/cp_from_container.txt
   Copy test file content
   Added inside container
   ```

4. **Публикация порта (`-p 8080:80`):**

   ```text
   $ sudo docker run -d --name web -p 8080:80 nginx
   $ curl -I http://localhost:8080
   HTTP/1.1 200 OK
   Server: nginx/1.31.11
   Date: Tue, 22 Dec 2026 23:32:04 GMT
   Content-Type: text/html
   Content-Length: 896
   ...

   $ sudo ss -ltnp | grep :8080
   LISTEN 0      4096         0.0.0.0:8080      0.0.0.0:*    users:(("docker-proxy",pid=13073,fd=8))
   LISTEN 0      4096            [::]:8080         [::]:*    users:(("docker-proxy",pid=13081,fd=8))

   $ sudo docker stop web && sudo docker rm web
   ```

5. **Пользовательская сеть (`my_network`) и проверка связи по имени:**

   ```text
   $ sudo docker network create my_network
   $ sudo docker run -dit --name u1 --network my_network my-ubuntu:1.0
   $ sudo docker run -dit --name u2 --network my_network my-ubuntu:1.0

   $ sudo docker exec u1 ping -c 2 u2
   PING u2 (172.19.0.3) 56(84) bytes of data.
   64 bytes from u2.my_network (172.19.0.3): icmp_seq=1 ttl=64 time=0.131 ms
   64 bytes from u2.my_network (172.19.0.3): icmp_seq=2 ttl=64 time=0.154 ms

   --- u2 ping statistics ---
   2 packets transmitted, 2 received, 0% packet loss, time 1002ms

   $ sudo docker network ls
   NETWORK ID     NAME         DRIVER    SCOPE
   ba0f5306e996   bridge       bridge    local
   405d6a8a6845   host         host      local
   cc7a150f2779   my_network   bridge    local
   11d8ab403b9c   none         null      local

   $ sudo docker network inspect my_network
   [
       {
           "Name": "my_network",
           "Driver": "bridge",
           "IPAM": {
               "Config": [
                   {
                       "Subnet": "172.19.0.0/16",
                       "Gateway": "172.19.0.1"
                   }
               ]
           },
           "Containers": {
               "04f95c87a19f...": {
                   "Name": "u1",
                   "IPv4Address": "172.19.0.2/16"
               },
               "bf1e5d1001b5...": {
                   "Name": "u2",
                   "IPv4Address": "172.19.0.3/16"
               }
           }
       }
   ]
   ```

6. **Очистка созданных объектов по именам:**

   ```bash
   sudo docker rm -f d1 u1 u2
   sudo docker volume rm my_data
   sudo docker network rm my_network
   rm -rf /tmp/realdir /tmp/cp_test.txt /tmp/cp_from_container.txt
   ```

---

### 1.5. Часть 5. Практика: WordPress и MySQL

#### Блок А. Запуск с параметрами в командной строке

Проверил наличие тегов на Docker Hub — образы `mysql:8.0` и `wordpress:6.8-php8.3-apache` доступны. Скачал оба образа, создал сеть `wp_net` и каталоги `/wp/db_data` и `/wp/wp_data`:

```bash
sudo docker pull mysql:8.0
sudo docker pull wordpress:6.8-php8.3-apache
sudo docker network create wp_net
sudo mkdir -p /wp/db_data /wp/wp_data
```

Запуск контейнера БД `wp_db`:

```bash
sudo docker run -d \
  --name wp_db \
  --network wp_net \
  -v /wp/db_data:/var/lib/mysql \
  -e MYSQL_ROOT_PASSWORD=rootpass123 \
  -e MYSQL_DATABASE=wpdb \
  -e MYSQL_USER=wpuser \
  -e MYSQL_PASSWORD=wppass123 \
  mysql:8.0
```

Запуск контейнера `wp_web`:

```bash
sudo docker run -d \
  --name wp_web \
  --network wp_net \
  -p 8080:80 \
  -v /wp/wp_data:/var/www/html/wp-content \
  -e WORDPRESS_DB_HOST=wp_db \
  -e WORDPRESS_DB_NAME=wpdb \
  -e WORDPRESS_DB_USER=wpuser \
  -e WORDPRESS_DB_PASSWORD=wppass123 \
  wordpress:6.8-php8.3-apache
```

Пояснение ключей:

* `-d` — запуск контейнера в фоне;
* `--name` — имя контейнера (`wp_db` / `wp_web`), оно же используется в DNS-имени внутри сети;
* `--network wp_net` — подключение к пользовательской сети, чтобы `wp_web` находил `wp_db` по имени;
* `-v /wp/db_data:/var/lib/mysql` и `-v /wp/wp_data:/var/www/html/wp-content` — bind mount каталогов хоста для хранения БД и контента WordPress;
* `-p 8080:80` — публикация порта `80` контейнера `wp_web` на порт `8080` хоста (для `wp_db` ключ `-p` не указывался);
* `-e` — передача переменных окружения (имя БД, логин, пароли и адрес хоста БД `WORDPRESS_DB_HOST=wp_db`).

Проверка контейнеров, логов, статистики и ответа сайта:

```text
$ sudo docker ps
CONTAINER ID   IMAGE                         COMMAND                  CREATED          STATUS          PORTS                                     NAMES
13ed82ebffeb   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   25 minutes ago   Up 25 minutes   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
353b4c4dec60   mysql:8.0                     "docker-entrypoint.s…"   25 minutes ago   Up 25 minutes   3306/tcp, 33060/tcp                       wp_db

$ sudo docker logs --tail 5 wp_db
2026-12-23T00:00:48.294593Z 0 [Warning] [MY-011810] [Server] Insecure configuration for --pid-file...
2026-12-23T00:00:48.344276Z 0 [System] [MY-011323] [Server] X Plugin ready for connections. Bind-address: '::' port: 33060, socket: /var/run/mysqld/mysqlx.sock
2026-12-23T00:00:48.345327Z 0 [System] [MY-010931] [Server] /usr/sbin/mysqld: ready for connections. Version: '8.0.46'  socket: '/var/run/mysqld/mysqld.sock'  port: 3306  MySQL Community Server - GPL.

$ sudo docker stats --no-stream
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT     MEM %     NET I/O           BLOCK I/O       PIDS
13ed82ebffeb   wp_web    0.02%     35.66MiB / 5.786GiB   0.60%     7.71kB / 1.79kB   0B / 83.4MB     7
353b4c4dec60   wp_db     3.08%     361MiB / 5.786GiB     6.09%     7.36kB / 402B     131kB / 267MB   38

$ curl -I http://localhost:8080
HTTP/1.1 302 Found
Date: Wed, 23 Dec 2026 00:01:05 GMT
Server: Apache/2.4.65 (Debian)
X-Powered-By: PHP/8.3.28
X-Redirect-By: WordPress
Location: http://localhost:8080/wp-admin/install.php
Content-Type: text/html; charset=UTF-8
```

С основного компьютера открыл `http://127.0.0.1:8080`, прошёл первоначальную настройку (`Lab 05 WordPress`, учётная запись `wpadmin`), вошёл в панель и создал запись `Docker Lab 05 Test Post` (`http://127.0.0.1:8080/?p=7`). После установки главная страница отвечает кодом `200 OK`:

```text
$ curl -I http://localhost:8080
HTTP/1.1 200 OK
Date: Wed, 23 Dec 2026 00:21:55 GMT
Server: Apache/2.4.65 (Debian)
X-Powered-By: PHP/8.3.28
Link: <http://127.0.0.1:8080/index.php?rest_route=/>; rel="https://api.w.org/"
Content-Type: text/html; charset=UTF-8
```

#### Блок Б. Пересоздание с ограничениями и файлами конфигурации

Снял снимок ВМ `Lab5_BeforeBlockB`, удалил оба контейнера (`docker rm -f wp_db wp_web`). Каталоги `/wp/db_data` и `/wp/wp_data` остались на месте:

```text
$ sudo docker rm -f wp_db wp_web
wp_db
wp_web

$ ls -la /wp
total 16
drwxr-xr-x  4 root     root     4096 Dec 22 18:35 .
drwxr-xr-x 22 root     root     4096 Dec 22 18:35 ..
drwxr-xr-x  8 dnsmasq  root     4096 Dec 22 19:22 db_data
drwxr-xr-x  4 www-data www-data 4096 Dec 22 19:02 wp_data
```

Создал файлы с учебными паролями (без кавычек) и выставил права `600`:

* `/wp/db.env` ([db.env](db.env)):

```env
MYSQL_ROOT_PASSWORD=rootpass123
MYSQL_DATABASE=wpdb
MYSQL_USER=wpuser
MYSQL_PASSWORD=wppass123
```

* `/wp/wp.env` ([wp.env](wp.env)):

```env
WORDPRESS_DB_HOST=wp_db
WORDPRESS_DB_NAME=wpdb
WORDPRESS_DB_USER=wpuser
WORDPRESS_DB_PASSWORD=wppass123
```

```text
$ sudo chmod 600 /wp/db.env /wp/wp.env
$ sudo ls -l /wp/db.env /wp/wp.env
-rw------- 1 root root  95 Dec 22 19:48 /wp/db.env
-rw------- 1 root root 104 Dec 22 19:48 /wp/wp.env
```

Повторный запуск контейнеров с `--env-file`, лимитами ресурсов (`--memory=512m --cpus=0.5`) и автозапуском (`--restart unless-stopped`):

```bash
sudo docker run -d \
  --name wp_db \
  --network wp_net \
  --restart unless-stopped \
  --memory=512m \
  --cpus=0.5 \
  -v /wp/db_data:/var/lib/mysql \
  --env-file /wp/db.env \
  mysql:8.0

sudo docker run -d \
  --name wp_web \
  --network wp_net \
  --restart unless-stopped \
  --memory=512m \
  --cpus=0.5 \
  -p 8080:80 \
  -v /wp/wp_data:/var/www/html/wp-content \
  --env-file /wp/wp.env \
  wordpress:6.8-php8.3-apache
```

Новые ключи:

* `--env-file` — передача переменных из файла, чтобы пароли не светились в командной строке и истории bash;
* `--memory=512m` — ограничение оперативной памяти контейнера (`512 МБ`);
* `--cpus=0.5` — ограничение процессорного времени (`0.5` ядра);
* `--restart unless-stopped` — автоматический запуск контейнера при старте Docker и при сбоях, если его не остановили вручную.

*(На нашей ВМ под VirtualBox NEM при одновременном старте обоих контейнеров под `--cpus=0.5` MySQL сильно тормозил на инициализации из-за нагрузки на диск от распаковки WordPress, поэтому `wp_db` лучше запускать чуть раньше `wp_web` — тогда он поднимается за 16 секунд и без `OOMKilled`.)*

Проверка работы сайта, сохранности поста и выставленных лимитов:

```text
$ sudo docker ps
CONTAINER ID   IMAGE                         COMMAND                  CREATED          STATUS          PORTS                                     NAMES
16e597a10661   wordpress:6.8-php8.3-apache   "docker-entrypoint.s…"   16 seconds ago   Up 15 seconds   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
71062c42bb22   mysql:8.0                     "docker-entrypoint.s…"   34 seconds ago   Up 32 seconds   3306/tcp, 33060/tcp                       wp_db

$ sudo docker stats --no-stream
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT   MEM %     NET I/O         BLOCK I/O        PIDS
16e597a10661   wp_web    0.02%     79.07MiB / 512MiB   15.44%    2.83kB / 318B   123MB / 67.5MB   6
71062c42bb22   wp_db     3.07%     403.9MiB / 512MiB   78.89%    6.79kB / 126B   81MB / 16.9MB    38

$ sudo docker inspect -f 'Name={{.Name}} Memory={{.HostConfig.Memory}} NanoCpus={{.HostConfig.NanoCpus}} Restart={{.HostConfig.RestartPolicy.Name}} OOMKilled={{.State.OOMKilled}}' wp_db wp_web
Name=/wp_db Memory=536870912 NanoCpus=500000000 Restart=unless-stopped OOMKilled=false
Name=/wp_web Memory=536870912 NanoCpus=500000000 Restart=unless-stopped OOMKilled=false

$ curl -I http://localhost:8080
HTTP/1.1 200 OK
Date: Wed, 23 Dec 2026 00:48:38 GMT
Server: Apache/2.4.65 (Debian)
X-Powered-By: PHP/8.3.28
Link: <http://127.0.0.1:8080/index.php?rest_route=/>; rel="https://api.w.org/"
Content-Type: text/html; charset=UTF-8
```

Проверка сохранности записи с основного компьютера (`http://127.0.0.1:8080/`):

```text
> curl.exe -s http://127.0.0.1:8080/ | Select-String "Docker Lab 05 Test Post"
			<h2 class="wp-block-post-title has-x-large-font-size"><a href="http://127.0.0.1:8080/?p=7" target="_self" >Docker Lab 05 Test Post</a></h2>
```

Оба контейнера уложились в `512MiB` (`OOMKilled=false`), а запись с Блока А осталась на месте.

---

### 1.6. Часть 6. Доработка скрипта инвентаризации (`script_passport_v5.sh`)

Файл скрипта: [script_passport_v5.sh](script_passport_v5.sh)

Скрипт сделан на базе `script_passport_v4.sh` с сохранением трёх этапов (сбор в `PASSPORT/tmp/*.tmp` → сборка отчёта → запись в `PASSPORT/log/inventory.log` и удаление временных файлов) и всех функций (`check_privileges`, `check_tool`, `write_section`, `log_run`, `usage`, `die`, `cleanup`). Формат отчёта в логе обновлён до `v5`.

В отчёт добавлен раздел `===Docker===`:

1. Если `command -v docker` не находит команду, выводится `Docker не установлен`, скрипт продолжает работу и завершается с кодом `0`.
2. Если команда есть, через `systemctl is-active --quiet docker` проверяется работа службы (при остановке выводится `Docker установлен, служба не запущена`, остальное пропускается).
3. Если служба активна — выводятся версии клиента и сервера через `docker version --format '{{.Client.Version}}'` и `'{{.Server.Version}}'`.
4. Выводится список образов (`docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.ID}}\t{{.Size}}"`), если образов нет — пишется `Образов нет`.
5. Выводится список запущенных контейнеров (`docker ps --format "table {{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"`), если контейнеров нет — пишется `Запущенных контейнеров нет`.

#### Проверка работы скрипта

```text
# 1. Ключи запуска и проверка прав (u2):
$ ./script_passport_v5.sh -h          # справка, код 0
$ ./script_passport_v5.sh -z          # ошибка неизвестного флага, код 2
$ runuser -u u2 -- /tmp/spv5.sh -o /tmp/inv_u2.txt
Ошибка: нужны права root или группа sudo.   # код 3

# 2. Прерывание по Ctrl+C (SIGINT):
^CПрервано пользователем               # код 130, каталог PASSPORT/tmp/ пуст

# 3. Режимы sudo (obama) и root:
$ echo 1488 | sudo -S ./script_passport_v5.sh -o /tmp/inv_sudo.txt   # код 0
# ./script_passport_v5.sh                                           # код 0

# 4. При остановленных контейнерах (когда Docker работает, но ничего не запущено):
--- Запущенные контейнеры ---
Запущенных контейнеров нет
```

#### Отчёты для трёх состояний Docker и лог

* Без установленного Docker (снимок `Lab5_BeforeDocker`): [inventory_nodocker.txt](inventory_nodocker.txt)
* Docker работает с контейнерами WordPress + MySQL: [inventory_docker_running.txt](inventory_docker_running.txt)
* Служба Docker остановлена (`systemctl stop docker docker.socket`): [inventory_docker_stopped.txt](inventory_docker_stopped.txt)
* Лог запусков: [inventory.log](inventory.log)

Раздел `===Docker===` в трёх состояниях:

```text
# Состояние 1 (до установки Docker):
===Docker===
Docker не установлен

# Состояние 2 (Docker работает с wp_web и wp_db):
===Docker===
Версия клиента: 29.10.2
Версия сервера: 29.10.2

--- Образы ---
REPOSITORY    TAG                 IMAGE ID       SIZE
my-ubuntu     1.0                 889b9a4645a5   119MB
nginx         latest              d7651a0bea49   244MB
mysql         8.0                 7dcddc01f13b   1.1GB
hello-world   latest              8c1bdbe92e92   25.9kB
wordpress     6.8-php8.3-apache   30bff39330d1   1.06GB
ubuntu        latest              a8417def3fc3   163MB

--- Запущенные контейнеры ---
CONTAINER ID   NAMES     IMAGE                         STATUS          PORTS
16e597a10661   wp_web    wordpress:6.8-php8.3-apache   Up 9 seconds    0.0.0.0:8080->80/tcp, [::]:8080->80/tcp
71062c42bb22   wp_db     mysql:8.0                     Up 26 seconds   3306/tcp, 33060/tcp

# Состояние 3 (после systemctl stop docker docker.socket):
===Docker===
Docker установлен, служба не запущена
```

Содержимое `PASSPORT/log/inventory.log`:

```text
Script start at Tue Dec 22 06:02:40 PM EST 2026 report-format=v4 mode=root user=root report=PASSPORT/inventory.txt
Script start at Tue Dec 22 06:02:42 PM EST 2026 report-format=v4 mode=root user=root report=PASSPORT/inventory.txt
Script start at Tue Dec 22 06:21:56 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory_nodocker.txt
Script start at Tue Dec 22 07:48:58 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory_docker_running.txt
Script start at Tue Dec 22 07:51:30 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory_docker_stopped.txt
Script start at Tue Dec 22 07:51:46 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory.txt
Script start at Tue Dec 22 07:51:50 PM EST 2026 report-format=v5 mode=root user=root report=/tmp/inv_nocont.txt
Script start at Tue Dec 22 10:10:51 PM EST 2026 report-format=v5 mode=root user=root report=/tmp/inv_nocont.txt
Script start at Tue Dec 22 10:11:18 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory_docker_running.txt
Script start at Tue Dec 22 10:11:22 PM EST 2026 report-format=v5 mode=root user=root report=/tmp/inv_noports.txt
Script start at Tue Dec 22 10:11:25 PM EST 2026 report-format=v5 mode=root user=root report=/tmp/inv_sudo.txt
Script start at Tue Dec 22 10:11:28 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory.txt
Script start at Tue Dec 22 10:11:31 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory_docker_stopped.txt
Script start at Tue Dec 22 10:42:16 PM EST 2026 report-format=v5 mode=root user=root report=/tmp/inv_nocont.txt
Script start at Tue Dec 22 10:42:44 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory_docker_running.txt
Script start at Tue Dec 22 10:42:48 PM EST 2026 report-format=v5 mode=root user=root report=/tmp/inv_noports.txt
Script start at Tue Dec 22 10:42:53 PM EST 2026 report-format=v5 mode=root user=root report=/tmp/inv_sudo.txt
Script start at Tue Dec 22 10:42:57 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory.txt
Script start at Tue Dec 22 10:43:00 PM EST 2026 report-format=v5 mode=root user=root report=PASSPORT/inventory_docker_stopped.txt
```

---

## 2. Ответы на вопросы и задания

### 1. Чем контейнер отличается от виртуальной машины? Какие механизмы ядра Linux обеспечивают изоляцию контейнера?

Виртуальная машина эмулирует железо и запускает внутри себя полноценную гостевую ОС со своим отдельным ядром, поэтому загружается долго и требует заметно больше оперативной памяти и места на диске, но даёт более строгую изоляцию. Контейнер запускается на общем ядре хоста как обычный изолированный процесс, за счёт чего стартует за секунды и почти не тратит лишних ресурсов, но зависит от ядра и архитектуры хоста.

Изоляцию обеспечивают механизмы ядра Linux: пространства имён (`namespaces`) отделяют процессы, сеть, точки монтирования и имена хостов так, чтобы контейнер видел только своё окружение; контрольные группы (`cgroups`) ограничивают процессорное время и память; слоистая файловая система (`overlayfs`) позволяет накладывать поверх общих слоёв образа тонкий слой для записи.

---

### 2. Чем образ отличается от контейнера? Что происходит с данными в контейнере при его удалении? Почему `nano` не появился в исходном образе `ubuntu`, когда вы установили его в контейнере?

Образ — это неизменяемый шаблон только для чтения, состоящий из слоёв файловой системы и параметров запуска. Контейнер — это уже запущенный или остановленный экземпляр образа, которому сверху добавлен один тонкий слой для записи.

При удалении контейнера (`docker rm`) этот изменяемый слой стирается вместе со всеми новыми и отредактированными файлами внутри (выживают только данные, вынесенные в тома или bind mount).

Когда в Части 3 ставили `nano` внутри контейнера `base`, все изменения попали только в его собственный изменяемый слой. Базовый образ `ubuntu` открыт только для чтения и не менялся, поэтому новый контейнер из `ubuntu` по-прежнему запускается без `nano`.

---

### 3. Что делает `docker commit` и что показывает `docker diff`? Какой слой контейнера попадает в новый образ, а что в образ не попадает?

`docker diff` выводит список файлов и каталогов, которые изменились в контейнере относительно его образа (`A` — добавлен, `C` — изменён, `D` — удалён). `docker commit` сохраняет верхний изменяемый слой контейнера как новый неизменяемый слой образа.

В новый образ попадают только изменения внутри корневой файловой системы самого контейнера (в нашем случае — установленный `nano` и списки пакетов `apt`). Содержимое смонтированных каталогов хоста (`bind mount`), именованных томов и оперативная память работающих процессов в образ при `commit` не попадают.

---

### 4. Чем образ, созданный через `commit`, хуже образа из `Dockerfile`? Назовите не менее трёх причин и скажите, в каких случаях `commit` всё же уместен

Во-первых, такой образ не воспроизводим: в `docker image history` у `my_ubuntu_nano` видно только `/bin/bash`, а не конкретные команды установки, поэтому его нельзя пересобрать заново с нуля. Во-вторых, внутрь попадает всё лишнее — кеши `apt`, списки пакетов, временные файлы и история команд, из-за чего `my_ubuntu_nano` занял `242MB` (верхний слой `48.8MB`), а собранный из `Dockerfile` `my-ubuntu:1.0` — `119MB` (слой `1.33MB`). В-третьих, при ручной настройке в образ легко случайно зашить пароли, а сам бинарный слой нельзя нормально проверять и хранить в Git в отличие от текстового `Dockerfile`.

При этом `docker commit` бывает полезен при отладке — например, чтобы быстро зафиксировать проблемное состояние контейнера для разбора или проверить идею в эксперименте, прежде чем оформить шаги в `Dockerfile`.

---

### 5. Был ли контейнер MySQL доступен из внешней сети? Почему?

Нет, контейнер `wp_db` не был доступен с основного компьютера и из внешней сети.

При запуске `wp_db` мы не указывали ключ публикации портов `-p` (в `docker ps` отображается только внутреннее объявление `3306/tcp, 33060/tcp` без проброса на адрес хоста). Из-за этого база принимала подключения только от контейнера `wp_web` внутри сети `wp_net`, а снаружи к ней подключиться нельзя.

---

### 6. Почему сайт после пересоздания контейнеров в Блоке Б остался доступным и с теми же данными?

Потому что все важные данные хранились не внутри контейнеров, а на диске хоста через `bind mount`: база MySQL (пользователи, настройки WordPress и созданная запись `Docker Lab 05 Test Post`) лежала в `/wp/db_data`, а файлы `wp-content` — в `/wp/wp_data`. Когда мы удалили `wp_db` и `wp_web` через `docker rm -f`, эти каталоги не тронулись, а новые контейнеры просто подключили их обратно и снова открыли сайт на порту `8080`.

---

### 7. Как в Docker автоматически запускать контейнеры при старте системы без `docker-compose`?

Через параметр политики перезапуска `--restart unless-stopped` в команде `docker run` (или `docker update`). Такой контейнер Docker сам поднимает при старте службы `docker.service` после перезагрузки ВМ и при аварийных падениях, но не запускает снова, если его остановили вручную командой `docker stop`.

---

### 8. Как поставить конкретную версию образа и почему тег `latest` нежелателен в учебных и производственных конфигурациях?

Нужно указать конкретный тег через двоеточие после имени образа, например `mysql:8.0`, `ubuntu:24.04` или `wordpress:6.8-php8.3-apache`.

Тег `latest` не привязан к одной версии — он постоянно сдвигается на самый свежий выпуск. Например, у нас на стенде `ubuntu:latest` уже скачался как `Ubuntu 26.04.1 LTS`, хотя в `Dockerfile` требовалась `ubuntu:24.04`. Если опираться на `latest`, через время при пересборке могут измениться версии библиотек или конфиги и старый сценарий перестанет работать.

---

### 9. Как в Linux посмотреть строку запуска процесса (команду и её ключи), в том числе процесса контейнера?

Так как процессы контейнера видны на хосте как обычные процессы, их команду и аргументы можно посмотреть через `ps -ef` (или `ps -eo pid,args -p <PID>`), а также прочитать из `/proc/<PID>/cmdline` (разделены нулевым байтом, удобно выводить через `tr '\0' ' ' < /proc/<PID>/cmdline`). Со стороны самого Docker строку команды показывают `docker top <контейнер>` и `docker inspect`.

---

### 10. В чём преимущество передачи параметров через файл (`--env-file`) по сравнению с ключами `-e` в командной строке?

При передаче через `-e` пароли и ключи остаются в истории оболочки (`~/.bash_history`) и попадают в строку запуска команды. С `--env-file` в команде указывается только путь к файлу, а сам файл можно положить отдельно и ограничить доступ правами `chmod 600` (как мы сделали для `/wp/db.env` и `/wp/wp.env`). Кроме того, длинный список переменных удобнее держать и менять в одном файле, чем каждый раз дописывать в `docker run`.

---

### 11. Чем опасна команда `docker rm -f $(docker ps -aq)`? Зачем в однострочнике нужен запрос подтверждения и что происходит с данными в `bind mount` после такой очистки?

Команда без подтверждения принудительно (`SIGKILL`) завершает и удаляет вообще все контейнеры на машине, не разбирая, учебные они или рабочие. Всё, что было записано внутри контейнеров, при этом пропадает.

Запрос подтверждения (`read` и проверка точной строки `I AM SURE`) не даёт случайно запустить удаление из истории команд, по опечатке или не на том сервере.

Данные в каталогах `bind mount` (например, `/wp/db_data` и `/wp/wp_data`) на хосте остаются и не удаляются, хотя после принудительного снятия базы через `SIGKILL` при следующем запуске ей может потребоваться восстановление журнала InnoDB, а сами контейнеры придётся создавать заново.

---

### 12. Как ваш скрипт определяет, что Docker установлен и работает? Что покажет скрипт, если служба остановлена?

Сначала скрипт проверяет наличие команды через `command -v docker >/dev/null 2>&1`. Если команды нет, в раздел `===Docker===` пишется `Docker не установлен`, и скрипт нормально завершает работу с кодом `0`.

Дальше проверяется состояние службы командой `systemctl is-active --quiet docker` (это не вызывает случайный запуск демона через `docker.socket`). Если служба остановлена (`systemctl stop docker docker.socket`), скрипт выводит строку `Docker установлен, служба не запущена`, пропускает вызовы `docker version`/`images`/`ps` и тоже завершается без ошибки.
