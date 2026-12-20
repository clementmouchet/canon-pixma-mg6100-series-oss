"""Check source and staged messages without contacting CUPS or a scanner."""

import json
import os
from pathlib import Path
import re
import subprocess
import sys


def read_catalog(path):
    return json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", path]))


def check_catalogs(files):
    english = read_catalog(files["en"])
    for path in files.values():
        messages = read_catalog(path)
        difference = english.keys() ^ messages.keys()
        if difference:
            sys.exit(f"{path} has missing or extra keys: {sorted(difference)}")
        for key, value in messages.items():
            if not value or re.findall(r"%.", value) != re.findall(r"%.", english[key]):
                sys.exit(f"{path} has an empty translation or incorrect placeholders for {key}")


def check(command, expected, *, status=0, **locale):
    env = dict(os.environ, LC_ALL="", LC_MESSAGES="", LANG="")
    env.update(locale)
    result = subprocess.run(command, env=env, capture_output=True, encoding="utf-8")
    output = result.stdout + result.stderr
    if result.returncode != status or expected not in output:
        sys.exit(f"{command} under {locale} returned {result.returncode}: {output!r}, expected {expected!r}")


driver = Path(sys.argv[1]).resolve()
catalogs = {file.stem: file for file in (driver / "share/localization").glob("*.strings")}
check_catalogs(catalogs)
check_catalogs({file.parent.stem: file for file in Path("installer/resources").glob("*.lproj/Localizable.strings")})

setup = driver / "bin/mg6100series-print-setup"
ink = driver / "bin/mg6100series-ink-levels"
for tool in [setup, driver / "bin/mg6100series-pair-scanner", driver / "bin/mg6100series-scan-service",
             Path("mg6100series-scan").resolve()]:
    check([tool, "--help"], "Usage:", LC_ALL="C", LC_MESSAGES="fr_FR.UTF-8")
    check([tool, "--help"], "Utilisation", LC_MESSAGES="fr_CA.UTF-8", LANG="en_US.UTF-8")
    check([tool, "--help"], "Utilisation", LANG="fr-FR")
    check([tool, "--help"], "Usage:", LANG="zz_ZZ.UTF-8")

check([setup, "--discover-usb", "extra"], "utilisez --discover-usb sans autre argument", status=1, LANG="fr")
check(["./mg6100series-scan", "--test%name"], "option inconnue --test%name", status=1, LANG="fr_FR.UTF-8")
check(["./mg6100series-scan", "--host"], "--host requires", status=1, LANG="en_US.UTF-8")
check([ink], "ERROR: La consultation des niveaux d’encre Canon", status=1, LANG="fr_FR.UTF-8")
check([ink], "ERROR: Canon ink levels", status=1, LANG="C")
print("Verified English and French driver messages and English fallback.")
