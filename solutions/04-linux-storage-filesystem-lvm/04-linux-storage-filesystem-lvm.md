---
lab: 4
title: "Подсистема хранения Linux: диски, файловые системы, LVM"
student: "Скобелев Александр Андреевич"
group: "К3121"
---

# Отчет по практической работе №4

## Тема: «Подсистема хранения Linux: диски, файловые системы, LVM»

**Выполнил:** Скобелев Александр Андреевич  
**Группа:** К3121  
**Задание:** [04-linux-storage-filesystem-lvm.md](../../labs/04-linux-storage-filesystem-lvm.md)

---

## Цель работы

Освоить подсистему хранения Linux: блочные устройства, разделы GPT, файловые системы `ext4`, монтирование и автомонтирование через `/etc/fstab`, логические тома LVM (линейные, чередующиеся, зеркальные), снапшоты и восстановление после отказа диска, а также доработать скрипт инвентаризации (`script_passport_v4.sh`) для описания дисковой подсистемы.

---

## 1. Артефакты выполнения

### 1.1. Часть 1. Подключение диска и монтирование файловой системы

Перед началом работы создан снимок состояния ВМ, в настройках ВМ `DebLin` (VirtualBox) подключён новый динамический диск объёмом 2 ГБ (`DebLin_2.vdi`).

Определение имени нового диска, размера сектора и количества секторов (`lsblk`, `blockdev`):

```text
$ lsblk
NAME   MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda      8:0    0    2G  0 disk 
└─sda1   8:1    0    1G  0 part /mnt/disk1
sdb      8:16   0   20G  0 disk 
├─sdb1   8:17   0 18.9G  0 part /
├─sdb2   8:18   0    1K  0 part 
└─sdb5   8:21   0  1.1G  0 part [SWAP]
sr0     11:0    1 50.6M  1 rom  

$ sudo blockdev --getss /dev/sda
512
$ sudo blockdev --getsz /dev/sda
4194304
```

На диске `/dev/sda` утилитой `fdisk` создана таблица разделов GPT и один раздел `/dev/sda1` размером 1 ГБ (`+1G`), после чего создана ФС `ext4` (`mkfs.ext4 /dev/sda1`), определён её UUID (`blkid`) и выполнено монтирование в `/mnt/disk1`:

```text
$ sudo fdisk -l /dev/sda
Disk /dev/sda: 2 GiB, 2147483648 bytes, 4194304 sectors
Disk model: VBOX HARDDISK   
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: E9AC5ADA-F002-4664-AB1C-508A54AD9FA8

Device     Start     End Sectors Size Type
/dev/sda1   2048 2099199 2097152   1G Linux filesystem

$ sudo blkid /dev/sda1
/dev/sda1: UUID="106289c5-7301-4704-b93b-ad6bc636df3a" BLOCK_SIZE="4096" TYPE="ext4" PARTUUID="c0277eda-9c7d-4ee0-b4a0-91d54ff68c61"

$ findmnt /mnt/disk1
TARGET     SOURCE    FSTYPE OPTIONS
/mnt/disk1 /dev/sda1 ext4   rw,relatime
```

На новый диск скопирован файл `/etc/hosts`, проверена его целостность и выведено свободное место на всех смонтированных ФС (`df -h`):

```text
$ ls -la /mnt/disk1
total 28
drwxr-xr-x 3 root root  4096 Dec  8 19:06 .
drwxr-xr-x 3 root root  4096 Dec  8 19:05 ..
-rw-r--r-- 1 root root   182 Dec  8 19:06 hosts
drwx------ 2 root root 16384 Dec  8 19:03 lost+found

$ diff -s /etc/hosts /mnt/disk1/hosts
Files /etc/hosts and /mnt/disk1/hosts are identical

$ df -h
Filesystem      Size  Used Avail Use% Mounted on
udev            2.9G     0  2.9G   0% /dev
tmpfs           593M  1.2M  592M   1% /run
/dev/sdb1        19G  7.0G   11G  40% /
tmpfs           2.9G     0  2.9G   0% /dev/shm
tmpfs           5.0M  8.0K  5.0M   1% /run/lock
tmpfs           1.0M     0  1.0M   0% /run/credentials/systemd-journald.service
tmpfs           2.9G  4.0K  2.9G   1% /tmp
tmpfs           593M   92K  593M   1% /run/user/1000
tmpfs           593M   68K  593M   1% /run/user/1001
/dev/sda1       974M  284K  937M   1% /mnt/disk1
```

---

### 1.2. Часть 2. Получение информации и изменение параметров файловой системы

Определено устройство корневой ФС и получены параметры суперблока (`tune2fs -l`):

```text
$ findmnt -no SOURCE /
/dev/sdb1

$ sudo tune2fs -l /dev/sdb1
tune2fs 1.47.2 (1-Jan-2025)
Filesystem volume name:   <none>
Last mounted on:          /
Filesystem UUID:          c8a937e2-877d-4042-8600-e0a3bcc53f2e
Filesystem magic number:  0xEF53
Filesystem revision #:    1 (dynamic)
Filesystem features:      has_journal ext_attr resize_inode dir_index orphan_file filetype needs_recovery extent 64bit flex_bg metadata_csum_seed sparse_super large_file huge_file dir_nlink extra_isize metadata_csum orphan_present
Filesystem flags:         signed_directory_hash 
Default mount options:    user_xattr acl
Filesystem state:         clean
Errors behavior:          Continue
Filesystem OS type:       Linux
Inode count:              1240320
Block count:              4960256
Reserved block count:     248012
Overhead clusters:        121900
Free blocks:              3035021
Free inodes:              1023393
First block:              0
Block size:               4096
...
Last mount time:          Tue Dec  8 18:48:36 2026
Last write time:          Tue Dec  8 18:48:33 2026
Mount count:              18
Maximum mount count:      -1
```

Девять требуемых параметров корневой ФС `/dev/sdb1`:

| Параметр | Значение |
| --- | --- |
| Магическое число ФС (`Filesystem magic number`) | `0xEF53` |
| Состояние ФС (`Filesystem state`) | `clean` |
| Число inode (`Inode count`) | `1240320` |
| Число блоков (`Block count`) | `4960256` (размер блока `4096` байт = 8 секторов по `512` байт) |
| Блоков зарезервировано для root (`Reserved block count`) | `248012` (5 %) |
| Свободных блоков (`Free blocks`) | `3035021` |
| Свободных inode (`Free inodes`) | `1023393` |
| Время последней записи (`Last write time`) | `Tue Dec  8 18:48:33 2026` |
| Монтирований с последней проверки (`Mount count`) | `18` |

