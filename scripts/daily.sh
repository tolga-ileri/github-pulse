#!/usr/bin/env bash
# GitHub profil istatistiklerini data/stats.csv dosyasına ekler ve
# README.md içindeki "Günlük durum" tablosunu yeniler.
#
# Kullanım: GH_USER=<kullanıcı adı> [GITHUB_TOKEN=<token>] bash scripts/daily.sh
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

API="https://api.github.com"
CSV="data/stats.csv"
README="README.md"
BASLIK="tarih,takipci,public_repo,yildiz,fork"
ISARET_BAS="<!-- PULSE:START -->"
ISARET_SON="<!-- PULSE:END -->"

hata() {
  echo "Hata: $*" >&2
  exit 1
}

[[ -n "${GH_USER:-}" ]] || hata "GH_USER ortam değişkeni tanımlı değil. Örnek: GH_USER=octocat bash scripts/daily.sh"
[[ "$GH_USER" =~ ^[A-Za-z0-9_-]+$ ]] || hata "Geçersiz kullanıcı adı: $GH_USER"
for arac in curl jq; do
  command -v "$arac" >/dev/null 2>&1 || hata "'$arac' bulunamadı, lütfen kurun."
done

bugun="$(date +%F)"

if [[ -f "$CSV" ]] && grep -q "^${bugun}," "$CSV"; then
  echo "$bugun zaten kayıtlı, yapılacak bir şey yok."
  exit 0
fi

curl_ayar=(
  -fsSL --retry 3 --max-time 30
  -H "Accept: application/vnd.github+json"
  -H "X-GitHub-Api-Version: 2022-11-28"
)
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  curl_ayar+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
fi

api() {
  curl "${curl_ayar[@]}" "${API}/$1" || hata "GitHub API isteği başarısız: $1"
}

# Windows'taki jq satır sonuna CR eklediği için temizlenir.
json() {
  jq -r "$1" | tr -d '\r'
}

# --- Verileri çek ---------------------------------------------------------
profil="$(api "users/${GH_USER}")"
read -r takipci public_repo < <(json '"\(.followers) \(.public_repos)"' <<<"$profil")

yildiz=0
fork=0
sayfa=1
while :; do
  repolar="$(api "users/${GH_USER}/repos?type=owner&per_page=100&page=${sayfa}")"
  read -r adet s f < <(
    json '"\(length) \(map(.stargazers_count) | add // 0) \(map(.forks_count) | add // 0)"' <<<"$repolar"
  )
  [[ "$adet $s $f" =~ ^[0-9]+\ [0-9]+\ [0-9]+$ ]] || hata "Repo listesi okunamadı (sayfa ${sayfa})."
  yildiz=$((yildiz + s))
  fork=$((fork + f))
  ((adet == 100)) || break
  sayfa=$((sayfa + 1))
done

satir="${bugun},${takipci},${public_repo},${yildiz},${fork}"
[[ "$satir" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}(,[0-9]+){4}$ ]] || hata "API'den beklenmeyen veri geldi: $satir"

# --- Yeni içerikleri geçici dosyalarda hazırla ----------------------------
# Asıl dosyalara ancak her şey hazır olunca dokunulur; yarım kayıt kalmaz.
gecici="$(mktemp -d)"
trap 'rm -rf "$gecici"' EXIT

if [[ -s "$CSV" ]]; then
  # awk, son satırda eksik olabilecek satır sonunu da tamamlar.
  awk '{ sub(/\r$/, ""); print }' "$CSV" >"$gecici/stats.csv"
else
  echo "$BASLIK" >"$gecici/stats.csv"
fi
echo "$satir" >>"$gecici/stats.csv"

# Bugün dahil son 7 gün (GNU date, olmazsa BSD/macOS date).
ilk_gun="$(date -d "$bugun -6 days" +%F 2>/dev/null || date -v-6d +%F)"

{
  echo "| Tarih | Takipçi | Public repo | Yıldız | Fork |"
  echo "| --- | ---: | ---: | ---: | ---: |"
  awk -F, -v ilk="$ilk_gun" '
    NR > 1 && $1 >= ilk { printf "| %s | %s | %s | %s | %s |\n", $1, $2, $3, $4, $5 }
  ' "$gecici/stats.csv" | sort -r
} >"$gecici/tablo.md"

# README'de işaretler yoksa (dosya düzenlenmiş veya boşaltılmış olabilir) günlük
# kayıt yine de yazılır; yalnızca tablo güncellenmez.
readme_guncelle=true
awk -v bas="$ISARET_BAS" -v son="$ISARET_SON" -v tablo="$gecici/tablo.md" '
  { sub(/\r$/, "") }
  $0 == bas && !basladi {
    print
    while ((getline satir < tablo) > 0) print satir
    basladi = 1
    atla = 1
    next
  }
  $0 == son && atla { atla = 0; bitti = 1 }
  !atla { print }
  END { exit !bitti }
' "$README" >"$gecici/README.md" 2>/dev/null || readme_guncelle=false

# --- Dosyaları güncelle ---------------------------------------------------
mkdir -p "$(dirname "$CSV")"
if [[ "$readme_guncelle" == true ]]; then
  cat "$gecici/README.md" >"$README"
else
  echo "::warning::$README içinde PULSE:START ve PULSE:END işaretleri bulunamadı. Kayıt $CSV dosyasına yazıldı, README tablosu güncellenmedi."
fi
cat "$gecici/stats.csv" >"$CSV"

echo "Kaydedildi: $bugun | takipçi: $takipci | public repo: $public_repo | yıldız: $yildiz | fork: $fork"
