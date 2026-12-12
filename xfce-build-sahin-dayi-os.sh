#!/usr/bin/env bash
# =====================================================================
#  SAHIN DAYI OS - XFCE surumu (Debian tabanli, BIOS + UEFI canli ISO)
#
#  Eski surumdeki (statik C) masaustu yerine tam bir XFCE masaustu:
#   - Terminal ......... xfce4-terminal
#   - Web tarayici ..... Firefox ESR (gercek tarayici, JavaScript'li)
#   - Paket yukleyici .. Synaptic (+ apt)
#   - Baslat menusu .... Whisker Menu ("Baslat" dugmesi)
#   - Oyunlar .......... Kup Dunyasi (Luanti, Minecraft tarzi), Roblox
#                        kisayolu (siteyi acar), Minecraft kurucusu
#                        (resmi Mojang baslaticisini indirir), + kucuk oyunlar
#
#  Kullanim:  ./xfce-build-sahin-dayi-os.sh        (Debian/Ubuntu/MX/WSL)
#             DIST=bookworm ./xfce-build-sahin-dayi-os.sh   (eski surum)
#             COMP=zstd ./xfce-build-sahin-dayi-os.sh       (hizli derleme)
#             ./xfce-build-sahin-dayi-os.sh temizle         (build klasorunu sil)
#  Gerekenler: ~14 GB bos disk, internet, 20-60 dk. Cikti: xfce-sahin-dayi-os.iso
#  Giris: kullanici "sahin", parola "live" (otomatik girer, sudo sifresiz)
# =====================================================================
set -euo pipefail
[ "$EUID" -eq 0 ] || [ "${ONLY_FILES:-}" = 1 ] || exec sudo -E bash "$0" "$@"

