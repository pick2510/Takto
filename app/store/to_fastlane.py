"""Writes the store listing (metadata/*.md, screenshots/) in the folder layout of fastlane deliver.

    python3 app/store/to_fastlane.py OUT [--whats-new]

OUT gets metadata/<locale>/*.txt and screenshots/<locale>/*.png. "What's New" is left out unless
--whats-new is given: App Store Connect refuses it for an app's first version.
"""
import datetime
import pathlib
import re
import shutil
import sys

HERE = pathlib.Path(__file__).parent
LOCALES = {"en": "en-US", "de": "de-DE", "fr": "fr-FR", "it": "it"}
FIELDS = {
    "Name": "name.txt",
    "Subtitle": "subtitle.txt",
    "Promotional text": "promotional_text.txt",
    "Keywords": "keywords.txt",
    "Description": "description.txt",
    "What's New": "release_notes.txt",
}
PRIVACY_URL = "https://pick2510.github.io/Takto/privacy.html"
SUPPORT_URL = "https://github.com/pick2510/Takto"
LIMITS = {"name.txt": 30, "subtitle.txt": 30, "promotional_text.txt": 170, "description.txt": 4000}


def sections(text):
    return {k: v.strip() for k, v in re.findall(r"^# (.+?)\n(.*?)(?=^# |\Z)", text, re.S | re.M)}


def main(out, whats_new):
    out = pathlib.Path(out)
    meta, shots = out / "metadata", out / "screenshots"
    for d in (meta, shots):
        shutil.rmtree(d, ignore_errors=True)
        d.mkdir(parents=True)
    (meta / "copyright.txt").write_text(f"{datetime.date.today().year} Dominik Strebel\n")
    (meta / "primary_category.txt").write_text("NAVIGATION\n")
    (meta / "secondary_category.txt").write_text("TRAVEL\n")
    for lang, locale in LOCALES.items():
        parts = sections((HERE / "metadata" / f"{lang}.md").read_text())
        d = meta / locale
        d.mkdir()
        for title, name in FIELDS.items():
            if name == "release_notes.txt" and not whats_new:
                continue
            value = parts[title]
            limit = 100 if name == "keywords.txt" else LIMITS.get(name)
            size = len(value.encode()) if name == "keywords.txt" else len(value)
            if limit and size > limit:
                sys.exit(f"{lang}: {title} is {size} long, at most {limit}")
            (d / name).write_text(value + "\n")
        (d / "privacy_url.txt").write_text(PRIVACY_URL + "\n")
        (d / "support_url.txt").write_text(SUPPORT_URL + "\n")
        s = shots / locale
        s.mkdir()
        # deliver orders screenshots by file name: 1_favourites, 2_departures, ...
        for png in sorted((HERE / "screenshots" / lang).glob("*.png")):
            shutil.copy(png, s / png.name)
        # The iPad's pictures are told apart by their size, not by their name.
        for png in sorted((HERE / "screenshots" / lang / "ipad").glob("*.png")):
            shutil.copy(png, s / f"ipad_{png.name}")
    print(f"store listing for {', '.join(LOCALES.values())} written to {out}")


if __name__ == "__main__":
    main(sys.argv[1], "--whats-new" in sys.argv)
