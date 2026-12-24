#!/usr/bin/env bash
# GitHub profil başarımları için yardımcı komutlar.
# Yerelde çalıştırılır; git ve oturum açılmış GitHub CLI (gh) gerektirir.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

LOG="data/pr-log.md"
AZAMI_PR=50

kullanim() {
  cat <<'EOF'
Kullanım: bash scripts/achievements.sh <komut>

Komutlar:
  quickdraw             Issue açar ve hemen kapatır.
  yolo                  PR açar ve review olmadan merge eder.
  pull-shark N          Aynı PR akışını N kez sırayla yapar (1-50).
  pair "Ad <eposta>"    PR akışını Co-authored-by satırı olan bir commit ile yapar.
  all                   quickdraw + yolo + pull-shark 1

Örnekler:
  bash scripts/achievements.sh pull-shark 2
  bash scripts/achievements.sh pair "Ayşe Yılmaz <ayse@example.com>"
EOF
}

hata() {
  echo "Hata: $*" >&2
  exit 1
}

kullanim_hatasi() {
  echo "Hata: $*" >&2
  echo >&2
  kullanim >&2
  exit 2
}

REPO=""
ANA_DAL=""
EPOSTA=""
AGAC=""

temizle() {
  if [[ -n "$AGAC" ]]; then
    git worktree remove --force "$AGAC" >/dev/null 2>&1 || true
    rm -rf "$AGAC"
  fi
}
trap temizle EXIT

hazirlan() {
  local uzak
  for arac in git gh; do
    command -v "$arac" >/dev/null 2>&1 || hata "'$arac' bulunamadı, lütfen kurun."
  done
  gh auth status >/dev/null 2>&1 || hata "GitHub CLI oturumu açık değil. Önce 'gh auth login' çalıştırın."
  uzak="$(git remote get-url origin 2>/dev/null)" || hata "Bu klasörde 'origin' adlı bir uzak repo yok."
  REPO="$(gh repo view "$uzak" --json nameWithOwner --jq .nameWithOwner)" || hata "Repo bilgisi alınamadı: $uzak"
  ANA_DAL="$(gh repo view "$uzak" --json defaultBranchRef --jq .defaultBranchRef.name)"
  [[ -n "$ANA_DAL" ]] || hata "$REPO boş görünüyor. Önce projeyi push edin."
  # Kişisel e-posta public commit'lerde görünmesin diye hesabın noreply adresi kullanılır.
  EPOSTA="$(gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"')" || hata "GitHub hesap bilgisi alınamadı."
  [[ "$EPOSTA" =~ ^[0-9]+\+[A-Za-z0-9_-]+@users\.noreply\.github\.com$ ]] || hata "noreply adresi oluşturulamadı: '$EPOSTA'"
}

# PR'lar geçici bir git worktree içinde hazırlanır; açık dalınıza ve
# commit'lenmemiş değişikliklerinize dokunulmaz.
agac_hazirla() {
  [[ -z "$AGAC" ]] || return 0
  [[ -n "$(git config user.name)" ]] || hata "git user.name ayarlı değil."
  git fetch --quiet origin "$ANA_DAL"
  AGAC="$(mktemp -d)"
  git worktree add --quiet --detach "$AGAC" FETCH_HEAD
}

