"""Generate the app's document associations from the bundled lexer tables."""

from pathlib import Path
import plistlib
import re
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def lexer_extensions(path, field):
    groups = re.findall(r"^\s*" + field + r"\s*'([^']*)'", path.read_text(encoding="utf-8"), re.M)
    if not groups:
        raise ValueError(f"No lexer extensions found in {path}")
    for group in groups:
        for token in group.lower().split():
            # /Makefile, /Dockerfile, etc. match a whole filename.
            if token.startswith("/"):
                continue
            if not re.fullmatch(r"[a-z0-9_+-]+", token):
                raise ValueError(f"Unexpected lexer extension {token!r} in {path}")
            yield token


def make_plist(version):
    with (HERE / "Info.plist").open("rb") as f:
        info = plistlib.load(f)
    info["CFBundleShortVersionString"] = info["CFBundleVersion"] = version
    doc = next(d for d in info["CFBundleDocumentTypes"] if "CFBundleTypeExtensions" in d)
    extensions = set(doc["CFBundleTypeExtensions"])
    extensions.update(lexer_extensions(ROOT / "src/syntax/usyntaxdefs.pas", r"Extensions\s*:"))
    extensions.update(lexer_extensions(ROOT / "data/lexlib/lib.lxl", r"Extentions\s*="))
    doc["CFBundleTypeExtensions"] = sorted(extensions)
    return info


if __name__ == "__main__":
    plistlib.dump(make_plist(sys.argv[1]), sys.stdout.buffer, sort_keys=False)
