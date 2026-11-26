# Éditeur métadonnées : petit éditeur de métadonnées pour scans de photos argentiques.
# Utilise ExifTool (exiftool.exe à côté de ce script, dans .\exiftool\, ou dans le PATH).
param([string]$Dossier)

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Racine      = Split-Path -Parent $MyInvocation.MyCommand.Path
$Extensions  = @('.jpg', '.jpeg', '.tif', '.tiff', '.png', '.dng', '.heic')
$DossierPrefs = Join-Path $env:APPDATA 'EditeurMetadonnees'
$FichierPrefs = Join-Path $DossierPrefs 'prefs.json'

$Pellicules = @(
    'Kodak Portra 160', 'Kodak Portra 400', 'Kodak Portra 800', 'Kodak Ektar 100',
    'Kodak Gold 200', 'Kodak UltraMax 400', 'Kodak ColorPlus 200', 'Kodak Tri-X 400',
    'Kodak T-Max 100', 'Kodak T-Max 400', 'Ilford HP5 Plus 400', 'Ilford FP4 Plus 125',
    'Ilford Delta 100', 'Ilford Delta 400', 'Ilford Delta 3200', 'Ilford XP2 Super 400',
    'Ilford Pan F Plus 50', 'Fujifilm Superia X-TRA 400', 'Fujifilm C200', 'Fujifilm Velvia 50',
    'Fujifilm Provia 100F', 'CineStill 800T', 'CineStill 50D', 'CineStill 400D',
    'Lomography Color 400', 'Lomography Color 800', 'Harman Phoenix 200', 'Foma Fomapan 100'
)

# ---------------------------------------------------------------- utilitaires

function Find-ExifTool {
    foreach ($c in @((Join-Path $Racine 'exiftool\exiftool.exe'), (Join-Path $Racine 'exiftool.exe'))) {
        if (Test-Path -LiteralPath $c) { return $c }
    }
    $cmd = Get-Command exiftool -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $lien = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\exiftool.exe'
    if (Test-Path -LiteralPath $lien) { return $lien }
    return $null
}