Информация об inode и свободном месте для корневого раздела (`df -i /`, `df -h /`):

```text
$ df -i /
Filesystem      Inodes  IUsed   IFree IUse% Mounted on
/dev/sdb1      1240320 216955 1023365   18% /

$ df -h /
Filesystem      Size  Used Avail Use% Mounted on
/dev/sdb1        19G  7.0G   11G  40% /
```

Изменение доли зарезервированных блоков для `/dev/sda1` (`/mnt/disk1`) до 1 % (`tune2fs -m 1 /dev/sda1`):

```text
# До изменения:
$ sudo tune2fs -l /dev/sda1 | grep -iE "Block count|Reserved block count|Free blocks|Block size"
Block count:              262144
Reserved block count:     5242
Free blocks:              249124
Block size:               4096

$ sudo tune2fs -m 1 /dev/sda1
tune2fs 1.47.2 (1-Jan-2025)
Setting reserved blocks percentage to 1% (2621 blocks)

# После изменения:
$ sudo tune2fs -l /dev/sda1 | grep -iE "Block count|Reserved block count|Free blocks|Block size"
Block count:              262144
Reserved block count:     2621
Free blocks:              249124
Block size:               4096

$ df -h /mnt/disk1
Filesystem      Size  Used Avail Use% Mounted on
/dev/sda1       974M  284K  947M   1% /mnt/disk1
```

Доступное для обычных пользователей место выросло с `937M` до `947M` за счёт уменьшения резерва с `5242` до `2621` блока.

---

### 1.3. Часть 3. Изменение размера раздела и файловой системы

Раздел `/dev/sda1` размонтирован (`sudo umount /mnt/disk1`), зафиксирован размер раздела и ФС до изменения:

```text
$ df -h /mnt/disk1
Filesystem      Size  Used Avail Use% Mounted on
/dev/sda1       974M  284K  947M   1% /mnt/disk1

$ sudo fdisk -l /dev/sda
Disk /dev/sda: 2 GiB, 2147483648 bytes, 4194304 sectors
...
Device     Start     End Sectors Size Type
/dev/sda1   2048 2099199 2097152   1G Linux filesystem
```

В `fdisk /dev/sda` раздел 1 удалён (`d`) и создан заново (`n`) с тем же начальным сектором `2048` до конца диска (`4192255`), на вопрос об удалении сигнатуры `ext4` дан ответ `N`:

```text
$ sudo fdisk -l /dev/sda
Disk /dev/sda: 2 GiB, 2147483648 bytes, 4194304 sectors
Disk model: VBOX HARDDISK   
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: E9AC5ADA-F002-4664-AB1C-508A54AD9FA8

Device     Start     End Sectors Size Type
/dev/sda1   2048 4192255 4190208   2G Linux filesystem
```

Проверка целостности ФС (`e2fsck -f`), расширение ФС на весь раздел (`resize2fs`) и обратное монтирование:

```text
$ sudo e2fsck -f -p /dev/sda1
/dev/sda1: 13/65536 files (0.0% non-contiguous), 13020/262144 blocks

$ sudo resize2fs /dev/sda1
resize2fs 1.47.2 (1-Jan-2025)
Resizing the filesystem on /dev/sda1 to 523776 (4k) blocks.
The filesystem on /dev/sda1 is now 523776 (4k) blocks long.

$ sudo mount /dev/sda1 /mnt/disk1
$ diff -s /etc/hosts /mnt/disk1/hosts
Files /etc/hosts and /mnt/disk1/hosts are identical

$ df -h /mnt/disk1
Filesystem      Size  Used Avail Use% Mounted on
/dev/sda1       2.0G  284K  1.9G   1% /mnt/disk1
```

Файл `hosts` сохранился полностью, объём ФС вырос с `974M` до `2.0G` (`523776` блоков по 4 КБ).

---

### 1.4. Часть 4. Логические тома LVM

Установлен пакет `lvm2` (`2.03.31-2`). В свойствах ВМ добавлены 7 динамических дисков по 2 ГБ (`d1.vdi`–`d7.vdi`). После загрузки определено соответствие дисков по `/dev/disk/by-path/` (системный диск — `/dev/sda`, диск из Частей 1–3 — `/dev/sdb`, новые диски `d1`–`d7` — `/dev/sdc`..`/dev/sdi`).

На дисках `/dev/sdc`..`/dev/sdi` созданы таблицы GPT и разделы на 100 % объёма с типом `Linux LVM`, разделы инициализированы как PV:

```text
$ sudo pvcreate /dev/sdc1 /dev/sdd1 /dev/sde1 /dev/sdf1 /dev/sdg1 /dev/sdh1 /dev/sdi1
  Physical volume "/dev/sdc1" successfully created.
  ...
  Physical volume "/dev/sdi1" successfully created.

$ sudo pvs
  PV         VG Fmt  Attr PSize  PFree 
  /dev/sdc1     lvm2 ---  <2.00g <2.00g
  /dev/sdd1     lvm2 ---  <2.00g <2.00g
  /dev/sde1     lvm2 ---  <2.00g <2.00g
  /dev/sdf1     lvm2 ---  <2.00g <2.00g
  /dev/sdg1     lvm2 ---  <2.00g <2.00g
  /dev/sdh1     lvm2 ---  <2.00g <2.00g
  /dev/sdi1     lvm2 ---  <2.00g <2.00g
```

Создание трёх VG и LV, форматирование в `ext4` и монтирование:

```bash
# Группа gr01 (линейный том 3 ГБ -> /mnt/vol1)
sudo vgcreate gr01 /dev/sdc1 /dev/sdd1
sudo lvcreate -L 3G -n lv_linear gr01
sudo mkfs.ext4 /dev/gr01/lv_linear
sudo mkdir -p /mnt/vol1 && sudo mount /dev/gr01/lv_linear /mnt/vol1

# Группа gr02 (чередующийся том на всё место, 2 полосы по 64 КБ -> /mnt/vol2)
sudo vgcreate gr02 /dev/sde1 /dev/sdf1
sudo lvcreate -l 100%FREE -i 2 -I 64 -n lv_stripe gr02
sudo mkfs.ext4 /dev/gr02/lv_stripe
sudo mkdir -p /mnt/vol2 && sudo mount /dev/gr02/lv_stripe /mnt/vol2

# Группа gr03 (зеркальный том raid1 1 ГБ -> /mnt/vol3)
sudo vgcreate gr03 /dev/sdg1 /dev/sdh1
sudo lvcreate -L 1G --type raid1 -m 1 -n lv_mirror gr03
sudo mkfs.ext4 /dev/gr03/lv_mirror
sudo mkdir -p /mnt/vol3 && sudo mount /dev/gr03/lv_mirror /mnt/vol3
```

