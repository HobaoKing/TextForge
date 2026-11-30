#!/bin/bash
set -euo pipefail

# 重新生成详细指南的配图：在模拟器里运行 scripts/readme-images/Gallery.swift，把渲染出的 PNG 拷到 docs/images。
# 每张图对应 docs/guide.md 的一个小节，文件名以小节编号开头。参数为已启动模拟器的 UDID，或 booted。
if [[ $# != 1 ]]; then
    echo "Usage: bash scripts/render-readme-images.sh <booted-simulator-udid|booted>" >&2
    exit 2
fi

device="$1"
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scratch_dir="$(mktemp -d "${TMPDIR:-/tmp}/textforge-gallery.XXXXXX")"
trap 'rm -rf "$scratch_dir"' EXIT
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
target="$(uname -m)-apple-ios15.0-simulator"
bundle_id="dev.textforge.readme-gallery"
xcrun simctl getenv "$device" SIMULATOR_UDID >/dev/null

xcrun swift build --package-path "$repo_dir" --scratch-path "$scratch_dir/spm" \
    --triple "$target" --sdk "$sdk" --build-system swiftbuild
products_dir="$scratch_dir/spm/out/Products/Debug-iphonesimulator"

app_dir="$scratch_dir/Gallery.app"
mkdir -p "$app_dir"
cp "$repo_dir/Examples/Info.plist" "$app_dir/Info.plist"
plutil -replace CFBundleIdentifier -string "$bundle_id" "$app_dir/Info.plist"
plutil -replace CFBundleExecutable -string Gallery "$app_dir/Info.plist"
plutil -replace CFBundleName -string "TextForge Gallery" "$app_dir/Info.plist"
plutil -insert MinimumOSVersion -string 15.0 "$app_dir/Info.plist"
plutil -insert UIDeviceFamily -json '[1]' "$app_dir/Info.plist"
xcrun --sdk iphonesimulator swiftc -target "$target" -sdk "$sdk" -parse-as-library -I "$products_dir" \
    -framework WebKit "$repo_dir/scripts/readme-images/Gallery.swift" "$products_dir/libTextForge.a" -o "$app_dir/Gallery"

xcrun simctl install "$device" "$app_dir"
container="$(xcrun simctl get_app_container "$device" "$bundle_id" data)"
rm -f "$container/Documents/"*.png "$container/Documents/result.txt"
xcrun simctl launch --terminate-running-process "$device" "$bundle_id" >/dev/null
for ((attempt = 0; attempt < 240; attempt++)); do
    [[ ! -f "$container/Documents/result.txt" ]] || break
    sleep 0.25
done
xcrun simctl terminate "$device" "$bundle_id" >/dev/null 2>&1 || true
if [[ ! -f "$container/Documents/result.txt" ]]; then
    echo "Gallery did not finish." >&2
    exit 1
fi
if [[ "$(cat "$container/Documents/result.txt")" != DONE ]]; then
    echo "Gallery reported failures:" >&2
    cat "$container/Documents/result.txt" >&2
    exit 1
fi

# 比对本次新生成的文件，不能用 docs/images 里上次遗留的图补上缺项。
shopt -s nullglob
images=("$container/Documents/"*.png)
expected="$(awk -F'"' '/^<img src="(docs\/)?images\/[0-9]+\.[0-9]+-[^\"]+\.png"/ { sub(/^(docs\/)?images\//, "", $2); print $2 }' "$repo_dir/docs/guide.md" | LC_ALL=C sort)"
actual="$(for image in "${images[@]}"; do printf '%s\n' "${image##*/}"; done | LC_ALL=C sort)"
if (( ${#images[@]} == 0 )) || [[ "$expected" != "$actual" ]]; then
    echo "Rendered PNGs do not match the docs/guide.md image references (expected vs. actual):" >&2
    diff -u <(printf '%s\n' "$expected") <(printf '%s\n' "$actual") >&2 || true
    exit 1
fi

mkdir -p "$repo_dir/docs/images"
cp "${images[@]}" "$repo_dir/docs/images/"
xcrun simctl uninstall "$device" "$bundle_id" >/dev/null 2>&1 || true
echo "Rendered ${#images[@]} images into docs/images"