function Invoke-ExifTool([string[]]$Arguments) {
    # Les arguments passent par un fichier UTF-8 : accents et noms de fichiers restent intacts.
    $argFile = [IO.Path]::GetTempFileName()
    [IO.File]::WriteAllLines($argFile, $Arguments, (New-Object Text.UTF8Encoding $false))
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $script:ExifTool
    $psi.Arguments = "-@ `"$argFile`""
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    $p = [Diagnostics.Process]::Start($psi)
    $errTask = $p.StandardError.ReadToEndAsync()
    $out = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    Remove-Item -LiteralPath $argFile -ErrorAction SilentlyContinue
    [pscustomobject]@{ Out = $out; Err = $errTask.Result; Code = $p.ExitCode }
}

function Read-Prefs {
    if (Test-Path -LiteralPath $FichierPrefs) {
        try { return Get-Content -LiteralPath $FichierPrefs -Raw -Encoding UTF8 | ConvertFrom-Json } catch { }
    }
    return [pscustomobject]@{}
}

function Save-Prefs {
    # Un champ vidé (ex. pour des photos numériques) ne fait pas oublier la valeur mémorisée.
    $anc = Read-Prefs
    $garder = { param($nouveau, $cle)
        if ($nouveau.Trim() -and $nouveau.Trim() -ine '/delete') { $nouveau.Trim() } else { Get-Prop $anc $cle } }
    $p = [ordered]@{
        Dossier    = $script:DossierCourant
        Pellicule  = & $garder $cbFilm.Text 'Pellicule'
        Marque     = & $garder $tbMarque.Text 'Marque'
        Modele     = & $garder $tbModele.Text 'Modele'
        Objectif   = & $garder $tbObjectif.Text 'Objectif'
        Auteur     = & $garder $tbAuteur.Text 'Auteur'
        Pellicules = @($script:PelliculesPerso)
    }
    New-Item -ItemType Directory -Force -Path $DossierPrefs | Out-Null
    [IO.File]::WriteAllText($FichierPrefs, ($p | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
}

function Get-Prop($obj, [string]$name) {
    if ($obj -and $obj.PSObject.Properties[$name]) { return [string]$obj.$name }
    return ''
}

# ---------------------------------------------------------------- fenêtre

$form = New-Object Windows.Forms.Form
$form.Text = 'Éditeur métadonnées'
$form.Size = New-Object Drawing.Size(1150, 800)
$form.MinimumSize = New-Object Drawing.Size(900, 760)
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object Drawing.Font('Segoe UI', 9)
$form.AllowDrop = $true
$icone = Join-Path $Racine 'EditeurMetadonnees.ico'
if (Test-Path -LiteralPath $icone) { try { $form.Icon = New-Object Drawing.Icon($icone) } catch { } }

$main = New-Object Windows.Forms.TableLayoutPanel
$main.Dock = 'Fill'
$main.ColumnCount = 2
$main.RowCount = 3
$main.Padding = New-Object Windows.Forms.Padding(8)
[void]$main.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
[void]$main.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Absolute', 360)))
[void]$main.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
[void]$main.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent', 100)))
[void]$main.RowStyles.Add((New-Object Windows.Forms.RowStyle('AutoSize')))
$form.Controls.Add($main)

# Barre du dossier
$barre = New-Object Windows.Forms.TableLayoutPanel
$barre.Dock = 'Fill'; $barre.AutoSize = $true; $barre.ColumnCount = 5
[void]$barre.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
[void]$barre.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
[void]$barre.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
[void]$barre.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
[void]$barre.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
$lblDossier = New-Object Windows.Forms.Label
$lblDossier.Text = 'Dossier :'; $lblDossier.AutoSize = $true; $lblDossier.Anchor = 'Left'
$tbDossier = New-Object Windows.Forms.TextBox
$tbDossier.Dock = 'Fill'
$btnParcourir = New-Object Windows.Forms.Button
$btnParcourir.Text = 'Ouvrir un dossier…'; $btnParcourir.AutoSize = $true
$btnPhotos = New-Object Windows.Forms.Button
$btnPhotos.Text = 'Choisir des photos…'; $btnPhotos.AutoSize = $true
$btnRecharger = New-Object Windows.Forms.Button
$btnRecharger.Text = 'Recharger'; $btnRecharger.AutoSize = $true
$barre.Controls.AddRange(@($lblDossier, $tbDossier, $btnParcourir, $btnPhotos, $btnRecharger))
$main.Controls.Add($barre, 0, 0)
$main.SetColumnSpan($barre, 2)

# Liste des photos
$lv = New-Object Windows.Forms.ListView
$lv.Dock = 'Fill'
$lv.View = 'Details'
$lv.CheckBoxes = $true
$lv.FullRowSelect = $true
$lv.HideSelection = $false
$lv.MultiSelect = $true
[void]$lv.Columns.Add('Fichier', 170)
[void]$lv.Columns.Add('Prise de vue', 125)
[void]$lv.Columns.Add('Titre (pellicule)', 150)
[void]$lv.Columns.Add('Notes', 170)
[void]$lv.Columns.Add('ISO', 50)
[void]$lv.Columns.Add('Appareil', 120)
[void]$lv.Columns.Add('Lieu', 160)
$main.Controls.Add($lv, 0, 1)

# Panneau de droite
$droite = New-Object Windows.Forms.TableLayoutPanel
$droite.Dock = 'Fill'; $droite.ColumnCount = 2
[void]$droite.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
[void]$droite.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
$main.Controls.Add($droite, 1, 1)

$apercu = New-Object Windows.Forms.PictureBox
$apercu.Height = 150
$apercu.Dock = 'Fill'
$apercu.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 6)
$apercu.SizeMode = 'Zoom'
$apercu.BackColor = [Drawing.Color]::FromArgb(40, 40, 40)
$droite.Controls.Add($apercu, 0, 0)
$droite.SetColumnSpan($apercu, 2)

$script:ligne = 1
function Add-Champ([string]$libelle, $controle) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $libelle; $l.AutoSize = $true; $l.Anchor = 'Left'
    $l.Margin = New-Object Windows.Forms.Padding(0, 6, 6, 0)
    $controle.Dock = 'Fill'
    $droite.Controls.Add($l, 0, $script:ligne)
    $droite.Controls.Add($controle, 1, $script:ligne)
    $script:ligne++
}

$dtp = New-Object Windows.Forms.DateTimePicker
$dtp.Format = 'Custom'
$dtp.CustomFormat = 'dd/MM/yyyy  HH:mm'
$dtp.ShowCheckBox = $true
$dtp.Value = [datetime]::Today.AddHours(12)
$dtp.Checked = $false
Add-Champ 'Date' $dtp

$cbIncr = New-Object Windows.Forms.CheckBox
$cbIncr.Text = '+1 min par photo (garde l''ordre des fichiers)'
$cbIncr.Checked = $true; $cbIncr.AutoSize = $true
Add-Champ '' $cbIncr

$cbFilm = New-Object Windows.Forms.ComboBox
$cbFilm.DropDownStyle = 'DropDown'
$cbFilm.AutoCompleteMode = 'SuggestAppend'
$cbFilm.AutoCompleteSource = 'ListItems'
Add-Champ 'Pellicule' $cbFilm

$tbIso = New-Object Windows.Forms.TextBox
Add-Champ 'ISO' $tbIso

$tbMarque = New-Object Windows.Forms.TextBox
Add-Champ 'Marque' $tbMarque

$tbModele = New-Object Windows.Forms.TextBox
Add-Champ 'Appareil' $tbModele

$tbObjectif = New-Object Windows.Forms.TextBox
Add-Champ 'Objectif' $tbObjectif

$tbAuteur = New-Object Windows.Forms.TextBox
Add-Champ 'Auteur' $tbAuteur

$tbNotes = New-Object Windows.Forms.TextBox
$tbNotes.Multiline = $true; $tbNotes.Height = 44
Add-Champ 'Notes' $tbNotes

$tbLieu = New-Object Windows.Forms.TextBox
Add-Champ 'Lieu' $tbLieu

$tbVille = New-Object Windows.Forms.TextBox
Add-Champ 'Ville' $tbVille

$tbPays = New-Object Windows.Forms.TextBox
Add-Champ 'Pays' $tbPays

$panGps = New-Object Windows.Forms.TableLayoutPanel
$panGps.ColumnCount = 3; $panGps.RowCount = 1; $panGps.Height = 27
$panGps.Margin = New-Object Windows.Forms.Padding(0)
[void]$panGps.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
[void]$panGps.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
[void]$panGps.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
$tbGps = New-Object Windows.Forms.TextBox
$tbGps.Dock = 'Fill'
$btnChercher = New-Object Windows.Forms.Button
$btnChercher.Text = 'Chercher'; $btnChercher.AutoSize = $true
$btnChercher.Margin = New-Object Windows.Forms.Padding(3, 0, 0, 0)
$panGps.Controls.Add($tbGps, 0, 0)
$panGps.Controls.Add($btnChercher, 1, 0)
$btnCarte = New-Object Windows.Forms.Button
$btnCarte.Text = 'Carte…'; $btnCarte.AutoSize = $true
$btnCarte.Margin = New-Object Windows.Forms.Padding(3, 0, 0, 0)
$panGps.Controls.Add($btnCarte, 2, 0)
Add-Champ 'GPS' $panGps
$tip = New-Object Windows.Forms.ToolTip
$tip.SetToolTip($tbGps, 'Latitude, longitude (ex. 43.2951, 5.3740). Astuce : clic droit sur Google Maps copie les coordonnées.')
$tip.SetToolTip($btnChercher, 'Trouve les coordonnées à partir de Lieu / Ville / Pays (OpenStreetMap)')

$aide = New-Object Windows.Forms.Label
$aide.Text = "Un champ vide = inchangé. /delete dans un champ = l'effacer. La date ne s'applique que si sa case est cochée. Les modifications portent sur les photos cochées dans la liste."
$aide.ForeColor = [Drawing.Color]::DimGray
$aide.MaximumSize = New-Object Drawing.Size(345, 0); $aide.AutoSize = $true
$aide.Margin = New-Object Windows.Forms.Padding(0, 8, 0, 0)
$droite.Controls.Add($aide, 0, $script:ligne)
$droite.SetColumnSpan($aide, 2)

# Barre du bas
$bas = New-Object Windows.Forms.FlowLayoutPanel
$bas.Dock = 'Fill'; $bas.AutoSize = $true
$btnTout = New-Object Windows.Forms.Button
$btnTout.Text = 'Tout cocher'; $btnTout.AutoSize = $true
$btnRien = New-Object Windows.Forms.Button
$btnRien.Text = 'Tout décocher'; $btnRien.AutoSize = $true
$btnSel = New-Object Windows.Forms.Button
$btnSel.Text = 'Cocher la sélection'; $btnSel.AutoSize = $true
$cbSauvegarde = New-Object Windows.Forms.CheckBox
$cbSauvegarde.Text = 'Garder une copie des originaux (_original)'; $cbSauvegarde.AutoSize = $true
$cbSauvegarde.Margin = New-Object Windows.Forms.Padding(16, 7, 3, 3)
$btnAppliquer = New-Object Windows.Forms.Button
$btnAppliquer.Text = 'Appliquer aux photos cochées'; $btnAppliquer.AutoSize = $true
$btnAppliquer.Font = New-Object Drawing.Font('Segoe UI', 9, [Drawing.FontStyle]::Bold)
$statut = New-Object Windows.Forms.Label
$statut.AutoSize = $true; $statut.Margin = New-Object Windows.Forms.Padding(12, 8, 3, 3)
$btnVider = New-Object Windows.Forms.Button
$btnVider.Text = 'Vider les champs'; $btnVider.AutoSize = $true
$btnVider.Margin = New-Object Windows.Forms.Padding(16, 3, 3, 3)
$bas.Controls.AddRange(@($btnTout, $btnRien, $btnSel, $btnVider, $cbSauvegarde, $btnAppliquer, $statut))
$main.Controls.Add($bas, 0, 2)
$main.SetColumnSpan($bas, 2)

# ---------------------------------------------------------------- logique

$script:ExifTool = Find-ExifTool
$script:DossierCourant = ''
$prefs = Read-Prefs
$script:PelliculesPerso = @()
if ($prefs.PSObject.Properties['Pellicules'] -and $prefs.Pellicules) { $script:PelliculesPerso = @($prefs.Pellicules) }

function Update-ListeFilms {
    $txt = $cbFilm.Text
    $cbFilm.Items.Clear()
    $tous = @($Pellicules) + @($script:PelliculesPerso) | Sort-Object -Unique
    foreach ($f in $tous) { [void]$cbFilm.Items.Add($f) }
    $cbFilm.Text = $txt
}
Update-ListeFilms
$cbFilm.Text   = Get-Prop $prefs 'Pellicule'
$tbMarque.Text = Get-Prop $prefs 'Marque'
$tbModele.Text = Get-Prop $prefs 'Modele'
$tbObjectif.Text = Get-Prop $prefs 'Objectif'
$tbAuteur.Text = Get-Prop $prefs 'Auteur'

function Set-IsoDepuisFilm {
    if ($cbFilm.Text -match '(\d{2,4})\D*$') { $tbIso.Text = $Matches[1] }
}
$cbFilm.add_SelectionChangeCommitted({ $form.BeginInvoke([Action]{ Set-IsoDepuisFilm }) | Out-Null })
$cbFilm.add_Leave({ if (-not $tbIso.Text) { Set-IsoDepuisFilm } })

$script:Selection = $null

function Load-Dossier([string]$chemin) {
    if (-not $chemin -or -not (Test-Path -LiteralPath $chemin -PathType Container)) {
        $statut.Text = 'Dossier introuvable.'
        return
    }
    $script:Selection = $null
    $script:DossierCourant = (Resolve-Path -LiteralPath $chemin).ProviderPath
    $tbDossier.Text = $script:DossierCourant
    $fichiers = @(Get-ChildItem -LiteralPath $script:DossierCourant -File |
        Where-Object { $Extensions -contains $_.Extension.ToLower() } | Sort-Object Name)
    Show-Liste $fichiers
}

function Load-Fichiers([string[]]$chemins) {
    $fichiers = @($chemins | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
        ForEach-Object { Get-Item -LiteralPath $_ } |
        Where-Object { $Extensions -contains $_.Extension.ToLower() } | Sort-Object Name)
    if (-not $fichiers.Count) { $statut.Text = 'Aucune photo reconnue.'; return }
    $script:Selection = @($fichiers | ForEach-Object { $_.FullName })
    $script:DossierCourant = $fichiers[0].DirectoryName
    $tbDossier.Text = "$($script:DossierCourant)  ($($fichiers.Count) photo(s) choisie(s))"
    Show-Liste $fichiers
}

function Update-Liste {
    if ($script:Selection) { Load-Fichiers $script:Selection } else { Load-Dossier $script:DossierCourant }
}

function Show-Liste($fichiers) {
    $form.Cursor = 'WaitCursor'
    $script:cocheEnCours = $true
    $script:dernierCoche = -1
    $lv.BeginUpdate()
    $lv.Items.Clear()

    $meta = @{}
    if ($fichiers.Count -and $script:ExifTool) {
        $a = @('-charset', 'filename=utf8', '-j', '-DateTimeOriginal', '-XMP-dc:Title', '-XPTitle', '-XMP-dc:Description',
               '-ImageDescription', '-ISO', '-Make', '-Model', '-XMP-photoshop:City',
               '-XMP-iptcCore:Location', '-GPSLatitude') + ($fichiers | ForEach-Object { $_.FullName })
        $r = Invoke-ExifTool $a
        if ($r.Out) {
            $liste = $r.Out | ConvertFrom-Json
            foreach ($m in $liste) { $meta[[IO.Path]::GetFullPath($m.SourceFile)] = $m }
        }
    }

    foreach ($f in $fichiers) {
        $m = $meta[$f.FullName]
        $desc = Get-Prop $m 'Description'
        if (-not $desc) { $desc = Get-Prop $m 'ImageDescription' }
        $titre = Get-Prop $m 'Title'
        if (-not $titre) { $titre = Get-Prop $m 'XPTitle' }
        $app = ((Get-Prop $m 'Make') + ' ' + (Get-Prop $m 'Model')).Trim()
        $it = New-Object Windows.Forms.ListViewItem($f.Name)
        [void]$it.SubItems.Add((Get-Prop $m 'DateTimeOriginal'))
        [void]$it.SubItems.Add($titre)
        [void]$it.SubItems.Add($desc)
        [void]$it.SubItems.Add((Get-Prop $m 'ISO'))
        [void]$it.SubItems.Add($app)
        $ou = (@((Get-Prop $m 'Location'), (Get-Prop $m 'City')) | Where-Object { $_ }) -join ', '
        if (Get-Prop $m 'GPSLatitude') { $ou = ($ou + ' (GPS)').Trim() }
        [void]$it.SubItems.Add($ou)
        $it.Tag = $f.FullName
        $it.Checked = $true
        [void]$lv.Items.Add($it)
    }
    $lv.EndUpdate()
    $script:cocheEnCours = $false
    $form.Cursor = 'Default'
    $statut.Text = "$($fichiers.Count) photo(s) trouvée(s)."
    if (-not $script:ExifTool) { $statut.Text += '  ExifTool introuvable : lecture/écriture impossible.' }
}

function Show-Apercu([string]$chemin) {
    if ($apercu.Image) { $apercu.Image.Dispose(); $apercu.Image = $null }
    try {
        # Chargé depuis la mémoire pour ne pas verrouiller le fichier.
        $ms = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($chemin))
        $img = [Drawing.Image]::FromStream($ms)
        $ratio = [Math]::Min(680 / $img.Width, 460 / $img.Height)
        if ($ratio -gt 1) { $ratio = 1 }
        $vignette = New-Object Drawing.Bitmap($img, [int]($img.Width * $ratio), [int]($img.Height * $ratio))
        $img.Dispose(); $ms.Dispose()
        $apercu.Image = $vignette
    } catch { }
}

function Get-Gps([string]$texte) {
    # « 43.2951, 5.3740 » -> @(43.2951, 5.374) ; $null si invalide ou vide
    if ($texte -notmatch '^\s*(-?\d+(?:\.\d+)?)\s*[,;\s]\s*(-?\d+(?:\.\d+)?)\s*$') { return $null }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $lat = [double]::Parse($Matches[1], $inv)
    $lon = [double]::Parse($Matches[2], $inv)
    if ([Math]::Abs($lat) -gt 90 -or [Math]::Abs($lon) -gt 180) { return $null }
    return ,@($lat, $lon)
}

function Invoke-Nominatim([string]$chemin) {
    # Requête OpenStreetMap (recherche ou recherche inverse). Renvoie le premier résultat ou $null.
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $rep = Invoke-RestMethod -Uri ('https://nominatim.openstreetmap.org/' + $chemin) -UserAgent 'EditeurMetadonnees/1.0' -TimeoutSec 15
    $r = @($rep)
    if ($r.Count -and $r[0] -and -not $r[0].PSObject.Properties['error']) { return $r[0] }
    return $null
}

function Set-VillePays($ad) {
    if (-not $ad) { return }
    if (-not $tbVille.Text.Trim()) {
        foreach ($k in 'city', 'town', 'village', 'municipality') {
            if ($ad.PSObject.Properties[$k]) { $tbVille.Text = $ad.$k; break }
        }
    }
    if (-not $tbPays.Text.Trim() -and $ad.PSObject.Properties['country']) { $tbPays.Text = $ad.country }
}

function Format-Gps([double]$lat, [double]$lon) {
    $inv = [Globalization.CultureInfo]::InvariantCulture
    [Math]::Round($lat, 6).ToString($inv) + ', ' + [Math]::Round($lon, 6).ToString($inv)
}

function Search-Lieu([string]$q) {
    $res = Invoke-Nominatim ('search?format=json&limit=1&addressdetails=1&accept-language=fr&q=' + [Uri]::EscapeDataString($q))
    if (-not $res) { return $null }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    [pscustomobject]@{
        Lat = [double]::Parse($res.lat, $inv); Lon = [double]::Parse($res.lon, $inv)
        Nom = $res.display_name; Adresse = $res.address
    }
}

function Find-Lieu {
    $q = (@($tbLieu.Text.Trim(), $tbVille.Text.Trim(), $tbPays.Text.Trim()) | Where-Object { $_ }) -join ', '
    if (-not $q) { $statut.Text = 'Remplis Lieu, Ville ou Pays pour chercher (ou utilise Carte).'; return }
    $form.Cursor = 'WaitCursor'
    try {
        $res = Search-Lieu $q
        if (-not $res) { $statut.Text = "Aucun résultat pour « $q »."; return }
        $tbGps.Text = Format-Gps $res.Lat $res.Lon
        Set-VillePays $res.Adresse
        $statut.Text = "Trouvé : $($res.Nom)"
    } catch {
        $statut.Text = "Recherche impossible (connexion ?) : $($_.Exception.Message)"
    } finally {
        $form.Cursor = 'Default'
    }
}

$CarteHtml = @'
<!DOCTYPE html>
<html><head>
<meta http-equiv="X-UA-Compatible" content="IE=edge">
<meta charset="utf-8">
<link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css">
<script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
<style>html, body, #m { height: 100%; margin: 0; } .leaflet-container { cursor: crosshair; }</style>
</head><body><div id="m"></div>
<script>
var map = L.map('m').setView([__LAT__, __LON__], __ZOOM__);
L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
  maxZoom: 19, attribution: '&copy; OpenStreetMap'
}).addTo(map);
var mk = null;
function signaler(lat, lon) { document.title = 'pos:' + lat.toFixed(6) + ',' + lon.toFixed(6); }
function poser(lat, lon) {
  if (mk) { mk.setLatLng([lat, lon]); }
  else {
    mk = L.marker([lat, lon], { draggable: true }).addTo(map);
    mk.on('dragend', function () { var p = mk.getLatLng(); signaler(p.lat, p.lng); });
  }
  signaler(lat, lon);
}
function allerA(lat, lon) { map.setView([lat, lon], 16); poser(lat, lon); }
map.on('click', function (e) { poser(e.latlng.lat, e.latlng.lng); });
__MARQUEUR__
</script></body></html>
'@

function Show-Carte {
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $g = Get-Gps $tbGps.Text
    $script:CarteChoix = $null
    if ($g) { $lat = $g[0]; $lon = $g[1]; $zoom = 16 } else { $lat = 46.6; $lon = 2.4; $zoom = 6 }
    $marq = if ($g) { "poser($($lat.ToString($inv)), $($lon.ToString($inv)));" } else { '' }
    $html = $CarteHtml.Replace('__LAT__', $lat.ToString($inv)).Replace('__LON__', $lon.ToString($inv)).
                       Replace('__ZOOM__', [string]$zoom).Replace('__MARQUEUR__', $marq)

    $f = New-Object Windows.Forms.Form
    $f.Text = 'Clique sur la carte pour placer la photo'
    $f.Size = New-Object Drawing.Size(1000, 720)
    $f.StartPosition = 'CenterParent'
    $f.Font = $form.Font
    $f.Icon = $form.Icon

    $haut = New-Object Windows.Forms.TableLayoutPanel
    $haut.Dock = 'Top'; $haut.AutoSize = $true; $haut.ColumnCount = 5
    $haut.Padding = New-Object Windows.Forms.Padding(6)
    foreach ($s in 'Percent', 'AutoSize', 'AutoSize', 'AutoSize', 'AutoSize') {
        if ($s -eq 'Percent') { [void]$haut.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100))) }
        else { [void]$haut.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize'))) }
    }
    $script:CarteRech = New-Object Windows.Forms.TextBox
    $script:CarteRech.Dock = 'Fill'
    $script:CarteRech.Text = (@($tbLieu.Text.Trim(), $tbVille.Text.Trim(), $tbPays.Text.Trim()) | Where-Object { $_ }) -join ', '
    $bRech = New-Object Windows.Forms.Button; $bRech.Text = 'Aller à'; $bRech.AutoSize = $true
    $script:CartePos = New-Object Windows.Forms.Label
    $script:CartePos.AutoSize = $true; $script:CartePos.Anchor = 'Left'
    $script:CartePos.Margin = New-Object Windows.Forms.Padding(10, 6, 10, 0)
    $script:CartePos.Text = 'Aucun point choisi'
    $script:CarteOk = New-Object Windows.Forms.Button; $script:CarteOk.Text = 'Valider ce point'; $script:CarteOk.AutoSize = $true
    $script:CarteOk.DialogResult = 'OK'; $script:CarteOk.Enabled = $false
    $bAnnuler = New-Object Windows.Forms.Button; $bAnnuler.Text = 'Annuler'; $bAnnuler.AutoSize = $true
    $bAnnuler.DialogResult = 'Cancel'
    $haut.Controls.AddRange(@($script:CarteRech, $bRech, $script:CartePos, $script:CarteOk, $bAnnuler))
    $f.AcceptButton = $bRech
    $f.CancelButton = $bAnnuler

    $script:CarteWeb = New-Object Windows.Forms.WebBrowser
    $script:CarteWeb.Dock = 'Fill'
    $script:CarteWeb.ScriptErrorsSuppressed = $true
    $f.Controls.Add($script:CarteWeb)
    $f.Controls.Add($haut)

    $script:CarteWeb.add_DocumentTitleChanged({
        if ($script:CarteWeb.DocumentTitle -match '^pos:(-?[\d.]+),(-?[\d.]+)$') {
            $inv = [Globalization.CultureInfo]::InvariantCulture
            $script:CarteChoix = @([double]::Parse($Matches[1], $inv), [double]::Parse($Matches[2], $inv))
            $script:CartePos.Text = Format-Gps $script:CarteChoix[0] $script:CarteChoix[1]
            $script:CarteOk.Enabled = $true
        }
    })
    $bRech.add_Click({
        $q = $script:CarteRech.Text.Trim()
        if (-not $q) { return }
        try {
            $res = Search-Lieu $q
            if ($res) { [void]$script:CarteWeb.Document.InvokeScript('allerA', [object[]]@($res.Lat, $res.Lon)) }
            else { $script:CartePos.Text = 'Introuvable' }
        } catch { $script:CartePos.Text = 'Recherche impossible' }
    })

    $script:CarteWeb.DocumentText = $html
    $ok = $f.ShowDialog($form)
    $script:CarteWeb.Dispose()
    if ($ok -eq 'OK' -and $script:CarteChoix) {
        $tbGps.Text = Format-Gps $script:CarteChoix[0] $script:CarteChoix[1]
        $statut.Text = "Point choisi : $($tbGps.Text)"
        # Complète ville / pays si vides
        if (-not $tbVille.Text.Trim() -or -not $tbPays.Text.Trim()) {
            try {
                $res = Invoke-Nominatim ('reverse?format=json&zoom=14&addressdetails=1&accept-language=fr&lat=' +
                    $script:CarteChoix[0].ToString($inv) + '&lon=' + $script:CarteChoix[1].ToString($inv))
                if ($res) { Set-VillePays $res.address }
            } catch { }
        }
    }
}

function Test-Suppr([string]$v) { $v.Trim() -ieq '/delete' }

function Add-Balises($liste, [string]$valeur, [string[]]$balises) {
    if (Test-Suppr $valeur) { foreach ($b in $balises) { $liste.Add("-$b=") } }
    elseif ($valeur) { foreach ($b in $balises) { $liste.Add("-$b=$valeur") } }
}

function Invoke-Appliquer {
    if (-not $script:ExifTool) {
        [Windows.Forms.MessageBox]::Show("ExifTool est introuvable. Place exiftool.exe (et son dossier exiftool_files) dans :`n$Racine\exiftool\", 'Éditeur métadonnées') | Out-Null
        return
    }
    $items = @($lv.CheckedItems)
    if (-not $items.Count) { $statut.Text = 'Aucune photo cochée.'; return }

    $film   = $cbFilm.Text.Trim()
    $notes  = $tbNotes.Text.Trim() -replace '\r?\n', ' '
    $iso    = $tbIso.Text.Trim()
    $marque = $tbMarque.Text.Trim()
    $modele = $tbModele.Text.Trim()
    $obj    = $tbObjectif.Text.Trim()
    $auteur = $tbAuteur.Text.Trim()

    $lieu   = $tbLieu.Text.Trim()
    $ville  = $tbVille.Text.Trim()
    $pays   = $tbPays.Text.Trim()

    if ($iso -and -not (Test-Suppr $iso) -and $iso -notmatch '^\d+$') { $statut.Text = 'ISO : chiffres uniquement (ou /delete).'; return }

    $gps = Get-Gps $tbGps.Text
    if (Test-Suppr $tbGps.Text) { $gps = 'suppr' }
    if ($tbGps.Text.Trim() -and -not $gps) {
        $statut.Text = 'GPS : format attendu « 43.2951, 5.3740 » (point décimal).'
        return
    }

    $rien = -not ($dtp.Checked -or $film -or $notes -or $iso -or $marque -or $modele -or $obj -or $auteur -or
                  $lieu -or $ville -or $pays -or $gps)
    if ($rien) { $statut.Text = 'Rien à appliquer : tous les champs sont vides.'; return }

    $msg = "Écrire les métadonnées dans $($items.Count) photo(s) ?"
    if ([Windows.Forms.MessageBox]::Show($msg, 'Éditeur métadonnées', 'OKCancel', 'Question') -ne 'OK') { return }

    $a = New-Object Collections.Generic.List[string]
    $i = 0
    foreach ($it in $items) {
        if ($a.Count) { $a.Add('-execute') }
        $a.Add('-charset'); $a.Add('filename=utf8')
        if (-not $cbSauvegarde.Checked) { $a.Add('-overwrite_original') }
        if ($dtp.Checked) {
            $d = $dtp.Value
            $d = $d.Date.AddHours($d.Hour).AddMinutes($d.Minute)
            if ($cbIncr.Checked) { $d = $d.AddMinutes($i) }
            $a.Add('-AllDates=' + $d.ToString('yyyy:MM:dd HH:mm:ss'))
        }
        # Champ = /delete -> les balises correspondantes sont effacées (« -BALISE= »)
        Add-Balises $a $notes @('ImageDescription', 'XMP-dc:Description', 'XPComment')
        if (Test-Suppr $film) {
            # retire aussi le mot-clé égal au titre actuel, sans toucher aux autres mots-clés
            $a.Add('-XMP-dc:Subject-<XMP-dc:Title')
            $a.Add('-XMP-dc:Title='); $a.Add('-XPTitle=')
        } elseif ($film) {
            # Pellicule -> Titre (Windows, Lightroom) + mot-clé
            $a.Add("-XMP-dc:Title=$film")
            $a.Add("-XPTitle=$film")
            # retirer puis ajouter : évite les mots-clés en double
            $a.Add("-XMP-dc:Subject-=$film")
            $a.Add("-XMP-dc:Subject+=$film")
        }
        Add-Balises $a $iso    @('ISO')
        Add-Balises $a $marque @('Make')
        Add-Balises $a $modele @('Model')
        Add-Balises $a $obj    @('LensModel', 'XMP-aux:Lens')
        if (Test-Suppr $auteur) { Add-Balises $a $auteur @('Artist', 'XMP-dc:Creator', 'Copyright') }
        elseif ($auteur) {
            $a.Add("-Artist=$auteur")
            $a.Add("-XMP-dc:Creator=$auteur")
            $a.Add("-Copyright=© $auteur")
        }
        Add-Balises $a $lieu  @('XMP-iptcCore:Location')
        Add-Balises $a $ville @('XMP-photoshop:City')
        Add-Balises $a $pays  @('XMP-photoshop:Country')
        if ($gps -eq 'suppr') {
            $a.Add('-gps:all=')
            $a.Add('-XMP-exif:GPSLatitude='); $a.Add('-XMP-exif:GPSLongitude=')
        }
        elseif ($gps) {
            $inv = [Globalization.CultureInfo]::InvariantCulture
            $a.Add('-GPSLatitude=' + [Math]::Abs($gps[0]).ToString($inv))
            $a.Add('-GPSLatitudeRef=' + $(if ($gps[0] -ge 0) { 'N' } else { 'S' }))
            $a.Add('-GPSLongitude=' + [Math]::Abs($gps[1]).ToString($inv))
            $a.Add('-GPSLongitudeRef=' + $(if ($gps[1] -ge 0) { 'E' } else { 'W' }))
        }
        $a.Add([string]$it.Tag)
        $i++
    }

    $form.Cursor = 'WaitCursor'
    $statut.Text = 'Écriture en cours…'
    $form.Refresh()
    $r = Invoke-ExifTool $a.ToArray()
    $form.Cursor = 'Default'

    $ok = ([regex]::Matches($r.Out, '(\d+) image files? updated') | ForEach-Object { [int]$_.Groups[1].Value } | Measure-Object -Sum).Sum
    if ($film -and -not (Test-Suppr $film) -and ($Pellicules -notcontains $film) -and ($script:PelliculesPerso -notcontains $film)) {
        $script:PelliculesPerso += $film
        Update-ListeFilms
    }
    Save-Prefs
    Update-Liste
    $statut.Text = "$ok / $($items.Count) photo(s) mise(s) à jour."
    if ($r.Err.Trim()) {
        [Windows.Forms.MessageBox]::Show("Messages d'ExifTool :`n`n" + $r.Err.Trim(), 'Éditeur métadonnées', 'OK', 'Warning') | Out-Null
    }
}