DIST=${DIST:-trixie}
MIRROR=${MIRROR:-http://deb.debian.org/debian}
NAME=${NAME:-xfce-sahin-dayi-os}
COMP=${COMP:-xz}
WORK="${WORK:-$PWD/build-xfce}"
CH="${CH:-$WORK/chroot}"
ISO="$WORK/iso"
OUT="$PWD/$NAME.iso"

if [ "${1:-}" = "temizle" ]; then
  for m in dev/pts dev proc sys; do mountpoint -q "$CH/$m" 2>/dev/null && umount -lf "$CH/$m" || true; done
  rm -rf "$WORK"; echo "build klasoru silindi: $WORK"; exit 0
fi

# ---------------------------------------------------------------------
#  Chroot'a yazilan tum yapilandirma dosyalari (agsiz test edilebilsin diye fonksiyon)
# ---------------------------------------------------------------------
write_configs() {
  local R="$1"
  mkdir -p "$R"/etc/skel/Desktop "$R"/etc/skel/.config/xfce4/panel "$R"/etc/xdg/xfce4/panel \
           "$R"/etc/xdg/autostart "$R"/usr/share/backgrounds/sahin "$R"/usr/share/applications \
           "$R"/usr/local/bin "$R"/etc/lightdm/lightdm.conf.d "$R"/etc/polkit-1/rules.d \
           "$R"/etc/default "$R"/etc/skel/.config

  # ---- Kimlik
  echo 'sahin-dayi-os' > "$R/etc/hostname"
  printf '127.0.0.1 localhost\n127.0.1.1 sahin-dayi-os\n' > "$R/etc/hosts"
  printf 'Sahin Dayi OS (XFCE) - Debian tabanli\n\n' > "$R/etc/issue"

  # ---- Klavye / dil
  cat > "$R/etc/default/keyboard" <<'SD_KBD'
XKBMODEL="pc105"
XKBLAYOUT="tr"
XKBVARIANT=""
XKBOPTIONS=""
BACKSPACE="guess"
SD_KBD
  echo 'LANG=tr_TR.UTF-8' > "$R/etc/default/locale"

  # ---- Kullanici klasorleri Ingilizce kalsin (Desktop kisayollari gorunsun)
  cat > "$R/etc/skel/.config/user-dirs.dirs" <<'SD_UD'
XDG_DESKTOP_DIR="$HOME/Desktop"
XDG_DOWNLOAD_DIR="$HOME/Downloads"
XDG_DOCUMENTS_DIR="$HOME/Documents"
XDG_MUSIC_DIR="$HOME/Music"
XDG_PICTURES_DIR="$HOME/Pictures"
XDG_VIDEOS_DIR="$HOME/Videos"
XDG_TEMPLATES_DIR="$HOME/Templates"
XDG_PUBLICSHARE_DIR="$HOME/Public"
SD_UD
  echo 'enabled=False' > "$R/etc/xdg/user-dirs.conf"
  mkdir -p "$R"/etc/skel/{Downloads,Documents,Music,Pictures,Videos}

  # ---- Giris ekrani: otomatik giris + arka plan
  cat > "$R/etc/lightdm/lightdm.conf.d/50-sahin.conf" <<'SD_LDM'
[Seat:*]
autologin-user=sahin
autologin-user-timeout=0
autologin-session=xfce
user-session=xfce
SD_LDM
  cat > "$R/etc/lightdm/lightdm-gtk-greeter.conf" <<'SD_GRT'
[greeter]
background=/usr/share/backgrounds/sahin/sahin-dayi.png
SD_GRT

  # ---- Canli ortamda sifre sormayan yonetici islemleri (Synaptic vb.)
  cat > "$R/etc/polkit-1/rules.d/49-sahin-live.rules" <<'SD_POL'
polkit.addRule(function(action, subject) {
    if (subject.isInGroup("sudo")) { return polkit.Result.YES; }
});
SD_POL

  # ---- Alt panel: Baslat (Whisker) + kisayollar + gorev listesi + saat
  cat > "$R/etc/xdg/xfce4/panel/default.xml" <<'SD_PANEL'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=10;x=0;y=0"/>
      <property name="length" type="uint" value="100"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="size" type="uint" value="38"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="5"/>
        <value type="int" value="6"/>
        <value type="int" value="7"/>
        <value type="int" value="8"/>
        <value type="int" value="9"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="xfce4-terminal-emulator.desktop"/>
      </property>
    </property>
    <property name="plugin-3" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="xfce4-web-browser.desktop"/>
      </property>
    </property>
    <property name="plugin-4" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="xfce4-file-manager.desktop"/>
      </property>
    </property>
    <property name="plugin-5" type="string" value="separator">
      <property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-6" type="string" value="tasklist">
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="grouping" type="uint" value="0"/>
    </property>
    <property name="plugin-7" type="string" value="separator">
      <property name="expand" type="bool" value="true"/>
      <property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-8" type="string" value="systray"/>
    <property name="plugin-9" type="string" value="clock">
      <property name="digital-format" type="string" value="%H:%M"/>
    </property>
  </property>
</channel>
SD_PANEL
  cat > "$R/etc/skel/.config/xfce4/panel/whiskermenu-1.rc" <<'SD_WM'
button-title=Başlat
button-icon=start-here
show-button-title=true
show-button-icon=true
button-single-row=false
SD_WM

  # ---- Duvar kagidi (sahinsiz): SVG, derleme sonunda PNG'ye cevrilir
  cat > "$R/usr/share/backgrounds/sahin/sahin-dayi.svg" <<'SD_SVG'
<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">
  <defs>
    <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#4f86d6"/>
      <stop offset="0.55" stop-color="#9fc2ea"/>
      <stop offset="1" stop-color="#f3d9a6"/>
    </linearGradient>
    <radialGradient id="sun">
      <stop offset="0" stop-color="#fff6c8" stop-opacity="0.9"/>
      <stop offset="1" stop-color="#fff6c8" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="1920" height="1080" fill="url(#sky)"/>
  <circle cx="1280" cy="430" r="330" fill="url(#sun)"/>
  <circle cx="1280" cy="430" r="86" fill="#fff3c0"/>
  <g fill="#ffffff" fill-opacity="0.88">
    <ellipse cx="380" cy="210" rx="120" ry="38"/><ellipse cx="450" cy="190" rx="90" ry="40"/><ellipse cx="320" cy="195" rx="80" ry="32"/>
    <ellipse cx="1180" cy="170" rx="130" ry="36"/><ellipse cx="1260" cy="152" rx="84" ry="34"/>
    <ellipse cx="1620" cy="270" rx="110" ry="32"/><ellipse cx="1690" cy="252" rx="76" ry="30"/>
  </g>
  <path d="M0 760 C 260 690 560 700 880 745 S 1480 790 1920 705 L1920 1080 L0 1080 Z" fill="#7f9f7c"/>
  <path d="M0 835 C 300 770 640 800 980 840 S 1560 860 1920 800 L1920 1080 L0 1080 Z" fill="#5f8f55"/>
  <path d="M0 930 C 360 880 760 910 1100 940 S 1640 950 1920 905 L1920 1080 L0 1080 Z" fill="#41763f"/>
  <g>
    <rect x="620" y="760" width="110" height="80" fill="#f1e6cf"/><polygon points="608,762 675,708 742,762" fill="#b5483a"/><rect x="662" y="796" width="26" height="44" fill="#6a4a30"/><rect x="636" y="778" width="18" height="18" fill="#7fb2e0"/>
    <rect x="1000" y="800" width="96" height="70" fill="#f1e6cf"/><polygon points="988,802 1048,756 1108,802" fill="#b5483a"/><rect x="1038" y="834" width="22" height="36" fill="#6a4a30"/>
    <rect x="1450" y="780" width="120" height="86" fill="#f1e6cf"/><polygon points="1436,782 1510,726 1584,782" fill="#b5483a"/><rect x="1498" y="820" width="28" height="46" fill="#6a4a30"/><rect x="1466" y="800" width="20" height="20" fill="#7fb2e0"/>
  </g>
  <g fill="#2f6a35">
    <circle cx="540" cy="820" r="30"/><circle cx="780" cy="850" r="26"/><circle cx="930" cy="905" r="34"/>
    <circle cx="1230" cy="880" r="30"/><circle cx="1680" cy="860" r="34"/><circle cx="260" cy="900" r="36"/>
  </g>
  <g fill="#5b3f26">
    <rect x="536" y="840" width="8" height="26"/><rect x="776" y="870" width="8" height="24"/><rect x="926" y="925" width="8" height="28"/>
    <rect x="1226" y="900" width="8" height="26"/><rect x="1676" y="880" width="8" height="28"/><rect x="256" y="922" width="8" height="30"/>
  </g>
  <text x="1860" y="1010" text-anchor="end" font-family="DejaVu Sans, sans-serif" font-weight="bold" font-size="76" fill="#fff3c0" stroke="#3a2a14" stroke-width="2">Şahin Dayı OS</text>
  <text x="1860" y="1050" text-anchor="end" font-family="DejaVu Sans, sans-serif" font-size="26" letter-spacing="8" fill="#e7c36a">X F C E   -   çok hafif, çok köylü</text>
</svg>
SD_SVG

  # Tum monitorlere duvar kagidini uygular (monitor adi onceden bilinmedigi icin)
  cat > "$R/usr/local/bin/sahin-wallpaper" <<'SD_WP'
#!/bin/sh
IMG=/usr/share/backgrounds/sahin/sahin-dayi.png
[ -f "$IMG" ] || exit 0
sleep 3
setp() { xfconf-query -c xfce4-desktop -p "$1" -s "$3" 2>/dev/null || xfconf-query -c xfce4-desktop -p "$1" -n -t "$2" -s "$3" 2>/dev/null; }
for m in 0 $(xrandr --listmonitors 2>/dev/null | awk 'NR>1{print $NF}'); do
  b="/backdrop/screen0/monitor$m/workspace0"
  setp "$b/last-image" string "$IMG"
  setp "$b/image-style" int 5
  setp "$b/color-style" int 0
done
SD_WP
  cat > "$R/etc/xdg/autostart/sahin-wallpaper.desktop" <<'SD_WPD'
[Desktop Entry]
Type=Application
Name=Sahin duvar kagidi
Exec=/usr/local/bin/sahin-wallpaper
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
NoDisplay=true
SD_WPD

  # ---- Yardimci betikler
  cat > "$R/usr/local/bin/kup-dunyasi" <<'SD_KUP'
#!/bin/sh
# Minecraft tarzi acik kaynak oyun: Luanti (eski adi Minetest)
if command -v luanti >/dev/null 2>&1; then exec luanti "$@"; fi
if command -v minetest >/dev/null 2>&1; then exec minetest "$@"; fi
exec xfce4-terminal --title "Kup Dunyasi" -x sh -c 'echo "Luanti/Minetest kurulu degil. Su komutu dene:  sudo apt install luanti"; read x'
SD_KUP
  cat > "$R/usr/local/bin/minecraft-ac" <<'SD_MCA'
#!/bin/sh
if command -v minecraft-launcher >/dev/null 2>&1; then exec minecraft-launcher; fi
exec xfce4-terminal --title "Minecraft kurulumu" -x /usr/local/bin/minecraft-kur
SD_MCA
  cat > "$R/usr/local/bin/minecraft-kur" <<'SD_MCK'
#!/bin/bash
echo "=== Minecraft (resmi Mojang baslaticisi) kurulumu ==="
echo "Not: Minecraft ucretli bir oyundur. Oynamak icin Microsoft/Mojang hesabi ve"
echo "satin alinmis oyun gerekir (baslaticida demo secenegi cikabilir)."
echo "Sanal makinede 3B hizlandirma yoksa oyun yavas calisir."
echo
read -rp "Resmi baslaticiyi indirip kurayim mi? [e/H] " c
[[ "$c" =~ ^[eE]$ ]] || exit 0
tmp=$(mktemp --suffix=.deb)
if curl -fL --progress-bar -o "$tmp" https://launcher.mojang.com/download/Minecraft.deb; then
  if sudo apt-get install -y "$tmp"; then echo; echo "Kuruldu! Minecraft'i menuden ya da masaustunden tekrar ac."
  else echo "Kurulum basarisiz oldu."; fi
else
  echo "Indirilemedi. Internet baglantisini (sag alttaki ag simgesi) kontrol et."
fi
rm -f "$tmp"; read -rp "Kapatmak icin Enter..." _
SD_MCK

  # ---- Masaustu + menu kisayollari
  mk() {  # dosya-adi  Ad  Aciklama  Exec  Icon  Kategori
    cat > "$R/usr/share/applications/$1.desktop" <<SD_DSK
[Desktop Entry]
Type=Application
Name=$2
Comment=$3
Exec=$4
Icon=$5
Terminal=false
Categories=$6
SD_DSK
    cp "$R/usr/share/applications/$1.desktop" "$R/etc/skel/Desktop/$1.desktop"
    chmod 755 "$R/etc/skel/Desktop/$1.desktop"
  }
  mk sahin-terminal    "Terminal"         "Komut satiri"                       "xfce4-terminal"                                  utilities-terminal      "System;TerminalEmulator;"
  mk sahin-tarayici    "Web Tarayıcı"     "Firefox ile internete gir"          "firefox-esr %u"                                  firefox-esr             "Network;WebBrowser;"
  mk sahin-paket       "Paket Yükleyici"  "Program kur / kaldir (Synaptic)"    "synaptic-pkexec"                                 synaptic                "System;PackageManager;Settings;"
  mk sahin-kup         "Küp Dünyası"      "Minecraft tarzı (Luanti)"           "/usr/local/bin/kup-dunyasi"                      applications-games      "Game;"
  mk sahin-roblox      "Roblox"           "Roblox sitesini tarayicida acar"    "firefox-esr --new-window https://www.roblox.com/" applications-games     "Game;Network;"
  mk sahin-minecraft   "Minecraft"        "Resmi baslaticiyi kur/ac"           "/usr/local/bin/minecraft-ac"                     applications-games      "Game;"
}

# ---------------------------------------------------------------------
#  Agsiz test kipi: yalniz yapilandirma dosyalarini uretir  (ONLY_FILES=1 CH=/tmp/x)
# ---------------------------------------------------------------------
if [ "${ONLY_FILES:-}" = 1 ]; then write_configs "$CH"; echo "yapilandirma dosyalari yazildi: $CH"; exit 0; fi

# ---------------------------------------------------------------------
echo "==> Bagimliliklar (ana makine)"
apt-get update -qq
apt-get install -y debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin grub-common \
    mtools dosfstools ca-certificates curl >/dev/null
apt-get install -y debian-archive-keyring >/dev/null || true   # yeni surum anahtarlari icin

avail=$(df --output=avail -BG "$PWD" | tail -n1 | tr -dc '0-9')
[ "${avail:-0}" -ge 14 ] || echo "   UYARI: bos disk ${avail:-?} GB; ~14 GB onerilir."

umount_all() { for m in dev/pts dev proc sys; do mountpoint -q "$CH/$m" 2>/dev/null && umount -lf "$CH/$m" || true; done; }
trap umount_all EXIT
mkdir -p "$WORK"

# ---------------------------------------------------------------------
echo "==> Debian ($DIST) temel sistemi (debootstrap)"
bootstrap() {
  local d=$1 scr=/usr/share/debootstrap/scripts/$1
  [ -e "$scr" ] || scr=/usr/share/debootstrap/scripts/sid
  debootstrap --arch=amd64 --variant=minbase --include=ca-certificates "$d" "$CH" "$MIRROR" "$scr"
}
if [ ! -f "$WORK/.stage-bootstrap" ]; then
  rm -rf "$CH"
  if ! bootstrap "$DIST"; then
    if [ "$DIST" = trixie ]; then
      echo "   UYARI: trixie kurulamadi (imza anahtari/ayna?). bookworm deneniyor..."
      rm -rf "$CH"; DIST=bookworm; bootstrap bookworm
    else exit 1; fi
  fi
  echo "$DIST" > "$WORK/.stage-bootstrap"
else
  DIST=$(cat "$WORK/.stage-bootstrap"); echo "   (onceki asama bulundu, atlandi: $DIST)"
fi

mount --bind /dev "$CH/dev"; mount -t devpts devpts "$CH/dev/pts"
mount -t proc proc "$CH/proc"; mount -t sysfs sysfs "$CH/sys"
cp /etc/resolv.conf "$CH/etc/resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$CH/usr/sbin/policy-rc.d"; chmod +x "$CH/usr/sbin/policy-rc.d"
cat > "$CH/etc/apt/sources.list" <<EOF
deb $MIRROR $DIST main contrib non-free non-free-firmware
deb $MIRROR $DIST-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security $DIST-security main contrib non-free non-free-firmware
EOF
echo "lightdm shared/default-x-display-manager select lightdm" | chroot "$CH" debconf-set-selections
echo "keyboard-configuration keyboard-configuration/layoutcode string tr" | chroot "$CH" debconf-set-selections

# ---------------------------------------------------------------------
echo "==> Paketler (en uzun adim; masaustu + Firefox + oyunlar)"
cat > "$CH/root/setup1.sh" <<'SD_SETUP1'
#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
apt-get update
try() { for p in "$@"; do apt-get install -y "$p" >/dev/null 2>&1 && echo "   + $p" || echo "   - atlandi: $p"; done; }

# --- Zorunlu cekirdek: biri yoksa derleme durur
apt-get install -y linux-image-amd64 live-boot live-config sudo locales systemd-sysv
try live-config-systemd systemd-timesyncd
apt-get install -y xorg lightdm lightdm-gtk-greeter xfce4 xfce4-whiskermenu-plugin xfce4-terminal \
    mousepad ristretto thunar-archive-plugin file-roller xfce4-taskmanager xfce4-screenshooter \
    dbus-x11 gvfs-backends network-manager network-manager-gnome \
    firefox-esr synaptic gdebi fonts-dejavu fonts-liberation librsvg2-bin libgl1-mesa-dri mesa-utils \
    curl wget nano htop unzip

# --- Istege bagli: bulunamazsa atlanir
try firefox-esr-l10n-tr pkexec polkitd policykit-1 policykit-1-gnome
try fonts-noto-color-emoji pavucontrol
apt-get install -y pipewire-audio >/dev/null 2>&1 || try pulseaudio
try firmware-linux-free firmware-linux-nonfree firmware-misc-nonfree firmware-iwlwifi firmware-realtek \
    firmware-atheros firmware-brcm80211 firmware-amd-graphics
# --- Oyunlar (Debian'da adi surume gore degisebilir)
try luanti
command -v luanti >/dev/null 2>&1 || try minetest
try supertux gnome-mines gnome-sudoku aisleriot quadrapassel gnome-nibbles gnome-2048 tali
SD_SETUP1
chroot "$CH" /bin/bash /root/setup1.sh

# ---------------------------------------------------------------------
echo "==> Yapilandirma (Turkce, Baslat menusu, duvar kagidi, kisayollar)"
write_configs "$CH"
cat > "$CH/root/setup2.sh" <<'SD_SETUP2'
#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
sed -i 's/^# *\(tr_TR.UTF-8 UTF-8\)/\1/; s/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen
update-locale LANG=tr_TR.UTF-8
echo Europe/Istanbul > /etc/timezone; ln -sf /usr/share/zoneinfo/Europe/Istanbul /etc/localtime
chmod 755 /usr/local/bin/* ; chmod 755 /etc/skel/Desktop/*.desktop
rsvg-convert -w 1920 -h 1080 -o /usr/share/backgrounds/sahin/sahin-dayi.png /usr/share/backgrounds/sahin/sahin-dayi.svg
systemctl disable NetworkManager-wait-online.service 2>/dev/null || true
update-initramfs -u -k all
apt-get clean
truncate -s0 /etc/machine-id; rm -f /var/lib/dbus/machine-id
rm -f /usr/sbin/policy-rc.d /etc/resolv.conf /root/.bash_history /root/setup*.sh
rm -rf /tmp/* /var/tmp/*
SD_SETUP2
chroot "$CH" /bin/bash /root/setup2.sh
umount_all

# ---------------------------------------------------------------------
echo "==> ISO hazirlaniyor (squashfs: $COMP - birkac dakika surebilir)"
rm -rf "$ISO"; mkdir -p "$ISO/live" "$ISO/boot/grub"
KERN=$(ls "$CH"/boot/vmlinuz-* | sort -V | tail -n1); INITRD=$(ls "$CH"/boot/initrd.img-* | sort -V | tail -n1)
cp "$KERN" "$ISO/live/vmlinuz"; cp "$INITRD" "$ISO/live/initrd.img"
case $COMP in
  zstd) CO="-comp zstd -Xcompression-level 15 -b 1M" ;;
  *)    CO="-comp xz -Xbcj x86 -b 1M" ;;
esac
# shellcheck disable=SC2086
mksquashfs "$CH" "$ISO/live/filesystem.squashfs" -noappend $CO -wildcards -e 'boot/vmlinuz-*' 'boot/initrd.img-*' >/dev/null

APPEND="boot=live components quiet locales=tr_TR.UTF-8 keyboard-layouts=tr timezone=Europe/Istanbul username=sahin hostname=sahin-dayi-os"
cat > "$ISO/boot/grub/grub.cfg" <<EOF
set default=0
set timeout=5
menuentry "Sahin Dayi OS (XFCE) - Canli" {
    linux /live/vmlinuz $APPEND
    initrd /live/initrd.img
}
menuentry "Sahin Dayi OS - guvenli grafik (nomodeset)" {
    linux /live/vmlinuz $APPEND nomodeset
    initrd /live/initrd.img
}
menuentry "Sahin Dayi OS - RAM'e yukle (toram; sonra USB/CD cikarilabilir)" {
    linux /live/vmlinuz $APPEND toram
    initrd /live/initrd.img
}
EOF
grub-mkrescue -o "$OUT" "$ISO" -- -volid SAHIN_DAYI_OS >"$WORK/grub-mkrescue.log" 2>&1 \
  || { echo "grub-mkrescue basarisiz:"; tail -n 15 "$WORK/grub-mkrescue.log"; exit 1; }

echo
echo "============================================================"
echo " ISO hazir: $OUT   ($(du -h "$OUT" | cut -f1))"
echo " Giris: sahin / live  (otomatik girer, sudo sifresiz)"
echo " Test:  qemu-system-x86_64 -enable-kvm -m 3072 -smp 2 -cdrom $OUT -vga virtio -nic user"
echo "        (KVM yoksa -enable-kvm'i sil; VirtualBox: Linux/Debian 64-bit, 3 GB RAM, 2 CPU)"
echo " USB:   sudo dd if=$OUT of=/dev/sdX bs=4M status=progress conv=fsync"
echo " Not:   UEFI'de Secure Boot'u kapat (grub imzasiz)."
echo "============================================================"
