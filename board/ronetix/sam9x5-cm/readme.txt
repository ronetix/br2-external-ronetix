Ronetix SAM9X5-CM

Intro
=====

The Ronetix SAM9X5-CM is a System-on-Module for the Microchip
AT91SAM9x5 family (G15/G25/G35/X25/X35, ARM926EJ-S). This configuration
boots from NAND flash with AT91Bootstrap, U-Boot, Linux and a UBIFS
root filesystem. Device trees are built for all five SoC variants.

https://wiki.ronetix.at/index.php?title=SAM9X5-CM

Build
=====

  $ make BR2_EXTERNAL=/path/to/br2-external-ronetix ronetix_sam9x5_cm_defconfig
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

