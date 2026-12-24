# Canon PIXMA MG6100 Series OSS

[English](README.md)

Ce **pilote natif d’impression et de numérisation pour macOS** prend en charge les imprimantes **Canon PIXMA de la série MG6100** sur les **Mac avec puce Apple** et les **Mac Intel**.
Imprimez depuis la boîte de dialogue d’impression de macOS et numérisez avec Transfert d’images ou Aperçu.
Le programme d’installation inclut les moteurs Gutenprint et SANE PIXMA ainsi qu’un service AirScan local.

![Informations sur l’imprimante dans macOS](docs/screenshots/printer-info.png)

[Site du pilote et guide d’installation](https://clementmouchet.github.io/canon-pixma-mg6100-series-oss/index.fr.html)

## Imprimantes compatibles

MG6100, MG6110, MG6120, PIXUS MG6130, MG6140, MG6150, MG6170, MG6180.

## Installation

1. Allumez l’imprimante. Connectez-la au même réseau que le Mac ou utilisez un câble USB permettant le transfert de données.
2. Téléchargez le paquet depuis [GitHub Releases](https://github.com/clementmouchet/canon-pixma-mg6100-series-oss/releases/latest), ouvrez-le et autorisez l’installation dans macOS. Choisissez `Canon-PIXMA-MG6100-Series-OSS-arm64.pkg` pour un Mac avec puce Apple ou `Canon-PIXMA-MG6100-Series-OSS-x86_64.pkg` pour un Mac Intel.
3. Utilisez la boîte de dialogue d’impression de macOS ou [ouvrez Transfert d’images](docs/image-capture.fr.md).

Les deux versions nécessitent macOS 15 Sequoia ou une version ultérieure. Le service de numérisation démarre à l’installation, puis à chaque démarrage du Mac. Si macOS affiche un réglage d’activité en arrière-plan pour le pilote, laissez-le activé pour pouvoir numériser. Le service rend le scanner accessible sur l’interface de bouclage de ce Mac. Si le programme d’installation détecte l’imprimante et le scanner, il les regroupe sous une même entrée dans **Imprimantes et scanners** pour la connexion utilisée.

## Impression

Sélectionnez votre imprimante Canon dans la boîte de dialogue d’impression. Pour chaque type de connexion, le programme d’installation crée automatiquement une file d’attente s’il détecte une seule imprimante compatible. Il reprend le nom annoncé par l’imprimante ou, à défaut, **Canon PIXMA MG6100 Series**. Le pilote ajoute **(WiFi)** ou **(USB)** au nom affiché de chaque file d’attente native.

Pour ajouter l’imprimante une fois connectée, ouvrez **Réglages Système → Imprimantes et scanners → Ajouter une imprimante, un scanner ou un fax**. Sélectionnez l’appareil Canon et conservez le nom proposé par macOS ou saisissez celui de votre choix. Dans **Utiliser → Sélectionner le logiciel**, choisissez **Canon PIXMA MG6100 Series OSS**. Le suffixe indiquant la connexion apparaît après l’ajout de l’imprimante. Le champ **Type** indique les noms et les versions des composants libres inclus. [Guide Apple de configuration des imprimantes](https://support.apple.com/fr-fr/guide/mac-help/mh14004/mac)

Pour configurer manuellement la connexion Wi-Fi, ouvrez l’onglet **IP**. Saisissez l’adresse de l’imprimante, choisissez **Line Printer Daemon (LPD)** et indiquez `auto` dans le champ **File d’attente**. Dans **Utiliser**, choisissez **Canon PIXMA MG6100 Series OSS**. Sur l’imprimante, vous trouverez son adresse dans **Configuration → Paramètres périphérique → Paramètres réseau → Confirmer paramètres réseau**. Les options d’activation du protocole LPR et de diffusion du service LPR se trouvent dans **Paramètres réseau → Autres paramètres**. [Manuel de la série Canon MG6100 en anglais](https://files.canon-europe.com/files/soft39403/Manual/Canon%20MG6100%20EN.pdf#page=856)

### Préréglages d’impression

**IJ Match s’active automatiquement** pour les préréglages de document, de photo et de CD. Pour chaque combinaison de papier et de qualité, le pilote applique les quantités d’encre mesurées avec le pilote Linux de Canon pour la MG6100. Il ignore alors les réglages de luminosité, de contraste et de saturation de Gutenprint. [Méthode de mesure et de test d’IJ Match](printing/reference/README.fr.md)

Pour imprimer **un PDF ou un autre document sur papier brillant**, chargez le papier dans le bac arrière, face imprimable vers le haut, puis choisissez le format de la feuille dans la boîte de dialogue d’impression. Sélectionnez **Document - Brillant haute qualité (IJ Match)** pour le papier brillant ordinaire ou **Document - Brillant II haute qualité (IJ Match)** pour le papier Canon Photo Paper Plus Glossy II. Les deux préréglages impriment en recto seul à 600 ppp avec les mêmes cinq encres que les préréglages photo et ajustent la page entière à la zone imprimable.

Par défaut, les documents sur papier ordinaire s’impriment en **recto verso avec reliure sur le bord long**. Les quatre préréglages pour papier ordinaire utilisent la qualité Standard à 600 ppp et sélectionnent automatiquement la source du papier. Choisissez le format du papier dans la boîte de dialogue d’impression.

| Impression | Préréglage couleur | Préréglage en niveaux de gris |
| --- | --- | --- |
| Recto verso | **Document - Couleur (recto verso)** | **Document - Niveaux de gris (recto verso)** |
| Recto seul | **Document - Couleur (recto seul)** | **Document - Niveaux de gris (recto seul)** |

Pour relier les pages sur le bord court ou augmenter la qualité, utilisez les réglages **Impression recto verso** et **Qualité d’impression**. Les préréglages génériques **Couleur**, **Niveaux de gris**, **Couleur haute qualité** et **Niveaux de gris haute qualité** respectent le choix de reliure. Si l’ancien réglage par défaut du papier ordinaire était le recto seul, le programme d’installation le remplace par le recto verso avec reliure sur le bord long. Ce changement ne s’applique qu’à la première mise à jour. Il conserve la reliure sur le bord court et les modifications ultérieures des réglages par défaut de la file d’attente. Une application peut mémoriser ses propres réglages.

**Noir et blanc rapide** imprime toujours en recto seul à 300 ppp. Sur papier ordinaire, tous les préréglages de document en niveaux de gris et en recto seul utilisent uniquement la grande cartouche de noir pigmenté (PGBK). En recto verso, l’impression en niveaux de gris utilise aussi le cyan, le magenta et le jaune. La petite cartouche de noir à base de colorant (BK) ne prend pas le relais lorsque la cartouche PGBK est vide. Remplacez la cartouche épuisée. Le nettoyage de la tête d’impression peut consommer d’autres encres. [Explications de Canon sur les deux cartouches de noir](https://files.canon-europe.com/files/soft39403/Manual/Canon%20MG6100%20EN.pdf#page=120)

### Impression de photos

Chargez le papier photo **dans le bac arrière, face imprimable vers le haut**. Sélectionnez la file d’attente native **(WiFi)** ou **(USB)**, puis le format de la feuille et un préréglage. Les préréglages photo impriment en recto seul à 600 × 600 ppp en haute qualité. Vous pouvez toujours régler le format de page, l’échelle et l’impression sans marges. [Guide Canon de l’impression photo sur la MG6150](https://www.manualslib.com/manual/1144166/Canon-Pixma-Mg6150.html?page=77)

| Préréglage | Utilisation |
| --- | --- |
| **Photo brillante - Haute qualité (IJ Match)** | Impression couleur à cinq encres sur papier photo brillant ordinaire. |
| **Brillant II - Haute qualité (IJ Match)** | Même traitement des couleurs, avec les réglages d’alimentation et de support du papier Canon Photo Paper Plus Glossy II. |
| **Photo noir et blanc - Haute qualité** | Photos sur papier brillant avec uniquement les petites cartouches de noir à base de colorant (BK) et de gris (GY). |
| **Photo mate - Haute qualité** | Impression couleur sur papier mat avec le cyan, le magenta, le jaune et le noir photo. |

**Photo noir et blanc - Haute qualité** suit les courbes de noir et de gris mesurées avec le pilote Canon. Le mode niveaux de gris de Canon emploie aussi les encres de couleur. Ce préréglage n’utilise ni cyan, ni magenta, ni jaune, ce qui peut éclaircir certaines nuances.

Pour une configuration manuelle, choisissez **Bac arrière**, **600 ppp**, **Type d’image → Photographie** et l’impression en recto seul. Sélectionnez **Papier photo brillant**, **Photo Paper Plus Glossy II**, **Photo Paper Pro Platinum** ou **Photo Paper Plus Semi-gloss**. Sous **Encres pour papier photo brillant**, choisissez **Couleur (5 encres)** ou **Noir et gris (BK + GY)**. Une image source en niveaux de gris sélectionne également les encres BK et GY sur ces papiers. La qualité **Standard** utilise six niveaux de points gris et la qualité **Haute** en utilise huit. Les réglages manuels qui reproduisent le type de papier, la qualité et le mode couleur d’un préréglage activent aussi IJ Match. Les autres combinaisons, par exemple le papier brillant en qualité Standard ou le papier Pro Platinum, utilisent le traitement des couleurs de Gutenprint.

Après une mise à jour, sélectionnez à nouveau un préréglage pour papier brillant si votre application a mémorisé un ancien réglage High ou Vivid. En ligne de commande, utilisez `APPrinterPreset=GlossyIJ` pour le papier brillant ordinaire ou `APPrinterPreset=Glossy2IJ` pour le papier Glossy II.

Le réglage manuel **Autre papier photo** reste disponible pour l’impression à quatre encres à 600 ppp. Le papier mat, les disques et le papier ordinaire conservent leurs propres modes sans encre grise (GY).

### Impression sur un CD

Choisissez **CD haute qualité (120 mm)** sur un modèle équipé du plateau pour disque Canon **G**, avec un disque de 120 mm imprimable par jet d’encre. Si l’application conserve le format de papier précédent, choisissez **CD - 5 pouces**. Le préréglage utilise le plateau CD et le support **Disque imprimable (compatible)** pour une impression couleur en recto seul à 600 ppp. Les formats mini et personnalisés ne génèrent pas la commande requise pour le plateau G avec ce pilote.

Centrez votre illustration sur une page carrée. Le pilote masque les coins et le trou central. Le réglage **Taille du moyeu du CD → Normal** laisse une zone centrale non imprimée d’environ 43 mm de diamètre. Choisissez **Imprimer sur le moyeu** uniquement si le revêtement imprimable s’étend jusqu’à un diamètre intérieur de 16 mm. Le diamètre extérieur de l’impression est d’environ 116 mm.

**Attendez que l’imprimante vous demande de charger le disque** avant d’ouvrir le capot intérieur et d’insérer le plateau G, face imprimable du disque vers le haut. Suivez les [instructions de Canon pour charger un disque](https://www.canon.com.au/support/sims-content?cid=11706EEA3E4545CD94B97E639249ACD2&ctype=ts&pid=267dd18e1503470ca3deafd430dde714). L’alignement sur un disque réel reste à vérifier.

## Niveaux d’encre

Dans le **Centre d’impression**, sélectionnez votre imprimante et choisissez **Imprimante → Infos sur l’imprimante → Niveaux des fournitures**. Le pilote récupère les estimations de l’imprimante pour les six cartouches via la connexion sélectionnée. Pour actualiser les niveaux, exécutez la commande suivante avec `WiFi` ou `USB` selon la file d’attente. Cette opération ne consomme aucune feuille. [Guide Apple du Centre d’impression](https://support.apple.com/fr-fr/guide/mac-help/mchl33bd189d/mac)

```sh
/Library/Printers/CanonMG6100Series/bin/mg6100series-print-setup --refresh-supplies USB
```

## Numérisation

Dans **Réglages Système → Imprimantes et scanners**, sélectionnez l’entrée qui regroupe l’imprimante et le scanner, puis cliquez sur **Ouvrir le scanner**. Dans **Transfert d’images**, sélectionnez **Canon PIXMA MG6100 Series (Wi-Fi)** ou **Canon PIXMA MG6100 Series (USB)** sous **Partagés**. Cliquez sur **Afficher les détails** pour choisir la zone de numérisation, la résolution, le format et la destination. Dans Aperçu, choisissez **Fichier → Importer depuis le scanner**.

## Configuration USB après la suppression du pilote Canon d’origine

Si une tâche d’impression USB reste bloquée et que le Centre d’impression mentionne le module supprimé `CIJUSBClassDriver2.plugin`, redémarrez le Mac pour supprimer l’association avec l’ancien pilote USB. La MG6100 utilise le module d’impression USB de macOS.

## Langues

macOS choisit le français ou l’anglais pour le programme d’installation et la boîte de dialogue d’impression. Sur le site, cliquez sur **Français** ou **English** pour changer de langue. La [commande de numérisation](docs/scanning.fr.md) et les outils de configuration utilisent la première variable non vide parmi `LC_ALL`, `LC_MESSAGES` et `LANG`, puis la langue préférée du Mac. Toutes les variantes régionales du français utilisent la même traduction. Pour les autres langues, le texte s’affiche en anglais.

Pour consulter l’aide en français sans connecter l’appareil, exécutez `LC_ALL=fr_FR.UTF-8 ./mg6100series-scan --help`.

Pour ajouter une langue, remplacez `fr` par son code à deux lettres et enregistrez les fichiers en UTF-8.

| Composant | Fichiers de traduction |
| --- | --- |
| Programme d’installation | Copiez [fr.lproj](installer/resources/fr.lproj/) et traduisez le fichier de présentation et l’avertissement relatif à l’architecture du Mac. |
| Outils en ligne de commande et diagnostics des niveaux d’encre | Copiez [en.strings](localization/en.strings) sur le modèle de [fr.strings](localization/fr.strings). Conservez les clés et les paramètres de formatage. |
| Boîte de dialogue et filtre d’impression | Fournissez les deux fichiers [fr.ppd et fr.po](printing/gutenprint/locales/). Conservez les identifiants des options CUPS et des préréglages, ainsi que les préfixes des messages. |
| Site web | Copiez [en.json](site/locales/en.json) en utilisant le code de langue comme nom de fichier. Seules les clés se terminant par `_html` acceptent du balisage. Le fichier SVG qui accompagne l’âge de l’imprimante est facultatif. |
| Documentation | Ajoutez les fichiers Markdown traduits sur le modèle de [README.fr.md](README.fr.md) et reliez les versions entre elles. |

Exécutez `./build-site` pour vérifier les traductions et consulter les pages dans `.build/site/`. Les pages anglaises conservent leur adresse d’origine. Les pages françaises sont `index.fr.html` et `guide.fr.html`. Les deux scripts de compilation utilisent Python 3 et sa bibliothèque standard. La compilation du pilote vérifie aussi la traduction des libellés et des messages, la mise à jour des files d’impression et l’affichage en anglais en l’absence de traduction.

## Compilation et vérification

Exécutez `./build-driver` sur un Mac avec puce Apple ou un Mac Intel équipé des outils en ligne de commande de Xcode et de `pkg-config`, fourni par exemple par `pkgconf`. Le script télécharge les archives sources, vérifie leurs sommes de contrôle et crée dans `.build/` un paquet non signé pour l’architecture du Mac. Le [workflow GitHub Actions](.github/workflows/build-driver.yml) compile et vérifie chaque programme d’installation sur une machine macOS 15 de l’architecture correspondante, puis le met à disposition avec sa somme de contrôle et l’archive des sources associées.

La compilation exécute les [tests d’impression](printing/README.fr.md) pour vérifier la mise à jour des files d’attente et produire hors ligne, avec le système CUPS de macOS, le rendu des préréglages de document, de photo et de disque. Les tests vérifient la résolution, le support, le bac, la qualité et les canaux d’encre dans les données destinées à l’imprimante Canon. Des documents de deux pages permettent de contrôler le réglage par défaut, le passage au recto seul et les deux sens de reliure en recto verso. Les tests vérifient aussi l’activation automatique d’IJ Match et décodent les données d’encre d’un dégradé neutre allant du noir au blanc. Ils n’envoient aucune tâche à l’imprimante.

Les modes à cinq encres suivent la [table des modes de la MG6100 dans le pilote Linux de Canon](https://github.com/teast/cnijfilter/blob/b347f02ae186c14f4abf5db9c1e84947156acca6/376/database/cnb_3760.tbl). Le [correctif de Gutenprint](printing/gutenprint/gutenprint-mg6100-gray.patch) implémente le canal gris de manière indépendante. La compilation ne nécessite pas le pilote Canon et le paquet ne le distribue pas.

Le paquet utilise [l’illustration originale de la MG6150](assets/canon-mg6150.png) pour l’icône d’imprimante de macOS et la vignette du scanner AirScan. La compilation génère les tailles requises pour le fichier `.icns` et le fichier PNG du scanner à partir de la même illustration.

Sur un Mac avec puce Apple sous macOS 26.7.3, une Canon PIXMA MG6150 connectée en Wi-Fi a imprimé une page et produit un fichier PNG valide avec le framework Image Capture d’Apple. La file d’attente installée signale que l’appareil est multifonction, indique l’UUID AirScan correspondant et fournit les six niveaux d’encre par l’intermédiaire de CUPS. Les essais sur un Mac Intel ou sous macOS 15 restent à effectuer. L’impression et la numérisation en USB ciblent l’identifiant matériel `04a9:174a` de la série MG6100. L’impression utilise l’interface des filtres CUPS de macOS. La compatibilité avec macOS 28 reste à vérifier. [Calendrier de prise en charge de Rosetta par Apple](https://support.apple.com/fr-fr/102527)

### Publier une version

Dans [build-driver](build-driver), donnez à `version` le numéro de version en quatre parties du programme d’installation et enregistrez la modification dans un commit. Envoyez sur GitHub un nouveau tag formé du préfixe `v` et de ce numéro. Par exemple, si le commit actuel produit la version `5.3.5.29`, utilisez les commandes suivantes.

```sh
git tag v5.3.5.29
git push origin v5.3.5.29
```

GitHub Actions vérifie que la version de chaque composant correspond au tag. Une fois les deux compilations et leurs contrôles terminés avec succès, le workflow publie les deux paquets, leurs archives sources `-Source.tar.gz` et un fichier `SHA256SUMS.txt` commun. Les envois sur une branche, les pull requests et les exécutions manuelles produisent et vérifient les artefacts sans publier de version.

## Architecture

```mermaid
flowchart TD
    accTitle: Architecture du pilote Canon PIXMA MG6100
    accDescr: macOS imprime avec CUPS et Gutenprint et numérise avec AirSane et SANE PIXMA. Les deux fonctions communiquent avec l’imprimante en Wi-Fi ou en USB.

    subgraph mac["macOS"]
        print["Boîte de dialogue d’impression"] --> cups["File d’attente CUPS"]
        cups --> gutenprint["Filtre de tramage Gutenprint"]
        gutenprint --> backend["Module d’impression CUPS"]

        scan["Transfert d’images ou Aperçu"] -->|"eSCL sur l’interface de bouclage"| airsane["AirSane"]
        airsane --> pixma["Pilote SANE PIXMA"]
    end

    backend -->|"Wi-Fi (LPD) ou USB"| printer["Canon PIXMA série MG6100"]
    pixma -->|"Wi-Fi (BJNP) ou USB"| printer
```

Un service `launchd` démarre AirSane et actualise la liste des scanners lorsque Bonjour ou USB signale un changement. Lors de la configuration, le programme d’installation utilise l’UUID AirScan pour associer le scanner à la file d’attente CUPS correspondante.

## Licence

Le code d’intégration du projet est distribué sous [licence MIT](LICENSE). Consultez les [mentions légales des composants tiers](THIRD-PARTY-NOTICES.md) pour connaître les composants fournis, leurs licences et la marche à suivre pour diffuser les sources correspondantes avec le programme d’installation.

## Références

- [Liste des modèles pris en charge par Gutenprint](https://gimp-print.sourceforge.io/p_Supported_Printers.php)
- [Liste des appareils pris en charge par SANE](https://www.sane-project.org/sane-mfgs.html)
- [AirSane](https://github.com/SimulPiscator/AirSane)
