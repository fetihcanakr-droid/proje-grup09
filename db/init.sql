-- =============================================================================
--  init.sql: veritabanı, tablolar, örnek veri ve uygulama kullanıcısı
--  compose.yaml'daki 'db-init' kapsayıcısı her açılışta sqlcmd ile çalıştırır.
--  Her adım "yoksa oluştur" biçimindedir: ikinci kez çalışınca hiçbir şeyi
--  bozmaz, var olan veriyi silmez (PostgreSQL'deki initdb.d'nin SQL Server karşılığı).
--
--  $(UYG_PAROLA): sqlcmd değişkeni, .env dosyasındaki parola (koda gömülmez).
-- =============================================================================
SET NOCOUNT ON;
GO

IF DB_ID('OkulDb') IS NULL
    CREATE DATABASE OkulDb;
GO

USE OkulDb;
GO

-- ---------------------------------------------------------------------------
-- Tablolar: Ogrenciler 1—n Notlar n—1 Dersler  (yabancı anahtarlarla ilişkili)
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.Ogrenciler') IS NULL
CREATE TABLE dbo.Ogrenciler (
    Id      INT IDENTITY(1,1) PRIMARY KEY,
    OkulNo  VARCHAR(12)   NOT NULL UNIQUE,
    Ad      NVARCHAR(50)  NOT NULL,
    Soyad   NVARCHAR(50)  NOT NULL,
    Bolum   NVARCHAR(80)  NOT NULL,
    Sinif   TINYINT       NOT NULL CHECK (Sinif BETWEEN 1 AND 2)
);

IF OBJECT_ID('dbo.Dersler') IS NULL
CREATE TABLE dbo.Dersler (
    Id       INT IDENTITY(1,1) PRIMARY KEY,
    Kod      VARCHAR(10)   NOT NULL UNIQUE,
    Ad       NVARCHAR(80)  NOT NULL,
    Kredi    TINYINT       NOT NULL,
    Ogretmen NVARCHAR(80)  NOT NULL
);

IF OBJECT_ID('dbo.Notlar') IS NULL
CREATE TABLE dbo.Notlar (
    Id        INT IDENTITY(1,1) PRIMARY KEY,
    OgrenciId INT NOT NULL REFERENCES dbo.Ogrenciler(Id),
    DersId    INT NOT NULL REFERENCES dbo.Dersler(Id),
    Vize      TINYINT NOT NULL CHECK (Vize  <= 100),
    Final     TINYINT NOT NULL CHECK (Final <= 100),
    CONSTRAINT UQ_Notlar UNIQUE (OgrenciId, DersId)   -- bir öğrenci bir dersten bir not alır
);
GO

-- ---------------------------------------------------------------------------
-- Örnek veri: yalnızca tablolar boşsa eklenir (ikinci çalıştırmada çoğalmaz)
-- Kişiler hayalidir.
-- ---------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.Ogrenciler)
INSERT INTO dbo.Ogrenciler (OkulNo, Ad, Soyad, Bolum, Sinif) VALUES
 ('DEMO001', N'Ayşe',   N'Yılmaz',  N'Bilgisayar Programcılığı', 1),
 ('DEMO002', N'Mehmet', N'Kaya',    N'Bilgisayar Programcılığı', 1),
 ('DEMO003', N'Zeynep', N'Demir',   N'Bilgisayar Programcılığı', 2),
 ('DEMO004', N'Emre',   N'Çelik',   N'Bilgisayar Programcılığı', 2),
 ('DEMO005', N'Elif',   N'Şahin',   N'Elektronik Haberleşme Teknolojisi', 1),
 ('DEMO006', N'Burak',  N'Öztürk',  N'Elektronik Haberleşme Teknolojisi', 1),
 ('DEMO007', N'Selin',  N'Aydın',   N'Elektronik Haberleşme Teknolojisi', 2),
 ('DEMO008', N'Can',    N'Arslan',  N'Elektronik Haberleşme Teknolojisi', 2),
 ('DEMO009', N'Deniz',  N'Doğan',   N'Web Tasarımı ve Kodlama', 1),
 ('DEMO010', N'Ece',    N'Kılıç',   N'Web Tasarımı ve Kodlama', 1),
 ('DEMO011', N'Mert',   N'Aslan',   N'Web Tasarımı ve Kodlama', 2),
 ('DEMO012', N'İrem',   N'Koç',     N'Web Tasarımı ve Kodlama', 2);

