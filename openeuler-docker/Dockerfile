FROM --platform=linux/riscv64 xfan1024/openeuler:24.03-lts-riscv64
RUN dnf install -y kernel linux-firmware dracut grub2 grub2-efi-riscv64-modules \
    dbus NetworkManager systemd-timesyncd \
    && systemctl enable systemd-timesyncd \
    && echo "root:openEuler12#$" | chpasswd