Размер физического экстента в `gr01` (`vgdisplay gr01`): `PE Size 4.00 MiB` (`Total PE 1022`, `Alloc PE 768 / 3.00 GiB`, `Free PE 254 / 1016.00 MiB`).

Вывод `lsblk`, `vgs`, `lvs`, `vgdisplay`, `lvdisplay` и `df -hT` после создания томов и синхронизации зеркала (`Cpy%Sync = 100.00`):

```text
$ lsblk
NAME                        MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda                           8:0    0   20G  0 disk 
├─sda1                        8:1    0 18.9G  0 part /
├─sda2                        8:2    0    1K  0 part 
└─sda5                        8:5    0  1.1G  0 part [SWAP]
sdb                           8:16   0    2G  0 disk 
└─sdb1                        8:17   0    2G  0 part 
sdc                           8:32   0    2G  0 disk 
└─sdc1                        8:33   0    2G  0 part 
  └─gr01-lv_linear          254:0    0    3G  0 lvm  /mnt/vol1
sdd                           8:48   0    2G  0 disk 
└─sdd1                        8:49   0    2G  0 part 
  └─gr01-lv_linear          254:0    0    3G  0 lvm  /mnt/vol1
sde                           8:64   0    2G  0 disk 
└─sde1                        8:65   0    2G  0 part 
  └─gr02-lv_stripe          254:1    0    4G  0 lvm  /mnt/vol2
sdf                           8:80   0    2G  0 disk 
└─sdf1                        8:81   0    2G  0 part 
  └─gr02-lv_stripe          254:1    0    4G  0 lvm  /mnt/vol2
sdg                           8:96   0    2G  0 disk 
└─sdg1                        8:97   0    2G  0 part 
  ├─gr03-lv_mirror_rmeta_0  254:2    0    4M  0 lvm  
  │ └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
  └─gr03-lv_mirror_rimage_0 254:3    0    1G  0 lvm  
    └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
sdh                           8:112  0    2G  0 disk 
└─sdh1                        8:113  0    2G  0 part 
  ├─gr03-lv_mirror_rmeta_1  254:4    0    4M  0 lvm  
  │ └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
  └─gr03-lv_mirror_rimage_1 254:5    0    1G  0 lvm  
    └─gr03-lv_mirror        254:6    0    1G  0 lvm  /mnt/vol3
sdi                           8:128  0    2G  0 disk 
└─sdi1                        8:129  0    2G  0 part 
sr0                          11:0    1 50.6M  1 rom  

$ sudo vgs
  VG   #PV #LV #SN Attr   VSize VFree   
  gr01   2   1   0 wz--n- 3.99g 1016.00m
  gr02   2   1   0 wz--n- 3.99g       0 
  gr03   2   1   0 wz--n- 3.99g    1.98g

$ sudo lvs -a -o name,vg_name,attr,size,segtype,stripes,stripesize,copy_percent,devices
  LV                   VG   Attr       LSize Type    #Str Stripe Cpy%Sync Devices                                    
  lv_linear            gr01 -wi-ao---- 3.00g linear     1     0           /dev/sdc1(0)                               
  lv_linear            gr01 -wi-ao---- 3.00g linear     1     0           /dev/sdd1(0)                               
  lv_stripe            gr02 -wi-ao---- 3.99g striped    2 64.00k          /dev/sde1(0),/dev/sdf1(0)                  
  lv_mirror            gr03 rwi-aor--- 1.00g raid1      2     0  100.00   lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
  [lv_mirror_rimage_0] gr03 iwi-aor--- 1.00g linear     1     0           /dev/sdg1(1)                               
  [lv_mirror_rimage_1] gr03 iwi-aor--- 1.00g linear     1     0           /dev/sdh1(1)                               
  [lv_mirror_rmeta_0]  gr03 ewi-aor--- 4.00m linear     1     0           /dev/sdg1(0)                               
  [lv_mirror_rmeta_1]  gr03 ewi-aor--- 4.00m linear     1     0           /dev/sdh1(0)                               

$ df -hT
Filesystem                 Type      Size  Used Avail Use% Mounted on
...
/dev/sda1                  ext4       19G  7.0G   11G  40% /
/dev/mapper/gr01-lv_linear ext4      2.9G  792K  2.8G   1% /mnt/vol1
/dev/mapper/gr02-lv_stripe ext4      3.9G  1.1M  3.7G   1% /mnt/vol2
/dev/mapper/gr03-lv_mirror ext4      974M  280K  906M   1% /mnt/vol3
```

Сводные фрагменты `vgdisplay` и `lvdisplay`:

```text
  --- Volume group ---
  VG Name               gr01
  VG Size               3.99 GiB
  PE Size               4.00 MiB
  Total PE              1022
  Alloc PE / Size       768 / 3.00 GiB
  Free  PE / Size       254 / 1016.00 MiB

  --- Volume group ---
  VG Name               gr02
  VG Size               3.99 GiB
  PE Size               4.00 MiB
  Total PE              1022
  Alloc PE / Size       1022 / 3.99 GiB
  Free  PE / Size       0 / 0

  --- Volume group ---
  VG Name               gr03
  VG Size               3.99 GiB
  PE Size               4.00 MiB
  Total PE              1022
  Alloc PE / Size       514 / <2.01 GiB
  Free  PE / Size       508 / 1.98 GiB

  --- Logical volume ---
  LV Path                /dev/gr01/lv_linear
  LV Size                3.00 GiB
  Current LE             768
  Segments               2

  --- Logical volume ---
  LV Path                /dev/gr02/lv_stripe
  LV Size                3.99 GiB
  Current LE             1022
  Segments               1

  --- Logical volume ---
  LV Path                /dev/gr03/lv_mirror
  LV Size                1.00 GiB
  Current LE             256
  Mirrored volumes       2
```

Расширение `gr01` и `lv_linear` на 1 ГБ на лету без размонтирования (`d7` = `/dev/sdi1`):

