#!/bin/bash
set -euo pipefail

if [[ $# != 1 ]]; then
    echo "Usage: bash scripts/verify-ios.sh <booted-simulator-udid|booted>" >&2
    exit 2
fi

device="$1"
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scratch_dir="$(mktemp -d "${TMPDIR:-/tmp}/textforge-check.XXXXXX")"
trap 'rm -rf "$scratch_dir"' EXIT
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
target="$(uname -m)-apple-ios15.0-simulator"
xcrun simctl getenv "$device" SIMULATOR_UDID >/dev/null

xcrun swift build --package-path "$repo_dir" --scratch-path "$scratch_dir/spm" \
    --triple "$target" --sdk "$sdk" --build-system swiftbuild

products_dir="$scratch_dir/spm/out/Products/Debug-iphonesimulator"
module_maps="$scratch_dir/spm/out/Intermediates.noindex/GeneratedModuleMaps-iphonesimulator"
library="$products_dir/libTextForge.a"
test -f "$library"
test -f "$module_maps/TextForge.modulemap"

# 为两种语言各自生成独立的示例 App，两者链接同一份 SwiftPM 产物。
prepare_app() {
    local variant="$1" app_dir="$scratch_dir/$1.app"
    mkdir -p "$app_dir"
    cp "$repo_dir/Examples/Info.plist" "$app_dir/Info.plist"
    plutil -replace CFBundleIdentifier -string "dev.textforge.verification.$variant" "$app_dir/Info.plist"
    plutil -replace CFBundleExecutable -string "$variant" "$app_dir/Info.plist"
    plutil -replace CFBundleName -string "TextForge $variant" "$app_dir/Info.plist"
    plutil -insert MinimumOSVersion -string 15.0 "$app_dir/Info.plist"
    plutil -insert UIDeviceFamily -json '[1,2]' "$app_dir/Info.plist"
    plutil -lint "$app_dir/Info.plist" >/dev/null
}

prepare_app Swift
prepare_app ObjectiveC
# 模拟宿主移除未引用动态库的链接配置，确认两种语言调用 HTML 分类时 WebKit 都实际可用。
xcrun --sdk iphonesimulator swiftc -target "$target" -sdk "$sdk" -parse-as-library -I "$products_dir" \
    -Xlinker -dead_strip_dylibs -framework WebKit "$repo_dir/Examples/Swift/Example.swift" \
    "$repo_dir/Examples/Swift/Recipes.swift" "$library" -o "$scratch_dir/Swift.app/Swift"
for file in main Recipes; do
    xcrun --sdk iphonesimulator clang -target "$target" -fmodules -fobjc-arc \
        -fmodule-map-file="$module_maps/TextForge.modulemap" \
        -c "$repo_dir/Examples/ObjectiveC/$file.m" -o "$scratch_dir/$file.o"
done
xcrun --sdk iphonesimulator swiftc -target "$target" -sdk "$sdk" -framework UIKit -framework Foundation -Xlinker -dead_strip_dylibs -framework WebKit \
    "$scratch_dir/main.o" "$scratch_dir/Recipes.o" "$library" -o "$scratch_dir/ObjectiveC.app/ObjectiveC"

# 每次启动都读取断言结果；进程能启动不代表场景通过。
verify_run() {
    local variant="$1" bundle_id="dev.textforge.verification.$1" name="$2"
    shift 2
    local container result attempt
    container="$(xcrun simctl get_app_container "$device" "$bundle_id" data)"
    result="$container/Documents/result.txt"
    rm -f "$result"
    xcrun simctl launch --terminate-running-process "$device" "$bundle_id" "$@"
    for ((attempt = 0; attempt < 100; attempt++)); do
        [[ ! -f "$result" ]] || break
        sleep 0.25
    done
    if [[ ! -f "$result" ]]; then
        echo "$variant $name did not report a result." >&2
        return 1
    fi
    if [[ "$(cat "$result")" != PASS ]]; then
        echo "$variant $name failed:" >&2
        cat "$result" >&2
        return 1
    fi
    echo "$variant $name: PASS"
}

for variant in Swift ObjectiveC; do
    xcrun simctl install "$device" "$scratch_dir/$variant.app"
    verify_run "$variant" example --verify
    for recipe in feed article composer; do
        verify_run "$variant" "$recipe" "--recipe-$recipe" --verify-recipe
    done
done
