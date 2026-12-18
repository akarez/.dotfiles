#!/usr/bin/env bash
# ============================================================================
# monitor-manager.sh  —  dynamic monitor + workspace manager for Hyprland
# ----------------------------------------------------------------------------
# Nothing is hardcoded. Everything is derived from the live monitor list and a
# small per-monitor profile (keyed by the monitor's *description*, which is
# stable across reconnects — unlike DP-4 / DP-5 names which can swap).
#
# States it handles:
#   A) laptop only (no external)          -> 1..10 on the laptop
#   B) laptop + external, lid OPEN        -> 1..9 on external, laptop = extra (ws 10)
#   C) external present,  lid CLOSED      -> laptop disabled, 1..10 on external
#   D) lid CLOSED, no external            -> keep laptop on (can't blank the only screen)
#
# Window migration (lid-close with windows on laptop, or unplugging the
# external) is handled automatically by Hyprland: disabling/removing a monitor
# relocates its workspaces to a surviving one. We then re-assert the mapping so
# everything lands where it belongs.
# ============================================================================
set -uo pipefail

# ---- where laptop sits relative to the external when docked (lid open) ------
LAPTOP_SIDE="right"          # right | left | below
# ---- state / profile storage (machine-local, not in dotfiles) --------------
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/hypr"
PROFILES="$STATE_DIR/monitors.json"
LID_FILE="$STATE_DIR/lid"
LOCK="$STATE_DIR/manager.lock"
mkdir -p "$STATE_DIR"
[[ -s "$PROFILES" ]] || echo '{}' > "$PROFILES"

log(){ printf '[mon-mgr] %s\n' "$*" >&2; }

# ---------------------------------------------------------------------------
# subcommand: record lid state, then fall through to apply
# ---------------------------------------------------------------------------
cmd="${1:-apply}"
case "$cmd" in
  lid-open)  echo open   > "$LID_FILE" ;;
  lid-close) echo closed > "$LID_FILE" ;;
  apply)     ;;
  set-mode)  : "${2:?usage: set-mode <monitor> <WxH@Hz|preferred>}" "${3:?}" ;;  # handled below
  set-scale) : "${2:?usage: set-scale <monitor> <scale>}" "${3:?}" ;;            # handled below
  *) log "unknown command: $cmd"; exit 1 ;;
esac
LID="$(cat "$LID_FILE" 2>/dev/null || echo open)"

# serialize: hotplug events can burst
exec 9>"$LOCK"
flock 9

# ---------------------------------------------------------------------------
# gather live monitor state
# ---------------------------------------------------------------------------
MONS="$(hyprctl monitors all -j)"
laptop="$(jq -r '[.[] | select(.name|test("^(eDP|LVDS)"))][0].name // empty' <<<"$MONS")"
mapfile -t externals < <(jq -r '.[] | select((.name|test("^(eDP|LVDS)"))|not) | .name' <<<"$MONS")
E="${#externals[@]}"

mon_field(){ jq -r --arg n "$1" --arg f "$2" '.[]|select(.name==$n)|.[$f]' <<<"$MONS"; }

# scale for a monitor: from profile (by description), else a sensible default
# that gets *written back* so you can fine-tune it later (Windows-style memory).
get_scale(){
  local name="$1" desc scale h tmp
  desc="$(mon_field "$name" description)"
  scale="$(jq -r --arg d "$desc" '.[$d].scale // empty' "$PROFILES")"
  if [[ -z "$scale" || "$scale" == "null" ]]; then
    if [[ "$name" =~ ^(eDP|LVDS) ]]; then
      scale=1.8                                   # retina laptop panel
    else
      h="$(mon_field "$name" height)"
      if   (( h >= 2160 )); then scale=1.5        # 4K
      else                       scale=1.0        # 1080p / 1440p
      fi
    fi
    tmp="$(mktemp)"
    jq --arg d "$desc" --argjson s "$scale" '.[$d].scale=$s' "$PROFILES" > "$tmp" && mv "$tmp" "$PROFILES"
    log "seeded profile: '$desc' scale=$scale"
  fi
  echo "$scale"
}
get_transform(){ local d; d="$(mon_field "$1" description)"; jq -r --arg d "$d" '.[$d].transform // 0' "$PROFILES"; }
# resolution+refresh for a monitor: from profile, else "preferred" (the EDID default)
get_mode(){ local d; d="$(mon_field "$1" description)"; jq -r --arg d "$d" '.[$d].mode // "preferred"' "$PROFILES"; }
# target pixel dims used for layout: from the chosen mode if explicit, else live
mon_w(){ local m; m="$(get_mode "$1")"; [[ "$m" =~ ^([0-9]+)x([0-9]+) ]] && echo "${BASH_REMATCH[1]}" || mon_field "$1" width; }
mon_h(){ local m; m="$(get_mode "$1")"; [[ "$m" =~ ^[0-9]+x([0-9]+) ]] && echo "${BASH_REMATCH[1]}" || mon_field "$1" height; }

# write a single field into the profile of a monitor (by its stable description)
profile_set(){ # <monitor-name> <field> <json-value>
  local name="$1" field="$2" val="$3" desc tmp
  desc="$(mon_field "$name" description)"
  if [[ -z "$desc" || "$desc" == "null" ]]; then log "no connected monitor named '$name'"; exit 1; fi
  tmp="$(mktemp)"
  jq --arg d "$desc" --arg f "$field" --argjson v "$val" '.[$d][$f]=$v' "$PROFILES" > "$tmp" && mv "$tmp" "$PROFILES"
  log "profile['$desc'].$field = $val"
}

