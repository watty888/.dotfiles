#!/usr/bin/env bash
# Trim paru's AUR build cache. Run monthly by aur-cache-clean.timer.
# (paccache.timer only covers /var/cache/pacman/pkg, not this folder.)
#
#   clean-aur-cache.sh             clean now
#   clean-aur-cache.sh --dry-run   show what would be removed
#
# Keeps, for each app: the newest built package, the PKGBUILD files (including
# local edits to them) and any *.patch / *.diff. Removes older packages,
# downloaded sources and build folders; paru downloads those again if needed.

set -uo pipefail

CLONES="$HOME/.cache/paru/clone"
KEEP=1   # built packages to keep per app

mode=-r; clean=-dxffq
case "${1:-}" in
    "") ;;
    -n|--dry-run) mode=-d; clean=-dxffn ;;
    *) echo "usage: clean-aur-cache.sh [--dry-run]" >&2; exit 2 ;;
esac

command -v paccache >/dev/null || { echo "error: paccache not found (pacman-contrib)" >&2; exit 1; }
[ -d "$CLONES" ] || { echo "nothing to clean"; exit 0; }

before=$(du -sh "$CLONES" | cut -f1)
failed=0

for dir in "$CLONES"/*/; do
    dir=${dir%/}
    [ -d "$dir/.git" ] || continue

    # Never delete files from under a running install or build.
    while pgrep -x 'paru|makepkg|pacman' >/dev/null; do
        echo "package manager is running, waiting"
        sleep 60
    done

    echo "${dir##*/}:"
    paccache "$mode" -k "$KEEP" -c "$dir" || failed=1
    git -C "$dir" clean "$clean" -e '*.pkg.tar*' -e '*.patch' -e '*.diff' || failed=1
done

echo "AUR cache: $before before, $(du -sh "$CLONES" | cut -f1) after"
exit "$failed"
