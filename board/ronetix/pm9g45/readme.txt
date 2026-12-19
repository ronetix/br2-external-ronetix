Ronetix PM9G45

Intro
=====

The Ronetix PM9G45 is a System-on-Module based on the Microchip
AT91SAM9G45 (ARM926EJ-S). This configuration boots from NAND flash
with AT91Bootstrap, U-Boot, Linux and a UBIFS root filesystem.

https://www.ronetix.at

Build
=====

  $ make BR2_EXTERNAL=/path/to/br2-external-ronetix ronetix_pm9g45_defconfig
  $ make

Result of the build
===================

After building, output/images contains:

  + at91bootstrap.bin   first-stage bootloader (NAND)
  + u-boot.bin          U-Boot
  + zImage              Linux kernel
  + *.dtb               device trees
  + rootfs.ubi          UBI image with the UBIFS root filesystem

Flashing
========

TODO: describe how to write the images to the board.

