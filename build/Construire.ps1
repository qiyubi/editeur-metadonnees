# Génère l'icône EditeurMetadonnees.ico et le lanceur EditeurMetadonnees.exe.
# Par défaut dans le dossier parent de build\, ou dans -Sortie.
param([string]$Sortie)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$out = if ($Sortie) { $Sortie } else { Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
New-Item -ItemType Directory -Force -Path $out | Out-Null
$out = (Resolve-Path -LiteralPath $out).ProviderPath

# ---- Icône (ICO contenant des PNG en plusieurs tailles)
function New-IconePng([int]$s) {
    $b = New-Object Drawing.Bitmap $s, $s
    $g = [Drawing.Graphics]::FromImage($b)
    $g.SmoothingMode = 'AntiAlias'
    $g.Clear([Drawing.Color]::Transparent)
    $k = $s / 256.0
    # fond arrondi
    $r = 48 * $k
    $p = New-Object Drawing.Drawing2D.GraphicsPath
    $p.AddArc(8*$k, 8*$k, 2*$r, 2*$r, 180, 90); $p.AddArc(248*$k - 2*$r, 8*$k, 2*$r, 2*$r, 270, 90)
    $p.AddArc(248*$k - 2*$r, 248*$k - 2*$r, 2*$r, 2*$r, 0, 90); $p.AddArc(8*$k, 248*$k - 2*$r, 2*$r, 2*$r, 90, 90)
    $p.CloseFigure()
    $g.FillPath((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(38, 34, 30))), $p)
    # bande de film
    $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(232, 140, 40))), 8*$k, 64*$k, 240*$k, 128*$k)
    $trou = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(38, 34, 30))
    for ($x = 20; $x -lt 240; $x += 36) {
        $g.FillRectangle($trou, $x*$k, 74*$k, 20*$k, 16*$k)
        $g.FillRectangle($trou, $x*$k, 166*$k, 20*$k, 16*$k)
    }
    # image (vue) au centre
    $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(250, 236, 210))), 52*$k, 98*$k, 152*$k, 60*$k)
    $pts = [Drawing.PointF[]]@(
        [Drawing.PointF]::new(60*$k, 152*$k), [Drawing.PointF]::new(110*$k, 112*$k),
        [Drawing.PointF]::new(140*$k, 136*$k), [Drawing.PointF]::new(162*$k, 120*$k),
        [Drawing.PointF]::new(198*$k, 152*$k))
    $g.FillPolygon((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(70, 60, 50))), $pts)
    $g.FillEllipse((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(232, 140, 40))), 170*$k, 104*$k, 18*$k, 18*$k)
    $g.Dispose()
    $ms = New-Object IO.MemoryStream
    if ($s -ge 256) {
        $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
    } else {
        # Petites tailles en DIB 32 bits classique (compatible partout)
        $bw = New-Object IO.BinaryWriter $ms
        $bw.Write([uint32]40); $bw.Write([int32]$s); $bw.Write([int32]($s * 2))
        $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]0)
        $bw.Write([uint32]($s * $s * 4)); $bw.Write([int32]0); $bw.Write([int32]0)
        $bw.Write([uint32]0); $bw.Write([uint32]0)
        for ($y = $s - 1; $y -ge 0; $y--) {
            for ($x = 0; $x -lt $s; $x++) {
                $c = $b.GetPixel($x, $y)
                $bw.Write([byte]$c.B); $bw.Write([byte]$c.G); $bw.Write([byte]$c.R); $bw.Write([byte]$c.A)
            }
        }
        $masque = [Math]::Ceiling($s / 32) * 4 * $s
        $bw.Write((New-Object byte[] $masque))
        $bw.Flush()
    }
    $b.Dispose()
    return ,$ms.ToArray()
}

$tailles = 256, 48, 32, 16
$pngs = foreach ($t in $tailles) { ,(New-IconePng $t) }
$ico = Join-Path $out 'EditeurMetadonnees.ico'
$fs = [IO.File]::Create($ico); $w = New-Object IO.BinaryWriter $fs
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$tailles.Count)
$offset = 6 + 16 * $tailles.Count
for ($i = 0; $i -lt $tailles.Count; $i++) {
    $t = $tailles[$i]; $d = $pngs[$i]
    $w.Write([byte]($t % 256)); $w.Write([byte]($t % 256)); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$d.Length); $w.Write([uint32]$offset)
    $offset += $d.Length
}
foreach ($d in $pngs) { $w.Write($d) }
$w.Close()

# ---- Lanceur .exe (ouvre EditeurMetadonnees.ps1 sans fenêtre console)
$code = @'
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Windows.Forms;

static class Lanceur {
    [STAThread]
    static void Main(string[] args) {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "EditeurMetadonnees.ps1");
        if (!File.Exists(script)) {
            MessageBox.Show("EditeurMetadonnees.ps1 est introuvable à côté de l'application.", "Éditeur métadonnées");
            return;
        }
        string extra = string.Join(" ", args.Select(a => "\"" + a.TrimEnd('\\') + "\""));
        var psi = new ProcessStartInfo("powershell.exe",
            "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" + script + "\" " + extra);
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        psi.WorkingDirectory = dir;
        Process.Start(psi);
    }
}
'@
$exe = Join-Path $out 'EditeurMetadonnees.exe'
$prov = New-Object Microsoft.CSharp.CSharpCodeProvider
$cp = New-Object CodeDom.Compiler.CompilerParameters
$cp.GenerateExecutable = $true
$cp.OutputAssembly = $exe
$cp.CompilerOptions = "/target:winexe /win32icon:`"$ico`" /optimize"
[void]$cp.ReferencedAssemblies.AddRange(@('System.dll', 'System.Core.dll', 'System.Windows.Forms.dll'))
$res = $prov.CompileAssemblyFromSource($cp, $code)
if ($res.Errors.HasErrors) { $res.Errors | ForEach-Object { $_.ToString() }; throw 'Compilation échouée' }
"OK : $ico"
"OK : $exe"
