#!/usr/bin/env python3
"""Create a static WebGL 2 build with Godot 4.7.1 and no desktop windows."""
import gzip
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
DEST = BUILD / "web"
GODOT = os.environ.get("GODOT", "godot")


def run(project, *args):
    subprocess.run([GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(project),
                    "--log-file", str(BUILD / "web-export.log"), *args], check=True)


def build():
    BUILD.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=BUILD) as tmp:
        # Isolate imports and local editor preferences from published resources.
        project = Path(tmp) / "src"
        out = Path(tmp) / "web"
        project.mkdir()
        out.mkdir()
        for folder in ("assets", "scripts", "web"):
            shutil.copytree(ROOT / folder, project / folder, ignore=shutil.ignore_patterns(".DS_Store"))
        for file in ("main.tscn", "project.godot"):
            shutil.copy(ROOT / file, project / file)
        preset = (ROOT / "export_presets.cfg").read_text()
        if os.environ.get("GODOT_WEB_TEMPLATE"):
            template = Path(os.environ["GODOT_WEB_TEMPLATE"]).resolve(strict=True)
            preset = preset.replace("[preset.1.options]", '[preset.1.options]\ncustom_template/release="' + str(template) + '"')
        (project / "export_presets.cfg").write_text(preset)
        run(project, "--import")
        run(project, "--export-release", "Web", str(out / "index.html"))
        wasm = out / "index.wasm"
        js = out / "index.js"
        marker = "return fetch(file).then(function (response)"
        glue = js.read_text()
        if glue.count(marker) != 1 or not wasm.read_bytes().startswith(b"\x00asm"):
            raise RuntimeError("Unexpected engine template. Use the 4.7.1 single-thread release.")
        js.write_text(glue.replace(marker, "return window.kartAsset(file).then(function (response)"))
        (out / "index.wasm.bin").write_bytes(gzip.compress(wasm.read_bytes(), compresslevel=9, mtime=0))
        wasm.unlink()
        for file in ["style.css", "launcher.js", "badge.svg", "display.woff2", "robots.txt"]:
            shutil.copy(ROOT / "web" / file, out / file)
        shutil.copytree(ROOT / "web/screenshots", out / "screenshots")
        (out / "licenses").mkdir()
        for path in (ROOT / "licenses").glob("*.txt"):
            shutil.copy(path, out / "licenses" / path.name)
        shutil.copy(ROOT / "LICENSE", out / "licenses/LICENSE.txt")
        (out / ".nojekyll").touch()
        if "$GODOT_" in (out / "index.html").read_text() or (out / "index.pck").stat().st_size < 100000:
            raise RuntimeError("Incomplete web build")
        previous = Path(tmp) / "previous"
        if DEST.exists():
            DEST.rename(previous)
        try:
            out.rename(DEST)
        except OSError:
            if previous.exists():
                previous.rename(DEST)
            raise
    print("Static site:", DEST)


if __name__ == "__main__":
    build()
