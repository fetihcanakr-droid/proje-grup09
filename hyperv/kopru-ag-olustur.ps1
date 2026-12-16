#Requires -RunAsAdministrator
# =============================================================================
#  kopru-ag-olustur.ps1 - Hyper-V "Harici (External)" sanal anahtarı oluşturur.
#  VirtualBox'taki köprü (bridged) bağdaştırıcının karşılığıdır: sanal makine,
#  ev/laboratuvar modeminden ana makineyle AYNI alt ağda bir IP adresi alır.
#
#  DİKKAT: Anahtar oluşturulurken ana makinenin internet bağlantısı birkaç saniye kopar.
#  Kullanım (YÖNETİCİ PowerShell):  .\hyperv\kopru-ag-olustur.ps1
# =============================================================================
param([string]$Anahtar = "Kopru")
$ErrorActionPreference = "Stop"

if (Get-VMSwitch -Name $Anahtar -ErrorAction SilentlyContinue) {
    Write-Host "'$Anahtar' zaten var, bir şey yapılmadı."; return
}
# İnternete bağlı (varsayılan ağ geçidi olan) fiziksel bağdaştırıcıyı bul
$ag = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq "Up" } |
      Select-Object -First 1
if (-not $ag) { throw "İnternete bağlı bir ağ bağdaştırıcısı bulunamadı." }
Write-Host "==> '$Anahtar' anahtarı '$($ag.InterfaceAlias)' bağdaştırıcısına bağlanıyor..." -ForegroundColor Green
New-VMSwitch -Name $Anahtar -NetAdapterName $ag.InterfaceAlias -AllowManagementOS $true | Out-Null
Write-Host "Tamam. Ana makine bu bağdaştırıcıyı paylaşarak internete çıkmaya devam eder." -ForegroundColor Green
