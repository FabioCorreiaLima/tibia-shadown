#!/usr/bin/env bash
# Builds and signs the Android app of the commit checked out.
#
# Usage: tools/app/build_android.sh <output folder>
# Needs: GODOT (the engine, with its Android template installed), ANDROID_HOME,
# JAVA_HOME, and the key every version is signed with. Android refuses to update
# an app signed with another key:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD
#
# Leaves Shadown.apk and version.txt, the number of commits: it grows with every
# version, and a running app compares its own with the published one
# (ui/scripts/update_notice.gd).
set -euo pipefail
out=$(realpath "$1")
cd "$(dirname "$0")/../.."
number=$(git rev-list --count HEAD)

# Godot reads the version from these two files, and where the SDK is from the
# editor's own settings; everything is put back at the end.
settings=$(mktemp -d)
cp export_presets.cfg project.godot "$settings/"
trap 'cp "$settings"/{export_presets.cfg,project.godot} . && rm -r "$settings"' EXIT
sed -i "s|^version/code=.*|version/code=$number|; s|^version/name=.*|version/name=\"1.$number\"|" export_presets.cfg
sed -i "s|^config/name=.*|&\nconfig/version=\"$number\"|" project.godot
export XDG_CONFIG_HOME="$settings/config"
mkdir -p "$XDG_CONFIG_HOME/godot"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
EOF

timeout 600 "$GODOT" --headless --import < /dev/null || true
timeout 600 "$GODOT" --headless --export-release "Android" "$out/Shadown.apk" < /dev/null
test -s "$out/Shadown.apk"
rm -f "$out/Shadown.apk.idsig"
echo "$number" > "$out/version.txt"
