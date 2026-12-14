#!/bin/bash

echo "Starting entry script."

# This command only works in privileged container
tmp_mount='/tmp/_balena'
mkdir -p "$tmp_mount"
if mount -t devtmpfs none "$tmp_mount" &> /dev/null; then
	PRIVILEGED=true
	umount "$tmp_mount"
else
	PRIVILEGED=false
fi
rm -rf "$tmp_mount"

function mount_dev()
{
	tmp_dir='/tmp/tmpmount'
	mkdir -p "$tmp_dir"
	mount -t devtmpfs none "$tmp_dir"
	mkdir -p "$tmp_dir/shm"
	mount --move /dev/shm "$tmp_dir/shm"
	mkdir -p "$tmp_dir/mqueue"
	mount --move /dev/mqueue "$tmp_dir/mqueue"
	mkdir -p "$tmp_dir/pts"
	mount --move /dev/pts "$tmp_dir/pts"
	touch "$tmp_dir/console"
	mount --move /dev/console "$tmp_dir/console"
	umount /dev || true
	mount --move "$tmp_dir" /dev

	# Since the devpts is mounted with -o newinstance by Docker, we need to make
	# /dev/ptmx point to its ptmx.
	# ref: https://www.kernel.org/doc/Documentation/filesystems/devpts.txt
	ln -sf /dev/pts/ptmx /dev/ptmx

	# When using io.balena.features.sysfs the mount point will already exist
	# we need to check the mountpoint first.
	sysfs_dir='/sys/kernel/debug'

	if ! mountpoint -q "$sysfs_dir"; then
		mount -t debugfs nodev "$sysfs_dir"
	fi

}

function start_udev()
{
	if [ "$UDEV" == "on" ]; then
		if $PRIVILEGED; then
			mount_dev
			if command -v udevd &>/dev/null; then
				unshare --net udevd --daemon &> /dev/null
			else
				unshare --net /lib/systemd/systemd-udevd --daemon &> /dev/null
			fi
			udevadm trigger &> /dev/null
		else
			echo "Unable to start udev, container must be run in privileged mode to start udev!"
		fi
	fi
}

UDEV='on'

echo "Starting UDEV..."
start_udev

# usbrelay HURTM_1=1 needs to be executed before the DUT is powered on, so that the DUT enters USB boot mode
# HURTM_2 controls power
# After flashing is completed, usbrelay needs to toggle the sdp relay to off (HURTM_1) and cut power from the DUT (HURTM_2),
# so the next boot will be from eMMC.
# The relay is in NC mode and connects SW2 pins 1 and 4 on the carrier board.

# Vanilla U-boot needs to be built with
#--- a/common/autoboot.c
#+++ b/common/autoboot.c
#@@ -318,7 +318,7 @@ const char *bootdelay_process(void)
#                bootdelay = 0;
#        } else if (is_boot_from_usb()) {
#                printf("Boot from USB for uuu\n");
#-               env_set("bootcmd", "fastboot 0");
#+               env_set("bootcmd", "echo Booting iMX6UL from UMS; ums 1 mmc 1;");
#        } else {
#                printf("Normal Boot\n");
#        }


pushd /usr/src/app/imx_usb_loader/
./imx_usb
sleep 10

echo "Finished"
