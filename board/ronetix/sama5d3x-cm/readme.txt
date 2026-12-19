Ronetix SAMA5D3X-CM

Intro
=====

The Ronetix SAMA5D3X-CM is a System-on-Module for the Microchip
SAMA5D3 family (Cortex-A5). This configuration boots from NAND flash
with AT91Bootstrap, U-Boot, Linux and a UBIFS root filesystem. Device
trees are built for all SAMA5D3x SoC variants.

https://www.ronetix.at

Build
=====

  $ make BR2_EXTERNAL=/path/to/br2-external-ronetix ronetix_sama5d3x_cm_defconfig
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

