"""Adds a notice to each section, see tests/default.nix"""
import json
import os
import xml.etree.ElementTree as ET

XHTML = "{http://www.w3.org/1999/xhtml}"

with open(os.environ["DOCDIR_OPTIONS"]) as f:
    options = json.load(f)
tree = ET.parse(os.path.join(os.environ["DOCDIR_INPUT"], "fragment.full.xml"))
for section in tree.iter(XHTML + "section"):
    notice = ET.SubElement(section, options.get("element", XHTML + "p"), {"class": "notice"})
    notice.text = options["text"]
tree.write(os.path.join(os.environ["DOCDIR_OUT"], "fragment.full.xml"), encoding="utf-8")
