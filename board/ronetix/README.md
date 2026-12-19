# Board notes

## Patches

Each board keeps its patches in `<board>/patches/<package>/`, the
directory set as `BR2_GLOBAL_PATCH_DIR` in that board's defconfig (the
same layout as Buildroot mainline). Buildroot applies them in file-name
order. The same directory holds the `<package>.hash` file for each pinned
source tarball; `linux-headers/linux-headers.hash` is a symlink to
`linux/linux.hash`, since the internal toolchain builds its kernel headers
from the same kernel tarball.

- `scripts-unifdef-avoid-constexpr-keyword.patch` is carried by all three
  Microchip boards (`pm9g45` 0004, `sama5d3x-cm` 0003, `sam9x5-cm` 0001).
  GCC 15 makes `constexpr` a reserved C23 keyword, and `scripts/unifdef.c`
  uses it as an ordinary identifier. Renames `constexpr` →
  `constexpression`, matching the real upstream kernel fix. It applies
  cleanly to the 6.6.64 kernel used by all three boards.
- The former `global-patches/dtc/0002-fix-discarded-const-qualifiers.patch`
  is gone: Buildroot 2026.11 ships the same fix as
  `package/dtc/0002-fix-discarded-const-qualifiers.patch`.

## modtest

`package/modtest/` is a Buildroot package (`BR2_PACKAGE_MODTEST`)
providing a production test tool for this tree's three AT91 boards.
Two pieces, both installed to the target's `/usr/bin/`:

- **`gpiotest`** — a GPIO loopback pair test against a production test
  carrier that shorts connector pins together in known pairs: drives
  each pin high and low in turn while every other pin is read as a
  peer, catching opens, shorts, and stuck pins in one sweep. Pure
  libgpiod, builds and links against `libgpiod2` (2.2) for all three
  boards.
