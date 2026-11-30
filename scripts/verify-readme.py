#!/usr/bin/env python3
"""Compile all Swift / Objective-C snippets in README.md and docs/guide.md against TextForge's public API."""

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


def slugify(heading_text: str) -> str:
    text = re.sub(r"`([^`]+)`", r"\1", heading_text.strip())
    return re.sub(r"[^\w\u4e00-\u9fff\- ]", "", text.lower()).replace(" ", "-")


def check_links_and_structure(doc_path: Path, text: str):
    fence = re.compile(r"^ *```[\s\S]*?^ *```[ \t]*$", re.M)
    prose = fence.sub(lambda m: re.sub(r"[^\n]", " ", m[0]), text)
    lines = prose.splitlines()

    # Ensure no heading is hidden inside an outer <details> block.
    depth = 0
    for idx, line in enumerate(lines, 1):
        stripped = line.strip()
        if stripped == "<details>":
            depth += 1
        elif stripped == "</details>":
            depth = max(0, depth - 1)
        elif depth > 0 and re.match(r"^#{1,6}\s+", stripped):
            raise SystemExit(f"{doc_path.name}:{idx}: heading `{stripped}` must not be nested inside <details>")

    # Verify relative file paths and local #anchors.
    slugs = set()
    for line in lines:
        m = re.match(r"^#{1,6}\s+(.+)$", line)
        if m:
            slugs.add(slugify(m.group(1)))
    slugs.update(re.findall(r'<a\s+name="([^"]+)"', prose))

    for idx, line in enumerate(lines, 1):
        for m in re.finditer(r"\[[^\]]+\]\(([^)\s]+)\)", line):
            target = m.group(1)
            if target.startswith(("http://", "https://")):
                continue
            if target.startswith("#"):
                anchor = target[1:]
                if anchor not in slugs:
                    raise SystemExit(f"{doc_path.name}:{idx}: broken anchor #{anchor}")
                continue
            path_part = target.split("#", 1)[0]
            resolved = (doc_path.parent / path_part).resolve()
            if not resolved.exists():
                raise SystemExit(f"{doc_path.name}:{idx}: missing relative link target {target}")
        for m in re.finditer(r'<img\s+[^>]*src="([^"]+)"', line):
            src = m.group(1)
            if src.startswith(("http://", "https://")):
                continue
            if not (doc_path.parent / src).exists():
                raise SystemExit(f"{doc_path.name}:{idx}: missing image {src}")


