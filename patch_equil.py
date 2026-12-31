import pathlib
import re

root = pathlib.Path("EquilKit")
count = 0

for path in root.rglob("*.swift"):
    original = path.read_text()
    text = original.replace(".internationalUnit()", ".internationalUnit")
    text = text.replace(".hour()", ".hour")
    text = text.replace("HKQuantity(", "LoopQuantity(")

    lines = text.split("\n")
    out = []
    i = 0
    while i < len(lines):
        line = lines[i]
        out.append(line)
        if "DoseEntry(" in line and "init(" not in line:
            j = i + 1
            inserted = False
            while j < len(lines) and j <= i + 20:
                out.append(lines[j])
                stripped = lines[j].strip()
                if stripped.startswith("unit:"):
                    indent = lines[j][: len(lines[j]) - len(lines[j].lstrip())]
                    out.append(indent + "decisionId: nil,")
                    inserted = True
                    j += 1
                    break
                if stripped.endswith(")"):
                    break
                j += 1
            if inserted:
                i = j
                continue
        i += 1

    text = "\n".join(out)
    if text != original:
        path.write_text(text)
        count += 1
        print("patched", path)

print("files patched:", count)