```text
# До расширения:
$ sudo lvs gr01
  LV        VG   Attr       LSize Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
  lv_linear gr01 -wi-ao---- 3.00g                                                    
$ df -h /mnt/vol1
Filesystem                  Size  Used Avail Use% Mounted on
/dev/mapper/gr01-lv_linear  2.9G  792K  2.8G   1% /mnt/vol1

# Расширение VG и LV вместе с ФС:
$ sudo vgextend gr01 /dev/sdi1
  Volume group "gr01" successfully extended
$ sudo lvextend -r -L +1G /dev/gr01/lv_linear
  Size of logical volume gr01/lv_linear changed from 3.00 GiB (768 extents) to 4.00 GiB (1024 extents).
  Extending file system ext4 to 4.00 GiB (4294967296 bytes) on gr01/lv_linear...
  The filesystem on /dev/gr01/lv_linear is now 1048576 (4k) blocks long.
  Extended file system ext4 on gr01/lv_linear.

# После расширения:
$ lsblk /dev/sdc /dev/sdd /dev/sdi
NAME               MAJ:MIN RM SIZE RO TYPE MOUNTPOINTS
sdc                  8:32   0   2G  0 disk 
└─sdc1               8:33   0   2G  0 part 
  └─gr01-lv_linear 254:0    0   4G  0 lvm  /mnt/vol1
sdd                  8:48   0   2G  0 disk 
└─sdd1               8:49   0   2G  0 part 
  └─gr01-lv_linear 254:0    0   4G  0 lvm  /mnt/vol1
sdi                  8:128  0   2G  0 disk 
└─sdi1               8:129  0   2G  0 part 
  └─gr01-lv_linear 254:0    0   4G  0 lvm  /mnt/vol1

$ sudo vgs gr01
  VG   #PV #LV #SN Attr   VSize  VFree 
  gr01   3   1   0 wz--n- <5.99g <1.99g

$ sudo lvs -a -o name,vg_name,size,segtype,devices gr01
  LV        VG   LSize Type   Devices     
  lv_linear gr01 4.00g linear /dev/sdc1(0)
  lv_linear gr01 4.00g linear /dev/sdd1(0)
  lv_linear gr01 4.00g linear /dev/sdi1(0)

$ df -h /mnt/vol1
Filesystem                  Size  Used Avail Use% Mounted on
/dev/mapper/gr01-lv_linear  3.9G  796K  3.7G   1% /mnt/vol1
```

В группе `gr01` осталось `<1.99g` свободного места (для снапшота в Части 6). В файл `/mnt/vol1/live.txt` записаны тестовые строки.

---

### 1.5. Часть 5. Автоматическое монтирование

Сделана резервная копия `/etc/fstab.orig`. В `/etc/fstab` добавлены записи для `lv_linear`, `lv_stripe` и `lv_mirror` по путям `/dev/mapper/...` с опцией `nofail`:

```text
# /etc/fstab
UUID=c8a937e2-877d-4042-8600-e0a3bcc53f2e /               ext4    errors=remount-ro 0       1
UUID=a9b8f478-886c-4869-a2e1-5febdf3d01fa none            swap    sw              0       0
/dev/sr0        /media/cdrom0   udf,iso9660 user,noauto     0       0
/dev/mapper/gr01-lv_linear /mnt/vol1 ext4 defaults,nofail 0 2
/dev/mapper/gr02-lv_stripe /mnt/vol2 ext4 defaults,nofail 0 2
/dev/mapper/gr03-lv_mirror /mnt/vol3 ext4 defaults,nofail 0 2
```

Проверка без перезагрузки (`umount`, `systemctl daemon-reload`, `mount -a`, `findmnt --verify`):

```text
$ sudo umount /mnt/vol1 /mnt/vol2 /mnt/vol3
$ sudo systemctl daemon-reload
$ sudo mount -a
$ sudo findmnt --verify
/media/cdrom0
   [W] udf,iso9660 does not match with on-disk iso9660
0 parse errors, 0 errors, 1 warning
```

*(Единственное предупреждение относится к штатной записи `/media/cdrom0` для оптического привода; для всех трёх LVM-записей ошибок и предупреждений нет.)*

После перезагрузки ВМ проверено состояние монтирования (`findmnt -t ext4`, `df -h`): тома `lv_linear` и `lv_stripe` смонтировались автоматически; для группы `gr03` при старте произошла задержка загрузки модуля `raid6_pq` на этапе `initramfs` (из-за работы под VirtualBox NEM), поэтому её активация выполнена вручную (`vgchange -ay gr03 && mount -a`), после чего все три тома смонтированы:

```text
$ findmnt -t ext4
TARGET      SOURCE                     FSTYPE OPTIONS
/           /dev/sda1                  ext4   rw,relatime,errors=remount-ro
├─/mnt/vol1 /dev/mapper/gr01-lv_linear ext4   rw,relatime
├─/mnt/vol2 /dev/mapper/gr02-lv_stripe ext4   rw,relatime,stripe=32
└─/mnt/vol3 /dev/mapper/gr03-lv_mirror ext4   rw,relatime

$ df -h /mnt/vol1 /mnt/vol2 /mnt/vol3
Filesystem                  Size  Used Avail Use% Mounted on
/dev/mapper/gr01-lv_linear  3.9G  796K  3.7G   1% /mnt/vol1
/dev/mapper/gr02-lv_stripe  3.9G  1.1M  3.7G   1% /mnt/vol2
/dev/mapper/gr03-lv_mirror  974M  280K  906M   1% /mnt/vol3
```

---

### 1.6. Часть 6. Отказоустойчивость и снапшоты

#### Сценарий А. Авария диска в зеркале

1. На зеркальном томе `/mnt/vol3` создан файл `/mnt/vol3/mirror_test.txt` (`Important mirror test file\nLine 2: raid1 fault tolerance check`).
2. Создан снимок ВМ `Before_Disk_Failure`, ВМ выключена, из контроллера SATA отключён диск `d6.vdi` и подключён новый диск `d8.vdi` (2 ГБ, динамический).
3. ВМ запущена — система успешно загрузилась благодаря `nofail`, том `/mnt/vol3` не смонтирован:

```text
$ findmnt -t ext4
TARGET      SOURCE                     FSTYPE OPTIONS
/           /dev/sdb1                  ext4   rw,relatime,errors=remount-ro
├─/mnt/vol1 /dev/mapper/gr01-lv_linear ext4   rw,relatime
└─/mnt/vol2 /dev/mapper/gr02-lv_stripe ext4   rw,relatime,stripe=32
```

4. Диагностика по журналам и утилитам LVM (`journalctl -b`, `dmesg`, `pvs`, `vgs`, `lvs`):

