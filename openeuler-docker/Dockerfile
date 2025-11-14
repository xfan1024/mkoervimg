FROM --platform=linux/riscv64 xfan1024/openeuler:25.09

RUN sed -i 's~EPOL/$basearch~EPOL/main/$basearch~' /etc/yum.repos.d/openEuler.repo
RUN dnf install -y kernel linux-firmware dracut \
    grub2-tools grub2-efi-riscv64-modules grub2-efi-riscv64-cdboot \
    dbus NetworkManager systemd-timesyncd \
    vim nano gzip xz zstd sudo parted lsof \
    iputils bridge-utils openssh-server tcpdump \
    && systemctl enable systemd-timesyncd
RUN dnf install -y dde && systemctl set-default graphical.target
RUN dnf clean all && echo "root:openEuler12#$" | chpasswd