# ---- handle the set-* subcommands, then fall through to a normal apply -------
case "$cmd" in
  set-mode)  profile_set "$2" mode  "$(jq -Rn --arg s "$3" '$s')" ;;
  set-scale) profile_set "$2" scale "$3" ;;
esac

# logical dimension = pixels / scale, rounded
logical(){ awk -v v="$1" -v s="$2" 'BEGIN{printf "%d", (v/s)+0.5}'; }

# is the laptop screen on for this state?
laptop_on=1
if [[ -n "$laptop" && "$LID" == "closed" && "$E" -ge 1 ]]; then laptop_on=0; fi
[[ -z "$laptop" ]] && laptop_on=0

# ---------------------------------------------------------------------------
# compute positions + build the monitor batch
# ---------------------------------------------------------------------------
declare -A POS              # name -> "XxY"
monbatch=""

place(){ # name x y  -> queue monitor keyword
  local name="$1" x="$2" y="$3" s t mode suf
  s="$(get_scale "$name")"; t="$(get_transform "$name")"; mode="$(get_mode "$name")"
  suf=""; [[ "$t" != "0" && "$t" != "null" ]] && suf=", transform = $t"
  monbatch+="hl.monitor({ output = \"${name}\", mode = \"${mode}\", position = \"${x}x${y}\", scale = ${s}${suf} }) "
  POS[$name]="${x}x${y}"
}

# lay externals left-to-right starting at 0,0
x=0; max_ext_h=0
for e in "${externals[@]}"; do
  s="$(get_scale "$e")"; w="$(mon_w "$e")"; h="$(mon_h "$e")"
  lw="$(logical "$w" "$s")"; lh="$(logical "$h" "$s")"
  place "$e" "$x" 0
  x=$(( x + lw )); (( lh > max_ext_h )) && max_ext_h=$lh
done
ext_total_w=$x

# place / disable the laptop
if [[ -n "$laptop" ]]; then
  if (( laptop_on )); then
    if (( E == 0 )); then
      place "$laptop" 0 0
    else
      ls="$(get_scale "$laptop")"; lw="$(logical "$(mon_w "$laptop")" "$ls")"
      case "$LAPTOP_SIDE" in
        right) place "$laptop" "$ext_total_w" 0 ;;
        below) place "$laptop" 0 "$max_ext_h" ;;
        left)  # shift externals right by laptop width, laptop at 0
               monbatch=""; declare -A POS=()
               place "$laptop" 0 0
               x=$lw
               for e in "${externals[@]}"; do
                 s="$(get_scale "$e")"; ew="$(logical "$(mon_w "$e")" "$s")"
                 place "$e" "$x" 0; x=$(( x + ew ))
               done ;;
        *)     place "$laptop" "$ext_total_w" 0 ;;
      esac
    fi
  else
    monbatch+="hl.monitor({ output = \"${laptop}\", disabled = true }) "
  fi
fi

# Hyprland >= 0.57 (Lua config): `hyprctl keyword` is gone; push rules via Lua.
# Re-issuing hl.monitor()/hl.workspace_rule() for the same target replaces the
# previous rule, same as the old keyword did.
hl_eval(){ local out; out="$(hyprctl eval "$1" 2>&1)"; [[ "$out" == "ok" ]] || log "hyprctl eval failed: $out"; }
[[ -n "$monbatch" ]] && hl_eval "$monbatch"

# ---------------------------------------------------------------------------
# decide workspace -> monitor mapping
# ---------------------------------------------------------------------------
declare -A WS2MON
if (( E == 0 )); then
  for i in $(seq 1 10); do WS2MON[$i]="$laptop"; done
else
  # distribute 1..9 across externals in contiguous chunks (handles 1 or N)
  for i in $(seq 1 9); do
    idx=$(( (i-1) * E / 9 ))
    WS2MON[$i]="${externals[$idx]}"
  done
  if (( laptop_on )); then WS2MON[10]="$laptop"; else WS2MON[10]="${externals[0]}"; fi
fi

# default-workspace rules (where a NEW workspace/window opens per monitor)
wsbatch=""
for i in $(seq 1 10); do
  m="${WS2MON[$i]}"; [[ -z "$m" ]] && continue
  rule="workspace = \"$i\", monitor = \"$m\""
  def=false
  if (( i == 1 )); then def=true; fi
  # make the laptop's extra (ws10) the default target on the laptop when docked
  if (( i == 10 && laptop_on && E >= 1 )); then def=true; fi
  wsbatch+="hl.workspace_rule({ ${rule}, default = ${def} }) "
done
hl_eval "$wsbatch"

# move EXISTING workspaces (carrying their windows) onto the right monitor
for id in $(hyprctl workspaces -j | jq -r '.[].id'); do
  (( id >= 1 && id <= 10 )) || continue          # skip special/negative
  m="${WS2MON[$id]}"; [[ -z "$m" ]] && continue
  hyprctl dispatch moveworkspacetomonitor "$id" "$m" >/dev/null 2>&1
done

layout=""; for n in "${!POS[@]}"; do layout+="$n@${POS[$n]} "; done
log "applied: lid=$LID externals=$E laptop_on=$laptop_on  [${layout:-none}]"
