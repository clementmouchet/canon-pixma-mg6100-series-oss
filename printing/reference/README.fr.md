# IJ Match pour la MG6100

[English](README.md)

Le filtre utilise les quantités d’encre mesurées à partir des données du pilote Linux IJ 3.40 de la MG6100. Pour chaque page, il choisit une table selon le support, la résolution, le mode d’impression, les canaux d’encre et le réglage recto verso effectivement utilisés. Cette sélection s’applique aussi aux préréglages génériques de texte et de graphiques, qui reprennent le papier et la qualité en cours. Si les réglages manuels ne correspondent à aucun des modes mesurés, le filtre applique le traitement habituel de Gutenprint.

[mg6100-ij.h](../gutenprint/mg6100-ij.h) transmet les [quantités d’encre mesurées](tables/) directement au moteur de tramage de Gutenprint. Les préréglages ignorent la conversion générique des couleurs et ses réglages de luminosité, de saturation et de contraste. La compilation et l’impression ne nécessitent aucun logiciel Canon.

## Comparaison avec les données de sortie de Canon

Les chiffres ci-dessous indiquent les écarts absolus en **points de pourcentage de couverture nominale d’encre**. Dans le calcul de la moyenne, chaque plage de la mire et chaque encre ont le même poids. Le maximum correspond au plus grand écart observé pour une encre sur une plage. Ces tests comparent les commandes numériques d’impression. Le papier, l’encre, la gestion des couleurs par l’application, le volume des gouttes et la position des points peuvent tous influencer le résultat sur papier.

### Couleur

Le test a porté sur 400 couleurs RVB aléatoires et 16 gris intermédiaires absents de la grille de 8 000 points de mesure. Les noms de fichiers ci-dessous omettent le préfixe `mg6100-` et le suffixe `.csv`.

| Mode | Table | Encres dans l’ordre du fichier | Moyenne | Maximum |
| --- | --- | --- | ---: | ---: |
| Photo brillante et Brillant II, haute qualité | glossy | C M Y BK GY | 0,18 | 4,06 |
| Photo mate, haute qualité | matte | C M Y BK | 0,20 | 3,44 |
| Disque imprimable (compatible), haute qualité | disc | C M Y BK | 0,17 | 4,88 |
| Papier ordinaire, qualité standard | plain | C M Y PGBK | 0,26 | 2,89 |
| Papier ordinaire, haute qualité | plain-high | C M Y PGBK | 0,20 | 7,89 |
| Papier ordinaire, recto verso, qualité standard ou haute | duplex | C M Y PGBK | 0,25 | 3,31 |
| Papier ordinaire, 300 ppp | fast | C M Y PGBK | 0,72 | 4,21 |
| Papier ordinaire, recto verso, 300 ppp | fast-duplex | C M Y PGBK | 0,73 | 5,12 |

Les deux papiers brillants ont donné des quantités d’encre de référence identiques, avec des commandes de support et d’alimentation différentes. Le nouveau filtre a reproduit à l’octet près les deux tâches complètes d’impression des mires sur papier brillant de la version 5.3.5.25. Sur papier brillant, l’écart moyen était de 0,19 point pour un dégradé distinct de 256 gris et de 0,90 point pour 512 échantillons sombres. Avec l’ancien préréglage haute qualité de la version 5.3.5.24, les écarts étaient de 10,60 points pour le test couleur, de 10,89 pour le dégradé et de 27,00 pour les échantillons sombres.

### Niveaux de gris

Chaque table de gris contient 256 niveaux, du noir au blanc. La comparaison vérifie la reproduction du dégradé mesuré après tramage. Elle utilise les mêmes tons que l’étalonnage.

| Mode | Table | Encres dans l’ordre du fichier | Moyenne | Maximum |
| --- | --- | --- | ---: | ---: |
| Noir et blanc rapide | fast-gray | PGBK | 0,24 | 1,95 |
| Niveaux de gris | plain-gray | PGBK | 0,09 | 0,95 |
| Niveaux de gris haute qualité | plain-high-gray | PGBK | 0,10 | 1,32 |
| Recto verso, qualité standard ou haute | duplex-gray | C M Y PGBK | 0,06 | 0,56 |
| Recto verso, 300 ppp | fast-duplex-gray | C M Y PGBK | 0,25 | 1,66 |
| Photo noir et blanc, haute qualité | glossy-gray | BK GY uniquement | 0,02 | 0,42 |

Pour n’utiliser que deux cartouches, le préréglage **Photo noir et blanc** conserve uniquement les courbes de référence du noir à base de colorant et du gris. La dernière ligne compare ces deux encres seules. Sur papier brillant, la référence Canon en niveaux de gris utilise aussi le cyan, le magenta et le jaune. Si l’on inclut ces trois plans volontairement laissés vides, l’écart moyen atteint 6,98 points et le maximum 32,33 points. La photo imprimée peut être plus claire.

## Fonctionnement des tables

[measure.py](measure.py) lit les commandes matricielles Canon et décompresse les données PackBits. Pour chaque encre, il décode les niveaux de points à l’aide des pondérations relatives définies dans le fichier `canon-inks.h` de Gutenprint 5.3.5. Il arrondit la couverture moyenne à une valeur entière comprise entre 0 et 65 535.

La mire couleur se compose de plages de 28 × 28 pixels. Chaque axe RVB prend les valeurs 0, 1, 4, 9, les multiples de 16 jusqu’à 240, puis 255. La composante bleue varie le plus vite. L’interpolation tétraédrique maintient les entrées dont les trois composantes RVB sont égales sur la diagonale des gris mesurés. Après la grille viennent les 416 plages de validation, les 256 gris et les 512 échantillons sombres. Pour comparer les disques, le script place uniquement ces plages supplémentaires dans deux rectangles à l’intérieur de l’anneau imprimable. Il échantillonne les 22 × 22 pixels centraux de chaque plage, ou 10 × 10 pixels dans la sortie CUPS redimensionnée à 300 ppp.

