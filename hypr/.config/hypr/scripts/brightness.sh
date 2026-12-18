#!/usr/bin/env bash
# ============================================================================
# brightness.sh — route the laptop's brightness keys to the right panel.
# ----------------------------------------------------------------------------
# The Apple Studio Display ignores DDC / sysfs backlight; its brightness is
# driven over USB-HID by `asdcontrol`. When the Studio Display is connected we
# steer the keys to it (that's the screen you're looking at when docked);
# otherwise we fall back to the laptop's intel_backlight via brightnessctl.
#
# Usage: brightness.sh up|down|get
# Tunables: STEP (percent) for both panels.
# ============================================================================
set -uo pipefail

STEP="${STEP:-5}"                     # percent per keypress
SD_VENDOR="05ac"                      # Apple
SD_PRODUCT="1118"                     # Studio Display (2022, 27")

dir="${1:-get}"

# --- find the hidraw node(s) that belong to the Studio Display --------------
# hidraw numbering isn't stable across reboots, so resolve by USB vendor/product.
sd_nodes(){
  local h dev usb
  for h in /sys/class/hidraw/hidraw*; do
    dev="$(readlink -f "$h/device" 2>/dev/null)" || continue
    usb="$dev"
    while [[ -n "$usb" && "$usb" != "/" ]]; do
      if [[ -r "$usb/idVendor" && -r "$usb/idProduct" ]]; then
        if [[ "$(cat "$usb/idVendor")" == "$SD_VENDOR" && \
              "$(cat "$usb/idProduct")" == "$SD_PRODUCT" ]]; then
          echo "/dev/$(basename "$h")"
          break
        fi
      fi
      usb="$(dirname "$usb")"
    done
  done
}

mapfile -t NODES < <(sd_nodes)

if [[ ${#NODES[@]} -gt 0 ]]; then
  # Apple Studio Display present -> asdcontrol (monitor-specific percentage step)
  case "$dir" in
    up)   asdcontrol --silent --brief "${NODES[@]}" "+${STEP}%" ;;
    down) asdcontrol --silent --brief "${NODES[@]}" -- "-${STEP}%" ;;
    get)  asdcontrol --brief "${NODES[@]}" ;;
    *)    echo "usage: $0 up|down|get" >&2; exit 1 ;;
  esac
else
  # laptop only -> intel_backlight
  case "$dir" in
    up)   brightnessctl s "${STEP}%+" ;;
    down) brightnessctl s "${STEP}%-" ;;
    get)  brightnessctl g ;;
    *)    echo "usage: $0 up|down|get" >&2; exit 1 ;;
  esac
fi
