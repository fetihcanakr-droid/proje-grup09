#!/usr/bin/env bash
# =============================================================================
#  kurulum.sh - Grup 09: sistemi hazırlar, Docker Engine'i kurar,
#  C# + SQL Server uygulamasını derleyip başlatır.
#
#  Çalıştırma:  sudo bash /opt/proje/scripts/kurulum.sh
#  Otomatik  :  autoinstall/user-data içindeki runcmd, ilk açılışta root olarak çalıştırır.
#
#  İkinci kez çalıştırılabilir: her adım önce "zaten yapılmış mı?" diye bakar,
#  yapılmışsa atlar; var olan veriyi ve parolaları değiştirmez.
#  Günlük (log): /var/log/proje-kurulum.log
# =============================================================================
set -euo pipefail                      # hata, tanımsız değişken ya da boru hatası hatasında dur

LOG=/var/log/proje-kurulum.log
# root değilsek günlüğe yazamayız; önce root denetimi, sonra günlük
[[ $EUID -eq 0 ]] || { echo "Bu betik root olarak çalıştırılmalı: sudo bash $0"; exit 1; }
exec > >(tee -a "$LOG") 2>&1         # her şey hem ekrana hem günlüğe

PROJE="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"   # betiğin bir üst klasörü: /opt/proje
KULLANICI="${SUDO_USER:-ogrenci}"     # docker grubuna eklenecek kullanıcı
export DEBIAN_FRONTEND=noninteractive
APT="apt-get -y -o DPkg::Lock::Timeout=600"   # ilk açılışta apt kilidi meşgulse 10 dk bekle

adim() { echo; echo "==> [$(date '+%F %T')] $*"; }

# -----------------------------------------------------------------------------
paketleri_kur() {
  adim "1/5 Temel paketler ve otomatik güvenlik güncellemeleri"
  $APT update
  $APT install ca-certificates curl git openssl unattended-upgrades
  # Güvenlik güncellemeleri her gün kendiliğinden kurulur
  cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
  systemctl enable --now unattended-upgrades
}

# -----------------------------------------------------------------------------
docker_kur() {
  adim "2/5 Docker Engine (resmi Docker apt deposundan)"
  if command -v docker >/dev/null; then
    echo "Docker zaten kurulu: $(docker --version)"
  else
    # Docker'ın imza anahtarı ve depo tanımı (Ubuntu'nun docker.io paketi KULLANILMAZ)
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    chmod a+r /etc/apt/keyrings/docker.asc
    . /etc/os-release
    cat > /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: ${UBUNTU_CODENAME:-$VERSION_CODENAME}
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF
    $APT update
    $APT install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  fi
  systemctl enable --now docker        # açılışta başlasın
  # sudo'suz docker komutu için kullanıcıyı docker grubuna ekle (zaten üyeyse bir şey değişmez)
  if id "$KULLANICI" >/dev/null 2>&1; then usermod -aG docker "$KULLANICI"; fi
  docker version --format 'Docker {{.Server.Version}}'
  docker compose version
}

# -----------------------------------------------------------------------------
parolalari_hazirla() {
  adim "3/5 Veritabanı parolaları (.env)"
  if [[ -f "$PROJE/.env" ]]; then
    echo ".env zaten var, parolalar değiştirilmedi."
  else
    # SQL Server parola kuralı: büyük + küçük harf + rakam + sembol, en az 8 karakter
    umask 077
    {
      echo "DB_PAROLA=Sa$(openssl rand -hex 12)#1"
      echo "UYG_PAROLA=Uyg$(openssl rand -hex 12)#1"
    } > "$PROJE/.env"
    echo ".env oluşturuldu (rastgele parolalar)."
  fi
  # Yalnızca root ve docker grubu okuyabilir (docker grubu zaten root'a denk yetkilidir);
  # böylece 'ogrenci' sudo'suz 'docker compose ps' çalıştırabilir
  chown root:docker "$PROJE/.env"
  chmod 640 "$PROJE/.env"
}

# -----------------------------------------------------------------------------
uygulama_baslat() {
  adim "4/5 Uygulama derleniyor ve başlatılıyor (ilk seferde birkaç dakika sürer)"
  cd "$PROJE"
  # zaten çalışıyorsa yalnızca değişeni yeniler; --quiet-pull: indirme ilerlemesi günlüğü doldurmasın
  docker compose up -d --build --quiet-pull
  echo -n "Uygulamanın yanıt vermesi bekleniyor"
  for i in $(seq 1 60); do
    if curl -fs http://localhost:8080/saglik >/dev/null; then echo " hazır."; break; fi
    echo -n "."; sleep 5
    if [[ $i -eq 60 ]]; then echo; echo "Uygulama 5 dakikada yanıt vermedi: docker compose logs"; exit 1; fi
  done
  docker compose ps
}

# -----------------------------------------------------------------------------
ozet_yaz() {
  adim "5/5 Özet"
  hostnamectl --static
  ip -4 -brief addr show scope global
  IP=$(hostname -I | awk '{print $1}')
  echo "Test (aynı ağdaki başka bir bilgisayardan):"
  echo "  curl http://$IP:8080/saglik"
  echo "  curl http://$IP:8080/api/rapor"
  echo "Tüm uç noktalar: bash $PROJE/scripts/test.sh $IP"
}

paketleri_kur
docker_kur
parolalari_hazirla
uygulama_baslat
ozet_yaz
echo; echo "Kurulum tamamlandı. Günlük: $LOG"
