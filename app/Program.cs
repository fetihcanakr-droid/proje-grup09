// =============================================================================
//  Okul uygulaması: ASP.NET Core minimal API + SQL Server
//  Konu: öğrenci – ders – not (üç ilişkili tablo, db/init.sql oluşturur)
//
//  Uç noktalar
//    GET /                         Tarayıcıda görsel panel (wwwroot/index.html), curl'de /api'ye yönlendirir
//    GET /api                      Uç nokta listesi
//    GET /saglik                   Uygulama ve veritabanı bağlantısının durumu
//    GET /api/ogrenciler           Öğrenci listesi                  (SELECT)
//    GET /api/ogrenciler?bolum=..  Bölüme göre filtre              (WHERE Bolum = @bolum)
//    GET /api/ogrenciler/{id}      Tek öğrenci                     (WHERE Id = @id)
//    GET /api/ogrenciler/{id}/notlar  Öğrencinin notları           (JOIN + WHERE)
//    GET /api/dersler              Ders listesi                    (SELECT)
//    GET /api/dersler/{id}         Tek ders                        (WHERE Id = @id)
//    GET /api/rapor                Ders bazında özet               (JOIN + GROUP BY)
//
//  Kurallar (yönerge G4):
//    - Bağlantı dizesi koda gömülmez; ConnectionStrings__Ana ortam değişkeninden okunur.
//    - Kullanıcıdan gelen her değer SQL'e parametre (@id, @bolum) olarak verilir,
//      dize birleştirme yapılmaz (SQL enjeksiyonuna kapalı).
//    - Uygulama kapsayıcı içinde 8080 portunu tüm arayüzlerde dinler
//      (resmi aspnet:10.0 imajının varsayılanı: ASPNETCORE_HTTP_PORTS=8080).
// =============================================================================
using System.Text.Encodings.Web;
using System.Text.Unicode;
using Microsoft.Data.SqlClient;

var builder = WebApplication.CreateBuilder(args);

// Türkçe karakterler curl çıktısında ü gibi değil, okunur biçimde görünsün
builder.Services.ConfigureHttpJsonOptions(o =>
{
    o.SerializerOptions.Encoder = JavaScriptEncoder.Create(UnicodeRanges.All);
    o.SerializerOptions.WriteIndented = true;
});

var app = builder.Build();

// Bağlantı dizesi ortam değişkeninden: ConnectionStrings__Ana  (compose.yaml verir)
string baglantiDizesi = builder.Configuration.GetConnectionString("Ana")
    ?? throw new InvalidOperationException("ConnectionStrings__Ana ortam değişkeni tanımlı değil.");

// -----------------------------------------------------------------------------
// Yardımcı: bir SQL sorgusunu parametreleriyle çalıştırır, satırları
// {sütun adı: değer} sözlükleri olarak döndürür.
// -----------------------------------------------------------------------------
async Task<List<Dictionary<string, object?>>> Sorgula(string sql, params SqlParameter[] parametreler)
{
    await using var baglanti = new SqlConnection(baglantiDizesi);
    await baglanti.OpenAsync();
    await using var komut = new SqlCommand(sql, baglanti);
    komut.Parameters.AddRange(parametreler);

    var satirlar = new List<Dictionary<string, object?>>();
    await using var okuyucu = await komut.ExecuteReaderAsync();
    while (await okuyucu.ReadAsync())
    {
        var satir = new Dictionary<string, object?>();
        for (int i = 0; i < okuyucu.FieldCount; i++)
            satir[okuyucu.GetName(i)] = okuyucu.IsDBNull(i) ? null : okuyucu.GetValue(i);
        satirlar.Add(satir);
    }
    return satirlar;
}

// -----------------------------------------------------------------------------
// Uç noktalar
// -----------------------------------------------------------------------------
// Ana sayfa: tarayıcı (Accept: text/html) görsel paneli alır (wwwroot/index.html);
// curl gibi istemciler aynı adreste uç nokta listesini JSON olarak alır.
string panelYolu = Path.Combine(app.Environment.ContentRootPath, "wwwroot", "index.html");
app.MapGet("/", (HttpRequest istek) =>
    istek.Headers.Accept.ToString().Contains("text/html") && File.Exists(panelYolu)
        ? Results.File(panelYolu, "text/html; charset=utf-8")
        : Results.Redirect("/api"));

app.MapGet("/api", () => Results.Ok(new
{
    uygulama = "Okul uygulaması (C# .NET 10 + SQL Server)",
    sunucu = Environment.MachineName,
    uc_noktalar = new[]
    {
        "GET /saglik",
        "GET /api/ogrenciler",
        "GET /api/ogrenciler?bolum=Bilgisayar Programcılığı",
        "GET /api/ogrenciler/{id}",
        "GET /api/ogrenciler/{id}/notlar",
        "GET /api/dersler",
        "GET /api/dersler/{id}",
        "GET /api/rapor"
    }
}));