# ---------------------------------------------------------------- événements

$btnParcourir.add_Click({
    $dlg = New-Object Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Choisis le dossier des scans'
    if ($script:DossierCourant) { $dlg.SelectedPath = $script:DossierCourant }
    if ($dlg.ShowDialog($form) -eq 'OK') { Load-Dossier $dlg.SelectedPath }
})
$btnPhotos.add_Click({
    $dlg = New-Object Windows.Forms.OpenFileDialog
    $dlg.Title = 'Choisis les photos à modifier'
    $dlg.Multiselect = $true
    $dlg.Filter = 'Photos|' + (($Extensions | ForEach-Object { "*$_" }) -join ';') + '|Tous les fichiers|*.*'
    if ($script:DossierCourant) { $dlg.InitialDirectory = $script:DossierCourant }
    if ($dlg.ShowDialog($form) -eq 'OK') { Load-Fichiers $dlg.FileNames }
})
$btnRecharger.add_Click({ if ($script:DossierCourant) { Update-Liste } })
$tbDossier.add_KeyDown({ if ($_.KeyCode -eq 'Enter') { Load-Dossier $tbDossier.Text; $_.SuppressKeyPress = $true } })
function Set-Coches([scriptblock]$regle) {
    $script:cocheEnCours = $true
    $lv.BeginUpdate()
    foreach ($it in $lv.Items) { $it.Checked = [bool](& $regle $it) }
    $lv.EndUpdate()
    $script:cocheEnCours = $false
    $script:dernierCoche = -1
}
$btnTout.add_Click({ Set-Coches { $true } })
$btnRien.add_Click({ Set-Coches { $false } })
$btnSel.add_Click({ Set-Coches { param($it) $it.Selected } })
# Maj + clic sur une case : coche/décoche toute la plage depuis la dernière case cliquée
$script:dernierCoche = -1
$script:cocheEnCours = $false
$lv.add_ItemCheck({
    param($s, $e)
    if ($script:cocheEnCours) { return }
    $maj = ([Windows.Forms.Control]::ModifierKeys -band [Windows.Forms.Keys]::Shift) -eq [Windows.Forms.Keys]::Shift
    if ($maj -and $script:dernierCoche -ge 0 -and $script:dernierCoche -lt $lv.Items.Count) {
        $etat = ($e.NewValue -eq [Windows.Forms.CheckState]::Checked)
        $a = [Math]::Min($script:dernierCoche, $e.Index)
        $b = [Math]::Max($script:dernierCoche, $e.Index)
        $script:cocheEnCours = $true
        $lv.BeginUpdate()
        for ($k = $a; $k -le $b; $k++) { if ($k -ne $e.Index) { $lv.Items[$k].Checked = $etat } }
        $lv.EndUpdate()
        $script:cocheEnCours = $false
    }
    $script:dernierCoche = $e.Index
})

