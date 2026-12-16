#!/usr/bin/env bash
# =============================================================================
#  vscode-sql-baglanti.sh - İSTEĞE BAĞLI, sudo GEREKTİRMEZ ('docker' grubu yeter).
#  VS Code'un SQL Server (mssql) eklentisine "Grup09 OkulDb" bağlantısını ekler.
#   - Kullanıcı: okul_uygulama (YALNIZCA OKUMA yetkili; sa kullanılmaz)
#   - Sunucu: 127.0.0.1,1433 (compose.yaml portu yalnızca makinenin içine açar)
#   - Parola .env'den okunur, ekrana yazılmaz; settings.json yalnızca kullanıcıya açık (600)
#  Kullanım: bash /opt/proje/scripts/masaustu/vscode-sql-baglanti.sh
# =============================================================================
set -euo pipefail
PROJE=${PROJE:-/opt/proje}
AYAR=~/.config/Code/User/settings.json
[[ -r $PROJE/.env ]] || { echo "$PROJE/.env okunamıyor ('docker' grubunda olmalısınız)"; exit 1; }
UYG_PAROLA=$(grep -m1 '^UYG_PAROLA=' "$PROJE/.env" | cut -d= -f2-)
[[ -n $UYG_PAROLA ]] || { echo ".env içinde UYG_PAROLA yok"; exit 1; }

mkdir -p "$(dirname "$AYAR")"; [[ -s $AYAR ]] || echo '{}' > "$AYAR"
UYG_PAROLA="$UYG_PAROLA" python3 - "$AYAR" <<'PY'
import json, os, re, sys
yol = sys.argv[1]
metin = open(yol, encoding="utf-8").read()
metin = re.sub(r",(\s*[}\]])", r"\1", re.sub(r"^\s*//.*$", "", metin, flags=re.M))  # yorum/son virgül temizliği
ayar = json.loads(metin or "{}")
baglanti = {
    "profileName": "Grup09 OkulDb (salt okunur)",
    "server": "127.0.0.1,1433",
    "database": "OkulDb",
    "authenticationType": "SqlLogin",
    "user": "okul_uygulama",
    "password": os.environ["UYG_PAROLA"],
    "savePassword": True,
    "encrypt": "Mandatory",
    "trustServerCertificate": True,
    "applicationName": "vscode-mssql",
}
liste = [b for b in ayar.get("mssql.connections", []) if b.get("profileName") != baglanti["profileName"]]
ayar["mssql.connections"] = liste + [baglanti]
ayar["mssql.enableRichExperiences"] = True
json.dump(ayar, open(yol, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY
chmod 600 "$AYAR"

# Deneme: uygulama kullanıcısıyla sorgu (aynı SQL Server kapsayıcısının sqlcmd'i)
cd "$PROJE"
docker compose exec -T -e P="$UYG_PAROLA" db bash -c \
  '/opt/mssql-tools18/bin/sqlcmd -S 127.0.0.1 -U okul_uygulama -P "$P" -C -d OkulDb -h -1 -W -Q "SET NOCOUNT ON; SELECT CONCAT(COUNT(*), '"' ogrenci'"') FROM Ogrenciler"' \
  && echo "Bağlantı eklendi: VS Code → sol çubukta SQL Server simgesi → 'Grup09 OkulDb (salt okunur)'"
