#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Assemble Voice-Clipper-x86_64.AppImage from a release build.
# Run `cargo build --release` first; this only packages the result.
#
# Env:
#   VOSK_LIB     path to libvosk.so   (default: auto-detect Fedora / Debian / CI paths)
#   VERSION      version string       (default: read from Cargo.toml)
#   UPDATE_INFO  self-updater string  (optional; see the workflow for the format)
#   OUT_DIR      output directory     (default: dist)
#
# The AppImage bundles clipctl, the GUI, and libvosk. It deliberately does NOT
# bundle gpu-screen-recorder, pw-record or ffmpeg: they must run against the
# host's display server and PipeWire, so they belong to the host, not the pack.
set -euo pipefail
cd "$(dirname "$0")/../.."

VERSION="${VERSION:-$(grep -m1 '^version' Cargo.toml | cut -d'"' -f2)}"
VERSION="${VERSION#v}"
OUT_DIR="${OUT_DIR:-dist}"
# appimagetool insists on absolute paths.
APPDIR="$PWD/$OUT_DIR/Voice-Clipper.AppDir"
APPIMAGE="$PWD/$OUT_DIR/Voice-Clipper-x86_64.AppImage"

for bin in target/release/clipctl target/release/voice-clipper; do
    [ -x "$bin" ] || { echo "missing $bin — run: cargo build --release" >&2; exit 1; }
done

# --- find libvosk.so ---------------------------------------------------------
if [ -z "${VOSK_LIB:-}" ]; then
    for cand in /usr/lib64/libvosk.so /usr/lib/x86_64-linux-gnu/libvosk.so /usr/local/lib/libvosk.so; do
        [ -f "$cand" ] && VOSK_LIB="$cand" && break
    done
fi
[ -n "${VOSK_LIB:-}" ] && [ -f "$VOSK_LIB" ] || { echo "libvosk.so not found; set VOSK_LIB" >&2; exit 1; }
echo "using $VOSK_LIB"

# --- assemble the AppDir -----------------------------------------------------
rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/lib" "$APPDIR/icons/64x64"
cp target/release/clipctl target/release/voice-clipper "$APPDIR/usr/bin/"
cp "$VOSK_LIB" "$APPDIR/usr/lib/libvosk.so"
cp assets/voice-clipper.png "$APPDIR/icons/64x64/voice-clipper.png"
# appimagetool wants the icon at the AppDir top level too (makes .DirIcon).
cp assets/voice-clipper.png "$APPDIR/voice-clipper.png"
cp packaging/appimage/voice-clipper.desktop "$APPDIR/voice-clipper.desktop"
cp packaging/appimage/AppRun "$APPDIR/AppRun"
chmod +x "$APPDIR/AppRun"
echo "$VERSION" > "$APPDIR/version"

# --- get appimagetool if it is not already on PATH ---------------------------
if ! command -v appimagetool >/dev/null 2>&1; then
    curl -fLo "$OUT_DIR/appimagetool" \
        https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage
    chmod +x "$OUT_DIR/appimagetool"
    APPIAMETOOL="$PWD/$OUT_DIR/appimagetool"
else
    APPIAMETOOL="$(command -v appimagetool)"
fi

# --- squash it ---------------------------------------------------------------
# APPIMAGE_EXTRACT_AND_RUN: appimagetool is itself an AppImage; this runs it
# without needing FUSE on the build machine. APPIMAGELAUNCHER_DISABLE stops a
# desktop AppImageLauncher (binfmt) from hijacking the tool instead of running it.
export APPIMAGE_EXTRACT_AND_RUN=1 APPIMAGELAUNCHER_DISABLE=1
rm -f "$APPIMAGE" "$APPIMAGE.zsync"
if [ -n "${UPDATE_INFO:-}" ]; then
    # -u embeds update information; with zsync installed, appimagetool also
    # writes the .zsync file that self-updaters (appimageupdatetool,
    # Zenity AppImage Launcher, ...) use to fetch new versions.
    "$APPIAMETOOL" -u "$UPDATE_INFO" "$APPDIR" "$APPIMAGE"
else
    "$APPIAMETOOL" "$APPDIR" "$APPIMAGE"
fi
chmod +x "$APPIMAGE"
# appimagetool runs zsyncmake from its own runtime directory (often $HOME),
# so the .zsync lands there rather than next to the AppImage. Collect it.
ZSYNC_NAME="$(basename "$APPIMAGE").zsync"
for cand in "$PWD/$ZSYNC_NAME" "$HOME/$ZSYNC_NAME" "$APPDIR/$ZSYNC_NAME"; do
    if [ -f "$cand" ]; then mv -f "$cand" "$APPIMAGE.zsync"; break; fi
done
if [ -n "${UPDATE_INFO:-}" ] && [ ! -f "$APPIMAGE.zsync" ]; then
    echo "UPDATE_INFO was set but no .zsync file was produced" >&2
    exit 1
fi
ls -lh "$OUT_DIR"
