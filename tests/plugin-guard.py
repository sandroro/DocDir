"""Changes documents like a plugin in transforms and runs guard.xslt

usage: plugin-guard.py GUARD STAGE-DIR...
"""
import copy
import os
import subprocess
import sys
import xml.etree.ElementTree as ET

DD = "{http://docdir.esg-gmbh.de}"
DDA = "{http://docdir.esg-gmbh.de/annotation}"
XHTML = "{http://www.w3.org/1999/xhtml}"


def leaf(root):
    """a fragment without subfragments and its parent"""
    for parent in root.iter(DD + "subfragments"):
        for fragment in parent.findall(DD + "fragment"):
            if not fragment.findall(f"{DD}subfragments/{DD}fragment") and fragment.find(f".//{XHTML}p") is not None:
                return parent, fragment
    raise AssertionError("no leaf")


def nothing(root):
    pass


def text(root):
    leaf(root)[1].find(f".//{XHTML}p").text = "changed"


def meta(root):
    ET.SubElement(leaf(root)[1].find(f"{DD}item/{DD}meta"), DD + "author").text = "Somebody"


def number(root):
    next(root.iter(XHTML + "section")).set("data-dd-idx", "99")


def added_fragment(root, name="urn:uuid:added"):
    parent, fragment = leaf(root)
    new = copy.deepcopy(fragment)
    for e in new.iter():
        e.attrib.pop("rev", None)
        if e.tag == DD + "name":
            e.text = name
    parent.insert(list(parent).index(fragment) + 1, new)


def added_generated_relation(root):
    relation = copy.deepcopy(next(root.iter(DD + "relation")))
    relation.set("ddsrc", "prep1")
    leaf(root)[1].find(f"{DD}item/{DD}relations").append(relation)


def removed_fragment(root):
    parent, fragment = leaf(root)
    parent.remove(fragment)


def moved_fragment(root):
    for parent in root.iter(DD + "subfragments"):
        fragments = parent.findall(DD + "fragment")
        if len(fragments) > 1:
            parent.remove(fragments[0])
            parent.insert(list(parent).index(fragments[-1]) + 1, fragments[0])
            return


def changed_revision(root):
    leaf(root)[1].find(DD + "item").set("rev", "0" * 64)


def removed_revision(root):
    del leaf(root)[1].find(DD + "item").attrib["rev"]


def changed_name(root):
    leaf(root)[1].find(f"{DD}item/{DD}name").text = "urn:uuid:other"


def changed_alias(root):
    leaf(root)[1].find(f"{DD}item/{DD}alias").text = "other"


def used_name(root):
    added_fragment(root, leaf(root)[1].find(DD + "name").text)


def relations(root):
    return next(r for r in root.iter(DD + "relations") if len(r))


def removed_relation(root):
    r = relations(root)
    r.remove(r[0])


def changed_relation(root):
    r = relations(root)[0]
    e = r if r.find("raw") is None else r.find("raw")
    e.text += "&rel=other"


def added_relation(root):
    relation = copy.deepcopy(next(root.iter(DD + "relation")))
    relation.set("ddsrc", "relations")
    e = relation if relation.find("raw") is None else relation.find("raw")
    e.text = "docdir:///urn:uuid:other/item"
    relations(root).append(relation)


KEPT = "elements with rev have to be kept"
LINKS = "changed relations or references of the source"
# change: number of annotated items or the expected message
cases = {
    nothing: 0, text: 1, meta: 1, added_fragment: 1, added_generated_relation: 0,
    removed_fragment: KEPT, moved_fragment: KEPT, changed_revision: KEPT, removed_revision: KEPT,
    changed_name: KEPT, changed_alias: KEPT, used_name: "a name which is used already",
    removed_relation: LINKS, changed_relation: LINKS, added_relation: LINKS,
}


def run(guard, source, changed):
    return subprocess.run(
        ["saxon", "-warnings:fatal", changed, guard, f"input=file://{source}", "plugin=test"],
        capture_output=True, text=True)


def annotations(xml):
    return [a for a in ET.fromstring(xml).iter(DDA + "annotation") if a.findtext(DDA + "alias") == "@plugin-test"]


failures = []
guard, *stages = sys.argv[1:]
for stage in stages:
    source = f"{stage}/fragment.full.xml"
    all_cases = dict(cases)
    if "prep4" in stage:
        all_cases[number] = 1
    for change, expected in all_cases.items():
        tree = ET.parse(source)
        change(tree.getroot())
        tree.write("changed.xml", encoding="utf-8")
        result = run(guard, source, "changed.xml")
        if isinstance(expected, str):
            ok = result.returncode != 0 and expected in result.stderr
        else:
            ok = result.returncode == 0 and len(annotations(result.stdout)) == expected
            ok = ok and ("docdir: warning" in result.stderr) == (expected > 0)
        print(f"{'ok' if ok else 'FAILED'} {stage} {change.__name__}")
        if not ok:
            failures.append(change.__name__)
            print(result.returncode, result.stderr[:1500])
    # a following plugin removes the annotation of the first one
    tree = ET.parse(source)
    text(tree.getroot())
    tree.write("changed.xml", encoding="utf-8")
    with open("first.xml", "w", encoding="utf-8") as f:
        f.write(run(guard, source, "changed.xml").stdout)
    result = run(guard, os.path.abspath("first.xml"), "changed.xml")
    if result.returncode == 0 or "removed annotations of other plugins" not in result.stderr:
        failures.append("removed_annotation")
        print("FAILED removed_annotation", result.stderr[:1500])
sys.exit(1 if failures else 0)
