#!/usr/bin/env python3
"""Build dist/shift-calendar.html — one self-contained file, no server needed.

    python3 tools/build_single_file.py

Steps
  1. compile tools/web_entry.dart to JS with dart2js. The entry imports the very
     same lib/parsing + lib/models code the Android app uses, so parsing and
     shift classification can never drift between platforms;
  2. make sure PDF.js (the UMD/ES5 legacy build, for older iOS Safari) is cached
     in web_app/vendor/ — downloaded once, then inlined so the output needs no
     network at runtime;
  3. inline CSS, PDF.js, the PDF.js worker (base64 -> Blob URL), the compiled
     parser, the UI script, the sample roster and the app icon.

Note: this script is Python (not Dart) on purpose — `dart run` on this package
would build pdfium's native-asset hooks, which need a C toolchain, while
`dart compile js` (which has no use for them) does not.
"""
from __future__ import annotations

import base64
import pathlib
import shutil
import subprocess
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEB_APP = ROOT / "web_app"
BUILD = ROOT / "build" / "web_app"
DIST = ROOT / "dist"

PDFJS_VERSION = "3.11.174"
PDFJS_BASE = f"https://cdn.jsdelivr.net/npm/pdfjs-dist@{PDFJS_VERSION}/legacy/build"


def fail(message: str) -> "NoReturn":
    print(f"error: {message}", file=sys.stderr)
    raise SystemExit(1)


def ensure_vendor(name: str) -> pathlib.Path:
    target = WEB_APP / "vendor" / name
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists() and target.stat().st_size > 1024:
        print(f"using cached {target.relative_to(ROOT)}")
        return target
    url = f"{PDFJS_BASE}/{name}"
    print(f"downloading {url}")
    try:
        with urllib.request.urlopen(url) as response, open(target, "wb") as handle:
            handle.write(response.read())
    except Exception as error:  # noqa: BLE001 - surfaced to the user
        fail(f"could not download {url}: {error}")
    return target


def compile_parser() -> pathlib.Path:
    dart = shutil.which("dart")
    if dart is None:
        fail(
            "`dart` was not found on PATH. Add the Flutter/Dart SDK bin directory, "
            "e.g. export PATH=\"$PWD/../.flutter-sdk/flutter/bin:$PATH\""
        )
    output = BUILD / "parser.js"
    BUILD.mkdir(parents=True, exist_ok=True)
    print("compiling tools/web_entry.dart -> build/web_app/parser.js")
    result = subprocess.run(
        [
            dart,
            "compile",
            "js",
            "-O4",
            str(ROOT / "tools" / "web_entry.dart"),
            "-o",
            str(output),
        ],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        sys.stderr.write(result.stdout)
        sys.stderr.write(result.stderr)
        fail(f"dart2js failed with exit code {result.returncode}")
    print(f"  {result.stdout.strip().splitlines()[-1] if result.stdout.strip() else 'ok'}")
    return output


def read_text(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


def guard(source: str) -> str:
    """Keep inline <script> bodies from closing the tag early."""
    return source.replace("</script", "<\\/script")


def main() -> None:
    pdfjs = ensure_vendor("pdf.min.js")
    worker = ensure_vendor("pdf.worker.min.js")
    parser = compile_parser()

    template = read_text(WEB_APP / "index.template.html")
    replacements = {
        "{{CSS}}": guard(read_text(WEB_APP / "app.css")),
        "{{PDFJS}}": guard(read_text(pdfjs)),
        "{{PARSER}}": guard(read_text(parser)),
        "{{APP}}": guard(read_text(WEB_APP / "app.js")),
        "{{PDF_WORKER_B64}}": base64.b64encode(worker.read_bytes()).decode("ascii"),
        "{{SAMPLE_PDF_B64}}": base64.b64encode(
            (ROOT / "assets" / "sample_roster.pdf").read_bytes()
        ).decode("ascii"),
        "{{ICON_B64}}": base64.b64encode(
            (WEB_APP / "icon-180.png").read_bytes()
        ).decode("ascii"),
    }

    html = template
    for placeholder, value in replacements.items():
        if placeholder not in html:
            fail(f"placeholder {placeholder} missing from web_app/index.template.html")
        html = html.replace(placeholder, value)

    DIST.mkdir(parents=True, exist_ok=True)
    output = DIST / "shift-calendar.html"
    output.write_text(html, encoding="utf-8")

    size_mb = output.stat().st_size / (1024 * 1024)
    print()
    print(f"  {output.relative_to(ROOT)}  {size_mb:.2f} MB  (single file)")
    print("  open it directly, or serve it:")
    print("    python3 -m http.server 8080 --directory dist")


if __name__ == "__main__":
    main()
