# Çok aşamalı (multi-stage) Dockerfile
# 1. aşama: .NET 10 SDK imajında derle  (~800 MB, yalnızca derleme için)
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS derleme
WORKDIR /src
# Önce yalnızca proje dosyası: paketler değişmedikçe restore katmanı önbellekten gelir
COPY OkulApp.csproj ./
RUN dotnet restore
COPY . .
RUN dotnet publish -c Release -o /cikti --no-restore

# 2. aşama: yalnızca çalışma zamanı (aspnet:10.0, SDK yok → küçük imaj)
FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /uygulama
COPY --from=derleme /cikti .
# root olmayan kullanıcıyla çalış (imajda hazır gelen 'app' kullanıcısı)
USER $APP_UID
# Uygulama kapsayıcı içinde 8080'i tüm arayüzlerde dinler
EXPOSE 8080
ENTRYPOINT ["dotnet", "OkulApp.dll"]
