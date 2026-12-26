#!/usr/bin/env bash
# Summary: Firefox profiles
# Firefox profiles, each with its own Dock icon. Interactive, generic (no names in the repo).
#
#   mac-setup firefox            Wizard: create a profile (name, icon), then ask for another.
#   mac-setup firefox restore    Recreate every saved profile and its app (new Mac).
#   mac-setup firefox login [n]  Open profile(s) at the Sync sign-in page; you type the credentials.
#   mac-setup firefox list       Show saved profiles.
#
# Each profile is a classic named profile (own folder, launched with -P, own instance) plus a small
# app in ~/Applications whose icon is the one you chose. These profiles do NOT appear in Firefox's
# own Profiles menu. Your list lives in ~/.config/mac-setup/firefox-profiles (not in the repo):
# lines of "name|/path/to/icon.png" (icon optional). Back that file and your icons up yourself.
# macOS protects Firefox's data folder, so it is never read: Firefox is launched through `open`.
set -euo pipefail

PROG="${MAC_SETUP_PROG:-mac-setup firefox}"

CONF_DIR="$HOME/.config/mac-setup"
LIST="$CONF_DIR/firefox-profiles"
APPS="$HOME/Applications"
FF_APP="/Applications/Firefox.app"
FF_BIN="$FF_APP/Contents/MacOS/firefox"
SYNC_URL="about:preferences#sync"
IN="${SETUP_INPUT:-/dev/tty}"

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }
[[ -d "$FF_APP" ]] || die "Firefox not found (run mac-setup brew)"
mkdir -p "$CONF_DIR" "$APPS"; touch "$LIST"

valid() { [[ "$1" =~ ^[A-Za-z0-9_-]+$ ]]; }
saved() { grep -vE '^\s*(#|$)' "$LIST" || true; }
has()   { saved | cut -d'|' -f1 | grep -qx "$1"; }
ask()   { local a; read -r -p "$1" a <&3 || true; printf '%s' "$a"; }   # fd 3 = input
yes_no() {  # $1=prompt  $2=default (y|n)
  local a; a="$(ask "$1")"; a="${a:-$2}"; [[ "$a" =~ ^[Yy]$ ]]
}

# PNG -> .icns using tools built into macOS.
make_icns() {  # $1=png  $2=out.icns
  local png="$1" out="$2" set w h s
  [[ -f "$png" ]] || die "icon not found: $png"
  w="$(sips -g pixelWidth "$png" 2>/dev/null | awk '/pixelWidth/{print $2}')"
  h="$(sips -g pixelHeight "$png" 2>/dev/null | awk '/pixelHeight/{print $2}')"
  [[ -n "$w" && -n "$h" ]] || die "not a readable image: $png"
  [[ "$w" == "$h" ]] || echo "WARN: icon is ${w}x${h}, not square; it will look stretched" >&2
  set="$(mktemp -d)/icon.iconset"; mkdir -p "$set"
  for s in 16 32 128 256 512; do
    sips -z "$s" "$s" "$png" --out "$set/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$png" --out "$set/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$set" -o "$out"
}

# Builds ~/Applications/Firefox <name>.app launching that profile.
build_app() {  # $1=name  $2=icon png (optional)
  local name="$1" icon="${2:-}" app="$APPS/Firefox $1.app"
  rm -rf "$app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  if [[ -n "$icon" ]]; then make_icns "$icon" "$app/Contents/Resources/icon.icns"
  else cp "$FF_APP/Contents/Resources/firefox.icns" "$app/Contents/Resources/icon.icns" 2>/dev/null || true; fi
  cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Firefox $name</string>
  <key>CFBundleDisplayName</key><string>Firefox $name</string>
  <key>CFBundleIdentifier</key><string>local.macsetup.firefox.$name</string>
  <key>CFBundleExecutable</key><string>launcher</string>
  <key>CFBundleIconFile</key><string>icon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1</string>
</dict></plist>
PLIST
  printf '#!/bin/bash\nexec "%s" -P "%s" --no-remote "$@"\n' "$FF_BIN" "$name" > "$app/Contents/MacOS/launcher"
  chmod +x "$app/Contents/MacOS/launcher"
  codesign --force --sign - "$app" >/dev/null 2>&1 || true
  echo "app: $app"
}

create_profile() {
  # Firefox refuses to create a profile that already exists, so this is safe to repeat.
  open -W -n -a Firefox --args --no-remote -CreateProfile "$1" >/dev/null 2>&1 \
    && echo "profile '$1': create requested (verify in about:profiles)" \
    || echo "profile '$1': Firefox said it already exists or could not create it"
}

wizard() {
  yes_no "Create a Firefox profile? [Y/n] " y || { echo "Nothing to do."; return; }
  while true; do
    local name icon
    name="$(ask "  Profile name (letters, digits, - _): ")"
    valid "$name" || die "invalid name '$name'"
    has "$name" && die "profile '$name' is already saved"
    icon="$(ask "  Icon PNG path (Enter = Firefox's own icon): ")"
    icon="${icon/#\~/$HOME}"; icon="${icon//\\ / }"; icon="${icon%\"}"; icon="${icon#\"}"
    create_profile "$name"
    build_app "$name" "$icon"
    printf '%s|%s\n' "$name" "$icon" >> "$LIST"
    yes_no "Create another profile? [y/N] " n || break
  done
  echo; echo "Next:"; echo "  $PROG login      sign in to Firefox Sync in each profile"
  echo "  open ~/Applications   drag the apps to the Dock"
}

login_one() {
  info "Opening profile '$1' at the Sync sign-in page"
  open -na Firefox --args -P "$1" --no-remote "$SYNC_URL"
  read -r -p "    Sign in there, then press Enter to continue... " _ <&3 || true
}

case "${1:-}" in
  ""|new) exec 3<"$IN"; wizard ;;
  restore)
    [[ -n "$(saved)" ]] || die "no saved profiles in $LIST"
    exec 3<"$IN"
    saved | while IFS='|' read -r n icon; do
      create_profile "$n"; build_app "$n" "$icon"
    done
    echo; echo "Next: $PROG login" ;;
  login)
    exec 3<"$IN"; found=0
    while IFS='|' read -r n icon; do
      if [[ -z "${2:-}" || "${2:-}" == "$n" ]]; then login_one "$n" <&3; found=1; fi
    done < <(saved)
    [[ $found -eq 1 ]] || die "no saved profile${2:+ named '$2'}; run: $PROG"
    echo; echo "Done. Sync brings bookmarks, history, tabs and settings by itself." ;;
  list) saved | while IFS='|' read -r n icon; do echo "$n  ${icon:+(icon: $icon)}"; done ;;
  *) die "usage: $PROG [new] | restore | login [name] | list" ;;
esac
