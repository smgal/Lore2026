"""Add full offline support to a release build in build/web."""

import base64
import hashlib
import json
from pathlib import Path
from urllib.parse import quote


def main():
    app = Path(__file__).resolve().parents[1]
    output = app / "build" / "web"
    index = output / "index.html"
    worker = output / "offline-worker.js"
    template = (app / "web" / worker.name).read_bytes()
    legacy_worker = output / "flutter_service_worker.js"
    if legacy_worker.exists() and legacy_worker.stat().st_size:
        raise SystemExit("Build with --pwa-strategy=none before preparing offline assets.")

    html = index.read_text(encoding="utf-8")
    script = '<script src="offline-status.js" defer></script>'
    if script not in html:
        index.write_text(html.replace("</body>", f"  {script}\n</body>"), encoding="utf-8")

    revision = hashlib.sha256(template)
    assets = []
    for path in sorted(output.rglob("*")):
        relative = path.relative_to(output)
        if (
            not path.is_file()
            or path == worker
            or path == legacy_worker
            or any(part.startswith(".") for part in relative.parts)
            or path.suffix in {".map", ".symbols"}
        ):
            continue
        url = quote(relative.as_posix())
        digest = hashlib.sha256(path.read_bytes()).digest()
        assets.append([url, "sha256-" + base64.b64encode(digest).decode("ascii")])
        revision.update(url.encode())
        revision.update(digest)

    worker.write_text(
        f"const REVISION = {json.dumps(revision.hexdigest())};\n"
        f"const ASSETS = {json.dumps(assets)};\n"
        + template.decode(),
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
