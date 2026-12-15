"""Append Workshop JSON and its optional images and fonts to an unsigned IPA."""
import hashlib
import json
import re
import sys
import zipfile
from pathlib import Path


def resources(player, lyrics, fonts, lock="", images=""):
    for name, folder in (("Player", player), ("Lyrics", lyrics), ("LockScreen", lock)):
        if not folder:
            continue
        paths = sorted(Path(folder).glob("*.json"))
        if not paths:
            raise SystemExit(f"No shader packages in {folder}")
        for path in paths:
            data = json.loads(path.read_bytes())
            style = name == "LockScreen"
            body = data.get("style" if style else "shader", data)
            if style and ("style" not in data or body.get("engine") != 1 or not body.get("id")):
                raise SystemExit(f"Invalid Lock Screen style in {path}")
            source = body.get("css" if style else "msl")
            if not isinstance(source, str) or not source.strip():
                raise SystemExit(f"Missing shader source or CSS in {path}")
            yield path, f"{name}/{path.name}"
            if not style:
                package = body.get("id") or path.stem
                if Path(package).name != package or package.startswith("."):
                    raise SystemExit(f"Invalid package identifier in {path}")
                for image in body.get("manifest", {}).get("images", []):
                    filename = image["file"]
                    if Path(filename).name != filename or filename.startswith("."):
                        raise SystemExit(f"Invalid image filename in {path}")
                    digest = image.get("hash", "")
                    if images and isinstance(digest, str) and re.fullmatch(r"[a-f0-9]{64}", digest):
                        source = Path(images) / f"{digest}.webp"
                        if source.is_file():
                            if hashlib.sha256(source.read_bytes()).hexdigest() != digest:
                                raise SystemExit(f"Shader image hash mismatch: {source}")
                            yield source, f"{name}/{package}/{filename}"
                            continue
                    for directory in (path.parent / package, path.with_suffix(""), path.parent):
                        source = directory / filename
                        if source.is_file() and source.resolve().is_relative_to(path.parent.resolve()):
                            yield source, f"{name}/{package}/{filename}"
                            break
                    else:
                        print(f"Warning: {body.get('name', package)} needs {package}/{filename}", file=sys.stderr)
        print(f"==> {name}: {len(paths)} shader packages")
    if fonts:
        for path in sorted(Path(fonts).rglob("*")):
            if path.suffix.lower() in (".otf", ".ttf") or path.name == "OFL.txt":
                yield path, "Fonts/" + path.relative_to(fonts).as_posix()


def bundle(archive, player, lyrics, fonts, lock="", images=""):
    files = list(resources(player, lyrics, fonts, lock, images))
    with zipfile.ZipFile(archive, "a", compression=zipfile.ZIP_DEFLATED) as ipa:
        info, = [n for n in ipa.namelist() if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", n)]
        root = info[:-len("Info.plist")] + "ChromaShaders/"
        if any(n.startswith(root) for n in ipa.namelist()):
            raise SystemExit("Shader resources already present; use a clean input IPA")
        for path, relative in files:
            ipa.write(path, root + relative)


if __name__ == "__main__":
    bundle(*sys.argv[1:])
