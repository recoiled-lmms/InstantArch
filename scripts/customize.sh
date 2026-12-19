#!/usr/bin/env bash
set -e

PROFILE="/tmp/profile"
AIROOTFS="$PROFILE/airootfs"

# 1. Switch to fast zstd compression & set ISO branding
sed -i "s/airootfs_image_tool_options=.*/airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '6')/g" "$PROFILE/profiledef.sh"
sed -i 's/iso_name="archlinux"/iso_name="instantarch"/g' "$PROFILE/profiledef.sh"
sed -i 's/iso_label="ARCH_/iso_label="INSTANTARCH_/g' "$PROFILE/profiledef.sh"
sed -i 's/Arch Linux/InstantArch/g' "$PROFILE/profiledef.sh"

# 2. Add KDE, Audio, Networking, Drivers, and Calamares packages
cat << 'EOF' >> "$PROFILE/packages.x86_64"
plasma-meta
sddm
konsole
dolphin
kate
firefox
networkmanager
pipewire
pipewire-pulse
wireplumber
mesa
xf86-video-amdgpu
xf86-video-intel
nvidia-dkms
nvidia-utils
linux-headers
cachyos-calamares
EOF

# 3. Set Hostname & OS Branding
echo "instantarch" > "$AIROOTFS/etc/hostname"

cat << 'EOF' > "$AIROOTFS/etc/os-release"
NAME="InstantArch"
PRETTY_NAME="InstantArch Linux"
ID=instantarch
ID_LIKE=arch
BUILD_ID=rolling
ANSI_COLOR="38;2;23;147;209"
HOME_URL="https://github.com"
LOGO=instantarch-logo
EOF

# 4. Copy your logo into system pixmaps & Calamares branding
mkdir -p "$AIROOTFS/usr/share/pixmaps"
cp /workspace/logo.png "$AIROOTFS/usr/share/pixmaps/instantarch-logo.png"

# 5. Create 'liveuser' with passwordless sudo
echo "liveuser:x:1000:1000:Live User:/home/liveuser:/usr/bin/bash" >> "$AIROOTFS/etc/passwd"
echo "liveuser::14871::::::" >> "$AIROOTFS/etc/shadow"
echo "liveuser:x:1000:" >> "$AIROOTFS/etc/group"
echo "liveuser ALL=(ALL) NOPASSWD: ALL" > "$AIROOTFS/etc/sudoers.d/liveuser"
chmod 440 "$AIROOTFS/etc/sudoers.d/liveuser"

# 6. Configure SDDM Auto-Login into KDE Plasma (Wayland)
mkdir -p "$AIROOTFS/etc/sddm.conf.d"
cat << 'EOF' > "$AIROOTFS/etc/sddm.conf.d/autologin.conf"
[Autologin]
User=liveuser
Session=plasma
EOF

# 7. Force SDDM & NetworkManager to start automatically on boot
rm -rf "$AIROOTFS/etc/systemd/system/getty@tty1.service.d"
rm -f "$AIROOTFS/etc/systemd/system/display-manager.service"
mkdir -p "$AIROOTFS/etc/systemd/system/graphical.target.wants"
mkdir -p "$AIROOTFS/etc/systemd/system/multi-user.target.wants"

ln -sf /usr/lib/systemd/system/sddm.service "$AIROOTFS/etc/systemd/system/display-manager.service"
ln -sf /usr/lib/systemd/system/sddm.service "$AIROOTFS/etc/systemd/system/graphical.target.wants/sddm.service"
ln -sf /usr/lib/systemd/system/NetworkManager.service "$AIROOTFS/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
ln -sf /usr/lib/systemd/system/graphical.target "$AIROOTFS/etc/systemd/system/default.target"

# 8. Add Calamares Desktop Shortcut & Basic Config
mkdir -p "$AIROOTFS/home/liveuser/Desktop"
cat << 'EOF' > "$AIROOTFS/home/liveuser/Desktop/calamares.desktop"
[Desktop Entry]
Type=Application
Version=1.0
Name=Install InstantArch
Comment=Install InstantArch to your computer
Exec=sudo -E calamares
Icon=instantarch-logo
Terminal=false
Categories=System;
EOF
chmod +x "$AIROOTFS/home/liveuser/Desktop/calamares.desktop"
chown -R 1000:1000 "$AIROOTFS/home/liveuser"

# 9. Configure Calamares Branding & Unpackfs
mkdir -p "$AIROOTFS/etc/calamares/branding/instantarch"
cp /workspace/logo.png "$AIROOTFS/etc/calamares/branding/instantarch/logo.png"
cp /workspace/logo.png "$AIROOTFS/etc/calamares/branding/instantarch/welcome.png"

cat << 'EOF' > "$AIROOTFS/etc/calamares/branding/instantarch/branding.desc"
---
componentName: instantarch
strings:
    productName:         InstantArch
    shortProductName:    InstantArch
    version:             Rolling
    shortVersion:        Rolling
    versionedName:       InstantArch Rolling
    shortVersionedName:  InstantArch
    bootloaderEntryName: InstantArch
images:
    productLogo:         "logo.png"
    productIcon:         "logo.png"
    productWelcome:      "welcome.png"
style:
    sidebarBackground:    "#1e2229"
    sidebarText:          "#ffffff"
    sidebarTextSelect:    "#1793d1"
EOF

mkdir -p "$AIROOTFS/etc/calamares/modules"
cat << 'EOF' > "$AIROOTFS/etc/calamares/modules/unpackfs.conf"
---
unpack:
    - source: "/run/archiso/bootmnt/arch/x86_64/airootfs.sfs"
      sourcefs: "squashfs"
      destination: ""
EOF

# 10. Configure Calamares Main Sequence (settings.conf)
cat << 'EOF' > "$AIROOTFS/etc/calamares/settings.conf"
---
modules-search: [ local ]

sequence:
  - show:
      - welcome
      - locale
      - keyboard
      - partition
      - users
      - summary
  - exec:
      - partition
      - mount
      - unpackfs
      - machineid
      - fstab
      - locale
      - keyboard
      - localecfg
      - users
      - displaymanager
      - networkcfg
      - hwclock
      - initcpiocfg
      - initcpio
      - bootloader
      - shellprocess
      - umount
  - show:
      - finished

branding: instantarch
prompt-install: true
dont-chroot: false
oem-setup: false
disable-cancel: false
disable-cancel-during-exec: true
EOF

# 11. Configure Bootloader & Post-Install Cleanup
cat << 'EOF' > "$AIROOTFS/etc/calamares/modules/bootloader.conf"
---
efiBootLoader: "systemd-boot"
kernel: "/vmlinuz-linux"
img: "/initramfs-linux.img"
fallback: "/initramfs-linux-fallback.img"
timeout: "5"
bootloaderEntryName: "InstantArch"
EOF

cat << 'EOF' > "$AIROOTFS/etc/calamares/modules/shellprocess.conf"
---
dontChroot: false
timeout: 30
script:
  - "userdel -r liveuser || true"
  - "rm -f /etc/sudoers.d/liveuser"
  - "rm -f /etc/sddm.conf.d/autologin.conf"
  - "rm -rf /etc/calamares"
  - "pacman -Rns --noconfirm cachyos-calamares || true"
  - "mkinitcpio -P"
EOF
