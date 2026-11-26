# Éditeur métadonnées

Petit éditeur de métadonnées pour **scans de photos argentiques**, sous Windows.

Les scans n'ont pas de date de prise de vue, ni d'infos sur la pellicule ou l'appareil.
Cet éditeur permet de les ajouter rapidement, pellicule par pellicule, pour que
Lightroom, Google Photos, l'Explorateur Windows, etc. classent et affichent correctement les photos.

*A small Windows tool to add shooting date, film stock, camera and location metadata to film scans (French UI).*

![Capture d'écran](docs/capture.png)

## Fonctions

- **Date de prise de vue**, avec option *+1 min par photo* pour garder l'ordre de la pellicule
- **Pellicule** : liste des films courants (et ceux que tu ajoutes), ISO rempli automatiquement
- **Appareil** (marque, modèle), **objectif**, **auteur** / copyright, **notes**
- **Lieu** : lieu, ville, pays et **coordonnées GPS**
  - recherche par nom (OpenStreetMap)
  - ou **carte** : clique pour poser l'épingle
- Traitement par lot : coche les photos voulues (**Maj + clic** sur les cases pour une plage)
- Un champ vide = inchangé ; **`/delete`** dans un champ = l'effacer
- Bouton **Vider les champs** (pratique pour ajouter seulement un lieu à des photos numériques)
- Mémorise appareil, auteur et pellicules d'une fois sur l'autre

Formats : JPEG, TIFF, PNG, DNG, HEIC.

## Où vont les infos

| Champ | Métadonnées écrites |
|---|---|
| Date | `DateTimeOriginal`, `CreateDate`, `ModifyDate` |
| Pellicule | Titre (`XMP-dc:Title`, `XPTitle`) + mot-clé (`XMP-dc:Subject`) |
| ISO | `ISO` |
| Marque / Appareil / Objectif | `Make` / `Model` / `LensModel` |
| Auteur | `Artist`, `XMP-dc:Creator`, `Copyright` |
| Notes | `ImageDescription`, `XMP-dc:Description`, `XPComment` |
| Lieu / Ville / Pays | `XMP-iptcCore:Location`, `XMP-photoshop:City`, `XMP-photoshop:Country` |
| GPS | `GPSLatitude`, `GPSLongitude` (+ Ref) |

Il n'existe pas de champ standard « pellicule » : elle est mise en titre et en mot-clé,
ce qui la rend visible et cherchable presque partout.

## Installation

### Option 1 : la release (le plus simple)

1. Télécharge `EditeurMetadonnees-vX.Y.zip` dans [Releases](../../releases).
2. Dézippe-le où tu veux (ex. `Documents\EditeurMetadonnees`).
3. Lance `EditeurMetadonnees.exe`.

L'archive contient déjà ExifTool. Windows peut afficher un avertissement SmartScreen
(« éditeur inconnu ») car le lanceur n'est pas signé : *Informations complémentaires → Exécuter quand même*.

### Option 2 : depuis le code source

1. Clone ou télécharge ce dépôt.
2. Double-clique `Installer.cmd`.

Le script installe l'appli dans `%LOCALAPPDATA%\Programs\EditeurMetadonnees` (sans droits administrateur),
télécharge ExifTool depuis le site officiel, génère le lanceur et crée les raccourcis
Bureau et menu Démarrer.

Pour désinstaller : `Desinstaller.ps1` (clic droit → *Exécuter avec PowerShell*).

## Conseils

- Fais un essai sur une copie, ou coche **Garder une copie des originaux** la première fois.
- Pour une pellicule sur plusieurs jours : *Tout décocher*, coche les photos d'un jour
  (Maj + clic), règle la date, applique, puis passe au jour suivant.

## Comment c'est fait

- `EditeurMetadonnees.ps1` : l'appli (PowerShell + Windows Forms, rien à compiler)
- `build/Construire.ps1` : génère l'icône et un petit lanceur `.exe` en C# (compilé avec le .NET Framework de Windows)
- [ExifTool](https://exiftool.org) de Phil Harvey lit et écrit les métadonnées
- Carte : [Leaflet](https://leafletjs.com) + tuiles et recherche [OpenStreetMap](https://www.openstreetmap.org/copyright) (Nominatim)

La carte et la recherche de lieu nécessitent internet (et envoient le nom du lieu cherché à OpenStreetMap) ;
tout le reste fonctionne hors ligne.
Les réglages sont stockés dans `%APPDATA%\EditeurMetadonnees\prefs.json`.

Prérequis : Windows 10 ou 11 (Windows PowerShell 5.1 et .NET Framework 4.x, présents par défaut).

## Licence

MIT, voir [LICENSE](LICENSE).
ExifTool est distribué sous sa propre licence (celle de Perl) ; voir [exiftool.org](https://exiftool.org).
