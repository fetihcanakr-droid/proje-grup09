#Requires -RunAsAdministrator
# =============================================================================
#  vm-olustur.ps1 - Hyper-V'de BOŞ bir sanal makine oluşturur, Ubuntu kurulum
#  ISO'sunu ve seed.iso'yu takar, başlatır. Kurulum user-data ile kendiliğinden
#  ilerler; kurucu yalnızca bir kez "Continue with autoinstall? (yes|no)" diye
#  sorar: yes yazıp Enter'a basın (yönergeye göre bu tek onay kabul edilir).
#
#  Kullanım (YÖNETİCİ PowerShell, proje-grup09 klasöründe):
#    .\hyperv\vm-olustur.ps1 -IsoYolu "$env:USERPROFILE\Downloads\ubuntu-24.04.5-live-server-amd64.iso"
#
#  Ağ: VirtualBox'taki "köprü (bridged)" bağdaştırıcının Hyper-V karşılığı
#  "Harici (External)" sanal anahtardır. -Anahtar ile adı verilir.
# =============================================================================
param(
    [Parameter(Mandatory = $true)][string]$IsoYolu,
    [string]$SeedIso = (Join-Path $PSScriptRoot "..\autoinstall\seed.iso"),
    [string]$VmAdi   = "grup09-srv",
    [string]$Anahtar = "Kopru",
    [int64]$RamGB    = 4,      # SQL Server için 4 GB zorunlu
    [int]$Cpu        = 2,
    [int64]$DiskGB   = 25
)
$ErrorActionPreference = "Stop"
foreach ($d in @($IsoYolu, $SeedIso)) { if (-not (Test-Path $d)) { throw "Dosya bulunamadı: $d" } }
if (Get-VM -Name $VmAdi -ErrorAction SilentlyContinue) { throw "'$VmAdi' adlı sanal makine zaten var." }
if (-not (Get-VMSwitch -Name $Anahtar -ErrorAction SilentlyContinue)) {
    throw "'$Anahtar' sanal anahtarı yok. Önce: .\hyperv\kopru-ag-olustur.ps1"
}

$vhd = Join-Path (Get-VMHost).VirtualHardDiskPath "$VmAdi.vhdx"
Write-Host "==> $VmAdi oluşturuluyor ($RamGB GB bellek, $Cpu işlemci, $DiskGB GB disk, ağ: $Anahtar)" -ForegroundColor Green
New-VM -Name $VmAdi -Generation 2 -MemoryStartupBytes ($RamGB * 1GB) `
       -NewVHDPath $vhd -NewVHDSizeBytes ($DiskGB * 1GB) -SwitchName $Anahtar | Out-Null
Set-VM -Name $VmAdi -ProcessorCount $Cpu -StaticMemory -AutomaticCheckpointsEnabled $false `
       -AutomaticStartAction Start -AutomaticStopAction ShutDown
Set-VMFirmware -VMName $VmAdi -SecureBootTemplate MicrosoftUEFICertificateAuthority

# 1. optik sürücü: Ubuntu kurulum ISO'su   2. optik sürücü: seed.iso (user-data)
$kurulum = Add-VMDvdDrive -VMName $VmAdi -Path (Resolve-Path $IsoYolu) -Passthru
Add-VMDvdDrive -VMName $VmAdi -Path (Resolve-Path $SeedIso)
$disk = Get-VMHardDiskDrive -VMName $VmAdi
# Önyükleme: önce disk, sonra kurulum ISO'su. Disk boşken ISO'dan açılır,
# kurulumdan sonraki yeniden başlatmada doğrudan kurulu sistemden açılır.
Set-VMFirmware -VMName $VmAdi -BootOrder $disk, $kurulum

Start-VM -Name $VmAdi
Start-Process vmconnect.exe -ArgumentList "localhost", $VmAdi
Write-Host ""
Write-Host "Kurulum başladı. Konsolda 'Continue with autoinstall?' sorusuna  yes  yazıp Enter'a basın." -ForegroundColor Yellow
Write-Host "Kurulum ~10 dk, ilk açılıştaki kurulum.sh ~10 dk sürer. İlerleme: ssh ogrenci@<IP> 'sudo tail -f /var/log/proje-kurulum.log'" -ForegroundColor Yellow
