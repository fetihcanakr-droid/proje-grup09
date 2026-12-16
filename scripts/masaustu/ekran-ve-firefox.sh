#!/usr/bin/env bash
# =============================================================================
#  ekran-ve-firefox.sh - İSTEĞE BAĞLI, sudo ile çalışır.
#   1) Firefox (snap) açılmıyorsa: snap-confine'ın kaybolan yetkilerini geri verir
#      ("snap-confine is packaged without necessary permissions" hatası)
#   2) Ekranı 1920x1080 yapar (Hyper-V: çekirdek parametresi + GNOME ekran ayarı)
#  Kullanım:  sudo bash /opt/proje/scripts/masaustu/ekran-ve-firefox.sh [GENISLIKxYUKSEKLIK]
#  Ardından:  sudo reboot
# =============================================================================
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "sudo ile çalıştırın"; exit 1; }
COZ=${1:-1920x1080}
[[ $COZ =~ ^[0-9]{3,4}x[0-9]{3,4}$ ]] || { echo "Çözünürlük biçimi: 1920x1080"; exit 1; }
G=${COZ%x*}; Y=${COZ#*x}
GUNLUK=/var/log/proje-masaustu.log
exec > >(tee -a "$GUNLUK") 2>&1
echo "== $(date '+%F %T') ekran-ve-firefox.sh ($COZ)"

echo "==> 1/3 Firefox: snap-confine yetkileri"
SC=/usr/lib/snapd/snap-confine
if [[ -x $SC ]] && ! getcap "$SC" | grep -q cap_sys_admin; then
  setcap cap_chown,cap_dac_override,cap_dac_read_search,cap_fowner,cap_setgid,cap_setuid,cap_sys_chroot,cap_sys_ptrace,cap_sys_admin,cap_sys_resource=p "$SC"
  systemctl restart snapd.service || true
  echo "  yetkiler geri verildi: $(getcap $SC | cut -c1-60)..."
else
  echo "  sorun yok"
fi

echo "==> 2/3 Çekirdek: Hyper-V ekranı $COZ"
PARAM="video=hyperv_fb:$COZ video=Virtual-1:$COZ"
D=/etc/default/grub.d/90-grup09-ekran.cfg
echo "GRUB_CMDLINE_LINUX_DEFAULT=\"\$GRUB_CMDLINE_LINUX_DEFAULT $PARAM\"" > "$D"
update-grub 2>/dev/null | tail -1

echo "==> 3/3 GNOME: oturum ve giriş ekranı $COZ"
XML="<monitors version=\"2\">
  <configuration>
    <layoutmode>physical</layoutmode>
    <logicalmonitor>
      <x>0</x><y>0</y><scale>1</scale><primary>yes</primary>
      <monitor>
        <monitorspec><connector>Virtual-1</connector><vendor>unknown</vendor><product>unknown</product><serial>unknown</serial></monitorspec>
        <mode><width>$G</width><height>$Y</height><rate>60.000</rate></mode>
      </monitor>
    </logicalmonitor>
  </configuration>
</monitors>"
for EV in /home/ogrenci /var/lib/gdm3; do
  [[ -d $EV ]] || continue
  SAHIP=$(stat -c %U "$EV")
  install -d -o "$SAHIP" -g "$SAHIP" "$EV/.config"
  printf '%s\n' "$XML" > "$EV/.config/monitors.xml"
  chown "$SAHIP:$SAHIP" "$EV/.config/monitors.xml"
done
echo "Bitti. Uygulamak için: sudo reboot"
