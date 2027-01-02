# github-pulse

GitHub profil istatistiklerini (takipçi, public repo, yıldız, fork) her gün kaydeden ve günde bir commit atan küçük bir proje. Yanında, bazı GitHub profil başarımlarını almak için yerelde çalıştırılan komutlar da var.

## Günlük durum

Son 7 günün kayıtları. Geçmişin tamamı [data/stats.csv](data/stats.csv) dosyasında.

<!-- PULSE:START -->
| Tarih | Takipçi | Public repo | Yıldız | Fork |
| --- | ---: | ---: | ---: | ---: |
| 2027-01-02 | 80 | 11 | 37 | 1 |
| 2027-01-01 | 80 | 11 | 37 | 1 |
| 2026-12-31 | 79 | 11 | 37 | 1 |
| 2026-12-30 | 79 | 11 | 37 | 1 |
<!-- PULSE:END -->

## Nasıl çalışır?

- [GitHub Actions iş akışı](.github/workflows/daily.yml) her gün 06:17 UTC'de çalışır. 18:43 UTC'deki ikinci çalıştırma yedektir; o gün zaten kayıt varsa commit atmaz, PR da açmaz.
- [scripts/daily.sh](scripts/daily.sh) verileri GitHub API'den çeker, `data/stats.csv` dosyasına bir satır ekler ve yukarıdaki tabloyu yeniler.
- [scripts/publish.sh](scripts/publish.sh) kaydı GitHub'a gönderir: varsayılan olarak doğrudan ana dala commit atar, [`PULSE_TOKEN`](#günlük-kaydı-pr-ile-göndermek-isteğe-bağlı) tanımlıysa PR açıp merge eder.
- Yıldız ve fork sayıları, sahibi olduğun public repoların toplamıdır.
- Commit, hesabının `noreply` adresiyle atılır; böylece katkı grafiğinde sayılır.

## Kurulum

1. Bu projeyi kendi hesabında `github-pulse` adında **public** bir repoya push et. Fork'lardaki commit'ler katkı grafiğinde sayılmadığı için fork yerine yeni repo kullan.
2. Repoda **Settings → Actions → General → Workflow permissions** bölümünden **Read and write permissions** seçeneğini işaretleyip kaydet.
3. **Actions → Günlük istatistik → Run workflow** ile ilk çalıştırmayı elle başlat. Sonrası otomatik.
4. İsteğe bağlı: Saat dilimi varsayılan olarak `Europe/Istanbul`. Değiştirmek için **Settings → Secrets and variables → Actions → Variables** altında `PULSE_TZ` değişkenini ekle (örneğin `Europe/Berlin`).

### Günlük kaydı PR ile göndermek (isteğe bağlı)

`PULSE_TOKEN` tanımlarsan günlük kayıt `pulse/<tarih>` dalında commit'lenir, kendi hesabından PR açılır, review olmadan merge edilir ve dal silinir.

1. [Fine-grained token oluştur](https://github.com/settings/personal-access-tokens/new): **Repository access** için yalnızca bu repoyu seç, **Contents** ve **Pull requests** izinlerini **Read and write** yap.
2. Token'ı **Settings → Secrets and variables → Actions → Secrets** altında `PULSE_TOKEN` adıyla ekle. Token'ı hiçbir dosyaya yazma.

**Token'ın süresi dolunca** günlük kayıt durmaz: iş akışı uyarı verir ve kaydı doğrudan ana dala commit'ler, yalnızca PR açılmaz. PR'lara dönmek için yeni bir token oluşturup `PULSE_TOKEN` secret'ını güncelle. Token geçersizse veya izinleri eksikse de aynısı olur.

### Yerelde çalıştırma

`bash`, `curl` ve `jq` gerekir:

```bash
GH_USER=kullanici-adin bash scripts/daily.sh
```

`GITHUB_TOKEN` tanımlıysa istekler onunla yapılır; tanımlı değilse GitHub'ın saatlik anonim istek sınırı geçerlidir.

## Başarımlar

Komutlar `git` ve [GitHub CLI](https://cli.github.com/) ister. Önce `gh auth login` ile oturum aç, sonra repo klasöründe çalıştır:

```bash
bash scripts/achievements.sh quickdraw
bash scripts/achievements.sh yolo
bash scripts/achievements.sh pull-shark 2
bash scripts/achievements.sh pair "Ad Soyad <eposta@example.com>"
bash scripts/achievements.sh all    # quickdraw + yolo + pull-shark 1
```

| Başarım | Koşul | Seviye eşikleri (temel / bronz / gümüş / altın) | Komut |
| --- | --- | --- | --- |
| Quickdraw | Bir issue veya PR'ı açtıktan sonra 5 dakika içinde kapatmak | Tek seviye | `quickdraw` |
| YOLO | Kendi PR'ını review olmadan merge etmek | Tek seviye | `yolo` |
| Pull Shark | Merge edilmiş PR'lar | 2 / 16 / 128 / 1024 PR | `pull-shark N` |
| Pair Extraordinaire | Merge edilmiş PR'larda ortak yazarlı commit | 1 / 10 / 24 / 48 PR | `pair "Ad <eposta>"` (gerçek bir ortakla) |
| Galaxy Brain | Discussions'ta kabul edilen cevaplar | 2 / 8 / 16 / 32 cevap | Komutu yok |
| Starstruck | Sahibi olduğun bir reponun yıldız alması | 16 / 128 / 512 / 4096 yıldız | Komutu yok |
| Public Sponsor | GitHub Sponsors üzerinden herkese açık sponsor olmak | Tek seviye | Komutu yok |

GitHub bu koşulları resmî olarak yayımlamıyor. Tablo, topluluğun derlediği [github-profile-achievements](https://github.com/Schweinepriester/github-profile-achievements) listesine dayanır; koşullar değişebilir ve rozetin profilde görünmesi zaman alabilir.

Komutlar bu repoda gerçek issue ve PR'lar açar. PR'lar geçici bir klasörde hazırlandığı için üzerinde çalıştığın dosyalara dokunulmaz. Merge edilen değişiklikleri yerelde görmek için `git pull` çalıştır.

Commit'ler ve merge'ler hesabının `noreply` adresiyle yapılır. Web'den yaptığın merge'lerde de kişisel e-postanın görünmemesi için [GitHub e-posta ayarlarında](https://github.com/settings/emails) **Keep my email addresses private** seçeneğini aç.

### Gerçek insanlara bağlı başarımlar

**Galaxy Brain**, **Starstruck** ve **Pair Extraordinaire** başka insanların gerçek katılımını gerektirir:

- **Galaxy Brain:** Cevabını, soruyu soran kişinin veya repo yöneticisinin kabul etmesi gerekir.
- **Starstruck:** Yıldızları, projeni gerçekten beğenen insanlar verir.
- **Pair Extraordinaire:** `pair` komutunu yalnızca birlikte çalıştığın ve onayını aldığın biri için kullan. E-posta, o kişinin GitHub hesabına bağlı olmalıdır.

Bu başarımlar için ikinci hesap açmak veya yıldız takası yapmak GitHub kurallarına aykırıdır. **Bu proje bunları yapmaz.** Ayrıntılar: [GitHub Kabul Edilebilir Kullanım Politikaları](https://docs.github.com/en/site-policy/acceptable-use-policies/github-acceptable-use-policies) ve [Hizmet Şartları](https://docs.github.com/en/site-policy/github-terms/github-terms-of-service).

## Lisans

[MIT](LICENSE)
