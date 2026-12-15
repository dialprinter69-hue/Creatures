#!/usr/bin/env bash
# Build a debug APK of Creatures with Godot 4.8, JDK 17, and the Android
# command-line SDK. No Android Studio. The debug keystore is created outside
# the repo and is never committed.
#
# Usage:
#   tools/build_android.sh [output.apk]
#
# Environment overrides:
#   GODOT          path to the Godot 4.8 editor binary
#   JAVA_HOME      JDK 17 (or newer) home
#   ANDROID_HOME   Android SDK root (must end up containing platform-tools/adb)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_VERSION="4.8-stable"
TEMPLATE_DIR_NAME="4.8.stable"
BUILD_TOOLS="36.1.0"
PLATFORM="android-36"
CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-linux-14742923_latest.zip"
CMDLINE_TOOLS_URL_MAC="https://dl.google.com/android/repository/commandlinetools-mac-14742923_latest.zip"
OUT="${1:-"$ROOT/build/creatures-debug.apk"}"

log() { printf '\n==> %s\n' "$*"; }

OS="$(uname -s)"
case "$OS" in
  Linux)
    GODOT_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
    GODOT_BIN_NAME="Godot_v${GODOT_VERSION}_linux.x86_64"
    TEMPLATE_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${TEMPLATE_DIR_NAME}"
    EDITOR_SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.8.tres"
    DEFAULT_SDK="$HOME/Android/Sdk"
    ;;
  Darwin)
    ARCH="$(uname -m)"
    if [[ "$ARCH" == "arm64" ]]; then
      GODOT_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_macos.arm64.zip"
      GODOT_BIN_NAME="Godot.app/Contents/MacOS/Godot"
    else
      GODOT_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_macos.x86_64.zip"
      GODOT_BIN_NAME="Godot.app/Contents/MacOS/Godot"
    fi
    CMDLINE_TOOLS_URL="$CMDLINE_TOOLS_URL_MAC"
    TEMPLATE_ROOT="$HOME/Library/Application Support/Godot/export_templates/${TEMPLATE_DIR_NAME}"
    EDITOR_SETTINGS="$HOME/Library/Application Support/Godot/editor_settings-4.8.tres"
    DEFAULT_SDK="$HOME/Library/Android/sdk"
    ;;
  *)
    echo "Unsupported OS: $OS" >&2
    exit 1
    ;;
esac

CACHE="${CREATURES_CACHE:-$HOME/.cache/creatures}"
mkdir -p "$CACHE"

if [[ -z "${JAVA_HOME:-}" ]]; then
  if [[ "$OS" == "Darwin" ]] && /usr/libexec/java_home -v 17 >/dev/null 2>&1; then
    JAVA_HOME="$(/usr/libexec/java_home -v 17)"
  elif [[ -d /usr/lib/jvm/java-17-openjdk-amd64 ]]; then
    JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
  elif [[ -d /opt/homebrew/opt/openjdk@17 ]]; then
    JAVA_HOME=/opt/homebrew/opt/openjdk@17
  fi
fi
if [[ -z "${JAVA_HOME:-}" || ! -x "$JAVA_HOME/bin/java" ]]; then
  echo "JDK 17 not found. Install it and set JAVA_HOME." >&2
  echo "  Debian/Ubuntu: sudo apt-get install openjdk-17-jdk-headless" >&2
  echo "  macOS: brew install openjdk@17" >&2
  exit 1
fi
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"
log "Java: $("$JAVA_HOME/bin/java" -version 2>&1 | head -n 1)"

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$DEFAULT_SDK}}"
mkdir -p "$SDK"
if [[ ! -x "$SDK/cmdline-tools/latest/bin/sdkmanager" ]]; then
  log "Downloading Android command-line tools"
  TMP_ZIP="$CACHE/commandlinetools.zip"
  curl -fL --retry 3 -o "$TMP_ZIP" "$CMDLINE_TOOLS_URL"
  rm -rf "$CACHE/cmdline-tools-unpack"
  mkdir -p "$CACHE/cmdline-tools-unpack"
  unzip -q -o "$TMP_ZIP" -d "$CACHE/cmdline-tools-unpack"
  rm -rf "$SDK/cmdline-tools/latest"
  mkdir -p "$SDK/cmdline-tools/latest"
  cp -a "$CACHE/cmdline-tools-unpack/cmdline-tools/." "$SDK/cmdline-tools/latest/"