```text
$ sudo journalctl -b | grep -i gr03
Dec 08 19:56:39 db systemd[1]: Expecting device dev-mapper-gr03\x2dlv_mirror.device - /dev/mapper/gr03-lv_mirror...
Dec 08 19:56:39 db lvm[354]:   WARNING: VG gr03 is missing PV hSC9iG-qj95-CCUq-iXYi-NV0l-HGNY-UdcJFo (last written to /dev/sdh1).
Dec 08 19:56:41 db lvm[499]: PV /dev/sdh1 online, VG gr03 incomplete (need 1).

$ sudo dmesg | grep -i ata10
[    5.540167] ata10: SATA max UDMA/133 abar m8192@0xf0806000 port 0xf0806480 irq 21 lpm-pol 0
[    8.845738] ata10: SATA link down (SStatus 0 SControl 300)

$ sudo pvs
  PV         VG   Fmt  Attr PSize  PFree   
  ...
  /dev/sdh1  gr03 lvm2 a--  <2.00g 1016.00m
  [unknown]  gr03 lvm2 a-m  <2.00g 1016.00m

$ sudo vgs gr03
  VG   #PV #LV #SN Attr   VSize VFree
  gr03   2   1   0 wz-pn- 3.99g 1.98g

$ sudo lvs -a -o+devices gr03
  LV                   VG   Attr       LSize Devices                                    
  lv_mirror            gr03 rwi---r-p- 1.00g lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
  [lv_mirror_rimage_0] gr03 Iwi---r--- 1.00g /dev/sdh1(1)                               
  [lv_mirror_rimage_1] gr03 Iwi---r-p- 1.00g [unknown](1)                               
  [lv_mirror_rmeta_0]  gr03 ewi---r--- 4.00m /dev/sdh1(0)                               
  [lv_mirror_rmeta_1]  gr03 ewi---r-p- 4.00m [unknown](0)                               
```

5. Активация тома в аварийном режиме, проверка сохранности данных, разметка и подключение `d8` (`/dev/sdg`), восстановление зеркала и удаление отсутствующего PV:

```bash
sudo vgchange -ay --activationmode degraded gr03
sudo mount /dev/gr03/lv_mirror /mnt/vol3
cat /mnt/vol3/mirror_test.txt

# Разметка нового диска d8 (/dev/sdg): GPT, раздел 100 % объёма, тип Linux LVM
sudo fdisk /dev/sdg
sudo pvcreate /dev/sdg1
sudo vgextend gr03 /dev/sdg1
sudo lvconvert --repair gr03/lv_mirror
sudo vgreduce --removemissing gr03
```

Итоговое состояние после синхронизации (`100.00%`):

```text
$ sudo lvs -a -o name,vg_name,attr,size,copy_percent,devices gr03
  LV                   VG   Attr       LSize Cpy%Sync Devices                                    
  lv_mirror            gr03 rwi-aor--- 1.00g 100.00   lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
  [lv_mirror_rimage_0] gr03 iwi-aor--- 1.00g          /dev/sdh1(1)                               
  [lv_mirror_rimage_1] gr03 iwi-aor--- 1.00g          /dev/sdg1(1)                               
  [lv_mirror_rmeta_0]  gr03 ewi-aor--- 4.00m          /dev/sdh1(0)                               
  [lv_mirror_rmeta_1]  gr03 ewi-aor--- 4.00m          /dev/sdg1(0)                               

$ cat /mnt/vol3/mirror_test.txt
Important mirror test file
Line 2: raid1 fault tolerance check
```

Отсутствующих PV нет, данные сохранены, зеркало полностью синхронизировано между `d5` (`/dev/sdh1`) и `d8` (`/dev/sdg1`).

#### Сценарий Б. Резервная копия активно изменяемых данных

Последовательность команд и вывод:

```bash
# В отдельной консоли / фоне запущена непрерывная запись в /mnt/vol1/live.txt:
while true; do date >> /mnt/vol1/live.txt; sleep 3; done

# Проверка свободного места в gr01 и создание снапшота 1 ГБ:
sudo vgs gr01
sudo lvcreate -s -n snap1 -L 1G /dev/gr01/lv_linear

# Монтирование снапшота только для чтения:
sudo mkdir -p /mnt/snap
sudo mount -o ro /dev/gr01/snap1 /mnt/snap

# Остановка записи через ~10 секунд, проверка заполнения снапшота и сравнение файлов:
sudo lvs -a -o lv_name,vg_name,lv_attr,lv_size,origin,data_percent gr01
wc -l /mnt/snap/live.txt /mnt/vol1/live.txt
diff -u /mnt/snap/live.txt /mnt/vol1/live.txt

# Размонтирование и удаление снапшота:
sudo umount /mnt/snap
sudo lvremove /dev/gr01/snap1
```

Результаты сравнения файлов и состояния снапшота:

```text
$ sudo lvs -a -o lv_name,vg_name,lv_attr,lv_size,origin,data_percent gr01
  LV        VG   Attr       LSize Origin    Data% 
  lv_linear gr01 owi-aos--- 4.00g                 
  snap1     gr01 swi-aos--- 1.00g lv_linear 0.01  

$ wc -l /mnt/snap/live.txt /mnt/vol1/live.txt
  6 /mnt/snap/live.txt
 10 /mnt/vol1/live.txt
 16 total

$ diff -u /mnt/snap/live.txt /mnt/vol1/live.txt
--- /mnt/snap/live.txt	2026-12-08 19:59:14.644023616 -0500
+++ /mnt/vol1/live.txt	2026-12-08 19:59:26.850636852 -0500
@@ -4,3 +4,7 @@
 Tue Dec  8 07:59:08 PM EST 2026
 Tue Dec  8 07:59:11 PM EST 2026
 Tue Dec  8 07:59:14 PM EST 2026
+Tue Dec  8 07:59:17 PM EST 2026
+Tue Dec  8 07:59:20 PM EST 2026
+Tue Dec  8 07:59:23 PM EST 2026
+Tue Dec  8 07:59:26 PM EST 2026
```

После удаления снапшота (`lvremove /dev/gr01/snap1`) в `gr01` остался только исходный том `lv_linear` объёмом `4.00g`.

---

### 1.7. Часть 7. Доработка скрипта инвентаризации (`script_passport_v4.sh`)

Файл скрипта: [script_passport_v4.sh](script_passport_v4.sh)

Скрипт создан на базе `script_passport_v3.sh` с сохранением трёхэтапной архитектуры (сбор сырых данных в `PASSPORT/tmp/*.tmp` → формирование отчёта → запись строки в `PASSPORT/log/inventory.log` с `report-format=v4`) и всех функций (`check_privileges`, `check_tool`, `write_section`, `log_run`, `usage`, `die`, `cleanup`). Для разбора `lsblk -P` добавлена функция `parse_lsblk_kv`, все утилиты вызываются с `LC_ALL=C`.

