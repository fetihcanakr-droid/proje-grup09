#!/usr/bin/env bash
# =============================================================================
#  masaustu-hizlandir.sh - İSTEĞE BAĞLI (masaustu-kur.sh'den sonra):
#    1) Hyper-V'de ekran kartı olmadığı için GNOME'u hafifletir
#    2) Visual Studio Code'u Microsoft'un resmî deposundan kurar
#    3) Masaüstüne "Okul paneli" ve "Proje kodu" kısayolları koyar
#  Kullanım:  sudo bash /opt/proje/scripts/masaustu-hizlandir.sh
#  Hepsi geri alınabilir: /etc/dconf/db/local.d/00-grup09 silinip 'dconf update'.
# =============================================================================
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Bu betik root olarak çalışmalı: sudo bash $0" >&2
  exit 1
fi

LOG=/var/log/proje-masaustu.log
exec > >(tee -a "$LOG") 2>&1
KULLANICI=${SUDO_USER:-ogrenci}
EV=$(getent passwd "$KULLANICI" | cut -d: -f6)
export DEBIAN_FRONTEND=noninteractive
APT="apt-get -y -o DPkg::Lock::Timeout=600"

echo "==> [$(date '+%F %T')] 1/3 Masaüstü hafifletiliyor"
# Sistem geneli GNOME varsayılanları (dconf)
mkdir -p /etc/dconf/profile /etc/dconf/db/local.d
printf 'user-db:user\nsystem-db:local\n' > /etc/dconf/profile/user
cat > /etc/dconf/db/local.d/00-grup09 <<'EOF'
[org/gnome/desktop/interface]
enable-animations=false

[org/gnome/desktop/search-providers]
disable-external=true

[org/gnome/desktop/session]
idle-delay=uint32 1800

[org/gnome/shell]
favorite-apps=['firefox_firefox.desktop', 'com.microsoft.VSCode.desktop', 'org.gnome.Terminal.desktop', 'org.gnome.Nautilus.desktop']
EOF
dconf update
# Kullanıcının kendi ayarı varsa onu da düzelt (oturum dışından, dbus olmadan)
if command -v gsettings >/dev/null; then
  sudo -u "$KULLANICI" dbus-run-session gsettings set org.gnome.desktop.interface enable-animations false 2>/dev/null || true
fi
# Arka planda bütün dosyaları tarayan arama dizinleyicisini kapat
systemctl --global mask tracker-miner-fs-3.service 2>/dev/null || true
# Yazılım merkezi ve güncelleme bildirimi oturumla birlikte açılmasın
install -d -o "$KULLANICI" -g "$KULLANICI" "$EV/.config/autostart"
for d in org.gnome.Software.desktop update-notifier.desktop; do
  printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n' "$d" > "$EV/.config/autostart/$d"
  chown "$KULLANICI:$KULLANICI" "$EV/.config/autostart/$d"
done

echo "==> [$(date '+%F %T')] 2/3 Visual Studio Code (Microsoft resmî deposu)"
if ! command -v code >/dev/null; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor --yes -o /etc/apt/keyrings/microsoft.gpg
  chmod a+r /etc/apt/keyrings/microsoft.gpg
  cat > /etc/apt/sources.list.d/vscode.sources <<'EOF'
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/microsoft.gpg
EOF
  # code paketi kendi depo satırını eklemek ister; bizimki yeterli
  echo "code code/add-microsoft-repo boolean false" | debconf-set-selections
  $APT update -qq
  $APT install -qq code >/dev/null
else
  echo "VS Code zaten kurulu, atlandı."
fi

echo "==> [$(date '+%F %T')] 3/3 Masaüstü kısayolları"
install -d -o "$KULLANICI" -g "$KULLANICI" "$EV/Desktop"
cat > "$EV/Desktop/okul-uygulamasi.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Okul paneli
Comment=Grup 09 uygulamasının görsel ana sayfası
Icon=/snap/firefox/current/default256.png
Exec=firefox --new-window http://localhost:8080/
EOF
cat > "$EV/Desktop/proje-kodu.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Proje kodu (VS Code)
Comment=/opt/proje klasörünü VS Code'da açar
Icon=vscode
Exec=code /opt/proje
EOF
# Oturum açılınca panel açılsın
cat > "$EV/.config/autostart/okul-uygulamasi.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Okul paneli
Exec=sh -c 'sleep 5; firefox --new-window http://localhost:8080/'
X-GNOME-Autostart-enabled=true
EOF
for f in "$EV/Desktop/okul-uygulamasi.desktop" "$EV/Desktop/proje-kodu.desktop" "$EV/.config/autostart/okul-uygulamasi.desktop"; do
  chown "$KULLANICI:$KULLANICI" "$f"; chmod +x "$f"
  sudo -u "$KULLANICI" dbus-run-session gio set "$f" metadata::trusted true 2>/dev/null || true
done

echo
echo "Tamam. Değişikliklerin hepsi bir sonraki oturum açılışında görünür."
