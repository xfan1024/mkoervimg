FROM --platform=linux/riscv64 xfan1024/openeuler:25.09
RUN sed -i '/^\[EPOL\]/,/^$/ s/enabled=1/enabled=0/' /etc/yum.repos.d/openEuler.repo
# RUN dnf config-manager --set-disabled EPOL
RUN dnf install -y kernel linux-firmware dracut grub2 grub2-efi-riscv64-modules \
    dbus NetworkManager systemd-timesyncd \
    && systemctl enable systemd-timesyncd \
    && echo "root:openEuler12#$" | chpasswd