fi
export ANDROID_HOME="$SDK"
yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" --licenses >/dev/null || true
log "Installing Android SDK packages (platform-tools, build-tools $BUILD_TOOLS, $PLATFORM)"
"$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" \
  "platform-tools" "platforms;${PLATFORM}" "build-tools;${BUILD_TOOLS}"
test -x "$SDK/platform-tools/adb"
test -e "$SDK/build-tools/$BUILD_TOOLS/apksigner" || test -e "$SDK/build-tools/$BUILD_TOOLS/apksigner.bat"

if [[ -z "${GODOT:-}" ]]; then
  if command -v godot >/dev/null 2>&1 && godot --version 2>/dev/null | grep -q '^4\.8\.'; then
    GODOT="$(command -v godot)"
  else
    log "Downloading Godot ${GODOT_VERSION}"
    mkdir -p "$CACHE/godot"
    curl -fL --retry 3 -o "$CACHE/godot.zip" "$GODOT_URL"
    unzip -q -o "$CACHE/godot.zip" -d "$CACHE/godot"
    if [[ "$OS" == "Darwin" ]]; then
      GODOT="$CACHE/godot/$GODOT_BIN_NAME"
    else
      GODOT="$CACHE/godot/$GODOT_BIN_NAME"
      chmod +x "$GODOT"
    fi
  fi
fi
log "Godot: $GODOT ($("$GODOT" --version))"

mkdir -p "$TEMPLATE_ROOT"
if [[ ! -f "$TEMPLATE_ROOT/android_debug.apk" || ! -f "$TEMPLATE_ROOT/android_release.apk" ]]; then
  log "Downloading Godot export templates"
  curl -fL --retry 3 -o "$CACHE/templates.tpz" \
    "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
  rm -rf "$CACHE/templates"
  mkdir -p "$CACHE/templates"
  unzip -q -o "$CACHE/templates.tpz" \
    "templates/android_debug.apk" "templates/android_release.apk" "templates/version.txt" \
    -d "$CACHE/templates"
  cp -f "$CACHE/templates/templates/"* "$TEMPLATE_ROOT/"
fi

KS_DIR="$HOME/.local/share/godot/keystores"
if [[ "$OS" == "Darwin" ]]; then
  KS_DIR="$HOME/Library/Application Support/Godot/keystores"
fi
mkdir -p "$KS_DIR"
KS="$KS_DIR/debug.keystore"
if [[ ! -f "$KS" ]]; then
  log "Creating debug keystore (not stored in the repo)"
  keytool -genkeypair -keystore "$KS" -storepass android -alias androiddebugkey \
    -keypass android -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Creatures Debug, OU=Creatures, O=Creatures, L=Dawn, ST=Alba, C=US"
fi

log "Writing Godot editor Android settings"
mkdir -p "$(dirname "$EDITOR_SETTINGS")"
python3 - "$EDITOR_SETTINGS" "$SDK" "$JAVA_HOME" "$KS" << 'PY'
import sys
from pathlib import Path
path, sdk, java, keystore = sys.argv[1:]
file = Path(path)
keys = {
    "export/android/android_sdk_path": sdk,
    "export/android/java_sdk_path": java,
    "export/android/debug_keystore": keystore,
    "export/android/debug_keystore_user": "androiddebugkey",
    "export/android/debug_keystore_pass": "android",
}
if file.exists():
    text = file.read_text()
else:
    text = '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
for key, value in keys.items():
    line = f'{key} = "{value}"'
    replaced = False
    out = []
    for existing in text.splitlines():
        if existing.startswith(key + " ") or existing.startswith(key + "="):
            out.append(line)
            replaced = True
        else:
            out.append(existing)
    if not replaced:
        if not out or out[-1] != "":
            out.append(line)
        else:
            out.insert(-1, line)
    text = "\n".join(out)
    if not text.endswith("\n"):
        text += "\n"
file.write_text(text)
print(file)
PY

log "Importing project"
"$GODOT" --headless --path "$ROOT" --import --quit

mkdir -p "$(dirname "$OUT")"
log "Exporting debug APK to $OUT"
"$GODOT" --headless --path "$ROOT" --export-debug "Android" "$OUT"

if [[ ! -f "$OUT" ]]; then
  echo "Export finished without producing $OUT" >&2
  exit 1
fi
log "APK ready: $OUT ($(du -h "$OUT" | awk '{print $1}'))"
echo "Install on a phone with USB debugging:"
echo "  adb install -r \"$OUT\""
echo "If an older build was signed with a different key, uninstall com.dawncreatures.game first."
