#!/usr/bin/env python3
"""Compile the README's actual code blocks against TextForge's public API."""

import platform
import re
import subprocess
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent


def run(*args):
    result = subprocess.run(args, cwd=ROOT)
    if result.returncode:
        raise SystemExit(result.returncode)


def main():
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    fence = re.compile(r"^ *```(\w+)[ \t]*\n(.*?)^ *```[ \t]*$", re.M | re.S)
    code = [m for m in fence.finditer(readme) if m[1] in ("swift", "objc")]
    # Ignore headings and images inside code fences without changing their offsets.
    prose = fence.sub(lambda m: re.sub(r"[^\n]", " ", m[0]), readme)
    headings = list(re.finditer(r"^#{1,3} (.+)$", prose, re.M))
    examples, images = [], set()
    for index, heading in enumerate(headings):
        section = re.fullmatch(r"### (\d+\.\d+) .+", heading[0])
        if not section:
            continue
        number = section[1]
        end = headings[index + 1].start() if index + 1 < len(headings) else len(readme)
        blocks = [m for m in code if heading.end() < m.start() < end]
        if [m[1] for m in blocks] != ["swift", "objc"]:
            raise SystemExit(f"README.md §{number}: expected a Swift and an Objective-C block")
        refs = re.findall(r'<img src="(docs/images/[^"\n]+)"', prose[heading.end():end])
        if len(refs) != 1 or not re.fullmatch(rf"docs/images/{re.escape(number)}-[\w-]+\.png", refs[0]):
            raise SystemExit(f"README.md §{number}: expected one PNG named after the section")
        if refs[0] in images:
            raise SystemExit(f"README.md §{number}: duplicate image {refs[0]}")
        images.add(refs[0])
        examples.append((number, blocks))

    on_disk = {p.relative_to(ROOT).as_posix() for p in (ROOT / "docs/images").glob("*.png")}
    if images != on_disk:
        raise SystemExit(f"README.md images: missing {sorted(images - on_disk)}, unreferenced {sorted(on_disk - images)}")
    remaining = [m for m in code if not any(m in blocks for _, blocks in examples)]
    if len(remaining) != 1 or remaining[0][1] != "swift" or not remaining[0][2].startswith("// swift-tools-version:"):
        raise SystemExit("README.md: expected only the Package.swift block outside the numbered examples")
    print(f"README.md: {len(images)} numbered examples and matching PNGs", flush=True)

    sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], text=True).strip()
    target = f"{platform.machine()}-apple-ios15.0-simulator"
    with tempfile.TemporaryDirectory(prefix="textforge-readme-") as temp:
        scratch = Path(temp)
        manifest_dir = scratch / "manifest"
        manifest_dir.mkdir()
        (manifest_dir / "Package.swift").write_text(remaining[0][2], encoding="utf-8")
        # Compile the manifest without resolving/downloading the dependency it declares.
        result = subprocess.run(["xcrun", "swift", "package", "--package-path", manifest_dir, "dump-package"], stdout=subprocess.DEVNULL)
        if result.returncode:
            raise SystemExit("README.md: Package.swift block failed to compile")
        print("README.md: Package.swift OK", flush=True)

        build = scratch / "spm"
        run("xcrun", "swift", "build", "--scratch-path", build, "--triple", target, "--sdk", sdk, "--build-system", "swiftbuild")
        products = build / "out/Products/Debug-iphonesimulator"
        module_map = build / "out/Intermediates.noindex/GeneratedModuleMaps-iphonesimulator/TextForge.modulemap"
        failed = []
        for number, (swift, objc) in examples:
            print(f"Compiling README.md §{number} (Swift and Objective-C)", flush=True)
            swift_file = scratch / f"Example-{number}.swift"
            objc_file = scratch / f"Example-{number}.m"
            swift_line = readme.count("\n", 0, swift.start(2)) + 1
            objc_line = readme.count("\n", 0, objc.start(2)) + 1
            swift_file.write_text(f'import UIKit\nimport TextForge\n#sourceLocation(file: "README.md", line: {swift_line})\n{swift[2]}', encoding="utf-8")
            objc_file.write_text(f'@import UIKit;\n@import TextForge;\n#line {objc_line} "README.md"\n{objc[2]}', encoding="utf-8")
            swift_cmd = ["xcrun", "swiftc", "-target", target, "-sdk", sdk, "-I", products, "-swift-version", "6",
                         "-parse-as-library", "-warnings-as-errors", "-c", swift_file, "-o", scratch / "swift.o"]
            objc_cmd = ["xcrun", "clang", "-target", target, "-isysroot", sdk, "-fmodules", "-fobjc-arc", "-Werror",
                        f"-fmodule-map-file={module_map}", "-c", objc_file, "-o", scratch / "objc.o"]
            for language, command in [("Swift", swift_cmd), ("Objective-C", objc_cmd)]:
                if subprocess.run(command, cwd=ROOT).returncode:
                    failed.append(f"§{number} {language}")
        if failed:
            raise SystemExit(f"README.md: compilation failed: {', '.join(failed)}")
    print(f"README.md: {len(examples)} Swift and {len(examples)} Objective-C examples compiled", flush=True)


if __name__ == "__main__":
    main()
