"""Build a static page per locale. Only *_html messages contain trusted markup."""

from html import escape
import json
from pathlib import Path
from string import Template
import sys

site = Path(__file__).parent
output = Path(sys.argv[1])
locales = {}
for path in sorted((site / "locales").glob("*.json")):
    messages = json.loads(path.read_text(encoding="utf-8"))
    for key, value in messages.items():
        if not isinstance(value, str) or not value.strip():
            raise SystemExit(f"{path.name} needs a translation for {key}")
    locales[path.stem] = {
        key: value if key.endswith("_html") else escape(value)
        for key, value in messages.items()
    }


def suffix(lang):
    return "" if lang == "en" else f".{lang}"


for lang, messages in locales.items():
    difference = messages.keys() ^ locales["en"].keys()
    if difference:
        raise SystemExit(f"{lang}.json differs from the English keys: {sorted(difference)}")

    # Hand-drawn lettering is optional. A new translation can use ordinary SVG text.
    artwork = site / "locales" / f"{lang}.svg"
    unit = (artwork.read_text(encoding="utf-8").strip() if artwork.exists()
            else f'<text y="48">{messages["years"]}</text>')

    for page in ("index", "guide"):
        alternates = []
        languages = []
        for code, strings in locales.items():
            href = f"{page}{suffix(code)}.html"
            alternates.append(f'<link rel="alternate" hreflang="{code}" href="{href}">')
            if code != lang:
                languages.append(f'<a hreflang="{code}" lang="{code}" href="{href}">{strings["language"]}</a>')

        template = Template((site / f"{page}.html").read_text(encoding="utf-8"))
        html = template.substitute(messages, lang=lang, suffix=suffix(lang), year_artwork=unit,
                                   alternates="\n  ".join(alternates), languages="\n        ".join(languages))
        (output / f"{page}{suffix(lang)}.html").write_text(html, encoding="utf-8")
