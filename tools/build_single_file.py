#!/usr/bin/env python3
"""Build the cross-device web app.

    python3 tools/build_single_file.py

Outputs
  dist/web/                  installable PWA (deploy this folder to any HTTPS
                             static host; works on Android, iOS and desktop)
  dist/shift-calendar.html   one self-contained file, no server needed

Steps
  1. compile tools/web_entry.dart to JS with dart2js. The entry imports the very
     same lib/parsing + lib/models code the native app uses, so parsing, shift
     classification and the shuttle schedule can never drift between platforms;
  2. make sure PDF.js (the UMD/ES5 legacy build, for older iOS Safari) is cached
     in web_app/vendor/ — downloaded once, then inlined so the output needs no
     network at runtime;
  3. inline CSS, PDF.js, the PDF.js worker (base64 -> Blob URL), the compiled
     parser, the UI script, the sample roster and the app icon;
  4. emit both the deployable PWA directory (with manifest, icons and service
     worker) and the single-file HTML build.
"""
from __future__ import annotations

import base64
import hashlib
import pathlib
import shutil
import subprocess
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEB_APP = ROOT / "web_app"
BUILD = ROOT / "build" / "web_app"
DIST = ROOT / "dist"
PWA_DIST = DIST / "web"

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


def render_html(
    template: str,
    *,
    css: str,
    pdfjs: str,
    parser: str,
    app: str,
    worker: pathlib.Path,
    sample_pdf: pathlib.Path,
    icon: pathlib.Path,
    apple_touch_icon: str,
    head_extra: str,
    config_script: str,
) -> str:
    icon_b64 = base64.b64encode(icon.read_bytes()).decode("ascii")
    replacements = {
        "{{CSS}}": guard(css),
        "{{PDFJS}}": guard(pdfjs),
        "{{PARSER}}": guard(parser),
        "{{APP}}": guard(app),
        "{{HEAD_EXTRA}}": head_extra,
        "{{CONFIG_SCRIPT}}": config_script,
        "{{PDF_WORKER_B64}}": base64.b64encode(worker.read_bytes()).decode("ascii"),
        "{{SAMPLE_PDF_B64}}": base64.b64encode(sample_pdf.read_bytes()).decode("ascii"),
        "{{ICON_B64}}": icon_b64,
        "{{APPLE_TOUCH_ICON}}": apple_touch_icon,
    }
    html = template
    for placeholder, value in replacements.items():
        if placeholder not in html:
            fail(f"placeholder {placeholder} missing from web_app/index.template.html")
        html = html.replace(placeholder, value)
    return html


def build_pwa(html: str) -> None:
    icons_src = WEB_APP / "icons"
    manifest_src = WEB_APP / "manifest.webmanifest"
    sw_template = read_text(WEB_APP / "sw.template.js")
    if not icons_src.is_dir():
        fail("web_app/icons/ is missing")

    PWA_DIST.mkdir(parents=True, exist_ok=True)
    icons_dst = PWA_DIST / "icons"
    icons_dst.mkdir(parents=True, exist_ok=True)
    for icon_file in sorted(icons_src.glob("*.png")):
        shutil.copyfile(icon_file, icons_dst / icon_file.name)
    apple_icon = WEB_APP / "icon-180.png"
    shutil.copyfile(apple_icon, icons_dst / "icon-180.png")
    shutil.copyfile(manifest_src, PWA_DIST / "manifest.webmanifest")

    index_path = PWA_DIST / "index.html"
    index_path.write_text(html, encoding="utf-8")

    # Change the service-worker cache name whenever any precached byte changes,
    # so deployed clients pick up the new build on their next visit.
    digest = hashlib.sha256()
    digest.update(html.encode("utf-8"))
    digest.update(manifest_src.read_bytes())
    digest.update(sw_template.encode("utf-8"))
    digest.update(apple_icon.read_bytes())
    for icon_file in sorted(icons_src.glob("*.png")):
        digest.update(icon_file.read_bytes())
    cache_version = digest.hexdigest()[:12]
    sw_code = sw_template.replace("{{CACHE_VERSION}}", cache_version)
    if "{{CACHE_VERSION}}" in sw_code:
        fail("could not stamp the service worker cache version")
    (PWA_DIST / "sw.js").write_text(sw_code, encoding="utf-8")


def main() -> None:
    pdfjs = ensure_vendor("pdf.min.js")
    worker = ensure_vendor("pdf.worker.min.js")
    parser = compile_parser()

    template = read_text(WEB_APP / "index.template.html")
    css = read_text(WEB_APP / "app.css")
    app = read_text(WEB_APP / "app.js")
    pdfjs_code = read_text(pdfjs)
    parser_code = read_text(parser)
    sample_pdf = ROOT / "assets" / "sample_roster.pdf"
    icon = WEB_APP / "icon-180.png"

    # Deployable, installable PWA (served over HTTPS or localhost).
    pwa_html = render_html(
        template,
        css=css,
        pdfjs=pdfjs_code,
        parser=parser_code,
        app=app,
        worker=worker,
        sample_pdf=sample_pdf,
        icon=icon,
        apple_touch_icon="icons/icon-180.png",
        head_extra='<link rel="manifest" href="manifest.webmanifest" />',
        config_script="window.__SHIFT_CALENDAR_PWA__ = true;",
    )
    build_pwa(pwa_html)

    # Single-file build: open it directly, email it, or drop it anywhere.
    icon_b64 = base64.b64encode(icon.read_bytes()).decode("ascii")
    single_html = render_html(
        template,
        css=css,
        pdfjs=pdfjs_code,
        parser=parser_code,
        app=app,
        worker=worker,
        sample_pdf=sample_pdf,
        icon=icon,
        apple_touch_icon="data:image/png;base64," + icon_b64,
        head_extra="",
        config_script="window.__SHIFT_CALENDAR_PWA__ = false;",
    )
    DIST.mkdir(parents=True, exist_ok=True)
    single_path = DIST / "shift-calendar.html"
    single_path.write_text(single_html, encoding="utf-8")

    pwa_index = PWA_DIST / "index.html"
    print()
    print(
        f"  {pwa_index.relative_to(ROOT)}  "
        f"{pwa_index.stat().st_size / (1024 * 1024):.2f} MB  (PWA — deploy dist/web/)"
    )
    print(
        f"  {single_path.relative_to(ROOT)}  "
        f"{single_path.stat().st_size / (1024 * 1024):.2f} MB  (single file)"
    )
    print()
    print("  installable PWA on a static host or local server:")
    print("    python3 -m http.server 8080 --directory dist/web")
    print("  single file:")
    print("    open dist/shift-calendar.html directly")


if __name__ == "__main__":
    main()
