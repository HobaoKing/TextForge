#!/bin/bash
set -euo pipefail

# 在已启动的模拟器里生成包含全部 7 大场景的带手机外壳实机演示 GIF 与 MP4，输出到 docs/showcase/。
if [[ $# != 1 ]]; then
    echo "Usage: bash scripts/render-showcase.sh <booted-simulator-udid|booted>" >&2
    exit 2
fi

device="$1"
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scratch_dir="$(mktemp -d "${TMPDIR:-/tmp}/textforge-showcase.XXXXXX")"
trap 'rm -rf "$scratch_dir"' EXIT
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
target="$(uname -m)-apple-ios15.0-simulator"
bundle_id="dev.textforge.readme-showcase"
xcrun simctl getenv "$device" SIMULATOR_UDID >/dev/null

xcrun swift build --package-path "$repo_dir" --scratch-path "$scratch_dir/spm" \
    --triple "$target" --sdk "$sdk" --build-system swiftbuild
products_dir="$scratch_dir/spm/out/Products/Debug-iphonesimulator"

app_dir="$scratch_dir/Showcase.app"
mkdir -p "$app_dir"
cp "$repo_dir/Examples/Info.plist" "$app_dir/Info.plist"
plutil -replace CFBundleIdentifier -string "$bundle_id" "$app_dir/Info.plist"
plutil -replace CFBundleExecutable -string Showcase "$app_dir/Info.plist"
plutil -replace CFBundleName -string "TextForge Showcase" "$app_dir/Info.plist"
plutil -insert MinimumOSVersion -string 15.0 "$app_dir/Info.plist"
plutil -insert UIDeviceFamily -json '[1]' "$app_dir/Info.plist"
xcrun --sdk iphonesimulator swiftc -target "$target" -sdk "$sdk" -parse-as-library -I "$products_dir" \
    -framework WebKit "$repo_dir/scripts/readme-images/Showcase.swift" "$products_dir/libTextForge.a" -o "$app_dir/Showcase"

xcrun simctl install "$device" "$app_dir"
container="$(xcrun simctl get_app_container "$device" "$bundle_id" data)"
rm -f "$container/Documents/"*.png "$container/Documents/result.txt" "$container/Documents/timeline.json"
xcrun simctl launch --terminate-running-process "$device" "$bundle_id" >/dev/null
for ((attempt = 0; attempt < 240; attempt++)); do
    [[ ! -f "$container/Documents/result.txt" ]] || break
    sleep 0.25
done
xcrun simctl terminate "$device" "$bundle_id" >/dev/null 2>&1 || true
if [[ ! -f "$container/Documents/result.txt" ]] || [[ "$(cat "$container/Documents/result.txt")" != DONE ]]; then
    echo "Showcase failed to render." >&2
    exit 1
fi

mkdir -p "$repo_dir/docs/showcase"
python3 - "$container/Documents" "$repo_dir/docs/showcase" "$scratch_dir" <<'PY'
import json, os, pathlib, subprocess, sys
from PIL import Image

docs = pathlib.Path(sys.argv[1])
out_dir = pathlib.Path(sys.argv[2])
scratch = pathlib.Path(sys.argv[3])
timeline = json.loads((docs / "timeline.json").read_text())

frames, durations = [], []
mp4_index = 0
for item in timeline:
    img = Image.open(docs / item["file"]).convert("RGB")
    w, h = img.size
    target_w = 440
    target_h = int(round(h * target_w / w))
    if target_h % 2:
        target_h += 1
    resized = img.resize((target_w, target_h), Image.Resampling.LANCZOS)
    frames.append(resized)
    durations.append(item["durationMs"])
    base_path = scratch / ("base-" + item["file"])
    resized.save(base_path)
    ticks = max(1, round(item["durationMs"] / 50))
    for _ in range(ticks):
        os.link(base_path, scratch / f"mp4-{mp4_index:04d}.png")
        mp4_index += 1

frames[0].save(
    out_dir / "demo.gif",
    save_all=True,
    append_images=frames[1:],
    duration=durations,
    loop=0,
    optimize=True,
)

subprocess.run(
    [
        "ffmpeg", "-y", "-framerate", "20", "-i", str(scratch / "mp4-%04d.png"),
        "-pix_fmt", "yuv420p", "-c:v", "libx264", "-crf", "19", "-movflags", "+faststart",
        str(out_dir / "demo.mp4"),
    ],
    check=True,
)
PY

xcrun simctl uninstall "$device" "$bundle_id" >/dev/null 2>&1 || true
echo "Rendered showcase to docs/showcase/demo.gif and docs/showcase/demo.mp4"