- **`modtest`** (`scripts/modtest.sh`) — a POSIX shell runner that
  calls `gpiotest` plus functional checks, printing one
  `TEST <name> <PASS|FAIL|SKIP> <detail>` record per check and a final
  `RESULT PASS`/`FAIL`. With `-t` (only when stdin is also a real tty,
  e.g. a station's console — silently skipped otherwise even with
  `-t`) it waits 2s at startup for any keypress to abort before running
  any subtest, for skipping a run whose settings (e.g. a large
  `DDR_TEST_SIZE`) are known to be too slow for that station without
  editing the `.env` and rebooting; aborting this way exits 2, distinct
  from `0`/`1` for pass/fail. Without `-t` (the default for a manual or
  scripted run) it never waits. `S99modtest` passes `-t` at boot.
  When a full run ends with `RESULT PASS`, modtest creates
  `/root/modtest.done`; `S99modtest` then skips the test at every later
  boot. SKIPped checks don't block this, and `-g` alone never creates
  it. A later failing run doesn't remove it: `rm /root/modtest.done` to
  test again at the next boot.
  - **cpu** — sanity-checks `/proc/cpuinfo` against the expected core.
  - **ddr_size**/**ddr_pattern** — reports `/proc/meminfo`'s size and
    runs `memtester` (if installed) over a configurable chunk
    (`DDR_TEST_SIZE`, passed straight through to memtester's own
    `<mem>[SUFFIX]` argument, e.g. `32M` — not a bare MB count).
    Defaults to `1M` (fast) unless a board's `.env` overrides it;
    testing all of DDR is thorough but slow, since memtester runs 9
    patterns per pass. `DDR_TEST_SIZE=0` SKIPs `ddr_pattern` entirely.
  - **nand** — looks up the rootfs MTD partition **by label**
    (`MTD_PART_LABEL`, default `"rootfs"`) via `/proc/mtd`, not a
    hardcoded device index, since a numeric MTD index breaks silently
    the moment anything else on the board probes an MTD device before
    `atmel_nand` does.
  - **mmc** — only runs if `MMC_DEV` is set in the board's env file;
    unset means no check and no output line at all (not even SKIP),
    since a board or fixture with no MMC/SD to test has nothing
    meaningful to report.
  - **onewire** — gated on the live devicetree, not a `.env` flag:
    searches `/proc/device-tree` for any node whose `compatible`
    contains `w1-gpio` (the exact string the kernel's own `w1-gpio.c`
    matches on, so this doesn't assume a node name) that isn't
    `status = "disabled"`. No such node means no line at all, same
    convention as `mmc`. Otherwise looks for any slave device under
    `/sys/bus/w1/devices` (a bus master's own `w1_bus_masterN`
    directory doesn't count) — confirms a device answered a bus
    search, not any particular family's data.
  - **eth** — requires an actual DHCP-leased IPv4 address, not just
    link-up (a 169.254.0.0/16 zeroconf address doesn't count as a
    lease). Polls `operstate` for up to `ETH_LINK_TIMEOUT` seconds
    (default 8) instead of a fixed sleep, so a fast link returns
    immediately and a slower one isn't failed on a race; makes one
    bounded `udhcpc` attempt if no lease is already present.
    Which board variant to expect is fixed by the image, not detected,
    via `ETH_EXPECT` in `modtest.env` (`phy`, the default, or `none`
    from `BR2_PACKAGE_MODTEST_ETH_NO_PHY`). The check first lists the
    PHYs the kernel found on the MDIO bus (`/sys/bus/mdio_bus/devices`):
    with `phy`, no PHY is a FAIL and the link/DHCP test runs otherwise;
    with `none`, no PHY is a PASS and a PHY found is a FAIL. So a wrong
    image for the board fails instead of passing with Ethernet
    untested. The start of the output shows the variant
    (`INFO variant=ethernet-phy` or `variant=no-ethernet-phy`).
  - **i2c** — bus-presence check (one device answering is enough) for
    each bus number listed in `I2C_BUSES`. Empty (default) reports
    SKIP — the board's I2C buses haven't been characterized for a
    production fixture yet. `I2C_BUSES=0` means a carrier has been
    confirmed to have **no** I2C device to test at all, a different,
    more final state than "not yet configured" — no check, no output
    line.
  - **usb** — counts USB-attached block devices; `USB_STORAGE_COUNT=0`
    (default) reports the count as informational only, a real number
    turns it into a pass/fail check against the fixture's expected
    count.
  - **gpio** — runs `gpiotest -c $PAIRMAP` (default
    `/etc/modtest/pins.pairs`) if a pin map is installed for the
    board; otherwise SKIPs.

  None of pm9g45/sama5d3x-cm/sam9x5-cm (AT91SAM9G45, AT91SAM9x5,
  SAMA5D3x) have an on-chip thermal sensor, so there is no temperature
  check.

Per-board defaults live in `package/modtest/files/config/<board>.env`,
installed to `/etc/modtest/modtest.env` and sourced by `modtest` at
startup — which board's file gets installed is selected by a Kconfig
choice (`BR2_PACKAGE_MODTEST_PM9G45` / `_SAMA5D3X_CM` / `_SAM9X5_CM`),
set once per defconfig. Only facts confirmed on real hardware are
asserted as defaults; anything fixture-specific that hasn't been
characterized is left unconfigured rather than guessed.

**GPIO pin-pair map**: `modtest.mk` installs
`package/modtest/files/config/<board>.pairs` to `/etc/modtest/pins.pairs`
automatically when that file exists for the selected board — silently
skipped otherwise, so `modtest` reports SKIP for the `gpio` check.
`sama5d3x-cm.pairs` is shipped: 51 pairs (102 unique labels) across the
SAMA5-CARRIER's J12–J17 headers (`SAMA5-CARRIER_Schematic.PDF`, sheet 6
"IO"), matching the carrier's shorting-jig convention (each header's
pin1–pin2, pin3–pin4, ... shorted together, wired on the schematic as
two different SoC GPIO signals per row). `pm9g45.pairs` is also shipped:
31 pairs (62 unique labels) across the BB9G45 baseboard's J12/J13
headers (`pm9g45_carrier_scheamtics.pdf`, sheet 6 "Extenstion I/O,
WIFI"), same shorting-jig convention — see the pm9g45-specific notes
below. sam9x5-cm has none yet — its carrier's pinout isn't defined.

pm9g45-specific notes:

- **Requires two baseboard modifications** (see `pm9g45.pairs`'s own
  header): connect `USART1_SHDN`/`USART2_SHDN`/`USART3_SHDN` to GND at
  `J16`, and remove `R91` and `R86` (bottom/top side respectively) to
  free `PB5` and `PE31` for testing.
- **J14 is deliberately not used**: its pins are the raw EBI/memory bus
  (`D0-D15`, `A0-A10`, `NCS1`, `WE/WR0`, `NRD`, `BS1/WR1`, `BS3/WR3`),
  confirmed against the production kernel dts to be the live NAND
  interface this SoM boots and runs from (`pm9g45.dts`'s
  `nand-controller` is enabled with `pinctrl_nand_cs`/`pinctrl_nand_rb`,
  and `at91sam9g45.dtsi`'s EBI/NAND bus muxing covers the same physical
  pins) — not a spare expansion port.
- **`PB12`/`PB13` (J12 row 7) are excluded**: `dbgu` console (RXD/TXD),
  needed for modtest's own logging.
- **`PD0`/`PD8` (J13 rows 9/10) are excluded**: USB0/USB1
  `atmel,vbus-gpio` (see the USB VBUS patch below) — actively driven by
  the kernel, not free.
- **`PD30`/`PD29` (J13 row 17) are tested**: `PD30` is `led0` (see the
  same patch) in production; `pm9g45-modtest.dts` disables it (see its
  own comment there) to free the pin, no jumper needed since row 17 is
  a normal adjacent pair on the header.
- **`PD31`/`PE31` (J12 pins 38/36) need an external jumper**: each is
  `NC`-paired with its own row partner on the header itself (pin35-36
  is `NC`/`PE31`, pin37-38 is `NC`/`PD31`), so testing them as a pair
  needs a jumper bridging pins 36 and 38 directly, on top of the `R86`
  removal above. `pm9g45-modtest.dts` also disables `led1` (see below)
  to free `PD31`.
- **`PB2`/`PB3` (J12 row 5) are tested but not in the pinctrl hog**:
  `PB3` is `SPI0_NPCS0`, permanently pulled to 3.3V via a 100kΩ
  resistor (`R17`) on the SoM itself, for the onboard SPI DataFlash
  footprint's chip-select (`AT45DB321E`/`AT45DB321D`/`AT25DF321A`,
  three alternate parts on the `CPU_IO_SPI_FLASH.SchDoc` sheet) —
  populated on every unit regardless of whether that flash chip itself
  is fitted (not visible in the production kernel dts, since nothing
  there references SPI0). That fixed pull-up already agrees with this
  board's pull-up convention (below), so it does the hog's job on its
  own.
- **`chip=`/`offset=` mapping**: same `PA`→`gpiochip0` ... `PE`→
  `gpiochip4` convention as sama5d3x-cm. Confirmed on real hardware
  via `gpioinfo` (line names `pioA0`.. `pioE31` match this numbering
  exactly) despite the AT91SAM9G45 being an older SoC generation
  (ARM926EJ-S / `atmel,at91rm9200-gpio` driver) than sama5d3x-cm's
  Cortex-A5 `pinctrl-at91` driver.
- **`extbias=up` on every row, via a test-only dts**: gpiotest's own
  runtime bias request (`intbias=`) has no effect on this SoC's
  pinctrl driver (`atmel,at91rm9200-pinctrl`, `pinctrl-at91.c`), same
  conclusion as sama5d3x-cm, so `board/ronetix/pm9g45/dts/
  pm9g45-modtest.dts` defines a boot-time pinctrl hog instead. Unlike
  sama5d3x-cm's hog, it's **pull-up**, not pull-down: per the
  Microchip AT91SAM9G45 datasheet (doc6438E), Table 46-2 "DC
  Characteristics" only lists an `RPULLUP` row (typ. 75kΩ) for general
  PIO lines, and chapter 29.4's only bias-control section is "29.4.1
  Pull-up Resistor Control" — this chip has no internal pull-down at
  all on PA/PB/PD/PE lines, unlike sama5d3x-cm's SoC. Every row is
  marked `extbias=up` to match. Unlike sama5d3x-cm, every peripheral
  this board's production dts enables stays enabled in the test dts
  too — nothing needed disabling, since `pm9g45.pairs` was already
  built to avoid every pin those peripherals claim (see the exclusions
  above); the test dts is a straight copy of `pm9g45.dts` (patches
  replicated by hand — see below) plus the hog.

sama5d3x-cm-specific notes:

- **This map is for `ronetix_sama5d3x_cm_test_defconfig` only, not
  `ronetix_sama5d3x_cm_defconfig`**: it assumes the test-only device tree
  (`board/ronetix/sama5d3x-cm/dts/sama5d35ek-modtest.dts`) is what's
  booted. That dts disables several peripherals this carrier doesn't
  populate or doesn't need for the test image (`i2c1`, `macb1`,
  `mmc0`/`mmc1`, `can0`, `usart1`, `adc0`), specifically so their pins
  are free for this loopback test — see the dts file's own comments
  for the reasoning behind each one. `ronetix_sama5d3x_cm_defconfig` itself
  still boots stock `sama5d35ek.dts` unmodified and carries no
  modtest/test-dts settings at all; production and test are two fully
  separate images built from `configs/ronetix_sama5d3x_cm_test_defconfig` and
  `configs/ronetix_sama5d3x_cm_defconfig` respectively.
- **`chip=`/`offset=` mapping**: `PA`→`gpiochip0` ... `PE`→`gpiochip4`,
  offset = the number after the port letter (e.g. `PE24` = `gpiochip4`
  offset 24). Confirmed against a real `gpioinfo` dump on hardware.
- **`PB13`/`PD8` (J16 row 5) are excluded**, not freed: `PB13` is
  macb0's real eth0 RGMII `GRXER` signal, and the test dts's pinctrl
  pull-down hog (below) would otherwise claim it before macb0 can
  probe, taking eth0 down entirely. `PD8` has no partner without it.
- **Pull-down hog**: this carrier has no board pull-up/pull-down
  resistors on any of these nets, so `sama5d35ek-modtest.dts` defines
  a pinctrl group covering every pin in this file as plain GPIO with
  an actively enabled pull-down, applied automatically at boot via the
  pin controller's own "hog" mechanism (`pinctrl_claim_hogs()` in
  `drivers/pinctrl/core.c`) rather than a runtime `gpiotest` request —
  AT91's gpiochip driver has no live per-request bias support, so a
  static, boot-time pinctrl configuration is the only mechanism that
  actually works here.
- **`extbias=down` on every row**: since the pull-down comes from the
  dts, not from `gpiotest` itself, each row is marked `extbias=down`
  (a "board resistor" `gpiotest` doesn't manage, just needs to know
  about) rather than `intbias=down` (which would ask the tool to
  request a live pull that this SoC's gpiochip driver can't actually
  honor). This tells `gpiotest` to rely only on the high phase for its
  short/open checks on these pins.
- `J15` row 7 (`PD28`) is also `USB_A_OC#` (USB-A overcurrent sense)
  per the schematic — nothing currently claims it in Linux, but driving
  it as a test GPIO will interact with the USB-A power-switch
  overcurrent logic.

Operational note: building a single package target (e.g. `make
modtest`) populates `target/` but does **not** regenerate the final
flashable images (`rootfs.ubi`/`rootfs.ubifs`) — those are only
rebuilt by a full, plain `make`. Rebuild the full image before
reflashing after changing a single package.

## pm9g45

| Component | Source | Version pinned |
|---|---|---|
| Kernel | `https://github.com/linux4microchip/linux.git` | commit `c5ee3b5209256990ae272d97b69103e3289f2190` (tip of `linux-6.6-mchp` as of 2026-09-14) |
| U-Boot | `https://github.com/linux4sam/u-boot-at91.git` | commit `ffe4012789d5742fdd96c0e238138b1e83e4f460` (tip of `u-boot-2024.07-mchp` as of 2026-09-14) |
| AT91Bootstrap3 | `https://github.com/ronetix/at91bootstrap.git` | commit `e4aa5e99d57aad895a5076f8e82b7492de7ac9e2` (branch `at91bootstrap-3.10.4_rnx`), defconfig `pm9g45_nf_uboot` (`contrib/board/ronetix/pm9g45/`) |

Kernel, U-Boot and AT91Bootstrap3 are downloaded as GitHub tarballs of a
fixed commit (`$(call github,...)` in the defconfig), checked against the
`.hash` files in `patches/`. To move forward: pick a new commit, update
the defconfig and the `.hash` file, verify a build, then test on hardware.

Patches (4, all verified to apply cleanly against the pinned base):

- `patches/linux/0001-dts-microchip-pm9g45.dts-modify-partition-table.patch`
  — changes `arch/arm/boot/dts/microchip/pm9g45.dts`'s NAND partition
  layout from the stock barebox-oriented table to a U-Boot-oriented one
  (u-boot/env/env2/dtb/kernel/rootfs).
- `patches/uboot/0001-configs-pm9g45_defconfig-modify-to-boot-Linux-kernel.patch`
  — changes `CONFIG_BOOTARGS`/`CONFIG_BOOTCOMMAND` in
  `configs/pm9g45_defconfig` to boot a UBIFS rootfs instead of JFFS2.
- `patches/linux/0004-scripts-unifdef-avoid-constexpr-keyword.patch`
  (see "Patches" above).
- `patches/linux/0002-dts-microchip-pm9g45.dts-fix-led0-gpio-add-usb-vbus.patch`
  — two fixes to `pm9g45.dts`, derived from the PM9G45/BB9G45
  schematics (`pm9g45_Variant_Industrial_Schematic.PDF` for the SoM,
  `bb9g45-sch.pdf` for the baseboard):
  - `led0`'s gpio was `&pioD 0`. Per the baseboard schematic (sheet 4,
    "MMC, ETH, USB"), PD0 is actually the enable pin for `U10`
    (`AP2142AS`, a TPS2042-compatible dual USB power switch) channel 1,
    which supplies VBUS to `J10` "USB Host A" — not an LED. Moved to
    `&pioD 30`, which is otherwise unused in this dts.
  - Added `atmel,vbus-gpio = <&pioD 0 GPIO_ACTIVE_LOW &pioD 8
    GPIO_ACTIVE_LOW>;` to `usb0` (OHCI, `num-ports = <2>`), so the
    kernel actively drives both channels of `U10`: PD0 enables VBUS
    for `J10` "USB Host A" (USB-A), PD8 enables VBUS for `J3` "USB
    Micro-AB" (USB-B, host/device, per the SoM schematic's
    `HDPB`/`HDMB` labeling). `usb1` (EHCI) has no `atmel,vbus-gpio` of
    its own — it shares the same physical VBUS with `usb0` via the
    OHCI companion-controller model, same pattern as the upstream
    `at91sam9m10g45ek.dts` reference board.
  - Polarity is `GPIO_ACTIVE_LOW` — the switch IC's `EN` pins are
    active-low. Confirmed on real hardware: both USB-A and USB-B work
    correctly.
- `patches/linux/0003-dts-microchip-pm9g45.dts-add-ds2401-onewire.patch`
  — adds a `w1-gpio` node (`compatible = "w1-gpio"; gpios = <&pioA 31
  (GPIO_ACTIVE_HIGH | GPIO_OPEN_DRAIN)>;`) for the SoM's onboard DS2401
  serial-number chip (`U16`, "SERIAL NUMBER CHIP" on the `ETH.SchDoc`
  sheet — present, not marked DNP, in both
  `pm9g45_Variant_Standard_Schematic.PDF` and
  `pm9g45_Variant_Industrial_Schematic.PDF`, so this looks like a
  standard, always-populated component rather than a per-variant
  option), pulled up via a 2.2kΩ resistor (`R81`) to `VCC_3V3`.
  `GPIO_OPEN_DRAIN` matches how
  `w1-gpio.c` actually requests the pin (`GPIOD_OUT_LOW_OPEN_DRAIN` —
  a 1-Wire master must only pull the line low or release it, never
  drive it high, since the bus is shared and relies on the pull-up for
  its high state); without it, gpiolib silently enforces open-drain in
  software anyway and logs a "please flag it properly in DT" warning.
  `PA31` isn't used anywhere else in this dts or exposed on any BB9G45
  header, so this has no interaction with the `gpio` check's J12/J13
  pin map. Needs `board/ronetix/pm9g45/linux-w1.config` (`CONFIG_W1`,
  `CONFIG_W1_MASTER_GPIO`) merged in via
  `BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES` — no `CONFIG_W1_SLAVE_*` is
  needed, since DS2401 (family `0x01`) carries no data beyond its own
  ROM ID, which the w1 core exposes generically. Confirmed on real
  hardware: enumerates as `01-xxxxxxxxxxxx` under
  `/sys/bus/w1/devices/`.

`configs/ronetix_pm9g45_test_defconfig` builds **two** test-only dtbs from two
dts sources, `board/ronetix/pm9g45/dts/pm9g45-modtest.dts` and
`pm9g45-modtest-w1.dts` (see "modtest" above for why two — in short,
`-w1` adds the `onewire` node to also exercise the SoM's onboard
DS2401 chip, the other omits it; `modtest`'s own `onewire` check
auto-adapts to whichever is flashed). Both dtbs land in `images/`
(`BR2_LINUX_KERNEL_CUSTOM_DTS_PATH` takes a space-separated list, one
`.dtb` per `.dts` — a stock Buildroot mechanism, not something specific
to this tree); flash `-w1` for the onewire check, or the other to skip
it.
`ronetix_pm9g45_test_defconfig` also autostarts modtest at boot and brings up
eth0 via DHCP automatically — otherwise identical to
`ronetix_pm9g45_defconfig`. Each test dts's own header comment explains why it
exists and how it relates to this board's dts-modifying patches above
(both replicated into `pm9g45-modtest.dts` by hand, all three into
`pm9g45-modtest-w1.dts`, since they're built standalone and never go
through the patch queue).

The SoM does have a real `mmc0` slot (`pm9g45.dts`'s `mmc0` node,
already `status = "okay"` in production, 4-bit bus, `cd-gpios` on
`PD6`) — confirmed on real hardware with a card fitted: enumerates as
`mmcblk0`. `pm9g45.env` sets `MMC_DEV=/dev/mmcblk0` accordingly, so
modtest's `mmc` check runs on this board (see "modtest" above for what
that check does).

## sama5d3x-cm

| Component | Source | Version pinned |
|---|---|---|
| Kernel | `https://github.com/linux4microchip/linux.git` | commit `c5ee3b5209256990ae272d97b69103e3289f2190` (`linux-6.6-mchp`, 6.6.64, same as pm9g45 and sam9x5-cm; until 2026-12 this board used tag `linux4microchip-2021.10`, Linux 5.10.80; re-verify on hardware) |
| U-Boot | `https://github.com/linux4sam/u-boot-at91.git` | commit `ffe4012789d5742fdd96c0e238138b1e83e4f460` (same as pm9g45; was the floating branch `u-boot-2024.07-mchp`, re-verify on hardware) |
| AT91Bootstrap3 | `https://github.com/ronetix/at91bootstrap.git` | commit `e4aa5e99d57aad895a5076f8e82b7492de7ac9e2` (branch `at91bootstrap-3.10.4_rnx`), defconfig `sama5d3x_cm_nf_uboot` (`contrib/board/ronetix/sama5d3x_cm/`) |

- **NAND ECC DT binding**: `sama5d3xcm.dtsi` (in `arch/arm/boot/dts/microchip/` since 6.x) uses
  the generic NAND ECC bindings (`nand-ecc-strength` /
  `nand-ecc-step-size`), not the older Atmel-specific
  `atmel,pmecc-cap` properties. `patches/linux/0001-...patch` sets
  `nand-ecc-strength` from `4` to `8`, matching this SoC's PMECC
  hardware engine — the kernel and U-Boot sides need to agree with
  each other and with what the engine supports, which
  `CONFIG_PMECC_CORRECT_BITS_8=y` in the AT91Bootstrap3 defconfig
  cross-checks.
- **AT91Bootstrap3 board directory is `sama5d3x_cm`, not
  `sama5d3x_cmp`**: `BR2_TARGET_AT91BOOTSTRAP3_DEFCONFIG` points at
  `contrib/board/ronetix/sama5d3x_cm/sama5d3x_cm_nf_uboot_defconfig`.
  `board/sama5d3x_cmp/` (trailing `p`, "CM Plus") is a different,
  unrelated upstream board with a similar name.

Patches (3 kernel + 4 U-Boot):

- `patches/linux/0001-sama5d3xcm.dtsi-change-NAND-ECC-strength-from-4-to-8.patch`
  — see above.
- `patches/linux/0003-scripts-unifdef-avoid-constexpr-keyword.patch`
  (see "Patches" above).
- `patches/uboot/0001-configs-sama5d3xek_nandflash_defconfig-change-NAND-E.patch`
  — `CONFIG_PMECC_CAP=4` → `=8`, the U-Boot-side counterpart to the
  kernel dtsi change.
- `patches/uboot/0002-sama5d3xek_nandflash_defconfig-add-random-MAC-addres.patch`
  — adds `CONFIG_NET_RANDOM_ETHADDR=y`, `CONFIG_PHY_MICREL=y`,
  `CONFIG_PHY_MICREL_KSZ90X1=y` (the Microchip KSZ9131 PHY is a
  `KSZ90X1`-family part in this driver's naming).
- `patches/uboot/0003-configs-sama5d3xek_nandflash_defconfig-select-UBI-s-.patch`
  — changes the stock bootargs' `ubi.mtd=6` (a numeric MTD index) to
  `ubi.mtd=rootfs` (the mtdparts partition name). A SPI-NOR chip on
  this module probes before the NAND controller and claims global
  mtd0, shifting every NAND partition's index up by one, so a numeric
  index points at the wrong partition depending on probe order; the
  named lookup is correct regardless of what else probes first.
- `patches/linux/0002-sama5d3xmb_gmac.dtsi-use-rgmii-id-phy-mode-for-the-K.patch`
  — changes `phy-mode` from `"rgmii"` to `"rgmii-id"` for the GMAC PHY
  (Microchip KSZ9131). The KSZ9131 driver
  (`ksz9131_config_init()`) needs `rgmii-id` to enable its own
  internal RX+TX delay lines; the stock dtsi's `*-skew-ps` properties
  are specific to the KSZ9021 PHY driver's binding and aren't read by
  the KSZ9131 driver at all. This board has no external PCB-level
  delay compensation (RC-only PHY reset, no reset GPIO), so the
  internal delay lines are required for the RGMII data path to be
  correctly aligned. Confirmed on real hardware.
- `patches/uboot/0004-arch-dts-sama5d3xcm.dtsi-use-rgmii-id-phy-mode-for-t.patch`
  — the same `rgmii-id` fix, on the U-Boot side. U-Boot vendors two
  parallel device-tree source trees for this board
  (`dts/upstream/src/arm/microchip/`, used only when
  `CONFIG_OF_UPSTREAM` is selected, and the older, U-Boot-only
  `arch/arm/dts/`); `sama5d3xek_nandflash_defconfig` does not select
  `CONFIG_OF_UPSTREAM`, so `arch/arm/dts/sama5d3xcm.dtsi` is the file
  that actually matters here. Confirmed on real hardware: `tftp` at
  the U-Boot prompt completes cleanly at `1000Mbps full-duplex`.

**Status: NAND boot, rootfs mount, Linux-side Ethernet, and U-Boot-side
Ethernet all confirmed working on real sama5d3x-cm hardware. modtest's
`ronetix_sama5d3x_cm_test_defconfig` image, with its GPIO loopback test and
functional checks, confirmed working end-to-end on real hardware.**

**Variant without Ethernet PHY:** the production image
(`ronetix_sama5d3x_cm_defconfig`) is the same for both variants; on a
board without PHY eth0 just stays down. For production testing there are
two images: `ronetix_sama5d3x_cm_test_defconfig` (with PHY) and
`ronetix_sama5d3x_cm_nophy_test_defconfig` (without PHY). Both use
`sama5d35ek-modtest.dts` with eth0 enabled, so the nophy image can verify
that no PHY is present; it sets `BR2_PACKAGE_MODTEST_ETH_NO_PHY` and has
no DHCP at boot (see the **eth** check above).

## sam9x5-cm

| Component | Source | Version pinned |
|---|---|---|
| Kernel | `https://github.com/linux4microchip/linux.git` | commit `c5ee3b5209256990ae272d97b69103e3289f2190` (same repo/branch as pm9g45; verified built+booted on real AT91SAM9X35 hardware) |
| U-Boot | `https://github.com/linux4sam/u-boot-at91.git` | commit `ffe4012789d5742fdd96c0e238138b1e83e4f460` (`u-boot-2024.07-mchp` branch tip, same commit as pm9g45; verified built+booted on real sam9x5-cm hardware) |
| AT91Bootstrap3 | `https://github.com/ronetix/at91bootstrap.git` | commit `e4aa5e99d57aad895a5076f8e82b7492de7ac9e2` (branch `at91bootstrap-3.10.4_rnx`), defconfig `sam9x5_cm_nf_uboot` (`contrib/board/ronetix/sam9x5_cm/`) |

Derived from the wiki
(`https://wiki.ronetix.at/index.php?title=SAM9X5-CM`) plus a real,
already-built reference tree, whose exact
`BR2_TARGET_AT91BOOTSTRAP3_DEFCONFIG` / `BR2_TARGET_UBOOT_BOARD_DEFCONFIG`
values were carried over verbatim.

- **AT91SAM9x5 is a 5-chip family sharing one board** (G15/G25/G35/X25/
  X35, pin-compatible). The kernel image is identical across all five
  — the SoC variant is detected at runtime — but each needs its own
  device tree. `BR2_LINUX_KERNEL_INTREE_DTS_NAME` builds device trees
  for all five so no single physical variant needs to be known up
  front.
- **No runtime DTB auto-selection on this (NAND) boot path**.
  AT91Bootstrap3's `contrib/board/ronetix/sam9x5_cm/sam9x5_cm.c` has an
  `at91_board_set_dtb_name()` function that reads an on-module ID
  EEPROM and picks the matching dtb name automatically, but it's
  compiled only `#ifdef CONFIG_SDCARD`, and this defconfig uses
  `CONFIG_NANDFLASH=y`. U-Boot's `at91sam9x5ek_nandflash_defconfig`
  picks a device tree at build time via `CONFIG_DEFAULT_DEVICE_TREE`;
  real hardware is **X35** (`at91sam9x35ek`), overridden by the patch
  below to match. Linux itself doesn't depend on this: it gets its own
  device tree from a separate NAND `dtb` partition via a raw
  `nand read` in `CONFIG_BOOTCOMMAND`, independent of U-Boot's
  compiled-in default.
- U-Boot patch:
  - `patches/uboot/0001-configs-at91sam9x5ek_nandflash_defconfig-fix-dt-and-mac.patch`
    — two changes to `configs/at91sam9x5ek_nandflash_defconfig`,
    confirmed on real hardware:
    - `CONFIG_DEFAULT_DEVICE_TREE` `"at91sam9g35ek"` →
      `"at91sam9x35ek"`, per the real chip variant above.
    - Adds `CONFIG_NET_RANDOM_ETHADDR=y`, same rationale as the
      sama5d3x-cm counterpart: without it, networking has no MAC
      address unless `ethaddr` is already set in the U-Boot
      environment.
- Kernel patch:
  - `patches/linux/0001-scripts-unifdef-avoid-constexpr-keyword.patch`
    (see "Patches" above) — needed because this board
    shares pm9g45's kernel repo/branch (`linux4microchip/linux`,
    `linux-6.6-mchp`).

## imx93-smarc

| Component | Source | Version pinned |
|---|---|---|
| Kernel | `https://github.com/ronetix/linux` | commit `bb271112799eb485bf98663a9e9ad83038dc7182` (Ronetix 6.18 kernel, branch `ronetix/6.18-1.0.x-imx`) |
| U-Boot | `https://github.com/ronetix/u-boot` | commit `9480058f5fc0421e0de2103bcf09feb76f8b44e6`, defconfig `imx93-rnx_smarc_2gb` |
| ATF | `https://github.com/nxp-imx/imx-atf` | tag `lf-6.18.54-2.2.0` |

- Toolchain: built by Buildroot (glibc, kernel headers 6.18).
- No kernel patches: the fixes are in the Ronetix kernel branch
  `ronetix/6.18-1.0.x-imx`. Its device tree serves both SoM variants
  (with and without WiFi): it has no PMIC interrupt, since that goes
  through the PCAL6416 GPIO expander, which the variant without WiFi
  does not have. On that variant the kernel still reports the missing
  expander (`pca953x 1-0020 ... error -5`) and the WiFi power sequence
  waiting for it, which is harmless.
- `sdcard.img` (genimage): `flash.bin` at 32 KiB, GPT partition `root` at
  8 MiB; the kernel finds the root filesystem by `PARTLABEL=root`
  (`rootfs-overlay/boot/extlinux/extlinux.conf`). The U-Boot environment
  is at 7 MiB.
- `S03growfs` / `ronetix-growfs` grow the root partition and filesystem
  to the size of the eMMC at first boot.
- `ronetix-firmware-bcm43752` installs the BCM43752 WiFi/BT firmware from
  `github.com/ronetix/linux-firmware` (proprietary, not redistributable).
- For Buildroot mainline, the kernel and U-Boot will move to the mainline
  trees once the RNX-iMX93-SMARC support is merged there.
