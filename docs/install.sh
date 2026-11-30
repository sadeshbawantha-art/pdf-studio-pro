#!/bin/bash
# PDF Studio Pro – one-line installer for macOS and Linux
#
#   curl -fsSL <this page's address>/install.sh | bash                    install or update
#   curl -fsSL <this page's address>/install.sh | bash -s -- --uninstall  remove it
#
# Downloads the newest version from GitHub Releases and installs it:
#   macOS  → /Applications (or ~/Applications), ready to run – files fetched with curl are not
#            quarantined, so Gatekeeper's "unidentified developer" block doesn't appear
#   Linux  → ~/.local/opt/pdf-studio-pro with a menu entry (run with sudo to install for all users)
set -eu

REPO="sadeshbawantha-art/pdf-studio-pro"
NAME="PDF Studio Pro"
SLUG="pdf-studio-pro"

bold() { printf '\n\033[1m%s\033[0m\n' "$*"; }
die() { printf '\n\033[31mCould not install %s: %s\033[0m\nYou can also download it from https://github.com/%s/releases/latest\n' "$NAME" "$*" "$REPO" >&2; exit 1; }

OS="$(uname -s)"
MODE="${1:-install}"

if [ "$MODE" = "--uninstall" ]; then
  case "$OS" in
    Darwin)
      osascript -e "quit app \"$NAME\"" >/dev/null 2>&1 || true
      rm -rf "/Applications/$NAME.app" "$HOME/Applications/$NAME.app" 2>/dev/null || true
      bold "$NAME has been removed." ;;
    Linux)
      if [ "$(id -u)" = "0" ]; then DEST=/opt/$SLUG; BIN=/usr/local/bin; APPS=/usr/share/applications; ICONS=/usr/share/icons/hicolor
      else DEST="$HOME/.local/opt/$SLUG"; BIN="$HOME/.local/bin"; APPS="$HOME/.local/share/applications"; ICONS="$HOME/.local/share/icons/hicolor"; fi
      rm -rf "$DEST" "$BIN/$SLUG" "$APPS/$SLUG.desktop" "$ICONS/512x512/apps/$SLUG.png" "$ICONS/256x256/apps/$SLUG.png"
      update-desktop-database "$APPS" >/dev/null 2>&1 || true
      bold "$NAME has been removed." ;;
    *) die "this command is for macOS and Linux." ;;
  esac
  exit 0
fi

command -v curl >/dev/null 2>&1 || die "curl is not installed."
bold "$NAME – installer"
echo "Finding the newest version..."
JSON="$(curl -fsSL -H 'Accept: application/vnd.github+json' -H 'User-Agent: pdf-studio-pro-installer' "https://api.github.com/repos/$REPO/releases/latest")" || die "GitHub could not be reached – check the internet connection."
asset() { printf '%s\n' "$JSON" | grep -o "\"browser_download_url\": *\"[^\"]*$1\"" | sed -n '1s/.*"\(https[^"]*\)"$/\1/p'; }
VER="$(printf '%s\n' "$JSON" | grep -o '"tag_name": *"[^"]*"' | sed -n '1s/.*"v\{0,1\}\([^"]*\)"$/\1/p')"
TMP="$(mktemp -d 2>/dev/null || mktemp -d -t pdfstudio)"
trap 'rm -rf "$TMP"' EXIT

case "$OS" in
  Darwin)
    MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
    [ "${MAJOR:-0}" -ge 12 ] || die "macOS 12 Monterey or newer is needed (this Mac has $(sw_vers -productVersion))."
    URL="$(asset '-Mac\.zip')"
    [ -n "$URL" ] || die "the newest release has no Mac download."
    if [ "$(sysctl -in hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then INNER="mac-AppleSilicon.zip"; KIND="Apple Silicon"; else INNER="mac-Intel.zip"; KIND="Intel"; fi
    echo "Downloading $NAME $VER for Mac ($KIND)..."
    curl -fL --progress-bar -o "$TMP/mac.zip" "$URL" || die "the download failed – please try again."
    ditto -x -k "$TMP/mac.zip" "$TMP/kit" || die "the download is damaged – please try again."
    ZIP="$(find "$TMP/kit" -name "*-$INNER" | head -n 1)"
    [ -n "$ZIP" ] || die "the Mac package is incomplete."
    DEST="/Applications"
    if [ ! -w "$DEST" ]; then DEST="$HOME/Applications"; mkdir -p "$DEST"; fi
    APP="$DEST/$NAME.app"
    echo "Installing to $APP ..."
    osascript -e "quit app \"$NAME\"" >/dev/null 2>&1 || true
    rm -rf "$APP"
    ditto -x -k "$ZIP" "$DEST" || die "could not copy the app to $DEST."
    xattr -cr "$APP" >/dev/null 2>&1 || true
    # not notarized by Apple: sign it for this Mac (ad-hoc), which Apple Silicon requires
    codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
    bold "Done! $NAME $VER is in $DEST and in Launchpad."
    open "$APP" || true
    ;;
  Linux)
    [ "$(uname -m)" = "x86_64" ] || die "only 64-bit Intel/AMD Linux is supported (this computer is $(uname -m))."
    URL="$(asset '-linux-x64\.tar\.gz')"
    [ -n "$URL" ] || die "the newest release has no Linux download."
    echo "Downloading $NAME $VER for Linux..."
    curl -fL --progress-bar -o "$TMP/app.tar.gz" "$URL" || die "the download failed – please try again."
    tar -xzf "$TMP/app.tar.gz" -C "$TMP" || die "the download is damaged – please try again."
    DIR="$(find "$TMP" -mindepth 1 -maxdepth 1 -type d -name '*-linux-x64' | head -n 1)"
    [ -n "$DIR" ] && [ -f "$DIR/install.sh" ] || die "the Linux package is incomplete."
    sh "$DIR/install.sh" | grep -v 'To remove it later' || true
    [ -x "$( [ "$(id -u)" = "0" ] && echo /opt/$SLUG || echo "$HOME/.local/opt/$SLUG")/$SLUG" ] || die "the files could not be installed."
    echo "To remove it later:  curl -fsSL https://sadeshbawantha-art.github.io/pdf-studio-pro/install.sh | bash -s -- --uninstall"
    ;;
  *)
    die "this command is for macOS and Linux. On Windows, use the PowerShell command from the download page."
    ;;
esac
