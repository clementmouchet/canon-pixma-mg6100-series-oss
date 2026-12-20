# Diagnostiquer le scanner en ligne de commande

[English](scanning.md)

Pour les numérisations courantes, utilisez [le pilote et Transfert d’images](image-capture.fr.md). Les outils ci-dessous permettent de tester directement SANE lors du développement ou du dépannage.

La commande utilise l’utilitaire `scanimage` fourni avec le pilote installé ou compilé pour l’architecture du Mac dans `.build/scanner-build/`. Elle peut aussi utiliser le paquet `sane-backends` de Homebrew ou une version de `scanimage` accessible dans votre `PATH`. SANE reconnaît la MG6150 comme un modèle de la série MG6100 et indique une résolution maximale de 2 400 ppp en USB. [Liste des appareils pris en charge par SANE](https://www.sane-project.org/sane-mfgs.html)

Pour installer SANE séparément, exécutez `brew install sane-backends`. Vérifiez ensuite l’architecture avec `file -L "$(command -v scanimage)"`. La commande doit indiquer `arm64` sur un Mac avec puce Apple ou `x86_64` sur un Mac Intel. [Formule Homebrew](https://formulae.brew.sh/formula/sane-backends)

## Numériser en Wi-Fi

Allumez l’imprimante et connectez-la au même réseau local que le Mac. Relevez son adresse IPv4 dans les paramètres réseau de l’imprimante ou du routeur. Remplacez `192.168.1.50` par cette adresse, posez une page sur la vitre du scanner et exécutez les commandes suivantes depuis le répertoire du projet.

```sh
./mg6100series-scan --host 192.168.1.50 --list
./mg6100series-scan --host 192.168.1.50 scan.png
open scan.png
```

En Wi-Fi, le pilote utilise le protocole BJNP de Canon sur le port 8612. Un essai avec une MG6150 a produit une image PNG en niveaux de gris de 638 × 877 pixels à 75 ppp. Pour essayer la détection automatique, exécutez `./mg6100series-scan --list`. [Documentation réseau de SANE PIXMA](https://www.sane-project.org/man/sane-pixma.5.html)

## Numériser en USB

Reliez l’imprimante au Mac avec un câble USB permettant le transfert de données, puis allumez-la. L’identifiant de l’appareil doit commencer par `pixma:04A9174A`. Un essai direct avec SANE sur une MG6150 a produit une image PNG en niveaux de gris de 75 × 75 pixels à 75 ppp.

```sh
./mg6100series-scan --usb --list
./mg6100series-scan --usb --dpi 300 --mode gray scan.tiff
open scan.tiff
```

Pour numériser en USB avec une interface graphique, vous pouvez utiliser NAPS2. Il existe un programme d’installation pour les Mac avec puce Apple et NAPS2 inclut un pilote SANE. Dans la liste des périphériques, choisissez **SANE Driver**. [Guide de NAPS2 pour macOS](https://www.naps2.com/mac-scanning)

## Options et dépannage

- Sans les options `--dpi` et `--mode`, la numérisation se fait en couleur à 300 ppp. Les résolutions acceptées sont 75, 150, 300, 600, 1 200 et 2 400 ppp. L’extension du fichier détermine le format PNG, TIFF ou JPEG.
- Donnez un nouveau nom à chaque fichier. La commande écrit l’image en entier avant de la rendre disponible sous le nom choisi et préserve tout fichier existant. Enregistrez l’image sur un volume qui accepte les liens physiques, comme le disque interne de votre Mac au format APFS.
- Si la détection renvoie plusieurs connexions, utilisez `--usb`, `--host` ou `--device` suivi d’un identifiant affiché par `--list`.
- Pour obtenir les détails de la détection en Wi-Fi, exécutez `SANE_DEBUG_BJNP=5 ./mg6100series-scan --host 192.168.1.50 --list`. Vérifiez que l’adresse correspond à celle de l’imprimante et que les autres appareils du réseau peuvent la joindre. Si macOS a refusé l’accès au réseau local, autorisez votre application de terminal dans **Réglages Système → Confidentialité et sécurité → Réseau local**.
- Pour obtenir les détails de la détection en USB, exécutez `SANE_DEBUG_PIXMA=5 ./mg6100series-scan --usb --list`. Vérifiez le câble et fermez les autres applications qui utilisent le scanner avant de réessayer.

À chaque exécution, la commande utilise une configuration SANE temporaire et les droits de votre compte utilisateur habituel.
