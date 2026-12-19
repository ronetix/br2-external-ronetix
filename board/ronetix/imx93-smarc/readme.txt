Ronetix RNX-iMX93-SMARC

Intro
=====

The Ronetix RNX-iMX93-SMARC is a SMARC System-on-Module based on
the NXP i.MX 93 (Cortex-A55), used on the RNX-SMARC-CARRIER. The board
has 2 GB LPDDR4 and an i.MX 93 of silicon revision A1 or newer.

Both SoM variants are supported, with and without WiFi (the variant
without WiFi has no PCAL6416 GPIO expander either).

https://www.ronetix.at

Build
=====

  $ make BR2_EXTERNAL=/path/to/br2-external-ronetix ronetix_imx93_smarc_defconfig
  $ make

Result of the build
===================

After building, output/images contains:

  + flash.bin     boot image (SPL, ATF, U-Boot, ELE firmware)
  + Image         Linux kernel
  + *.dtb         device tree
  + rootfs.ext4   root filesystem
  + sdcard.img    complete eMMC/SD image: flash.bin at 32 KiB,
                  GPT partition "root" at 8 MiB

Flashing
========

TODO: describe how to write the images to the board.

Boot mode jumpers on RNX-SMARC-CARRIER:

  + USB serial download (boot over J9 from a PC): J4 1-2 closed
  + eMMC boot: J4 3-4 closed

Serial console: first port of J3 (CP2105 USB-UART), 115200 8N1.