Les bandes de gris mesurent 512 × 12 pixels dans la référence à 600 ppp et 256 × 6 pixels à 300 ppp. Le script prélève au centre de chaque bande 512 × 8 pixels, ou 256 × 4 pixels dans la sortie redimensionnée. Pour les entrées sur 16 bits, le filtre interpole entre deux niveaux adjacents. Les tests lancés à la compilation vérifient aussi que les plans cyan, magenta et jaune restent vides pour les photos monochromes. Ils contrôlent les deux réglages de moyeu du disque, **Normal** et **Imprimer sur le moyeu**.

## Reproduire les mesures hors ligne

Utilisez Python 3 à la racine du projet. Seule la régénération des tables nécessite le [pilote Canon pour Linux](https://sg.canon/en/support/0100302002), à obtenir séparément. Les mesures ont été réalisées avec [cette version du code source](https://github.com/teast/cnijfilter/tree/b347f02ae186c14f4abf5db9c1e84947156acca6), le modèle 376 et les bibliothèques 64 bits dans un conteneur Linux x86-64 isolé, sans accès au réseau ni à l’imprimante. Enregistrez la sortie standard du filtre sans redimensionner l’image PPM. Conservez les réglages par défaut du gamma et des couleurs.

```sh
tool=printing/reference/measure.py
python3 "$tool" chart chart.ppm
python3 "$tool" chart --ramp ramp.ppm
python3 "$tool" chart --ramp --dpi 300 fast.ppm
for paper in glossypaper glossygold matte; do
    cifmg6100 --papersize 4X6 --imageres 600 --paperload asf \
        --media "$paper" --quality 2 --renderintent photo < chart.ppm > "$paper.esc"
    python3 "$tool" extract "$paper.esc" "$paper.csv"
done
cmp glossypaper.csv printing/reference/tables/mg6100-glossy.csv
cmp glossygold.csv printing/reference/tables/mg6100-glossy.csv
cmp matte.csv printing/reference/tables/mg6100-matte.csv

cifmg6100 --papersize a4 --imageres 600 --media plain --quality 3 < chart.ppm > plain.esc
python3 "$tool" extract plain.esc plain.csv
cmp plain.csv printing/reference/tables/mg6100-plain.csv
```

Pour le papier ordinaire, utilisez la qualité 2 pour la haute qualité, 3 pour la qualité standard ou 4 avec `--imageres 300` pour le mode rapide. Utilisez le même fichier PPM couleur aux deux résolutions. Ajoutez `--duplex` pour le recto verso. Les deux réglages recto verso à 600 ppp ont donné des mesures identiques avec des codes de qualité distincts.

Pour les gris, ajoutez `--grayscale`, fournissez `ramp.ppm` à 600 ppp ou `fast.ppm` à 300 ppp et utilisez `extract --ramp`. Pour obtenir la table à deux encres sur papier brillant, ajoutez `--grayscale` à la commande pour papier brillant et conservez les colonnes 4 et 5 avec `cut -d, -f4,5`.

Le menu en ligne de commande sous Linux ne propose pas l’impression sur disque. Pour la référence sur disque uniquement, compilez séparément l’interface libre. Juste avant l’appel à `CNCL_SetParam` dans `bjfilter.c`, définissez `CnclData.MediaType = 1031` (DISC1), `CnclData.MediaSupply = 1026` et `CnclData.PaperSize = 1086`. Exécutez le programme avec `--papersize a4 --imageres 600 --media matte --quality 2 --renderintent photo` pour transmettre la mire rectangulaire entière au traitement destiné aux disques. Avant l’extraction, vérifiez que la sortie contient `ESC (c 30 0c 03`, `ESC (l 3a 12 00` et les canaux CMYk à 5/5/4/4 niveaux. Ce flux de test sans masque sert uniquement aux mesures. **Ne l’envoyez jamais à une imprimante.**

Sous macOS, utilisez le fichier PPD et le filtre préparés dans le répertoire de test pour produire les mêmes échantillons, sans transformation des couleurs par une application.

```sh
driver="$PWD/.build/comparison"
./build-print-driver --stage "$driver"
export PPD="$driver/Canon-MG6100-Series-OSS.ppd"
export STP_DATA_PATH="$driver/share/gutenprint/5.3/xml"
for preset in GlossyIJ Glossy2IJ MattePhoto DocumentColorSimplex; do
    case "$preset" in
        Glossy*) ref=glossypaper ;;
        MattePhoto) ref=matte ;;
        DocumentColorSimplex) ref=plain ;;
    esac
    python3 "$tool" raster "$PPD" --preset "$preset" |
        "$driver/bin/rastertogutenprint.5.3" 1 build Chart 1 \
        "media=w288h432 APPrinterPreset=$preset" > "$preset.esc" 2> "$preset.log"
    python3 "$tool" compare "$ref.esc" "$preset.esc"
done
```

Pour les disques, utilisez `--preset CDHigh` sans préciser de valeur `media=`. Les préréglages génériques de documents utilisent désormais le recto verso par défaut. Pour une comparaison en recto seul, passez `--simplex` au générateur de données matricielles et `Duplex=None` au filtre. Pour le mode à 300 ppp, passez-leur respectivement `--dpi 300` et `Resolution=300dpi`. Utilisez `compare --ramp` pour les niveaux de gris, y compris les dégradés à plusieurs encres en recto verso et sur papier brillant.