def main():
    readme_path = ROOT / "README.md"
    guide_path = ROOT / "docs/guide.md"
    recipes_path = ROOT / "docs/recipes.md"

    readme = readme_path.read_text(encoding="utf-8")
    guide = guide_path.read_text(encoding="utf-8")
    recipes = recipes_path.read_text(encoding="utf-8")

    check_links_and_structure(readme_path, readme)
    check_links_and_structure(guide_path, guide)
    check_links_and_structure(recipes_path, recipes)

    fence = re.compile(r"^ *```(\w+)[ \t]*\n(.*?)^ *```[ \t]*$", re.M | re.S)

    # 1. Inspect docs/guide.md numbered sections (1.1-7.4 require Swift+ObjC+PNG; 8.x require Swift+ObjC).
    guide_code = [m for m in fence.finditer(guide) if m[1] in ("swift", "objc")]
    guide_prose = fence.sub(lambda m: re.sub(r"[^\n]", " ", m[0]), guide)
    headings = list(re.finditer(r"^#{1,3} (.+)$", guide_prose, re.M))

    guide_examples, images = [], set()
    for index, heading in enumerate(headings):
        section = re.fullmatch(r"### (\d+\.\d+) .+", heading[0])
        if not section:
            continue
        number = section[1]
        major = int(number.split(".")[0])
        end = headings[index + 1].start() if index + 1 < len(headings) else len(guide)
        blocks = [m for m in guide_code if heading.end() < m.start() < end]
        if [m[1] for m in blocks] != ["swift", "objc"]:
            raise SystemExit(f"docs/guide.md §{number}: expected one Swift and one Objective-C block")
        if major <= 7:
            refs = re.findall(r'<img src="(images/[^"\n]+)"', guide_prose[heading.end():end])
            if len(refs) != 1 or not re.fullmatch(rf"images/{re.escape(number)}-[\w-]+\.png", refs[0]):
                raise SystemExit(f"docs/guide.md §{number}: expected one PNG named after the section")
            if refs[0] in images:
                raise SystemExit(f"docs/guide.md §{number}: duplicate image {refs[0]}")
            images.add(f"docs/{refs[0]}")
        guide_examples.append((number, blocks))

    if not guide_examples:
        raise SystemExit("docs/guide.md: no numbered examples found")

    on_disk = {p.relative_to(ROOT).as_posix() for p in (ROOT / "docs/images").glob("*.png")}
    if images != on_disk:
        raise SystemExit(f"docs/images mismatch: missing {sorted(images - on_disk)}, unreferenced {sorted(on_disk - images)}")
    print(f"docs/guide.md: {len(images)} illustrated sections + {len(guide_examples) - len(images)} extra sections verified", flush=True)

    # 2. Collect README.md code blocks (Package.swift + Quick Start Swift blocks).
    readme_code = [m for m in fence.finditer(readme) if m[1] in ("swift", "objc")]
    manifests = [m for m in readme_code if m[1] == "swift" and m[2].startswith("// swift-tools-version:")]
    readme_snippets = [m for m in readme_code if m not in manifests]
    if len(manifests) != 1:
        raise SystemExit("README.md: expected exactly one Package.swift block")

    sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], text=True).strip()
    target = f"{platform.machine()}-apple-ios15.0-simulator"
    with tempfile.TemporaryDirectory(prefix="textforge-docs-") as temp:
        scratch = Path(temp)
        manifest_dir = scratch / "manifest"
        manifest_dir.mkdir()
        (manifest_dir / "Package.swift").write_text(manifests[0][2], encoding="utf-8")
        result = subprocess.run(["xcrun", "swift", "package", "--package-path", manifest_dir, "dump-package"], stdout=subprocess.DEVNULL)
        if result.returncode:
            raise SystemExit("README.md: Package.swift block failed to compile")
        print("README.md: Package.swift OK", flush=True)

        build = scratch / "spm"
        run("xcrun", "swift", "build", "--scratch-path", build, "--triple", target, "--sdk", sdk, "--build-system", "swiftbuild")
        products = build / "out/Products/Debug-iphonesimulator"
        module_map = build / "out/Intermediates.noindex/GeneratedModuleMaps-iphonesimulator/TextForge.modulemap"

        failed = []

        def compile_block(label: str, source_name: str, lang: str, body: str, line_no: int):
            src = scratch / f"{label}.{ 'swift' if lang == 'swift' else 'm' }"
            if lang == "swift":
                src.write_text(f'import UIKit\nimport TextForge\n#sourceLocation(file: "{source_name}", line: {line_no})\n{body}', encoding="utf-8")
                cmd = ["xcrun", "swiftc", "-target", target, "-sdk", sdk, "-I", products, "-swift-version", "6",
                       "-parse-as-library", "-warnings-as-errors", "-c", src, "-o", scratch / "out.o"]
            else:
                src.write_text(f'@import UIKit;\n@import TextForge;\n#line {line_no} "{source_name}"\n{body}', encoding="utf-8")
                cmd = ["xcrun", "clang", "-target", target, "-isysroot", sdk, "-fmodules", "-fobjc-arc", "-Werror",
                       f"-fmodule-map-file={module_map}", "-c", src, "-o", scratch / "out.o"]
            if subprocess.run(cmd, cwd=ROOT).returncode:
                failed.append(f"{source_name} {label} ({lang})")

        for idx, snippet in enumerate(readme_snippets, 1):
            line_no = readme.count("\n", 0, snippet.start(2)) + 1
            print(f"Compiling README.md Quick Start #{idx} ({snippet[1]})", flush=True)
            compile_block(f"readme-{idx}", "README.md", snippet[1], snippet[2], line_no)

        for number, (swift, objc) in guide_examples:
            print(f"Compiling docs/guide.md §{number} (Swift and Objective-C)", flush=True)
            swift_line = guide.count("\n", 0, swift.start(2)) + 1
            objc_line = guide.count("\n", 0, objc.start(2)) + 1
            compile_block(f"guide-{number}-swift", "docs/guide.md", "swift", swift[2], swift_line)
            compile_block(f"guide-{number}-objc", "docs/guide.md", "objc", objc[2], objc_line)

        if failed:
            raise SystemExit(f"Documentation compilation failed: {', '.join(failed)}")

    print(
        f"Verified: {len(readme_snippets)} README snippets + {len(guide_examples)} Swift and {len(guide_examples)} Objective-C guide examples compiled",
        flush=True,
    )


if __name__ == "__main__":
    main()
