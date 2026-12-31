import pathlib
import re

root = pathlib.Path("EquilKit")
count = 0

for path in root.rglob("*.swift"):
    original = path.read_text()
    text = original
    text = text.replace(".internationalUnit()", ".internationalUnit")
    text = text.replace(".hour()", ".hour")
    text = text.replace("HKQuantity(", "LoopQuantity(")
    text = re.sub(
        r"(DoseEntry\(\s*\n(\s*)type: [^\n]+\n)",
        r"\1\2decisionId: nil,\n",
        text,
    )
    if text != original:
        path.write_text(text)
        count += 1
        print("patched", path)

print("files patched:", count)
