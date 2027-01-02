#!/usr/bin/env python3
"""Prepare the vendored SiBionics (硅基轻享 / GS1-P2) kit for inlining into the Trio app target.

The kit ships as three separate modules (SibionicsKit, SibionicsKitUI, SibionicsCore).
We compile all of them inside the Trio module so the CGM manager can be registered
statically in DeviceCatalog, exactly like the other kits Trio links in-process.
Inside one module the cross-module imports have to go, otherwise the compiler looks
for frameworks that are not built in this target.
"""
import os
import re
import sys

ROOTS = [
    "SibionicsKit/SibionicsKit",
    "SibionicsKit/SibionicsCore/Sources/SibionicsCore",
    "SibionicsKit/SibionicsKitUI",
]

STRIP = re.compile(r"^[ \t]*import[ \t]+(?:SibionicsKit|SibionicsKitUI)[ \t]*\r?\n", re.MULTILINE)

# Trio links another kit that defines its own `Logger` type in the app module, so the
# unqualified `Logger(...)` in the SiBionics sources resolves to that and fails to build.
# Pin it to the os module explicitly.
QUALIFY = [
    ("SibionicsKit/SibionicsKit/SibionicsLogger.swift",
     re.compile(r"(?<![\w.])Logger\(subsystem:"),
     "os.Logger(subsystem:"),
]

missing = [r for r in ROOTS if not os.path.isdir(r)]
if missing:
    print("FATAL: submodule not checked out: %s" % ", ".join(missing), file=sys.stderr)
    sys.exit(1)

touched = 0
for root in ROOTS:
    for dirpath, _, filenames in os.walk(root):
        for name in filenames:
            if not name.endswith(".swift"):
                continue
            path = os.path.join(dirpath, name)
            with open(path, encoding="utf-8") as handle:
                original = handle.read()
            patched = STRIP.sub("", original)
            if patched != original:
                with open(path, "w", encoding="utf-8") as handle:
                    handle.write(patched)
                touched += 1
                print("  stripped cross-module import: %s" % path)

print("patch_sibionics: %d file(s) rewritten" % touched)

for rel, pattern, replacement in QUALIFY:
    if not os.path.isfile(rel):
        print("WARN: %s missing" % rel, file=sys.stderr)
        continue
    with open(rel, encoding="utf-8") as handle:
        original = handle.read()
    patched = pattern.sub(replacement, original)
    if patched != original:
        with open(rel, "w", encoding="utf-8") as handle:
            handle.write(patched)
        print("  qualified os.Logger in %s" % rel)

# Trio raises a non-cancellable "Hey Trioneer, watch out! / I'm a Tester" alert on every launch
# when the build did not come from `main`. This fork always builds from `sibionics-v5`, so the
# popup would greet the user each time. Flip the upstream compile-time escape hatch so
# alertIfNeeded() returns immediately.
DEV_BRANCH_ALERTER = "Trio/Sources/Services/DevelopmentBranchAlerter/DevelopmentBranchAlerter.swift"
if os.path.isfile(DEV_BRANCH_ALERTER):
    with open(DEV_BRANCH_ALERTER, encoding="utf-8") as handle:
        original = handle.read()
    patched = original.replace("#if DEV_BRANCH_WARNING_DISABLED", "#if true")
    if patched != original:
        with open(DEV_BRANCH_ALERTER, "w", encoding="utf-8") as handle:
            handle.write(patched)
        print("  disabled non-main-branch startup warning")
    else:
        print("WARN: warning gate not found in %s" % DEV_BRANCH_ALERTER, file=sys.stderr)
else:
    print("WARN: %s missing" % DEV_BRANCH_ALERTER, file=sys.stderr)
