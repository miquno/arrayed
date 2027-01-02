#!/usr/bin/env python3
"""Checks that every text of the app is translated.

Usage: scripts/check-translations.py [--update] [DerivedData folder of a finished build]

Every entry of the String Catalogs needs a finished translation into each language, with the placeholders of the
source text. With the folder of a build, the catalog must also have exactly the texts that the compiler found in the
app's sources; --update adds and removes entries to match them. The translations are then written by hand.
"""
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

LANGUAGES = {"de": "German"}
REPO = Path(__file__).resolve().parent.parent
RESOURCES = REPO / "Arrayed" / "Resources"
TEXTS = RESOURCES / "Localizable.xcstrings"
DIALOGS = REPO / "Packages" / "UnraidAPI" / "Sources" / "UnraidAPI" / "Operations"
DIALOG_TEXT = re.compile(r'^\s+(?:title|message|confirmButton): "(.*)",?$', re.MULTILINE)
PLACEHOLDER = re.compile(r"%(?:(\d+)\$)?(@|(?:ll|l|h)?[dux]|l?f)")


def read(catalog):
    return json.loads(catalog.read_text(encoding="utf-8"))["strings"]


def placeholders(text):
    """The type of each argument by its position, so that a translation may use another order."""
    found = PLACEHOLDER.findall(text.replace("%%", ""))
    return {int(position or index): kind for index, (position, kind) in enumerate(found, start=1)}


def units(localization):
    """All texts of one translation: one, or several if it has variations such as plural forms."""
    if "stringUnit" in localization:
        yield localization["stringUnit"]
    for variations in localization.get("variations", {}).values():
        for variation in variations.values():
            yield from units(variation)


def untranslated(catalog):
    """What is wrong with the translations of one catalog."""
    for key, entry in read(catalog).items():
        if entry.get("shouldTranslate") is False:
            continue
        localizations = entry.get("localizations", {})
        source = next(units(localizations.get("en", {})), {}).get("value", key)
        for code, language in LANGUAGES.items():
            localization = localizations.get(code, {})
            texts = list(units(localization))
            if not texts or any(text["state"] != "translated" or not text["value"].strip() for text in texts):
                yield f'no finished {language} translation: "{key}"'
                continue
            expected = placeholders(source)
            for text in texts:
                used = placeholders(text["value"])
                # A plural form may leave out the number, as in "one error".
                fits = used.items() <= expected.items() if "variations" in localization else used == expected
                if not fits:
                    yield f'other placeholders in the {language} translation: "{key}"'


def extracted(build):
    """The files in which the compiler listed the texts of the app's sources."""
    names = {source.stem for source in (REPO / "Arrayed").rglob("*.swift")}
    folders = sorted(build.glob("Build/Intermediates.noindex/Arrayed.build/*/Arrayed.build/Objects-normal/*"))
    for folder in folders:
        # A build folder can still have files of sources that are gone.
        files = [str(file) for file in folder.glob("*.stringsdata") if file.stem in names]
        if files:
            return files
    sys.exit(f"error: no build of the app in {build}")


def dialog_texts():
    """The texts of the confirmation dialogs. They are in a package, for which the compiler lists no texts."""
    keys = set()
    for source in sorted(DIALOGS.glob("*.swift")):
        text = source.read_text(encoding="utf-8")
        found = DIALOG_TEXT.findall(text)
        if len(found) != 3 * text.count(" ConfirmationSummary("):
            sys.exit(f"error: {source.name}: every text of a dialog must be a literal in a line of its own")
        keys.update(found)
    location = {"startingColumn": 1, "startingLine": 1}
    entries = [{"comment": "", "key": key, "location": location} for key in sorted(keys)]
    return {"source": str(DIALOGS), "tables": {"Localizable": entries}, "version": 1}


def synchronize(catalog, build):
    with tempfile.TemporaryDirectory() as folder:
        dialogs = Path(folder) / "Dialogs.stringsdata"
        dialogs.write_text(json.dumps(dialog_texts()), encoding="utf-8")
        command = ["xcrun", "xcstringstool", "sync", str(catalog), "--stringsdata", *extracted(build), str(dialogs)]
        subprocess.run(command, check=True)


def outdated(build):
    """The texts that the catalog lacks, and those that the app no longer uses."""
    with tempfile.TemporaryDirectory() as folder:
        copy = Path(folder) / TEXTS.name
        shutil.copy(TEXTS, copy)
        synchronize(copy, build)
        before, after = read(TEXTS), read(copy)
    for key in sorted(after.keys() - before.keys()):
        yield f'not in the String Catalog: "{key}"'
    for key in sorted(before):
        if after.get(key, {"extractionState": "stale"}).get("extractionState") == "stale":
            yield f'no longer used by the app: "{key}"'


def main():
    arguments = [argument for argument in sys.argv[1:] if argument != "--update"]
    build = Path(arguments[0]) if arguments else None
    if "--update" in sys.argv:
        if build is None:
            sys.exit("error: --update needs the DerivedData folder of a finished build")
        synchronize(TEXTS, build)
    problems = []
    for catalog in sorted(RESOURCES.glob("*.xcstrings")):
        problems += [f"{catalog.name}: {text}" for text in untranslated(catalog)]
    if build is not None:
        problems += [f"{TEXTS.name}: {text}" for text in outdated(build)]
    for problem in problems:
        print(f"error: {problem}")
    if problems:
        sys.exit(1)
    print("check-translations: OK")


main()
