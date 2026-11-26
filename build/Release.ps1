# Construit l'archive de release dist\EditeurMetadonnees-v<Version>.zip
# (appli prête à l'emploi : lanceur .exe, script, icône, ExifTool, licence).
param([Parameter(Mandatory)][string]$Version)
$ErrorActionPreference = 'Stop'
$racine = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$dist = Join-Path $racine 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
# Préparation dans un dossier temporaire court (ExifTool n'aime pas les chemins de plus de 260 caractères)
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('EDM-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$staging = Join-Path $tmp 'EditeurMetadonnees'

& (Join-Path $racine 'Installer.ps1') -Destination $staging -SansRaccourcis
Copy-Item -LiteralPath (Join-Path $racine 'LICENSE') -Destination $staging
@"
Éditeur métadonnées $Version
========================

Lance EditeurMetadonnees.exe. Garde ce dossier entier (le dossier exiftool est nécessaire).

Si Windows affiche « Windows a protégé votre ordinateur » (lanceur non signé) :
Informations complémentaires -> Exécuter quand même.

Réglages mémorisés : %APPDATA%\EditeurMetadonnees\prefs.json
Documentation : voir le README du dépôt GitHub.

ExifTool (https://exiftool.org) est inclus et distribué sous sa propre licence.
"@ | Set-Content -LiteralPath (Join-Path $staging 'LISEZMOI.txt') -Encoding UTF8

$zip = Join-Path $dist "EditeurMetadonnees-v$Version.zip"
Remove-Item -LiteralPath $zip -ErrorAction SilentlyContinue
# Zip construit à la main pour avoir des chemins standards (« / ») lisibles partout
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
try {
    foreach ($fichier in Get-ChildItem -LiteralPath $staging -Recurse -File) {
        $nom = 'EditeurMetadonnees/' + $fichier.FullName.Substring($staging.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $fichier.FullName, $nom, 'Optimal')
    }
} finally { $archive.Dispose() }
Remove-Item -LiteralPath $tmp -Recurse -Force
Write-Host "Archive : $zip ($([Math]::Round((Get-Item $zip).Length / 1MB, 1)) Mo)"
