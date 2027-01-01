import pathlib
import re

root = pathlib.Path("EquilKit")
count = 0

unit_pattern = re.compile(r"(unit: [^,\n]+,)")


def patch_lines(text):
    lines = text.split("\n")
    out = []
    depth = 0
    in_block = False
    for line in lines:
        if not in_block and "DoseEntry(" in line:
            seg = line[line.index("DoseEntry("):]
            d = seg.count("(") - seg.count(")")
            if d > 0:
                in_block = True
                depth = d
                out.append(unit_pattern.sub(r"\1 decisionId: nil,", line))
                continue
        if in_block:
            depth += line.count("(") - line.count(")")
            if unit_pattern.search(line):
                line = unit_pattern.sub(r"\1 decisionId: nil,", line)
            out.append(line)
            if depth <= 0:
                in_block = False
            continue
        out.append(line)
    return "\n".join(out)


for path in root.rglob("*.swift"):
    original = path.read_text()
    text = original.replace(".internationalUnit()", ".internationalUnit")
    text = text.replace(".hour()", ".hour")
    text = text.replace("HKQuantity(", "LoopQuantity(")
    text = re.sub(r"DeviceStatusHighlight(?!State)", "PumpStatusHighlight", text)
    text = patch_lines(text)
    if text != original:
        path.write_text(text)
        count += 1
        print("patched", path)

print("files patched:", count)
