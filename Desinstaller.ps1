# Désinstalle Éditeur métadonnées (appli + raccourcis). Les photos ne sont pas touchées.
# -AvecReglages supprime aussi les réglages mémorisés (%APPDATA%\EditeurMetadonnees).
param(
    [string]$Destination = (Join-Path $env:LOCALAPPDATA 'Programs\EditeurMetadonnees'),
    [switch]$AvecReglages
)
foreach ($dossier in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
    Remove-Item -LiteralPath (Join-Path $dossier 'Éditeur métadonnées.lnk') -ErrorAction SilentlyContinue
}
if ((Test-Path -LiteralPath $Destination) -and (Test-Path -LiteralPath (Join-Path $Destination 'EditeurMetadonnees.ps1'))) {
    Remove-Item -LiteralPath $Destination -Recurse -Force
}
if ($AvecReglages) { Remove-Item -LiteralPath (Join-Path $env:APPDATA 'Éditeur métadonnées') -Recurse -Force -ErrorAction SilentlyContinue }
Write-Host 'Éditeur métadonnées est désinstallé.'