Добавлены пять разделов дисковой подсистемы:

1. **«Диски»:** физические диски (`TYPE="disk"` из `lsblk -dn -e7 -p -P`), объём, размер логического сектора (`blockdev --getss`), число секторов (`blockdev --getsz`), модель.
2. **«Разделы»:** разделы (`TYPE="part"`), родительский диск, размер, тип таблицы разделов (`PTTYPE`) и `PARTUUID` (из `lsblk` с добором через `blkid`); для диска без разделов выводится строка с `—` в столбцах раздела.
3. **«Файловые системы»:** устройство (без дублирования мультидисковых LV и без служебных `_rimage_`/`_rmeta_`), тип ФС, UUID, метка, размер, занятое место и процент использования (из `lsblk -f`, `blkid`, `df -hT`); для несмонтированных ФС и разделов без ФС выводятся прочерки `—`.
4. **«Точки монтирования»:** все смонтированные дисковые ФС (`/dev/...` из `findmnt`) и сверка с `/etc/fstab` с пометкой несмонтированных записей `[НЕ СМОНТИРОВАНО]`.
5. **«LVM»:** таблицы PV (`pvs`), VG (`vgs`) и LV (`lvs -a` с `segtype`, числом/размером полос, `copy_percent` и `devices`); при отсутствии утилит или объектов LVM выводится строка `LVM не используется` без ошибки.

#### Проверка в разных режимах

```text
# 1. Пользователь без прав (u2):
$ ./script_passport_v4.sh
Ошибка: нужны права root или группа sudo.

# 2. Пользователь из группы sudo (obama):
$ ./script_passport_v4.sh
[sudo] password for obama:
Готово: отчёт PASSPORT/inventory.txt

# 3. Запуск от root:
# ./script_passport_v4.sh
Готово: отчёт PASSPORT/inventory.txt

# 4. Справка, ошибка параметра и прерывание по Ctrl+C:
$ ./script_passport_v4.sh -h          # вывод справки, код 0
$ ./script_passport_v4.sh -z          # ошибка и справка, код 2
(при Ctrl+C выводится «Прервано пользователем», код 130, каталог PASSPORT/tmp/ очищается)
```

#### Сгенерированные отчёты и лог

* Полный отчёт для ВМ с LVM: [inventory_lvm.txt](inventory_lvm.txt)
* Отчёт для ВМ без LVM: [inventory_nolvm.txt](inventory_nolvm.txt)
* Лог запусков: [inventory.log](inventory.log)

Фрагмент отчёта для ВМ с LVM (новые разделы):

```text
Отчёт сформирован в режиме: root (для чтения /etc/shadow, sshd -T, chage, blockdev, blkid и LVM нужны root или sudo)
Версия формата отчёта: v4
...
===Диски===
DEVICE       SIZE     SECTOR_B     SECTORS        MODEL
/dev/sda     2G       512          4194304        VBOX HARDDISK
/dev/sdb     20G      512          41943040       VBOX HARDDISK
/dev/sdc     2G       512          4194304        VBOX HARDDISK
/dev/sdd     2G       512          4194304        VBOX HARDDISK
/dev/sde     2G       512          4194304        VBOX HARDDISK
/dev/sdf     2G       512          4194304        VBOX HARDDISK
/dev/sdg     2G       512          4194304        VBOX HARDDISK
/dev/sdh     2G       512          4194304        VBOX HARDDISK
/dev/sdi     2G       512          4194304        VBOX HARDDISK

===Разделы===
PARTITION      DISK         SIZE     PTTYPE   PARTUUID
/dev/sda1      /dev/sda     2G       gpt      833ac0b0-42b3-4860-b7bf-1b097dfcc036
/dev/sdb1      /dev/sdb     18.9G    dos      aa67e7a9-01
/dev/sdb2      /dev/sdb     1K       dos      aa67e7a9-02
/dev/sdb5      /dev/sdb     1.1G     dos      aa67e7a9-05
...
/dev/sdi1      /dev/sdi     2G       gpt      e92a8d13-6624-4364-af5c-75f6e5559c13

===Файловые системы===
DEVICE                       FSTYPE       UUID                                   LABEL            SIZE     USED     USE%   MOUNTPOINT
/dev/sda1                    ext4         106289c5-7301-4704-b93b-ad6bc636df3a   —                2G       —        —      —
/dev/sdb1                    ext4         c8a937e2-877d-4042-8600-e0a3bcc53f2e   —                19G      7.0G     40%    /
/dev/sdb2                    —            —                                      —                —        —        —      —
/dev/sdb5                    swap         a9b8f478-886c-4869-a2e1-5febdf3d01fa   —                1.1G     —        —      [SWAP]
...
/dev/mapper/gr02-lv_stripe   ext4         fbcb4174-5e12-4be7-8d6b-14f3821dc8f7   —                3.9G     1.1M     1%     /mnt/vol2
/dev/mapper/gr01-lv_linear   ext4         7aecd681-a1a2-4c0a-9c5b-233b13a4dcb8   —                3.9G     796K     1%     /mnt/vol1
/dev/mapper/gr03-lv_mirror   ext4         a5a0e99a-ecfc-4fe8-901a-588fa23ec6f3   —                974M     284K     1%     /mnt/vol3
/dev/sr0                     iso9660      2026-08-13-20-53-28-46                 VBox_GAs_7.2.16  50.6M    —        —      —

===Точки монтирования===
SOURCE                       TARGET               FSTYPE     OPTIONS
/dev/sdb1                    /                    ext4       rw,relatime,errors=remount-ro
/dev/mapper/gr01-lv_linear   /mnt/vol1            ext4       rw,relatime
/dev/mapper/gr02-lv_stripe   /mnt/vol2            ext4       rw,relatime,stripe=32
/dev/mapper/gr03-lv_mirror   /mnt/vol3            ext4       rw,relatime

Сверка с /etc/fstab (записи без смонтированной ФС):
  [НЕ СМОНТИРОВАНО] /dev/sr0 -> /media/cdrom0 (udf,iso9660, user,noauto)

===LVM===
--- Физические тома (PV) ---
PV             VG       FMT    ATTR   PSIZE      PFREE
/dev/sdc1      gr02     lvm2   a--    <2.00g     0
/dev/sdd1      gr02     lvm2   a--    <2.00g     0
/dev/sde1      gr01     lvm2   a--    <2.00g     <1.99g
/dev/sdf1      gr01     lvm2   a--    <2.00g     0
/dev/sdg1      gr03     lvm2   a--    <2.00g     1016.00m
/dev/sdh1      gr03     lvm2   a--    <2.00g     1016.00m
/dev/sdi1      gr01     lvm2   a--    <2.00g     0

--- Группы томов (VG) ---
VG         #PV  #LV  #SN  ATTR     VSIZE      VFREE      PE_SIZE
gr01       3    1    0    wz--n-   <5.99g     <1.99g     4.00m
gr02       2    1    0    wz--n-   3.99g      0          4.00m
gr03       2    1    0    wz--n-   3.99g      1.98g      4.00m

--- Логические тома (LV) ---
LV                     VG       ATTR         LSIZE    TYPE     STR  STRSIZE  CPY%     DEVICES
lv_linear              gr01     -wi-ao----   4.00g    linear   1    0        —        /dev/sdf1(0)
lv_linear              gr01     -wi-ao----   4.00g    linear   1    0        —        /dev/sdi1(0)
lv_linear              gr01     -wi-ao----   4.00g    linear   1    0        —        /dev/sde1(0)
lv_stripe              gr02     -wi-ao----   3.99g    striped  2    64.00k   —        /dev/sdd1(0),/dev/sdc1(0)
lv_mirror              gr03     rwi-aor---   1.00g    raid1    2    0        100.00   lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
[lv_mirror_rimage_0]   gr03     iwi-aor---   1.00g    linear   1    0        —        /dev/sdh1(1)
[lv_mirror_rimage_1]   gr03     iwi-aor---   1.00g    linear   1    0        —        /dev/sdg1(1)
[lv_mirror_rmeta_0]    gr03     ewi-aor---   4.00m    linear   1    0        —        /dev/sdh1(0)
[lv_mirror_rmeta_1]    gr03     ewi-aor---   4.00m    linear   1    0        —        /dev/sdg1(0)
```

