# RONETIX – Buildroot External Tree

**Board support, custom configurations, and production test tools for Ronetix System-on-Modules.**

This repository provides a `BR2_EXTERNAL` tree for vanilla [Buildroot](https://buildroot.org).
All boards build on the same Buildroot release.

| Board | Description | Processor | Defconfig |
|:---|:---|:---|:---|
| **PM9G45** | Ronetix PM9G45 System-on-Module | Microchip AT91SAM9G45 | `ronetix_pm9g45_defconfig` |
| **SAM9X5-CM** | Ronetix SAM9X5-CM System-on-Module | Microchip AT91SAM9X5 (G15/G25/G35/X25/X35) | `ronetix_sam9x5_cm_defconfig` |
| **SAMA5D3X-CM** | Ronetix SAMA5D3X-CM System-on-Module | Microchip SAMA5D3 | `ronetix_sama5d3x_cm_defconfig` |
| **RNX-iMX93-SMARC** | Ronetix i.MX 93 SMARC System-on-Module | NXP i.MX 93 | `ronetix_imx93_smarc_defconfig` |

Production test images (`modtest`): `ronetix_pm9g45_test_defconfig`,
`ronetix_sama5d3x_cm_test_defconfig`, `ronetix_sama5d3x_cm_nophy_test_defconfig`.

### Compatibility

| Component | Version |
|:---|:---|
| Buildroot | `2026.11` |

> **Microchip Buildroot:** the previous version of this tree, for the
> three Microchip boards on `linux4microchip/buildroot-mchp`
> (linux4microchip-2026.04, Buildroot 2025.02.11), is kept on the branch
> [`buildroot-mchp-2026.04`](https://github.com/ronetix/br2-external-ronetix/tree/buildroot-mchp-2026.04).

> **Renamed defconfigs:** earlier versions of this tree were based on
> `linux4microchip/buildroot-mchp` and used names without the `ronetix_`
> prefix (e.g. `sama5d3x_cm_defconfig`). The new names match the Buildroot
> mainline naming scheme.

---

## 📁 Repository Structure

The layout follows Buildroot mainline, so a board can be submitted upstream
by copying its `board/ronetix/<board>/` directory and defconfig.

```text
br2-external-ronetix/
├── build.sh                    convenience wrapper, not needed by Buildroot
├── external.desc / external.mk / Config.in
├── configs/
│   └── ronetix_<board>[_test]_defconfig
├── board/ronetix/
│   ├── README.md               technical notes per board
│   └── <board>/
│       ├── readme.txt          build and flashing instructions
│       ├── patches/<package>/  patches and .hash files (BR2_GLOBAL_PATCH_DIR)
│       └── ...                 genimage.cfg, kernel fragments, test DTS, overlay
└── package/
    ├── modtest/                production test tool (Microchip boards)
    └── ronetix-firmware-bcm43752/  WiFi/BT firmware (RNX-iMX93-SMARC)
```

Every defconfig enables `BR2_DOWNLOAD_FORCE_CHECK_HASHES`: all kernel,
U-Boot, AT91Bootstrap3 and ATF sources are pinned tarballs with a hash in
`board/ronetix/<board>/patches/<package>/<package>.hash`.

---

## 🚀 Getting Started

### 1. Clone the repositories

```bash
mkdir ronetix && cd ronetix
git clone -b 2026.11 https://gitlab.com/buildroot.org/buildroot.git buildroot-2026.11
git clone https://github.com/ronetix/br2-external-ronetix.git
```

### 2. Build an image

```bash
cd buildroot-2026.11
make BR2_EXTERNAL=../br2-external-ronetix O=../output-sama5d3x_cm \
    ronetix_sama5d3x_cm_defconfig
make O=../output-sama5d3x_cm
```

The images are in `output-<board>/images/`. See
`board/ronetix/<board>/readme.txt` for what each file is and how to flash it.

### 3. Build using `build.sh`

```bash
./br2-external-ronetix/build.sh --help
./br2-external-ronetix/build.sh ronetix_sama5d3x_cm_defconfig
./br2-external-ronetix/build.sh ronetix_sama5d3x_cm_defconfig linux-rebuild
```

The output goes to `output-<board>` next to this repository, with
`<board>` being the defconfig name without `ronetix_` and `_defconfig`.
`BUILDROOT_DIR` selects another Buildroot tree, and `BR2_FRAGMENT` merges a
config fragment into a new output directory, e.g. to use a prebuilt
external toolchain for faster local builds.

---

## 🏗️ Design Philosophy

### Upstream First – Minimal Patches, Maximum Maintainability

The repository deliberately uses different integration strategies for the Linux kernel, U-Boot, and AT91Bootstrap3.

The goal is to keep board-specific changes small, transparent, and easy to maintain across upstream releases.

#### Linux Kernel (Microchip boards)

Based on the stock Microchip Linux kernel:

`linux4microchip/linux`

Only a small number of targeted patches are maintained, covering board-specific requirements such as:

- NAND ECC configuration.
- Device tree partition layouts.

#### U-Boot (Microchip boards)

Based on the stock AT91 U-Boot repository:

`linux4sam/u-boot-at91`

Ronetix-specific changes are maintained as small patches rather than a separate fork.

Typical changes include:

- Boot commands and boot arguments.
- PMECC configuration.
- Ethernet PHY and MAC options.

**Why patches instead of a fork?**

A comparison of the `u-boot-2024.07-mchp` branches confirmed that the Ronetix fork contains exactly three additional commits compared with the corresponding upstream branch.

These three commits are represented by the patches maintained in this repository.

This approach makes future U-Boot upgrades easier and avoids maintaining an unnecessary long-term fork.

#### AT91Bootstrap3

Unlike the kernel and U-Boot, AT91Bootstrap3 is referenced directly from the Ronetix repository:

- Repository: `https://github.com/ronetix/at91bootstrap.git`
- Branch: `at91bootstrap-3.10.4_rnx`

The Ronetix fork contains the actual low-level hardware initialization required by the SoMs, including:

- DDR initialization and timing.
- NAND initialization and timing.
- Pin multiplexing.
- Platform-specific hardware bring-up.

These changes are fundamental to the hardware platform and do not lend themselves to the same small-patch approach used for Linux and U-Boot.

**Summary**

| Component | Integration Strategy | Rationale |
|:---|:---|:---|
| Linux | Small patch series | Minimal board-specific changes |
| U-Boot | Small patch series | Avoid maintaining a separate fork |
| AT91Bootstrap3 | Ronetix Git fork | Contains fundamental low-level hardware initialization |

---

## 📦 Microchip External Packages (Optional)

Microchip maintains its own companion external tree,
`buildroot-external-microchip`. It is **not required** for the Ronetix
board configurations; it is only needed for additional Microchip packages.
Buildroot supports multiple external trees at the same time:

```bash
make BR2_EXTERNAL=../buildroot-external-microchip:../br2-external-ronetix \
    ronetix_pm9g45_defconfig O=../output-pm9g45
```

---

## 🎯 Buildroot Mainline

The production defconfigs are intended for submission to Buildroot
mainline, one board per patch series. Not intended for mainline:
the `*_test_defconfig` images, `modtest`, `build.sh`, and
`ronetix-firmware-bcm43752` (proprietary firmware).

---

## 📚 Further Documentation

**[`board/ronetix/README.md`](board/ronetix/README.md)** covers per-board
hardware and software details, patch descriptions and provenance,
AT91Bootstrap integration, the production test application (`modtest`)
and known limitations.

---

## 🏢 About Ronetix

**Ronetix GmbH** develops embedded hardware and software solutions, including ARM-based System-on-Modules, development platforms, and embedded debugging and programming tools.

🌐 [www.ronetix.at](https://ronetix.at)

