# Debian 13 + OpenRC + XFCE4 + Chicago95 на Kindle Fire 1 (otter)

**Статус:** ядро скомпилировано, скрипты проверены только на синтаксис. Rootfs не собирался, на устройстве ничего не запускалось.

## Что заработает
По данным kc1-linux (для mainline с патчами): экран, подсветка, тачскрин, Wi-Fi, батарея, USB OTG.
**Не работают:** звук и 3D-ускорение. Сон не проверялся. Памяти 512 МБ: XFCE должен запуститься, но браузер будет мучением.

## 1. Сборка в GitHub Actions
1. Settings → Secrets and variables → Actions → секрет `OTTER_PASSWORD` (пароль пользователя `kindle`).
2. Actions → build-rootfs → Run workflow.
3. После успешной сборки скачайте артефакт `otter-debian` (внутри `rootfs-otter.tar.gz` и `boot.img`). Хранится 7 дней.

Локально на Debian/Ubuntu: `sudo ./build-debian.sh`.

Пользователь: `kindle`, пароль тот, что задан в `OTTER_PASSWORD` при сборке. Если образ собран не вами, после первого входа сразу смените пароль командой `passwd`.

## 2. Что нужно на планшете
Уже установленные кастомный загрузчик (FFF / u-boot от Hashcode) и TWRP. На стоковом загрузчике не получится.
Держите батарею заряженной и сделайте в TWRP бэкап.

## 3. Rootfs в раздел media
**Раздел media (внутренняя память с вашими файлами) будет стёрт.**
Загрузитесь в TWRP:

    adb shell parted /dev/block/mmcblk0 print

Проверьте, что раздел 12 называется `media` и его размер около 5 ГБ. Если разметка другая, остановитесь: ядро ищет раздел по имени `media`.

    adb shell umount /sdcard
    adb shell mke2fs -t ext4 /dev/block/mmcblk0p12
    adb shell mkdir -p /linux
    adb shell mount -t ext4 /dev/block/mmcblk0p12 /linux
    adb push rootfs-otter.tar.gz /linux/
    adb shell "cd /linux && tar -xzpf rootfs-otter.tar.gz && rm rootfs-otter.tar.gz && sync"
    adb shell umount /linux

Если TWRP после этого ругается на /sdcard, это ожидаемо.

## 4. Пробная загрузка без прошивки
Переведите планшет в fastboot (через меню загрузчика) и выполните:

    fastboot boot boot.img

`boot` только загружает ядро в память, раздел boot не меняется. Android при этом может пострадать от потери раздела media.
Прошивать насовсем (`fastboot flash boot boot.img`) стоит только после удачной пробы и с бэкапом boot: это заменит загрузку Android.

## Если не грузится
- Чёрный экран или `fastboot boot` не принят: версия загрузчика может не поддерживать такой образ.
- `Waiting for root device`: имя раздела не `media`.
- Текст есть, рабочего стола нет: войдите с USB-клавиатурой (OTG), посмотрите `rc-status` и `/var/log/Xorg.0.log`.
- Выключение: через меню XFCE или `sudo poweroff`.
