#!/bin/bash
set -e

# =====================================================================
# Ronetix Buildroot build script (convenience wrapper only)
#
# Expected directory structure:
#
# <workdir>/
# ├── buildroot-2026.11/        vanilla Buildroot (BUILDROOT_DIR)
# ├── br2-external-ronetix/     this tree (BR2_EXTERNAL)
# └── output-<board>/           created automatically, one per defconfig
#
# Environment:
#   BUILDROOT_DIR   Buildroot source (default: ../buildroot-2026.11)
#   BR2_FRAGMENT    optional config fragment merged into a new output
#                   directory, e.g. to use a prebuilt external toolchain
#
# Usage:
#   ./build.sh --help
#   ./build.sh ronetix_sama5d3x_cm_defconfig
#   ./build.sh ronetix_sama5d3x_cm_defconfig linux-rebuild
# =====================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOP_DIR="$(dirname "$SCRIPT_DIR")"
BUILDROOT_DIR="${BUILDROOT_DIR:-$TOP_DIR/buildroot-2026.11}"

usage() {
    local name cfg
    name="$(basename "$0")"

    cat <<EOF
Usage: $name [-h|--help] DEFCONFIG [MAKE_TARGET...]

Build a Ronetix Buildroot image using the BR2_EXTERNAL tree in
$SCRIPT_DIR

Arguments:
  DEFCONFIG      Buildroot defconfig to use. Output goes to
                 ../output-<board>, where <board> is the defconfig name
                 without the "ronetix_" prefix and "_defconfig" suffix.
  MAKE_TARGET    Optional Buildroot make targets (e.g. linux-rebuild,
                 menuconfig, clean). Without targets, the full image is built.

Environment:
  BUILDROOT_DIR  Buildroot source tree (default: $BUILDROOT_DIR)
  BR2_FRAGMENT   Config fragment merged when an output directory is
                 first configured (e.g. a prebuilt external toolchain).

Available defconfigs:
EOF
    for cfg in "$SCRIPT_DIR"/configs/*_defconfig; do
        [ -e "$cfg" ] && printf '  %s\n' "$(basename "$cfg")"
    done
}

case "$1" in
    -h|--help) usage; exit 0 ;;
    "")        usage; exit 1 ;;
esac

DEFCONFIG="$1"
if [ ! -f "$SCRIPT_DIR/configs/$DEFCONFIG" ]; then
    echo "Error: $DEFCONFIG not found in $SCRIPT_DIR/configs" >&2
    exit 1
fi

BOARD="${DEFCONFIG%_defconfig}"
BOARD="${BOARD#ronetix_}"
O="$TOP_DIR/output-${BOARD}"
export BR2_EXTERNAL="$SCRIPT_DIR"

if [ ! -f "$BUILDROOT_DIR/Makefile" ]; then
    echo "Error: Buildroot Makefile not found in $BUILDROOT_DIR" >&2
    exit 1
fi

echo "============================================================"
echo "Ronetix Buildroot Build"
echo "============================================================"
echo "Defconfig:    $DEFCONFIG"
echo "BR2_EXTERNAL: $BR2_EXTERNAL"
echo "Buildroot:    $BUILDROOT_DIR"
echo "Output:       $O"
[ -n "$BR2_FRAGMENT" ] && echo "Fragment:     $BR2_FRAGMENT"
echo "============================================================"

# Configure a new output directory once; later runs keep its .config.
# To reapply a changed defconfig, run the defconfig target manually.
if [ ! -f "$O/.config" ]; then
    echo "Initializing Buildroot configuration: $DEFCONFIG"
    make -C "$BUILDROOT_DIR" O="$O" "$DEFCONFIG"
    if [ -n "$BR2_FRAGMENT" ]; then
        cat "$BR2_FRAGMENT" >> "$O/.config"
        make -C "$BUILDROOT_DIR" O="$O" olddefconfig
    fi
else
    echo "Using existing Buildroot configuration: $O/.config"
fi

make -C "$BUILDROOT_DIR" O="$O" "${@:2}"
