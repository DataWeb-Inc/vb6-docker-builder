#!/usr/bin/env bash
# Download cd.rar and sp6.rar and extract them into media/ (producing
# media/cd and media/sp6), ready for build.sh.
#
# Usage:
#   ./extract-media.sh [dest]
#
# Environment:
#   VB6_MEDIA_URL  Base URL containing cd.rar and sp6.rar
#                  (default: https://pub-ae861286cc1f48beab4d2bbe81471595.r2.dev)
set -euo pipefail
cd "$(dirname "$0")"

MEDIA_URL="${VB6_MEDIA_URL:-https://pub-ae861286cc1f48beab4d2bbe81471595.r2.dev}"
MEDIA_URL="${MEDIA_URL%/}"
DEST="${1:-media}"

log() { echo "[extract-media] $*"; }

command -v curl >/dev/null 2>&1 || { echo "ERROR: curl is required." >&2; exit 1; }

# Find a tool that can unpack RAR5. Prefer unrar, then 7-Zip, then bsdtar.
UNRAR=""
for cmd in unrar; do
  command -v "$cmd" >/dev/null 2>&1 && UNRAR="$(command -v "$cmd")"
done
if [ -z "$UNRAR" ]; then
  for path in "/c/Program Files/WinRAR/UnRAR.exe" \
              "/c/Program Files (x86)/WinRAR/UnRAR.exe"; do
    [ -x "$path" ] && { UNRAR="$path"; break; }
  done
fi

SEVENZIP=""
if [ -z "$UNRAR" ]; then
  for cmd in 7zz 7z 7za; do
    command -v "$cmd" >/dev/null 2>&1 && { SEVENZIP="$(command -v "$cmd")"; break; }
  done
fi
if [ -z "$UNRAR" ] && [ -z "$SEVENZIP" ]; then
  for path in "/c/Program Files/7-Zip/7z.exe" \
              "/c/Program Files (x86)/7-Zip/7z.exe"; do
    [ -x "$path" ] && { SEVENZIP="$path"; break; }
  done
fi

if [ -z "$UNRAR" ] && [ -z "$SEVENZIP" ] && ! command -v bsdtar >/dev/null 2>&1; then
  echo "ERROR: no RAR extractor found." >&2
  echo "       Install unrar, 7-Zip, or bsdtar (libarchive)." >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

for name in cd sp6; do
  log "downloading $MEDIA_URL/$name.rar"
  curl -fL --retry 3 --connect-timeout 30 \
    -o "$TMP_DIR/$name.rar" "$MEDIA_URL/$name.rar"
done

mkdir -p "$DEST"

extract() {
  local archive="$1"
  log "extracting $(basename "$archive") -> $DEST/"
  if [ -n "$UNRAR" ]; then
    "$UNRAR" x -o+ -y "$archive" "$DEST/"
  elif [ -n "$SEVENZIP" ]; then
    "$SEVENZIP" x -y "-o$DEST" "$archive"
  else
    bsdtar -xf "$archive" -C "$DEST"
  fi
}

for name in cd sp6; do
  extract "$TMP_DIR/$name.rar"
done

for dir in cd sp6; do
  if [ ! -d "$DEST/$dir" ]; then
    echo "ERROR: extraction did not produce $DEST/$dir" >&2
    exit 1
  fi
done

log "done."
log "  cd : $(du -sh "$DEST/cd" 2>/dev/null | cut -f1)"
log "  sp6: $(du -sh "$DEST/sp6" 2>/dev/null | cut -f1)"
