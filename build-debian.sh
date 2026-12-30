#!/usr/bin/env bash
# Debian 13 (trixie, armhf) + OpenRC + Xorg + XFCE4 + Chicago95 для Kindle Fire 1.
# Запуск на Debian/Ubuntu x86_64 (или WSL2):  sudo ./build-debian.sh
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-/var/tmp/otter-debian}
ROOT=$WORK/root
MIRROR=${MIRROR:-http://deb.debian.org/debian}
OUT=$HERE/rootfs-otter.tar.gz

[ "$(id -u)" = 0 ] || { echo "Запустите через sudo"; exit 1; }
apt-get update
apt-get install -y debootstrap qemu-user-static binfmt-support debian-archive-keyring
grep -qs enabled /proc/sys/fs/binfmt_misc/qemu-arm || update-binfmts --enable qemu-arm
grep -qs enabled /proc/sys/fs/binfmt_misc/qemu-arm || { echo "binfmt для ARM не включился"; exit 1; }
[ -f "$HERE/modules.tar.gz" ] || { echo "Нет modules.tar.gz"; exit 1; }
[ ! -e "$ROOT" ] || { echo "Удалите $ROOT (убедитесь, что там ничего не смонтировано)"; exit 1; }
mkdir -p "$ROOT"

cleanup() {
    for m in dev/pts dev proc sys; do
        if mountpoint -q "$ROOT/$m"; then umount -l "$ROOT/$m"; fi
    done
}
trap cleanup EXIT

echo ">> debootstrap (долго)"
debootstrap --arch=armhf --variant=minbase \
    --keyring=/usr/share/keyrings/debian-archive-keyring.gpg \
    --include=ca-certificates trixie "$ROOT" "$MIRROR"

mount -t proc proc "$ROOT/proc"
mount -t sysfs -o ro sys "$ROOT/sys"
mount --bind /dev "$ROOT/dev"
mount --bind /dev/pts "$ROOT/dev/pts"
cp -L /etc/resolv.conf "$ROOT/etc/resolv.conf"
cat > "$ROOT/etc/apt/sources.list" <<EOF
deb $MIRROR trixie main non-free-firmware
deb $MIRROR trixie-updates main non-free-firmware
deb http://security.debian.org/debian-security trixie-security main non-free-firmware
EOF
tar -xzf "$HERE/modules.tar.gz" -C "$ROOT/usr"
cp "$HERE/chroot-debian.sh" "$ROOT/root/setup.sh"
chroot "$ROOT" /usr/bin/env -i HOME=/root TERM="${TERM:-linux}" \
    OTTER_PASSWORD="${OTTER_PASSWORD:-}" \
    PATH=/usr/sbin:/usr/bin:/sbin:/bin /bin/bash /root/setup.sh
rm "$ROOT/root/setup.sh"
cleanup
trap - EXIT

echo ">> Упаковка"
tar --numeric-owner -C "$ROOT" -czf "$OUT" .
du -sh "$ROOT" "$OUT"
echo "Готово: $OUT"
