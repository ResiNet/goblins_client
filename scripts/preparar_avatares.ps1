# Renombra las imágenes de una carpeta a 1.ext, 2.ext, 3.ext... (orden alfabético)
# y las copia a assets\avatars. Uso (desde la raíz del proyecto):
#   .\scripts\preparar_avatares.ps1 -Origen "D:\mis_avatares"
param([Parameter(Mandatory = $true)][string]$Origen)

$destino = Join-Path $PSScriptRoot "..\assets\avatars"
New-Item -ItemType Directory -Force $destino | Out-Null
$archivos = Get-ChildItem $Origen -File | Where-Object { $_.Extension -match '^\.(png|webp|jpg|jpeg)$' } | Sort-Object Name
$n = 1
foreach ($f in $archivos) {
    $nuevo = Join-Path $destino ("{0}{1}" -f $n, $f.Extension.ToLower())
    Copy-Item $f.FullName $nuevo -Force
    Write-Host ("{0,-35} -> {1}" -f $f.Name, (Split-Path $nuevo -Leaf))
    $n++
}
Write-Host "Listo: $($n - 1) avatares en $destino"
