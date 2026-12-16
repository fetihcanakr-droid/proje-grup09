# MBLP131 Dönem Projesi, Grup 09

Boş bir sanal makineye **Ubuntu Server 24.04**'ü otomatik kuran, Docker Engine'i yükleyen ve Docker içinde **SQL Server'a sorgu gönderen bir C# (.NET 10) uygulamasını** aynı ağdaki bilgisayarlara açan kurulum paketi.

```
İstemci (curl / tarayıcı) ──► http://VM_IP:8080 ──► app (C# .NET 10) ──SQL──► db (SQL Server 2022, birim: dbdata)
                                  Sanal makine: grup09-srv (Hyper-V, Harici/köprü ağ)
```

## Klasörler

| Yol | İçerik |
|---|---|
| `autoinstall/user-data`, `meta-data` | Otomatik kurulum (dil, klavye, kullanıcı, parola özeti, makine adı, SSH, paketler, ilk açılış komutları) |
| `autoinstall/seed-iso-olustur.sh` | Parolayı sorar, `mkpasswd -m sha-512` ile özetler, `cloud-localds` ile `seed.iso` üretir |
| `hyperv/kopru-ag-olustur.ps1` | Harici (köprü) sanal anahtar: sanal makine modemden IP alır |
| `hyperv/vm-olustur.ps1` | Boş sanal makine (2 işlemci, 4 GB, 25 GB): kurulum ISO'su ve seed.iso takılı |
| `scripts/kurulum.sh` | Paketler + otomatik güncelleme, Docker (resmi depo), `.env`, `docker compose up`, özet. Günlük: `/var/log/proje-kurulum.log` |
| `scripts/test.sh` | Bütün uç noktaları `curl` ile dener |
| `app/` | `Program.cs`, `OkulApp.csproj`, çok aşamalı `Dockerfile` |
| `app/wwwroot/index.html` | Görsel panel (tarayıcıda `/`): Panel, Öğrenciler, Dersler, Rapor, Sunucu sayfaları; veriler yalnızca API'den |
| `db/init.sql` | 3 ilişkili tablo (Ogrenciler 12, Dersler 10, Notlar 36 satır) + salt okunur uygulama kullanıcısı |
| `compose.yaml` | `db`, `db-init` (init.sql'i çalıştırıp çıkar), `app` (8080) |
| `scripts/masaustu-kur.sh`, `masaustu-hizlandir.sh`, `masaustu/` | **İsteğe bağlı** Ubuntu masaüstü, VS Code, kişiselleştirme ve üst çubuk eklentisi (aşağıda) |
| `prompts/P01-P12.json` | Yapay zekâ istem kayıtları (ajan yapısında) |

## Kurulum (Windows + Hyper-V)

1. `seed.iso` üret (herhangi bir Ubuntu makinede): `bash autoinstall/seed-iso-olustur.sh`
2. Yönetici PowerShell: `.\hyperv\kopru-ag-olustur.ps1` (bir kez)
3. Yönetici PowerShell: `.\hyperv\vm-olustur.ps1 -IsoYolu <ubuntu-24.04.5-live-server-amd64.iso>`
4. Konsolda `Continue with autoinstall?` sorusuna `yes` yaz. Gerisi kendiliğinden ilerler: kurulum → yeniden başlatma → ilk açılışta `git clone` + `kurulum.sh`.
5. Bitti mi? `ssh ogrenci@<VM_IP> 'sudo tail -n 20 /var/log/proje-kurulum.log'`

Elle çalıştırma (ikinci kez de güvenli): `sudo bash /opt/proje/scripts/kurulum.sh`

## Uç noktalar

| Uç nokta | Sorgu |
|---|---|
| `GET /` | Tarayıcıda görsel panel; `curl`'de `/api`'ye yönlendirir |
| `GET /api` | Uç nokta listesi (JSON) |
| `GET /saglik` | Uygulama + veritabanı bağlantısı |
| `GET /api/ogrenciler` | `SELECT` listeleme |
| `GET /api/ogrenciler?bolum=...` | `WHERE Bolum = @bolum` |
| `GET /api/ogrenciler/{id}` | `WHERE Id = @id` |
| `GET /api/ogrenciler/{id}/notlar` | `JOIN` + `WHERE` |
| `GET /api/dersler`, `/api/dersler/{id}` | Ders listesi / tek ders |
| `GET /api/rapor` | `JOIN` + `GROUP BY`: ders başına öğrenci sayısı, ortalama, geçen/kalan |

Test: `bash scripts/test.sh` (sanal makinede) ya da `bash scripts/test.sh <VM_IP>` (başka bilgisayarda).

## İsteğe bağlı: masaüstü (sunumda göstermek için)

Yönerge masaüstü istemez; G1–G7 bunlar olmadan tamamdır. Sunumda sayfaları sanal makinenin kendi ekranında göstermek için sonradan eklendi. Masaüstü + SQL Server için sanal makineye **6 GB bellek, 4 işlemci** verin.

1. `sudo bash /opt/proje/scripts/masaustu-kur.sh`: GNOME masaüstü (`ubuntu-desktop-minimal`) + Firefox; oturum açılınca panel açılır. Ardından `sudo reboot`.
2. `sudo bash /opt/proje/scripts/masaustu-hizlandir.sh`: animasyon ve dosya dizinleme kapalı, VS Code (Microsoft'un resmî deposu), masaüstü kısayolları.
3. `bash /opt/proje/scripts/masaustu/kisisellestir.sh` (sudo'suz): koyu mor tema, alt dock, koyu terminal, VS Code ayarları + eklentileri (Türkçe, C#, Docker, SQL Server) ve **Grup 09 Proje** üst çubuk eklentisi.

**Grup 09 Proje eklentisi** (`scripts/masaustu/grup09-proje@okul/`): üst çubukta `Proje ●`. Nokta yeşilse uygulama çalışıyor; menüde kayıt sayıları, sunucunun **güncel IP adresi** ve tek tıkla Okul paneli, Proje kodu (VS Code), proje klasöründe terminal, testler (`test.sh`), kurulum günlüğü.

Not: Masaüstüyle gelen NetworkManager sunucuya her açılışta yeni IP verebilir; güncel adres eklentide ve `ip -4 a` ile görülür.

## Gereksinimler ve kanıt komutları

| | Kanıt |
|---|---|
| G1 | `hostnamectl`, `cat autoinstall/user-data`, kurulum ekranı görüntüsü |
| G2 | `sudo bash /opt/proje/scripts/kurulum.sh` iki kez; `sudo tail /var/log/proje-kurulum.log` |
| G3 | `docker version`, `docker compose version`, `systemctl is-enabled docker`, `docker run hello-world` |
| G4 | `docker compose ps`, `bash scripts/test.sh` |
| G5 | `docker compose logs db-init` (12 öğrenci, 10 ders, 36 not), `curl .../api/ogrenciler` |
| G6 | İstemcide `ipconfig` + `curl http://VM_IP:8080/api/rapor`; sanal makinede `ip -4 a` |
| G7 | `sudo reboot` → `uptime`, `docker compose ps` |

## Güvenlik notları

- Parolalar `.env` dosyasındadır (kurulum.sh rastgele üretir; yalnızca root ve `docker` grubu okuyabilir, `chmod 640`; git'e girmez). `user-data` içinde yalnızca SHA-512 özeti bulunur, o da yalnızca `seed.iso`'da (git'e girmez).
- Uygulama SQL Server'a `sa` ile değil, yalnızca okuma yetkili `okul_uygulama` kullanıcısıyla bağlanır.
- Bütün SQL parametreleri `@id`, `@bolum` gibi parametrelerle verilir (SQL enjeksiyonuna kapalı).
- Not: Docker'ın yayımladığı portlar `ufw` kurallarını atlar; bu yüzden 8080'i Docker açar, ufw kullanılmaz.