IF NOT EXISTS (SELECT 1 FROM dbo.Dersler)
INSERT INTO dbo.Dersler (Kod, Ad, Kredi, Ogretmen) VALUES
 ('MBLP131', N'İşletim Sistemleri Temelleri', 3, N'Dr. Öğr. Üyesi A. Öğretmen'),
 ('BP101',   N'Algoritma ve Programlama',     4, N'Öğr. Gör. B. Öğretmen'),
 ('BP102',   N'Veritabanı Yönetimi',          3, N'Öğr. Gör. C. Öğretmen'),
 ('BP103',   N'Nesne Tabanlı Programlama',    4, N'Öğr. Gör. B. Öğretmen'),
 ('BP104',   N'Ağ Temelleri',                 3, N'Öğr. Gör. D. Öğretmen'),
 ('EH101',   N'Elektrik Devre Temelleri',     4, N'Öğr. Gör. E. Öğretmen'),
 ('EH102',   N'Sayısal Elektronik',           3, N'Öğr. Gör. E. Öğretmen'),
 ('WT101',   N'Web Tasarımın Temelleri',      3, N'Öğr. Gör. F. Öğretmen'),
 ('WT102',   N'İstemci Taraflı Programlama',  3, N'Öğr. Gör. F. Öğretmen'),
 ('GN101',   N'Teknik İngilizce',             2, N'Öğr. Gör. G. Öğretmen');

-- Her öğrenci üç dersten not almıştır (OgrenciId, DersId, Vize, Final)
IF NOT EXISTS (SELECT 1 FROM dbo.Notlar)
INSERT INTO dbo.Notlar (OgrenciId, DersId, Vize, Final) VALUES
 (1, 1, 65, 70), (1, 2, 80, 85), (1, 3, 55, 60),
 (2, 1, 68, 51), (2, 2, 45, 40), (2, 4, 72, 78),
 (3, 1, 50, 58), (3, 3, 90, 88), (3, 5, 62, 55),
 (4, 1, 80, 78), (4, 4, 35, 42), (4, 5, 70, 74),
 (5, 1, 59, 66), (5, 6, 77, 81), (5, 7, 48, 52),
 (6, 1, 55, 61), (6, 6, 30, 38), (6, 10, 85, 90),
 (7, 1, 96, 79), (7, 7, 88, 92), (7, 10, 70, 65),
 (8, 1, 75, 84), (8, 6, 60, 57), (8, 7, 42, 35),
 (9, 1, 65, 76), (9, 8, 92, 95), (9, 9, 78, 70),
 (10, 1, 83, 81), (10, 8, 66, 72), (10, 10, 54, 49),
 (11, 1, 81, 66), (11, 9, 40, 45), (11, 8, 73, 80),
 (12, 1, 47, 55), (12, 9, 88, 84), (12, 3, 69, 71);
GO

-- ---------------------------------------------------------------------------
-- Uygulama kullanıcısı: yalnızca OKUMA yetkisi (en az yetki ilkesi).
-- Uygulama 'sa' ile değil bu kullanıcıyla bağlanır.
-- ---------------------------------------------------------------------------
USE master;
IF SUSER_ID('okul_uygulama') IS NULL
    CREATE LOGIN okul_uygulama WITH PASSWORD = '$(UYG_PAROLA)', CHECK_POLICY = ON;
ELSE
    ALTER LOGIN okul_uygulama WITH PASSWORD = '$(UYG_PAROLA)';   -- .env değiştiyse eşitle
GO

USE OkulDb;
IF USER_ID('okul_uygulama') IS NULL
    CREATE USER okul_uygulama FOR LOGIN okul_uygulama;
ALTER ROLE db_datareader ADD MEMBER okul_uygulama;
GO

DECLARE @ogrenci INT, @ders INT, @not INT;
SELECT @ogrenci = COUNT(*) FROM dbo.Ogrenciler;
SELECT @ders    = COUNT(*) FROM dbo.Dersler;
SELECT @not     = COUNT(*) FROM dbo.Notlar;
PRINT CONCAT(N'init.sql tamam: ', @ogrenci, N' öğrenci, ', @ders, N' ders, ', @not, N' not.');
GO
