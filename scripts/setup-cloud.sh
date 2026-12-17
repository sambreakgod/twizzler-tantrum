#!/usr/bin/env bash
set -euo pipefail

tool_dir=/workspace/godot43
release=https://github.com/godotengine/godot-builds/releases/download/4.3-stable
editor=Godot_v4.3-stable_linux.x86_64
templates=Godot_v4.3-stable_export_templates.tpz
editor_sha=fd52bb4ba8acc30ca5accd1c566d470ad7282f891ccc0995dfafabcf92bcf76280ce182bf9d80ebd885f3ed2165d01e1fc3f2928436b15498dfbd98656c2a45a
templates_sha=476366caf0fd45a8f24136cf9cf1dc0bc2b96f7c82d53e5f82200b55aefd07b286d283fd6f1ce29e0de70648c5a51d3b12f96c6d4fafd4e8c4878ecda6406d6a

export XDG_DATA_HOME="$tool_dir/data"
export XDG_CACHE_HOME="$tool_dir/cache"
export XDG_CONFIG_HOME="$tool_dir/config"
export XDG_STATE_HOME="$tool_dir/state"
mkdir -p "$XDG_DATA_HOME/godot/export_templates/4.3.stable" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME"

fetch_verified() {
	local file="$1" expected_sha="$2"
	if ! printf '%s  %s\n' "$expected_sha" "$file" | sha512sum --check --status; then
		curl -fLsS --retry 2 "$release/$file" -o "$file.download"
		printf '%s  %s\n' "$expected_sha" "$file.download" | sha512sum --check --strict
		mv "$file.download" "$file"
	fi
}

(
	cd "$tool_dir"
	fetch_verified "$editor.zip" "$editor_sha"
	fetch_verified "$templates" "$templates_sha"
	unzip -oq "$editor.zip"
	unzip -joq "$templates" 'templates/web_nothreads_*.zip' -d "$XDG_DATA_HOME/godot/export_templates/4.3.stable"
)
"$tool_dir/$editor" --headless --path "$(cd "$(dirname "$0")/.." && pwd)" --editor --import --quit
