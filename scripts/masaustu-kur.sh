#!/usr/bin/env bash
# =============================================================================
#  masaustu-kur.sh - İSTEĞE BAĞLI: sunucuya Ubuntu masaüstü (GNOME) ekler.
#  Yönergenin istediği kurulum bunu gerektirmez; yalnızca sunumda uygulamanın
#  sayfalarını sanal makinenin kendi ekranında göstermek içindir.
#  Oturum açılınca Firefox uygulamanın sayfalarını kendiliğinden açar.
#
#  Kullanım:  sudo bash /opt/proje/scripts/masaustu-kur.sh
#  Bellek: masaüstü + SQL Server için sanal makineye en az 6 GB verin.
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

echo "==> [$(date '+%F %T')] 1/3 Ubuntu masaüstü kuruluyor (birkaç dakika sürer)"
$APT update -qq
$APT install -qq ubuntu-desktop-minimal firefox >/dev/null

echo "==> [$(date '+%F %T')] 2/3 Açılışta grafik ekran"
systemctl set-default graphical.target
# Sunucunun ağ ayarı (netplan + systemd-networkd) olduğu gibi kalır; NetworkManager
# eth0'a dokunmasın diye yalnızca kendi yönettiği arayüzlerle sınırlı kalır.

echo "==> [$(date '+%F %T')] 3/3 Oturum açılınca uygulama sayfaları açılsın"
install -d -o "$KULLANICI" -g "$KULLANICI" "$EV/.config/autostart"
cat > "$EV/.config/autostart/okul-uygulamasi.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Okul uygulaması
Comment=Grup 09 uygulamasının sayfalarını açar
Exec=sh -c 'sleep 5; firefox --new-window http://localhost:8080/api/rapor http://localhost:8080/api/ogrenciler http://localhost:8080/saglik'
X-GNOME-Autostart-enabled=true
EOF
chown "$KULLANICI:$KULLANICI" "$EV/.config/autostart/okul-uygulamasi.desktop"

# Masaüstüne de bir kısayol: istendiğinde yeniden açmak için
install -d -o "$KULLANICI" -g "$KULLANICI" "$EV/Desktop"
cp "$EV/.config/autostart/okul-uygulamasi.desktop" "$EV/Desktop/"
chown "$KULLANICI:$KULLANICI" "$EV/Desktop/okul-uygulamasi.desktop"
chmod +x "$EV/Desktop/okul-uygulamasi.desktop"

echo
echo "Masaüstü kuruldu. Yeniden başlatın:  sudo reboot"
echo "Açılışta '$KULLANICI' ile oturum açın; Firefox uygulamanın sayfalarını açar."
