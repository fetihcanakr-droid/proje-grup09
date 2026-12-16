// Grup 09 Proje: üst çubuğa bir menü ekler. Uygulamanın çalışıp çalışmadığını
// (yeşil / kırmızı nokta) ve sunucunun ağ adresini gösterir; paneli, kodu,
// terminali ve testleri tek tıkla açar.
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const PROJE = '/opt/proje';
const ADRES = 'http://localhost:8080';

function calistir(komut) {
    try {
        GLib.spawn_async(null, ['bash', '-c', komut], null, GLib.SpawnFlags.SEARCH_PATH, null);
    } catch (e) {
        Main.notify('Grup 09 Proje', 'Açılamadı: ' + e.message);
    }
}

function ciktiAl(argv) {
    return new Promise(coz => {
        try {
            const p = Gio.Subprocess.new(argv, Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE);
            p.communicate_utf8_async(null, null, (s, sonuc) => {
                try {
                    const [, cikti] = s.communicate_utf8_finish(sonuc);
                    coz({ok: s.get_successful(), cikti: (cikti || '').trim()});
                } catch (e) { coz({ok: false, cikti: ''}); }
            });
        } catch (e) { coz({ok: false, cikti: ''}); }
    });
}

const Gosterge = GObject.registerClass(
class Gosterge extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Grup 09 Proje');
        const kutu = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        kutu.add_child(new St.Icon({icon_name: 'applications-science-symbolic', style_class: 'system-status-icon'}));
        kutu.add_child(new St.Label({text: 'Proje', y_align: Clutter.ActorAlign.CENTER}));
        this._nokta = new St.Label({text: ' ●', y_align: Clutter.ActorAlign.CENTER, style: 'color: #f0c060;'});
        kutu.add_child(this._nokta);
        this.add_child(kutu);

        this._durum = new PopupMenu.PopupMenuItem('Denetleniyor…', {reactive: false});
        this._adres = new PopupMenu.PopupMenuItem('Ağ adresi: –', {reactive: false});
        this.menu.addMenuItem(this._durum);
        this.menu.addMenuItem(this._adres);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._ekle('Okul paneli (Firefox)', 'web-browser-symbolic', `firefox --new-window ${ADRES}/`);
        this._ekle('Proje kodu (VS Code)', 'text-editor-symbolic', `code ${PROJE}`);
        this._ekle('Proje klasöründe terminal', 'utilities-terminal-symbolic', `gnome-terminal --working-directory=${PROJE}`);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this._ekle('Testleri çalıştır (test.sh)', 'emblem-ok-symbolic',
            `gnome-terminal --title="Grup 09 testler" -- bash -c 'cd ${PROJE}; echo "$ docker compose ps"; docker compose ps; echo; bash scripts/test.sh; echo; read -rp "Kapatmak için Enter..."'`);
        this._ekle('Kurulum günlüğü', 'document-open-recent-symbolic',
            `gnome-terminal --title="Kurulum günlüğü" -- bash -c 'less +G /var/log/proje-kurulum.log'`);
        this._ekle('Proje klasörü', 'folder-symbolic', `nautilus ${PROJE}`);

        this.menu.connect('open-state-changed', (m, acik) => { if (acik) this._denetle(); });
        this._denetle();
        this._zaman = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 20, () => { this._denetle(); return GLib.SOURCE_CONTINUE; });
    }

    _ekle(baslik, ikon, komut) {
        const oge = new PopupMenu.PopupImageMenuItem(baslik, ikon);
        oge.connect('activate', () => calistir(komut));
        this.menu.addMenuItem(oge);
    }

    async _denetle() {
        const s = await ciktiAl(['curl', '-fs', '-m', '3', `${ADRES}/saglik`]);
        let yazi = 'Uygulama yanıt vermiyor', renk = '#ff7a6e';
        if (s.ok) {
            try {
                const j = JSON.parse(s.cikti);
                const k = j.kayit_sayilari || {};
                yazi = j.veritabani === 'bağlı'
                    ? `Çalışıyor · ${k.ogrenci} öğrenci, ${k.ders} ders, ${k.notlar} not`
                    : 'Uygulama açık, veritabanı bağlı değil';
                renk = j.veritabani === 'bağlı' ? '#46c86a' : '#f0c060';
            } catch (e) { yazi = 'Çalışıyor'; renk = '#46c86a'; }
        }
        if (!this._nokta) return;   // menü kapatılmışsa
        this._nokta.style = `color: ${renk};`;
        this._durum.label.text = yazi;
        const ip = await ciktiAl(['hostname', '-I']);
        const ilk = (ip.cikti.split(/\s+/).find(a => /^\d+\.\d+\.\d+\.\d+$/.test(a) && !a.startsWith('172.')) || '–');
        if (this._adres) this._adres.label.text = `Ağ adresi: http://${ilk}:8080`;
    }

    destroy() {
        if (this._zaman) { GLib.source_remove(this._zaman); this._zaman = null; }
        this._nokta = null; this._adres = null;
        super.destroy();
    }
});

export default class Grup09ProjeEklentisi extends Extension {
    enable() {
        this._gosterge = new Gosterge();
        Main.panel.addToStatusArea(this.uuid, this._gosterge, 0, 'right');
    }
    disable() {
        this._gosterge?.destroy();
        this._gosterge = null;
    }
}
