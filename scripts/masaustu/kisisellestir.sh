#!/usr/bin/env bash
# =============================================================================
#  kisisellestir.sh - İSTEĞE BAĞLI, sudo GEREKTİRMEZ. 'ogrenci' kullanıcısının
#  GNOME masaüstünü önceki sanal makinedeki (ubuntu-proje) gibi ayarlar:
#  mor-koyu Yaru tema, kuzey ışıkları duvar kağıdı, altta sabit dock, koyu terminal,
#  VS Code ayarları ve eklentileri, "Grup 09 Proje" üst çubuk eklentisi.
#
#  Kullanım (oturum açıkken ya da kapalıyken):
#     bash /opt/proje/scripts/masaustu/kisisellestir.sh
#  Bazı ayarlar (üst çubuk eklentisi) bir sonraki oturum açılışında görünür.
# =============================================================================
set -uo pipefail
BURASI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# Oturum kapalıyken çalıştırılırsa ayarları yazmak için geçici bir D-Bus oturumu aç
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  if [[ -S /run/user/$(id -u)/bus ]]; then export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
  else exec dbus-run-session -- bash "$0" "$@"; fi
fi
g() { gsettings set "$@" 2>/dev/null || echo "  !! ayarlanamadı: $*"; }

echo "==> 1/5 Görünüş: koyu tema, mor vurgu, duvar kağıdı"
g org.gnome.desktop.interface color-scheme 'prefer-dark'
g org.gnome.desktop.interface gtk-theme 'Yaru-purple-dark'
g org.gnome.desktop.interface icon-theme 'Yaru-purple-dark'
g org.gnome.desktop.interface clock-show-date true
g org.gnome.desktop.interface clock-show-weekday true
g org.gnome.desktop.interface show-battery-percentage false
DK="$HOME/.local/share/backgrounds/Northan_lights_by_mizuno.webp"
if [[ -f "$DK" ]]; then
  for a in picture-uri picture-uri-dark; do g org.gnome.desktop.background $a "file://$DK"; done
  g org.gnome.desktop.screensaver picture-uri "file://$DK"
else
  g org.gnome.desktop.background picture-uri-dark 'file:///usr/share/backgrounds/Numbat_wallpaper_dimmed_3480x2160.png'
fi
g org.gnome.desktop.background picture-options 'zoom'
g org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,maximize,close'
g org.gnome.mutter center-new-windows true

echo "==> 2/5 Hız: animasyon yok, dosya dizinleme yok, ekran kararmaz"
g org.gnome.desktop.interface enable-animations false
g org.gnome.desktop.interface enable-hot-corners false
g org.gnome.desktop.search-providers disable-external true
g org.gnome.desktop.session idle-delay 'uint32 0'
g org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type 'nothing'
for k in "index-recursive-directories []" "index-single-directories []" "enable-monitors false" "crawling-interval -2"; do
  g org.freedesktop.Tracker3.Miner.Files $k
done
mkdir -p ~/.config/autostart
for a in org.gnome.Evolution-alarm-notify update-notifier org.gnome.SettingsDaemon.Wacom org.gnome.Software; do
  [[ -f /etc/xdg/autostart/$a.desktop ]] && printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n' "$a" > ~/.config/autostart/$a.desktop
done

echo "==> 3/5 Dock ve masaüstü"
D=org.gnome.shell.extensions.dash-to-dock
g $D dock-position 'BOTTOM'
g $D extend-height false
g $D dash-max-icon-size 44
g $D dock-fixed true
g $D transparency-mode 'FIXED'
g $D background-opacity 0.85
g $D show-trash false
g $D show-mounts false
g $D click-action 'minimize-or-previews'
g org.gnome.shell.extensions.ding show-home false
# Uygulama menüsünde ve dock'ta proje kısayolları
U=~/.local/share/applications; mkdir -p "$U"
cat > "$U/okul-kayit.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Okul Paneli
Comment=Grup 09 okul uygulamasını Firefox'ta açar
Exec=firefox --new-window http://localhost:8080/
Icon=x-office-address-book
Terminal=false
Categories=Education;Office;
EOF
cat > "$U/proje-vscode.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Proje (VS Code)
Comment=Grup 09 projesinin kaynak kodunu VS Code'da açar
Exec=code /opt/proje
Icon=vscode
Terminal=false
Categories=Development;
EOF
FAV="['com.microsoft.VSCode.desktop','firefox_firefox.desktop', 'org.gnome.Nautilus.desktop', 'org.gnome.Terminal.desktop', 'okul-kayit.desktop', 'proje-vscode.desktop']"
g org.gnome.shell favorite-apps "$FAV"

echo "==> 4/5 Terminal ve VS Code"
T="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:b1dcc9dd-5262-4d8d-a863-c897e6d979b9/"
g "$T" use-theme-colors false
g "$T" background-color '#1e1e2e'
g "$T" foreground-color '#cdd6f4'
g "$T" use-system-font false
g "$T" font 'Ubuntu Mono 13'
g "$T" default-size-columns 110
g "$T" default-size-rows 30
mkdir -p ~/.config/Code/User ~/.vscode
cat > ~/.config/Code/User/settings.json <<'EOF'
{
  "workbench.colorTheme": "Default Dark Modern",
  "editor.fontSize": 15,
  "editor.smoothScrolling": false,
  "workbench.list.smoothScrolling": false,
  "editor.cursorSmoothCaretAnimation": "off",
  "telemetry.telemetryLevel": "off",
  "workbench.startupEditor": "none",
  "security.workspace.trust.untrustedFiles": "open"
}
EOF
# Ekran kartı yok: VS Code'un GPU hızlandırması titreme yapar, kapat; arayüz Türkçe
cat > ~/.vscode/argv.json <<'EOF'
{
  "disable-hardware-acceleration": true,
  "enable-crash-reporter": false,
  "locale": "tr"
}
EOF
if command -v code >/dev/null; then
  # C# eklentisi KURULMAZ: makinede .NET SDK yok (uygulama Docker içinde derlenir), eklenti
  # "NET SDK bulunamıyor" hatası verir. C# renklendirmesi VS Code'un kendisinde vardır.
  code --uninstall-extension ms-dotnettools.csharp >/dev/null 2>&1 || true
  # mssql eklentisi ilk açılışta kendi SQL Tools Service'ini (taşınabilir sürüm) indirir; ek eklenti gerekmez
  for e in ms-ceintl.vscode-language-pack-tr ms-azuretools.vscode-docker ms-mssql.mssql; do
    code --install-extension "$e" --force >/dev/null 2>&1 && echo "  VS Code eklentisi: $e" || echo "  !! kurulamadı: $e"
  done
fi

echo "==> 5/5 'Grup 09 Proje' üst çubuk eklentisi"
UUID=grup09-proje@okul
mkdir -p ~/.local/share/gnome-shell/extensions/$UUID
cp "$BURASI/$UUID/"* ~/.local/share/gnome-shell/extensions/$UUID/
g org.gnome.shell disable-user-extensions false
ACIK=$(gsettings get org.gnome.shell enabled-extensions 2>/dev/null)
if [[ "$ACIK" != *"$UUID"* ]]; then
  if [[ "$ACIK" == "@as []" || -z "$ACIK" ]]; then YENI="['$UUID']"; else YENI="${ACIK%]}, '$UUID']"; fi
  g org.gnome.shell enabled-extensions "$YENI"
fi
gnome-extensions enable $UUID 2>/dev/null || true

echo
echo "Bitti. Üst çubuktaki 'Proje' menüsü bir sonraki oturum açılışında görünür."
