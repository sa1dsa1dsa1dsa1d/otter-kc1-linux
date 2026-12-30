#!/bin/bash
# Выполняется внутри armhf chroot (вызывается из build-debian.sh)
set -euo pipefail
USERNAME=kindle
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8

# не запускать службы во время сборки и не пускать systemd в роли init
printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d
chmod 755 /usr/sbin/policy-rc.d
cat > /etc/apt/preferences.d/no-systemd <<'EOF'
Package: systemd systemd-sysv
Pin: release *
Pin-Priority: -1
EOF

apt-get update
apt-get -y full-upgrade
apt-get install -y sysvinit-core openrc udev elogind libpam-elogind dbus dbus-x11 kmod
apt-get install -y xserver-xorg xserver-xorg-input-libinput xinit x11-xserver-utils \
    xfce4 xfce4-terminal mousepad lightdm lightdm-gtk-greeter \
    network-manager network-manager-gnome wpasupplicant wireless-regdb firmware-ti-connectivity \
    sudo locales git fonts-dejavu onboard e2fsprogs procps

echo ">> службы"
svc() { cat > "/etc/init.d/$1"; chmod 755 "/etc/init.d/$1"; }

svc zram-swap <<'EOF'
#!/usr/bin/openrc-run
description="сжатый swap в памяти"
depend() { need localmount; after modules; }
start() {
    ebegin "Enabling zram swap"
    modprobe zram &&
    echo 384M > /sys/block/zram0/disksize &&
    mkswap /dev/zram0 >/dev/null &&
    swapon -p 100 /dev/zram0
    eend $?
}
stop() { swapoff /dev/zram0; }
EOF

rc-update add zram-swap boot
echo /usr/sbin/lightdm > /etc/X11/default-display-manager
for s in dbus elogind network-manager lightdm; do
    [ -x /etc/init.d/$s ] || { echo "!! нет init-скрипта $s"; exit 1; }
    rc-update show default | grep -qw "$s" || rc-update add "$s" default
done

echo ">> система"
echo otter > /etc/hostname
echo '127.0.1.1 otter' >> /etc/hosts
echo 'PARTLABEL=media / ext4 rw,noatime 0 1' > /etc/fstab
sed -i 's/^# *\(en_US.UTF-8 UTF-8\|ru_RU.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen
echo 'LANG=ru_RU.UTF-8' > /etc/default/locale
ln -sf /usr/share/zoneinfo/Europe/Moscow /etc/localtime

echo ">> Chicago95"
git clone --depth 1 https://github.com/grassmunk/Chicago95 /tmp/c95
cp -r /tmp/c95/Theme/Chicago95 /usr/share/themes/
cp -r /tmp/c95/Icons/* /tmp/c95/Cursors/* /usr/share/icons/
mkdir -p /usr/share/fonts/chicago95
cp -r /tmp/c95/Fonts/vga_font/. /usr/share/fonts/chicago95/
rm -rf /tmp/c95
fc-cache -f

X=/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml
mkdir -p $X /etc/skel/.config/autostart
cat > $X/xsettings.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Chicago95"/>
    <property name="IconThemeName" type="string" value="Chicago95"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="CursorThemeName" type="string" value="Chicago95_Standard_Cursors"/>
    <property name="FontName" type="string" value="Sans 9"/>
  </property>
</channel>
EOF
cat > $X/xfwm4.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="Chicago95"/>
    <property name="title_alignment" type="string" value="left"/>
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
EOF
# одна панель снизу, как в Windows 95 (экран всего 600 px в высоту)
cat > $X/xfce4-panel.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=8;x=0;y=0"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="length" type="uint" value="100"/>
      <property name="size" type="uint" value="36"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="applicationsmenu">
      <property name="button-title" type="string" value="Пуск"/>
    </property>
    <property name="plugin-2" type="string" value="tasklist"/>
    <property name="plugin-3" type="string" value="systray"/>
    <property name="plugin-4" type="string" value="clock"/>
  </property>
</channel>
EOF
# бирюзовый фон: имя выхода узнаём при первом входе
cat > /usr/local/bin/otter-wallpaper <<'EOF'
#!/bin/sh
for m in $(xrandr | awk '/ connected/{print $1}'); do
    p=/backdrop/screen0/monitor$m/workspace0
    xfconf-query -c xfce4-desktop -p $p/image-style -n -t int -s 0
    xfconf-query -c xfce4-desktop -p $p/color-style -n -t int -s 0
    xfconf-query -c xfce4-desktop -p $p/rgba1 -n -t double -t double -t double -t double \
        -s 0 -s 0.502 -s 0.502 -s 1
done
EOF
chmod 755 /usr/local/bin/otter-wallpaper
cat > /etc/skel/.config/autostart/otter-wallpaper.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Teal background
Exec=/usr/local/bin/otter-wallpaper
EOF
if [ -f /usr/share/applications/onboard.desktop ]; then
    cp /usr/share/applications/onboard.desktop /etc/skel/.config/autostart/ || true
fi

echo ">> пользователь"
groupadd -rf netdev
useradd -m -s /bin/bash -G sudo,video,input,netdev "$USERNAME"
if [ -n "${OTTER_PASSWORD:-}" ]; then
    echo "$USERNAME:$OTTER_PASSWORD" | chpasswd
else
    [ -t 0 ] || { echo "Задайте OTTER_PASSWORD"; exit 1; }
    echo "Придумайте пароль для $USERNAME:"
    until passwd "$USERNAME"; do :; done
fi
passwd -l root

mkdir -p /etc/lightdm/lightdm.conf.d
cat > /etc/lightdm/lightdm.conf.d/50-otter.conf <<EOF
[Seat:*]
autologin-user=$USERNAME
autologin-session=xfce
EOF
mkdir -p /etc/X11/xorg.conf.d
cat > /etc/X11/xorg.conf.d/10-otter.conf <<'EOF'
Section "OutputClass"
    Identifier "LCD"
    MatchDriver "omapdrm"
    Driver "modesetting"
    Option "AccelMethod" "none"
EndSection
EOF
for d in /usr/lib/modules/*-amazon-otter*; do depmod -a "${d##*/}"; done
rm /usr/sbin/policy-rc.d
apt-get clean
