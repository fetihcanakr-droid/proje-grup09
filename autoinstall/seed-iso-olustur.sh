#!/usr/bin/env bash
# =============================================================================
#  seed-iso-olustur.sh - user-data + meta-data dosyalarından seed.iso üretir.
#  Herhangi bir Ubuntu makinede (ör. laboratuvardaki MCMP117-Lab) çalışır:
#     bash seed-iso-olustur.sh
#  Sonuç: seed.iso  → sanal makineye İKİNCİ optik sürücü olarak takılır.
#
#  Kullanılan komutlar (yönerge 4.5):
#     mkpasswd -m sha-512          (whois paketi)          parola özeti
#     cloud-localds seed.iso ...   (cloud-image-utils)     seed ISO
# =============================================================================
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

# Gerekli araçlar yoksa kur (root değilsek sudo ile)
if ! command -v cloud-localds >/dev/null || ! command -v mkpasswd >/dev/null; then
  SUDO=""; [[ $EUID -eq 0 ]] || SUDO="sudo"
  # noninteractive: tzdata gibi paketler saat dilimi sorusu sorup beklemesin
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get update -qq
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq cloud-image-utils whois >/dev/null
fi

# Parolayı iki kez sor (ekranda görünmez); yalnızca SHA-512 özeti kullanılır
while true; do
  read -rsp "Sanal makinedeki 'ogrenci' kullanıcısının parolası: " P1; echo
  read -rsp "Parola (tekrar): " P2; echo
  [[ -n "$P1" && "$P1" == "$P2" ]] && break
  echo "Parolalar boş ya da aynı değil, tekrar deneyin."
done
OZET=$(printf '%s' "$P1" | mkpasswd -m sha-512 -s)
unset P1 P2

# user-data'nın geçici kopyasına özeti yaz; asıl dosya (git'teki) değişmez
GECICI=$(mktemp)
trap 'rm -f "$GECICI"' EXIT
sed "s|PAROLA_OZETI|$OZET|" user-data > "$GECICI"

cloud-localds seed.iso "$GECICI" meta-data
echo "seed.iso hazır: $(pwd)/seed.iso  ($(du -h seed.iso | cut -f1))"