$lv.add_SelectedIndexChanged({
    if ($lv.SelectedItems.Count -ge 1) { Show-Apercu ([string]$lv.SelectedItems[0].Tag) }
})
$btnAppliquer.add_Click({ Invoke-Appliquer })
$btnChercher.add_Click({ Find-Lieu })
$btnCarte.add_Click({ Show-Carte })
$btnVider.add_Click({
    $dtp.Checked = $false
    foreach ($c in @($cbFilm, $tbIso, $tbMarque, $tbModele, $tbObjectif, $tbAuteur, $tbNotes,
                     $tbLieu, $tbVille, $tbPays, $tbGps)) { $c.Text = '' }
    $statut.Text = 'Champs vidés : seuls ceux que tu rempliras seront écrits.'
})

$form.add_DragEnter({
    if ($_.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) { $_.Effect = 'Copy' }
})
$form.add_DragDrop({
    $p = @($_.Data.GetData([Windows.Forms.DataFormats]::FileDrop))
    if (Test-Path -LiteralPath $p[0] -PathType Container) { Load-Dossier $p[0] } else { Load-Fichiers $p }
})
$form.add_FormClosing({ Save-Prefs })

$form.add_Shown({
    if ($Dossier) { Load-Dossier $Dossier }
    elseif ((Get-Prop $prefs 'Dossier') -and (Test-Path -LiteralPath (Get-Prop $prefs 'Dossier'))) { Load-Dossier (Get-Prop $prefs 'Dossier') }
    else { $statut.Text = 'Ouvre un dossier ou choisis des photos (ou glisse-les sur la fenêtre).' }
    if (-not $script:ExifTool) { $statut.Text += '  ExifTool introuvable.' }
})

[void]$form.ShowDialog()
