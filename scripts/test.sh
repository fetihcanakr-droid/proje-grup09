#!/usr/bin/env bash
# =============================================================================
#  test.sh - Uç nokta testleri (G4 / G6 kanıtı için curl çıktıları)
#  Kullanım:  bash scripts/test.sh               # sanal makinenin kendisinde
#             bash scripts/test.sh 192.168.1.50  # aynı ağdaki başka bilgisayardan
# =============================================================================
set -uo pipefail                       # -e yok: bir test başarısız olsa da diğerleri çalışsın

HOST="${1:-localhost}"
ADRES="http://$HOST:8080"
BASARISIZ=0

dene() {   # dene <açıklama> <yol> [beklenen HTTP kodu]
  local aciklama="$1" yol="$2" beklenen="${3:-200}"
  echo
  echo "### $aciklama"
  echo "\$ curl -s \"$ADRES$yol\""
  local govde kod
  govde=$(curl -s -w '\n%{http_code}' "$ADRES$yol") || true
  kod=$(tail -n1 <<<"$govde")
  sed '$d' <<<"$govde" | head -n 40
  if [[ "$kod" == "$beklenen" ]]; then
    echo "--> HTTP $kod  TAMAM"
  else
    echo "--> HTTP $kod  (beklenen $beklenen)  HATA"
    BASARISIZ=$((BASARISIZ + 1))
  fi
}

echo "Hedef: $ADRES   ($(date '+%F %T'))"
dene "Sağlık: uygulama + veritabanı bağlantısı"        "/saglik"
dene "1. sorgu, listeleme (SELECT)"                   "/api/ogrenciler"
dene "2. sorgu, parametreli kayıt (WHERE Id = @id)"   "/api/ogrenciler/3"
dene "2. sorgu, parametreli filtre (WHERE Bolum = @bolum)" "/api/ogrenciler?bolum=Web%20Tasar%C4%B1m%C4%B1%20ve%20Kodlama"
dene "JOIN + WHERE: öğrencinin notları"               "/api/ogrenciler/3/notlar"
dene "Ders listesi"                                   "/api/dersler"
dene "3. sorgu, özet (JOIN + GROUP BY)"               "/api/rapor"
dene "Olmayan kayıt 404 döner"                        "/api/ogrenciler/9999" 404
dene "SQL enjeksiyonu denemesi reddedilir (id sayı olmalı)" "/api/ogrenciler/1%20OR%201=1" 404

echo
if [[ $BASARISIZ -eq 0 ]]; then echo "SONUÇ: bütün testler geçti."; else echo "SONUÇ: $BASARISIZ test başarısız."; fi
exit $BASARISIZ