// Sağlık: uygulama ayakta mı, veritabanına bağlanabiliyor mu?
app.MapGet("/saglik", async () =>
{
    try
    {
        var sonuc = await Sorgula(
            "SELECT (SELECT COUNT(*) FROM Ogrenciler) AS ogrenci, " +
            "(SELECT COUNT(*) FROM Dersler) AS ders, " +
            "(SELECT COUNT(*) FROM Notlar) AS notlar");
        return Results.Ok(new
        {
            durum = "çalışıyor",
            veritabani = "bağlı",
            kayit_sayilari = sonuc[0],
            zaman = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss")
        });
    }
    catch (Exception ex)
    {
        // 503: uygulama çalışıyor ama veritabanına ulaşamıyor
        return Results.Json(new { durum = "çalışıyor", veritabani = "bağlı değil", hata = ex.Message },
                            statusCode: StatusCodes.Status503ServiceUnavailable);
    }
});

// 1. sorgu – listeleme (SELECT); ?bolum= verilirse 2. sorgu – parametreli filtre (WHERE)
app.MapGet("/api/ogrenciler", async (string? bolum) =>
{
    if (string.IsNullOrWhiteSpace(bolum))
        return Results.Ok(await Sorgula(
            "SELECT Id, OkulNo, Ad, Soyad, Bolum, Sinif FROM Ogrenciler ORDER BY Id"));

    return Results.Ok(await Sorgula(
        "SELECT Id, OkulNo, Ad, Soyad, Bolum, Sinif FROM Ogrenciler WHERE Bolum = @bolum ORDER BY Id",
        new SqlParameter("@bolum", bolum)));
});

// 2. sorgu – tek kayıt, parametreli (WHERE Id = @id)
app.MapGet("/api/ogrenciler/{id:int}", async (int id) =>
{
    var satirlar = await Sorgula(
        "SELECT Id, OkulNo, Ad, Soyad, Bolum, Sinif FROM Ogrenciler WHERE Id = @id",
        new SqlParameter("@id", id));
    return satirlar.Count == 0
        ? Results.NotFound(new { hata = $"{id} numaralı öğrenci yok" })
        : Results.Ok(satirlar[0]);
});

// Öğrencinin notları: üç tabloyu birleştirir (JOIN) ve öğrenciye göre süzer (WHERE)
app.MapGet("/api/ogrenciler/{id:int}/notlar", async (int id) =>
    Results.Ok(await Sorgula(
        """
        SELECT d.Kod, d.Ad AS Ders, n.Vize, n.Final,
               CAST(n.Vize * 0.4 + n.Final * 0.6 AS DECIMAL(5,2)) AS Ortalama
        FROM Notlar n
        JOIN Dersler d ON d.Id = n.DersId
        WHERE n.OgrenciId = @id
        ORDER BY d.Kod
        """,
        new SqlParameter("@id", id))));

app.MapGet("/api/dersler", async () =>
    Results.Ok(await Sorgula("SELECT Id, Kod, Ad, Kredi, Ogretmen FROM Dersler ORDER BY Id")));

app.MapGet("/api/dersler/{id:int}", async (int id) =>
{
    var satirlar = await Sorgula(
        "SELECT Id, Kod, Ad, Kredi, Ogretmen FROM Dersler WHERE Id = @id",
        new SqlParameter("@id", id));
    return satirlar.Count == 0
        ? Results.NotFound(new { hata = $"{id} numaralı ders yok" })
        : Results.Ok(satirlar[0]);
});

// 3. sorgu – birleştirme + özet (JOIN + GROUP BY): her ders için öğrenci sayısı,
// not ortalaması, geçen ve kalan sayısı (ortalama 50 ve üstü geçer)
app.MapGet("/api/rapor", async () =>
    Results.Ok(await Sorgula(
        """
        SELECT d.Kod, d.Ad AS Ders, d.Ogretmen,
               COUNT(n.Id) AS OgrenciSayisi,
               CAST(AVG(n.Vize * 0.4 + n.Final * 0.6) AS DECIMAL(5,2)) AS Ortalama,
               SUM(CASE WHEN n.Vize * 0.4 + n.Final * 0.6 >= 50 THEN 1 ELSE 0 END) AS Gecen,
               SUM(CASE WHEN n.Vize * 0.4 + n.Final * 0.6 <  50 THEN 1 ELSE 0 END) AS Kalan
        FROM Dersler d
        LEFT JOIN Notlar n ON n.DersId = d.Id
        GROUP BY d.Kod, d.Ad, d.Ogretmen
        ORDER BY Ortalama DESC
        """)));

app.Run();
