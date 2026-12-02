#!/usr/bin/env bash
set -euo pipefail

: "${JAVA_HOME:?JDK location required}"
: "${ANDROID_HOME:?SDK location required}"
settings_dir="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
template_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
mkdir -p "$settings_dir" android/build dist/android
keystore="$settings_dir/mzansi-debug.keystore"
if [[ ! -f "$keystore" ]]; then
  "$JAVA_HOME/bin/keytool" -genkeypair -noprompt -storetype JKS -keystore "$keystore" \
    -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 \
    -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
fi

cat > "$settings_dir/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/debug_keystore = "$keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
SETTINGS

touch dist/.gdignore
unzip -oq "$template_dir/android_source.zip" -d android/build
printf '%s\n' '4.7.2.stable' > android/.build_version
touch android/build/.gdignore
