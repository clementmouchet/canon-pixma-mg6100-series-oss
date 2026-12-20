# Impression avec la MG6100

[English](README.md)

| Tâche | Fichiers |
| --- | --- |
| Modifier la boîte de dialogue d’impression, les préréglages ou les contraintes liées au papier | [Générateur de fichiers PPD Gutenprint](gutenprint/print-settings.awk) |
| Traduire les options d’impression, les préréglages, les noms des encres et les messages du filtre | [Libellés CUPS et catalogues de messages Gutenprint](gutenprint/locales/) |
| Modifier la façon dont le filtre choisit un mode d’impression ou transmet les données de chaque encre | [Correctifs Gutenprint](gutenprint/) et [IJ Match](gutenprint/mg6100-ij.h) |
| Vérifier ou reproduire les mesures des quantités d’encre | [Guide de mesure](reference/README.fr.md), [outil de création de mires](reference/measure.py) et [tables CSV](reference/tables/) |
| Assurer la maintenance du suivi des niveaux d’encre et du nommage des files d’attente | [Utilitaire de suivi des encres et tâches launchd](services/) |
| Vérifier les préréglages, les canaux d’encre, les masques de disque et la mise à jour des files d’attente | [Tests hors ligne](tests/) |

À la racine du dépôt, exécutez `./build-print-driver` pour compiler le filtre d’impression et lancer les tests hors ligne. Ces tests utilisent un profil d’imprimante temporaire et n’envoient aucune tâche à l’imprimante. Exécutez `./build-driver` pour créer le paquet d’installation qui regroupe les pilotes d’impression et de numérisation et les services macOS.
