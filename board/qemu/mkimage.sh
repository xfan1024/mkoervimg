#!/bin/bash
# NOTE: this file used in docker container
#       don't execute it directly
#                               -- xiaofan

set -xe

# now we are in /work
# /work/rootfs.tar mounted from host (read only)
# /work/board mounted from host (read only)
# /work/output mounted from host (read/write)
# /work/rootfs is temporary directory, store all files in rootfs partition
# /work/efi is temporary directory, store all files in efi partition

export GRUB_DISABLE_OS_PROBER=true

chroot_prepare() {
    mount --bind /dev $1/dev
    mount --bind /proc $1/proc
    mount --bind /sys $1/sys
    mount -t tmpfs tmpfs $1/tmp    
}

chroot_cleanup() {
    umount $1/dev
    umount $1/proc
    umount $1/sys
    umount $1/tmp
}

mkdir -p rootfs
tar -C rootfs -xf rootfs.tar

ESP_UUID=0045-5350
ROOT_UUID=78662d6f-706f-6570-6f72-742d726f6f74

rm -f rootfs/.dockerenv
rm -f rootfs/etc/resolv.conf
rm -f rootfs/etc/fstab

cat >rootfs/etc/fstab <<EOF
UUID=$ROOT_UUID /           ext4    defaults    0   1
UUID=$ESP_UUID /boot/efi    vfat    defaults    0   2
EOF

echo "oe2509lts-rv64" >rootfs/etc/hostname
mv rootfs/boot/efi efi
mkdir rootfs/boot/efi
cp efi/EFI/openEuler/grubriscv64.efi efi/EFI/BOOT/BOOTRISCV64.EFI

genimage --config board/genimage.cfg --input . --rootpath rootfs

LOOPDEV=$(losetup -fP --show images/oe2509lts-rv64-qemu.img)
mkdir -p mnt
mount ${LOOPDEV}p2 -o ro mnt
mount ${LOOPDEV}p1 -o rw mnt/boot/efi
chroot_prepare mnt
chroot mnt grub2-mkconfig -o /boot/efi/EFI/openEuler/grub.cfg
chroot_cleanup mnt
umount mnt/boot/efi
umount mnt
losetup -d $LOOPDEV

# compress and set ownership (if provided)
qemu-img convert -f raw -O qcow2 images/oe2509lts-rv64-qemu.img output/oe2509lts-rv64-qemu.qcow2
cp board/{*.fd,start_vm.sh} output/ 
if [ -n "$HOSTUID" -a -n "$HOSTGID" ]; then
    cd output/
    chown -R $HOSTUID:$HOSTGID oe2509lts-rv64-qemu.qcow2 RISCV_VIRT_CODE.fd RISCV_VIRT_VARS.fd start_vm.sh start_rvsp-ref.sh
fi

