"""Check the generated app metadata against the lexers loaded by EControl."""

from pathlib import Path
import plistlib
import subprocess
import sys

tests = Path(__file__).resolve().parent
generator = tests.parent / "packaging" / "macos" / "make-plist.py"
info = plistlib.loads(subprocess.check_output([sys.executable, str(generator), "1.2.3"]))
assert info["CFBundleVersion"] == info["CFBundleShortVersionString"] == "1.2.3"
assert info["NSPrincipalClass"] == "TCocoaApplication"

extensions = set()
types = set()
for doc in info["CFBundleDocumentTypes"]:
    assert doc["CFBundleTypeName"]
    assert doc["CFBundleTypeRole"] == "Editor" and doc["LSHandlerRank"] == "Alternate"
    if "LSItemContentTypes" in doc:
        assert "CFBundleTypeExtensions" not in doc, "macOS would ignore these extensions"
        types.update(doc["LSItemContentTypes"])
    else:
        extensions.update(doc["CFBundleTypeExtensions"])

assert {"public.plain-text", "public.source-code"} <= types
assert not types.intersection({"public.item", "public.data"})
assert "*" not in extensions and not any("/" in ext for ext in extensions)
lexers = subprocess.check_output([str(tests / "testsyntax"), "--extensions"], encoding="utf-8")
expected = {s.lower() for s in lexers.split() if not s.startswith("/")}
assert {"pas", "md", "tfvars", "tsx"} <= expected, "missing bundled lexers"
missing = (expected | {"txt", "csv", "log"}) - extensions
assert not missing, f"Unregistered filename extensions: {sorted(missing)}"

service = next(s for s in info["NSServices"] if s["NSMessage"] == "openFilesInTyEditor")
assert "public.data" in service["NSSendFileTypes"]
assert service["NSPortName"] == info["CFBundleName"]
print(f"PASS: Finder service and {len(extensions)} document extensions")