Фрагмент отчёта для ВМ без LVM ([inventory_nolvm.txt](inventory_nolvm.txt)):

```text
===Диски===
DEVICE       SIZE     SECTOR_B     SECTORS        MODEL
/dev/sda     2G       512          4194304        VBOX HARDDISK
/dev/sdb     20G      512          41943040       VBOX HARDDISK
...
===LVM===
LVM не используется
```

Содержимое `PASSPORT/log/inventory.log` после двух запусков:

```text
Script start at Tue Dec  8 08:03:01 PM EST 2026 report-format=v4 mode=root user=root report=PASSPORT/inventory.txt
Script start at Tue Dec  8 08:03:03 PM EST 2026 report-format=v4 mode=root user=root report=PASSPORT/inventory.txt
```

---

## 2. Ответы на вопросы и задания

### 1. Что такое inode? Какие поля он содержит в ext4?

`inode` (индексный дескриптор) — это структура данных файловой системы, в которой хранятся метаданные файла или каталога и ссылки на его блоки данных. Имя файла в `inode` не хранится: пары «имя файла — номер inode» записаны в самих каталогах.

Основные поля `inode` в `ext4` (размер по умолчанию 256 байт):

* тип файла и права доступа (`mode`, включая SUID/SGID/sticky bit);
* числовые идентификаторы владельца (`UID`) и группы (`GID`);
* размер файла в байтах и число занятых блоков;
* счётчик жёстких ссылок (`links_count`);
* отметки времени: последний доступ (`atime`), изменение содержимого (`mtime`), изменение метаданных (`ctime`) и время создания файла (`crtime`);
* корень дерева экстентов (поле `i_block`), описывающий диапазоны подряд идущих физических блоков;
* флаги файла и ссылка на расширенные атрибуты (`xattr`/ACL), если они вынесены в отдельный блок.

---

### 2. В Части 2 вы определили число блоков. Что такое блок в этом случае и чем он отличается от сектора диска?

Сектор диска — это минимальная адресуемая единица самого блочного устройства; на нашем стенде команда `blockdev --getss /dev/sda` показала размер сектора `512` байт. Блок файловой системы — логическая единица выделения места внутри `ext4`, размер которой по выводу `tune2fs -l` равен `4096` байт (4 КиБ).

Один блок `ext4` (`4096` байт) объединяет 8 секторов диска (`8 × 512 = 4096`). На корневом разделе `/dev/sdb1` определено `4960256` блоков (около 18.9 GiB), а на новом диске `/dev/sda` объёмом 2 GiB всего `4194304` секторов по `512` байт.

---

### 3. Как вы увеличили раздел в Части 3? Какие команды использовали? В чём состояла суть выполненных действий и почему порядок действий важен?

Для увеличения раздела и ФС выполнены следующие шаги:

1. Размонтирование ФС: `sudo umount /mnt/disk1`.
2. Переразметка в `fdisk /dev/sda`: удаление записи о разделе (`d`), создание раздела заново (`n`) с тем же начальным сектором `2048` и конечным сектором до конца диска (`4192255`), отказ от удаления сигнатуры `ext4` (`N`) и запись таблицы (`w`).
3. Проверка ФС: `sudo e2fsck -f /dev/sda1`.
4. Расширение ФС на весь раздел: `sudo resize2fs /dev/sda1`.
5. Обратное монтирование и проверка файла: `sudo mount /dev/sda1 /mnt/disk1`, `df -h`, `diff -s /etc/hosts /mnt/disk1/hosts`.

Таблица GPT хранит только границы раздела (`Start`–`End`), а сами данные и суперблок `ext4` лежат на диске начиная с первого сектора раздела (`2048`). Когда мы удаляем и пересоздаём запись раздела с тем же началом, содержимое диска не стирается — сдвигается только конечная граница.

Порядок действий важен по трём причинам: сначала должен вырасти сам раздел, иначе `resize2fs` некуда будет расширять ФС; начальный сектор обязан совпасть с исходным, иначе суперблок и таблицы `ext4` сместятся и данные будут потеряны; проверка `e2fsck -f` перед `resize2fs` нужна, чтобы не расширять повреждённую файловую систему.

---

### 4. Почему лучше указывать в fstab UUID или имя LVM-тома, а не `/dev/sdX`? Для чего нужна опция `nofail`?

Имена `/dev/sda`, `/dev/sdb`, `/dev/sdc` ядро назначает динамически в порядке обнаружения дисков. На нашем стенде при перезагрузках после подключения и отключения дисков системный диск менялся с `/dev/sdb` на `/dev/sda` и обратно. Если прописать в `/etc/fstab` путь `/dev/sdX`, после смены порядка дисков система смонтирует неверный раздел или не сможет загрузиться.

