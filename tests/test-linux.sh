#!/usr/bin/env bash
set -euo pipefail
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$repo/steam-deck/isaac-cpu-fix.sh"
# Match the two process names used by Wine/Proton without a long procps regex.
(
    pgrep() { [[ $1 == -ix && ${#2} -le 15 && $running =~ ^$2$ ]]; }
    for running in isaac-ng.exe isaac-ng; do
        if game_closed; then fail 'Running game ignored'; exit 1; fi
    done
    running=isaac-ng-test
    game_closed
)
# All remaining changes are confined to temporary fixtures.
game_closed() { :; }
test_dir=$(mktemp -d)
trap 'rm -rf -- "$test_dir"' EXIT
target="$test_dir/isaac-ng.exe"
# Minimal PE32 fixture: one raw-backed section containing both patch addresses.
truncate -s 16384 "$target"
printf '\x4d\x5a' | dd of="$target" conv=notrunc status=none
printf '\x80\x00\x00\x00' | dd of="$target" bs=1 seek=60 conv=notrunc status=none
printf '\x50\x45\x00\x00\x4c\x01\x01\x00' | dd of="$target" bs=1 seek=128 conv=notrunc status=none
printf '\xe0\x00' | dd of="$target" bs=1 seek=148 conv=notrunc status=none
printf '\x0b\x01' | dd of="$target" bs=1 seek=152 conv=notrunc status=none
printf '\x00\x00\x40\x00' | dd of="$target" bs=1 seek=180 conv=notrunc status=none
printf '\x00\xe0\x69\x00\x00\x30\x00\x00\x00\x02\x00\x00' | dd of="$target" bs=1 seek=388 conv=notrunc status=none
mutate "$target" original
production_hash=$ORIGINAL_HASH
[[ $(patch_state "$target") == unsupported ]]
# Tests inject only the synthetic fixture hash into the sourced library.
ORIGINAL_HASH=$(hash_file "$target")
[[ $(patch_state "$target") == original ]]
set_patch "$target" patched
[[ $(patch_state "$target") == patched ]]
set_patch "$target" patched
set_patch "$target" original
[[ $(hash_file "$target") == "$ORIGINAL_HASH" ]]
set_patch "$target" patched
printf '\x01' | dd of="$target" bs=1 seek=1024 conv=notrunc status=none
[[ $(patch_state "$target") == unsupported ]]
if set_patch "$target" original; then fail 'Tampered patch accepted'; exit 1; fi
printf 'not PE' > "$test_dir/invalid.exe"
[[ $(patch_state "$test_dir/invalid.exe") == unsupported ]]
# The modern install is a mod, even with brackets and spaces in the game path.
modern="$test_dir/Extra Library [2]"
mkdir -p "$modern"
game_exe="$modern/isaac-ng.exe"
printf 'demo game' > "$game_exe"
hash=$(hash_file "$game_exe")
ROOM_BUILDS[$hash]=1.9.7.22.J527
room_dir="$modern/mods/isaac-room-cache"
main install "$game_exe"
main apply "$game_exe"
[[ $(room_cache_state "$modern") == installed && $(hash_file "$game_exe") == "$hash" ]]
touch "$room_dir/disable.it"
main install "$game_exe"
[[ $(room_cache_state "$modern") == disabled ]]
printf 'local changes' > "$room_dir/main.lua"
if main install "$game_exe" || main uninstall "$game_exe"; then fail 'Changed file accepted'; exit 1; fi
[[ $(< "$room_dir/main.lua") == 'local changes' ]]
cp -- "$repo/isaac-room-cache/main.lua" "$room_dir/main.lua"
main uninstall "$game_exe"
main revert "$game_exe"
[[ ! -e $room_dir ]]
expected=${ROOM_FILES[metadata.xml]}
ROOM_FILES[metadata.xml]=wrong
if main install "$game_exe"; then fail 'Damaged payload accepted'; exit 1; fi
[[ -z $(find "$modern/mods" -mindepth 1 -print -quit) ]]
ROOM_FILES[metadata.xml]=$expected
ln -s "$test_dir" "$room_dir"
if main install "$game_exe"; then fail 'Symlink accepted'; exit 1; fi
unlink "$room_dir"
main install "$game_exe"
printf 'keep' > "$room_dir/custom"
printf 'different build' > "$game_exe"
main uninstall "$game_exe"
[[ $(< "$game_exe") == 'different build' && $(< "$room_dir/custom") == keep && ! -e $room_dir/main.lua ]]
if main install "$game_exe"; then fail 'Unsupported build accepted'; exit 1; fi
# Mock Steam completion and exercise the real downgrade copy and verification.
mkdir -p "$test_dir/steam/steamapps" "$test_dir/steam/logs" "$test_dir/depot/assets" "$test_dir/game/mods"
printf 'old build fixture' > "$test_dir/depot/isaac-ng.exe"
printf 'asset' > "$test_dir/depot/assets/a"
printf 'keep mod' > "$test_dir/game/mods/test"
printf 'new build fixture' > "$test_dir/game/isaac-ng.exe"
OLD_HASH=$(hash_file "$test_dir/depot/isaac-ng.exe")
export STEAM_ROOT="$test_dir/steam"
# Exercise Steam's usual alias, a stale folder and a second registered library.
(
    cd "$test_dir/steam"
    unset ISAAC_EXE
    extra="$test_dir/Library [2]"
    alias_path="$test_dir/client"
    ln -s "$STEAM_ROOT" "$alias_path"
    game_path='steamapps/common/The Binding of Isaac Rebirth/isaac-ng.exe'
    mkdir -p "$(dirname "$STEAM_ROOT/$game_path")" "$(dirname "$extra/$game_path")"
    printf '"path" "%s"\n' "$alias_path" "$extra" > "$STEAM_ROOT/steamapps/libraryfolders.vdf"
    if find_isaac; then fail 'Missing game accepted'; exit 1; fi
    touch "$STEAM_ROOT/$game_path"
    [[ $(find_isaac) == "$STEAM_ROOT/$game_path" ]]
    touch "$extra/$game_path" "$extra/steamapps/appmanifest_250900.acf"
    [[ $(find_isaac) == "$extra/$game_path" ]]
    touch "$STEAM_ROOT/steamapps/appmanifest_250900.acf"
    if find_isaac; then fail 'Ambiguous game accepted'; exit 1; fi
    [[ $(find_isaac "$alias_path/$game_path") == "$STEAM_ROOT/$game_path" ]]
)
pgrep() { [[ $* == '-x steam' ]]; }
steam() { local logged="$test_dir\\depot"; printf 'Depot download complete : "%s" (manifest %s)\n' "$logged" "$MANIFEST" >> "$STEAM_ROOT/logs/console_log.txt"; }
downgrade "$test_dir/game/isaac-ng.exe"
[[ $(hash_file "$test_dir/game/isaac-ng.exe") == "$OLD_HASH" && $(< "$test_dir/game/mods/test") == 'keep mod' ]]
unset -f pgrep steam
if [[ $# -gt 0 ]]; then
    ORIGINAL_HASH=$production_hash
    cp -- "$1" "$test_dir/real.exe"
    [[ $(patch_state "$test_dir/real.exe") == original ]]
    set_patch "$test_dir/real.exe" patched
    [[ $(patch_state "$test_dir/real.exe") == patched ]]
    set_patch "$test_dir/real.exe" original
    [[ $(hash_file "$test_dir/real.exe") == "$production_hash" ]]
    printf 'Real EXE temporary-copy round trip passed.\n'
fi
printf 'Linux tests passed (synthetic PE, tamper rejection, mocked downgrade).\n'
for interpreter in lua5.3 lua5.4 lua; do
    if command -v "$interpreter" >/dev/null; then
        (cd "$repo" && "$interpreter" tests/test-room-cache.lua)
        break
    fi
done
