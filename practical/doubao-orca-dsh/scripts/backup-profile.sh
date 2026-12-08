#!/usr/bin/env bash
# Back up DSH profile manifests before install/upgrade/uninstall.
# Copies only: package.json, pnpm-lock.yaml, cordis.patch.yml.
set -u
umask 077

ts=$(date +%Y%m%d-%H%M%S)
dest="$HOME/.dsh/backup/$ts"
mkdir -p "$dest"

for profile in dsh-tui acp; do
  src="$HOME/.dsh/profiles/$profile"
  [ -d "$src" ] || continue
  mkdir -p "$dest/$profile"
  for f in package.json pnpm-lock.yaml cordis.patch.yml; do
    [ -f "$src/$f" ] && cp "$src/$f" "$dest/$profile/$f"
  done
done

printf 'Backup written to %s\n' "$dest"
find "$dest" -maxdepth 3 -type f | sort
