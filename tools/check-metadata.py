#!/usr/bin/env python3
"""Check package/metadata.json, and that Version went up if the package changed.

Usage: tools/check-metadata.py [BASE_REF]

With BASE_REF (such as origin/main), compares against that commit: if anything
under package/ changed, Version must be higher than the base's.
"""
import json
import re
import shutil
import subprocess  # nosec B404: runs git only, with fixed arguments
import sys

PATH = "package/metadata.json"
REQUIRED = ["Id", "Name", "Description", "Version", "License", "Icon", "Website", "Authors"]
errors = []


def version_tuple(v):
    return tuple(int(p) for p in v.split("."))


try:
    meta = json.load(open(PATH, encoding="utf-8"))
except (OSError, ValueError) as e:
    sys.exit(f"{PATH}: {e}")

if meta.get("KPackageStructure") != "Plasma/Applet":
    errors.append('KPackageStructure must be "Plasma/Applet"')
if not str(meta.get("X-Plasma-API-Minimum-Version", "")).startswith("6"):
    errors.append('X-Plasma-API-Minimum-Version must be "6.0" or later')
plugin = meta.get("KPlugin", {})
for key in REQUIRED:
    if not plugin.get(key):
        errors.append(f"KPlugin.{key} is missing or empty")
version = plugin.get("Version", "")
if version and not re.fullmatch(r"\d+\.\d+\.\d+", version):
    errors.append(f'KPlugin.Version "{version}" is not MAJOR.MINOR.PATCH')
if plugin.get("Id") and not re.fullmatch(r"[a-z0-9]+(\.[a-z0-9]+)+", plugin["Id"]):
    errors.append(f'KPlugin.Id "{plugin["Id"]}" is not a reverse-domain id')

if len(sys.argv) > 1 and not errors:
    base = sys.argv[1]
    git = shutil.which("git")
    if not git:
        sys.exit("git not found")
    if not re.fullmatch(r"[\w./-]+", base):
        sys.exit(f"Unexpected base ref: {base!r}")
    changed = subprocess.run([git, "diff", "--quiet", base, "--", "package/"]).returncode != 0  # nosec B603
    if changed:
        old = json.loads(subprocess.run([git, "show", f"{base}:{PATH}"], capture_output=True,  # nosec B603
                                        text=True, check=True).stdout)
        old_version = old.get("KPlugin", {}).get("Version", "0.0.0")
        if version_tuple(version) <= version_tuple(old_version):
            errors.append(f"package/ changed, so bump KPlugin.Version above {old_version} (it is {version})")
        if old.get("KPlugin", {}).get("Id") != plugin.get("Id"):
            errors.append("KPlugin.Id changed: Plasma would treat this as a new widget")

for e in errors:
    print(f"::error file={PATH}::{e}")
if errors:
    sys.exit(1)
print(f"{PATH} OK (version {version})")