# pr_akisi <etiket> [ortak yazar]
pr_akisi() {
  local etiket="$1" ortak="${2:-}"
  local zaman dal mesaj url deneme
  agac_hazirla

  zaman="$(date '+%Y-%m-%d %H:%M:%S')"
  dal="pulse/${etiket}-$(date +%Y%m%d%H%M%S)-${RANDOM}"
  mesaj="pr-log: ${etiket} kaydı (${zaman})"

  git -C "$AGAC" fetch --quiet origin "$ANA_DAL"
  git -C "$AGAC" checkout --quiet --detach FETCH_HEAD

  mkdir -p "$AGAC/data"
  if [[ ! -s "$AGAC/$LOG" ]]; then
    printf '# PR günlüğü\n\n| Zaman | Komut | Dal |\n| --- | --- | --- |\n' >"$AGAC/$LOG"
  fi
  printf '| %s | %s | `%s` |\n' "$zaman" "$etiket" "$dal" >>"$AGAC/$LOG"

  git -C "$AGAC" add "$LOG"
  if [[ -n "$ortak" ]]; then
    git -C "$AGAC" -c user.email="$EPOSTA" commit --quiet -m "$mesaj" -m "Co-authored-by: ${ortak}"
  else
    git -C "$AGAC" -c user.email="$EPOSTA" commit --quiet -m "$mesaj"
  fi
  git -C "$AGAC" push --quiet origin "HEAD:refs/heads/${dal}"

  url="$(gh pr create --repo "$REPO" --base "$ANA_DAL" --head "$dal" \
    --title "$mesaj" \
    --body "\`scripts/achievements.sh ${etiket}\` tarafından açıldı.")" ||
    hata "PR açılamadı. '$dal' dalı GitHub'da kaldı."
  echo "PR açıldı: $url"

  # GitHub, PR'ın birleştirilebilirliğini birkaç saniye gecikmeyle hesaplar.
  for deneme in 1 2 3 4 5; do
    if gh pr merge "$url" --merge --author-email "$EPOSTA"; then
      break
    fi
    ((deneme < 5)) || hata "PR merge edilemedi, açık kaldı: $url"
    echo "Merge henüz mümkün değil, yeniden denenecek ($deneme/5)..."
    sleep 3
  done

  git push --quiet origin --delete "$dal" 2>/dev/null ||
    echo "Not: '$dal' dalı silinemedi (GitHub otomatik silmiş olabilir)."
  echo "PR merge edildi, dal silindi."
}

quickdraw() {
  local url
  url="$(gh issue create --repo "$REPO" \
    --title "Quickdraw: $(date '+%Y-%m-%d %H:%M:%S')" \
    --body "\`scripts/achievements.sh quickdraw\` tarafından açıldı, hemen kapatılacak.")" ||
    hata "Issue açılamadı."
  echo "Issue açıldı: $url"
  gh issue close "$url" || hata "Issue kapatılamadı: $url"
  echo "Issue kapatıldı."
}

pull_shark() {
  local n="$1" i
  for ((i = 1; i <= n; i++)); do
    echo "[$i/$n] PR hazırlanıyor..."
    pr_akisi pull-shark
    ((i == n)) || sleep 2
  done
}

komut="${1:-}"
[[ $# -eq 0 ]] || shift

case "$komut" in
  quickdraw | yolo | all)
    [[ $# -eq 0 ]] || kullanim_hatasi "'$komut' argüman almaz."
    ;;
  pull-shark)
    [[ $# -eq 1 ]] || kullanim_hatasi "pull-shark için tam olarak bir sayı verin."
    [[ "$1" =~ ^[1-9][0-9]?$ ]] && (($1 <= AZAMI_PR)) ||
      kullanim_hatasi "N, 1 ile $AZAMI_PR arasında bir tam sayı olmalı: '$1'"
    ;;
  pair)
    [[ $# -eq 1 ]] || kullanim_hatasi "pair için tırnak içinde tek bir \"Ad <eposta>\" verin."
    # [:cntrl:] gibi sınıflar bazı yerel ayarlarda Türkçe harfleri de reddettiği için kullanılmaz.
    kalip='^[^<> ][^<>]* <[^<>@ ]+@[^<>@ ]+\.[^<>@ ]+>$'
    [[ "$1" =~ $kalip && "$1" != *[$'\n\r\t']* ]] || kullanim_hatasi "Geçersiz biçim: '$1'. Beklenen: \"Ad <eposta>\""
    ;;
  -h | --help | help)
    kullanim
    exit 0
    ;;
  "")
    kullanim_hatasi "Komut belirtilmedi."
    ;;
  *)
    kullanim_hatasi "Bilinmeyen komut: '$komut'"
    ;;
esac

hazirlan

case "$komut" in
  quickdraw) quickdraw ;;
  yolo) pr_akisi yolo ;;
  pull-shark) pull_shark "$1" ;;
  pair) pr_akisi pair "$1" ;;
  all)
    quickdraw
    pr_akisi yolo
    pull_shark 1
    ;;
esac

echo "Tamamlandı. Rozetlerin profilde görünmesi biraz zaman alabilir."
