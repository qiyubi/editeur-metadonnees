# Installe Éditeur métadonnées pour l'utilisateur courant (aucun droit administrateur requis) :
#   - copie l'appli dans %LOCALAPPDATA%\Programs\EditeurMetadonnees
#   - télécharge ExifTool (exiftool.org, via SourceForge) s'il n'est pas déjà là
#   - génère l'icône et le lanceur EditeurMetadonnees.exe
#   - crée les raccourcis Bureau et menu Démarrer
param(
    [string]$Destination = (Join-Path $env:LOCALAPPDATA 'Programs\EditeurMetadonnees'),
    [switch]$SansRaccourcis
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "Installation dans $Destination"
New-Item -ItemType Directory -Force -Path $Destination | Out-Null
Copy-Item -LiteralPath (Join-Path $ici 'EditeurMetadonnees.ps1') -Destination $Destination -Force

# ---- ExifTool
$exif = Join-Path $Destination 'exiftool\exiftool.exe'
if (Test-Path -LiteralPath $exif) {
    Write-Host 'ExifTool déjà présent.'
} else {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $version = (Invoke-WebRequest 'https://exiftool.org/ver.txt' -UseBasicParsing).Content.Trim()
    if ($version -notmatch '^\d+\.\d+$') { throw "Version d'ExifTool illisible : $version" }
    Write-Host "Téléchargement d'ExifTool $version…"
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('EditeurMetadonnees-' + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zip = Join-Path $tmp 'exiftool.zip'
        Invoke-WebRequest "https://sourceforge.net/projects/exiftool/files/exiftool-${version}_64.zip/download" `
            -OutFile $zip -UserAgent 'Wget' -UseBasicParsing
        Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tmp 'x')
        $exe = Get-ChildItem -LiteralPath (Join-Path $tmp 'x') -Recurse -Filter 'exiftool*.exe' | Select-Object -First 1
        if (-not $exe) { throw "exiftool.exe introuvable dans l'archive téléchargée." }
        $cible = Join-Path $Destination 'exiftool'
        New-Item -ItemType Directory -Force -Path $cible | Out-Null
        Copy-Item -Path (Join-Path $exe.DirectoryName '*') -Destination $cible -Recurse -Force
        $copie = Join-Path $cible $exe.Name
        if ($exe.Name -ne 'exiftool.exe') { Move-Item -LiteralPath $copie -Destination $exif -Force }
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    $ver = & $exif -ver 2>$null
    if (-not $ver) { throw "ExifTool ne démarre pas (chemin d'installation trop long ?) : $Destination" }
    Write-Host "ExifTool installé : $ver"
}

# ---- Icône + lanceur
& (Join-Path $ici 'build\Construire.ps1') -Sortie $Destination

# ---- Raccourcis
if (-not $SansRaccourcis) {
    $sh = New-Object -ComObject WScript.Shell
    foreach ($dossier in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
        $l = $sh.CreateShortcut((Join-Path $dossier 'Éditeur métadonnées.lnk'))
        $l.TargetPath = Join-Path $Destination 'EditeurMetadonnees.exe'
        $l.WorkingDirectory = $Destination
        $l.IconLocation = (Join-Path $Destination 'EditeurMetadonnees.ico') + ',0'
        $l.Description = 'Métadonnées des scans argentiques'
        $l.Save()
    }
    Write-Host 'Raccourcis créés (Bureau + menu Démarrer).'
}
Write-Host 'Terminé.'
