#!/usr/bin/env python3
"""Print the user-facing text of the widget, one string per line, for spell checking.

Reads i18n(), i18nc() and i18np() strings from the QML files, and the name and
description from metadata.json.
"""
import glob
import json
import re

CALL = re.compile(r'\bi18n[cp]?\(\s*((?:"(?:[^"\\]|\\.)*"\s*,?\s*)+)')
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')

for path in sorted(glob.glob("package/contents/**/*.qml", recursive=True)):
    text = open(path, encoding="utf-8").read()
    for call in CALL.finditer(text):
        for s in STRING.findall(call.group(1)):
            print(s.replace('\\"', '"'))

plugin = json.load(open("package/metadata.json", encoding="utf-8"))["KPlugin"]
print(plugin["Name"])
print(plugin["Description"])