`UUID` и путь `/dev/mapper/VG-LV` берутся из метаданных самой ФС или LVM и не зависят от того, какую букву диск получил от контроллера.

Опция `nofail` указывает `systemd` не считать отсутствие устройства при старте критической ошибкой. Если диск или том недоступен (как `gr03` после потери диска `d6` в Части 6), система не уходит в аварийный режим и продолжает загрузку.

---

### 5. Чем различаются линейный, чередующийся и зеркальный тома? Для каждого укажите, что произойдёт при отказе одного диска.

| Тип отображения | Как размещаются данные | Объём | Производительность | Отказ одного диска |
| --- | --- | --- | --- | --- |
| Линейный (`linear`) | Экстенты идут подряд: сначала заполняется первый PV, затем следующий | Сумма размеров используемых участков PV | На уровне одного диска | Потеря данных: том не активируется, часть ФС на выпавшем диске утрачена |
| Чередующийся (`striped`, аналог RAID 0) | Данные пишутся по очереди полосами (`-I 64` КБ) на все PV | Сумма размеров (кратно числу полос) | Выше при параллельном вводе-выводе | Полное разрушение тома: без резервной копии данные не восстановить |
| Зеркальный (`raid1`, `-m 1`) | Каждый блок данных и метаданных дублируется на оба диска | Объём одного плеча (накладные расходы ×2) | Запись идёт на оба диска, чтение может распараллеливаться | Данные целы: том переходит в режим `degraded`, его можно активировать и восстановить новым диском |

---

### 6. Предположим, вы хотите расширить том `lv_stripe` из Части 4 ещё одним диском с единственным разделом. Получится ли это? Почему нет и что для этого нужно?

Нет, одним новым диском расширить `lv_stripe` с двумя полосами (`-i 2`) не получится.

Чередующийся том с `-i 2` обязан распределять каждый сегмент одновременно по двум разным физическим томам (по одной полосе на каждом PV). При добавлении в `gr02` только одного нового PV для второй полосы нового сегмента не будет отдельного физического тома. Чтобы расширить такой том, нужно добавить в группу `gr02` сразу два новых диска (число новых PV должно быть кратно числу полос `-i 2`), после чего `lvextend` сможет выделить ещё один чередующийся сегмент.

---

### 7. Почему при расширении тома в Части 4 не потребовалось размонтировать ФС, а при изменении раздела в Части 3 потребовалось (для безопасной работы)?

При расширении LVM (`lvextend -r`) в Части 4 таблица отображения `device-mapper` просто дописывает новые экстенты в конец логического тома без удаления самого блочного устройства и без сдвига его начала, после чего вызывается `resize2fs`, а `ext4` поддерживает увеличение на лету.

В Части 3 таблица разделов в `fdisk` правится через удаление и пересоздание записи раздела. Ядро не позволяет безопасно перечитать изменённую таблицу разделов, пока раздел диска смонтирован и открыт, а при активной записи в ФС возник бы риск рассинхронизации кэша ядра и таблицы разделов.

---

### 8. Вы создали снапшот в 1 ГБ для тома большего объёма, и его хватило. Почему? Что произойдёт, если снапшот заполнится?

Снапшот LVM работает по принципу copy-on-write: в момент создания он не копирует все 4 ГБ тома, а сохраняет в свою область только старые версии тех блоков оригинала, которые были перезаписаны после снятия снимка. Пока в `live.txt` дописывались лишь новые строки, снапшот `snap1` занял только `0.01 %` от 1 ГБ.

Если область изменений снапшота заполнится на 100 %, LVM пометит снапшот как недействительный (`invalid`) и отключит его — читать его больше нельзя, но сам исходный том продолжит работу без потерь.

---

### 9. Отличались ли файлы в снапшоте и в оригинале в Части 6? Почему?

Да, отличались. В снапшоте `/mnt/snap/live.txt` было 6 строк (состояние на `19:59:14` в момент вызова `lvcreate -s`), а в оригинале `/mnt/vol1/live.txt` после работы фонового цикла накопилось 10 строк (прибавились 4 строки за `19:59:17`–`19:59:26`).

Когда цикл дописывал данные в конец `live.txt` на исходном томе, старые версии изменённых блоков и `inode` сохранялись в область `snap1`, поэтому при чтении снапшота файл оставался зафиксированным на момент создания снимка.

---

### 10. Почему зеркало (`raid1`) не заменяет резервное копирование?

Зеркало защищает только от физического выхода из строя одного диска, но все логические изменения синхронно записываются на оба плеча. Случайное удаление файлов (`rm -rf`), ошибка в программе, повреждение или шифрование данных сразу отразятся на обеих копиях. В отличие от зеркала, резервная копия хранит состояние данных на прошлый момент времени на отдельном носителе или удалённом сервере.

---

### 11. Как ваш скрипт определяет, что в системе нет LVM? Как он поведёт себя без прав `root`?

Для проверки LVM скрипт без вывода ошибок проверяет наличие утилит `pvs`, `vgs` и `lvs` через `command -v`. Если утилиты есть, он запускает их с флагом `--noheadings` и смотрит, непустые ли полученные файлы. Если хотя бы одной утилиты нет или все три вывода пусты, в раздел `===LVM===` пишется строка `LVM не используется`, а скрипт завершается с кодом `0`.

Без прав `root` (и без членства в группе `sudo`) функция `check_privileges()` до начала сбора данных выводит сообщение `Ошибка: нужны права root или группа sudo.` в `stderr` и завершает скрипт с кодом `3`, не создавая неполный отчёт.

---

### 12. Для желающих: чем LVM отличается от программного RAID `mdadm`? В каких случаях вы выберете каждый из них?

`mdadm` работает на уровне блочных массивов и отвечает за отказоустойчивость и скорость (`RAID 0, 1, 5, 6, 10`), объединяя диски в устройство `/dev/mdX`. Он не предназначен для нарезки гибкого пула томов и не даёт встроенных снапшотов. LVM, наоборот, решает задачи гибкого управления местом поверх `device-mapper`: позволяет объединять диски в VG, создавать и расширять LV на лету, переносить данные между дисками (`pvmove`) и делать снапшоты.

Хотя LVM умеет создавать `raid1`/`raid5`, на практике для отказоустойчивого массива (особенно под загрузку ОС с `RAID 1` или массивов `RAID 5/6/10`) обычно выбирают `mdadm`, когда нужно простое и удобное управление местом и снапшотами на одном или нескольких дисках — выбирают LVM, а на серверах часто комбинируют оба слоя: собирают массив в `mdadm`, а поверх `/dev/md0` разворачивают PV, VG и LV.
