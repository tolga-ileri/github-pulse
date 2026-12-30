#!/usr/bin/env bash
# Günlük kaydı GitHub'a gönderir. Yalnızca GitHub Actions içinde çalıştırılır.
#
# PULSE_TOKEN varsa: pulse/<tarih> dalı + PR + merge.
# Yoksa veya PR yolu başarısız olursa: GITHUB_TOKEN ile doğrudan ana dala commit.
#
# Gerekli ortam değişkenleri: GH_USER, DAL, GITHUB_TOKEN, GITHUB_REPOSITORY
# İsteğe bağlı: PULSE_TOKEN
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

CSV="data/stats.csv"

if [[ -z "$(git status --porcelain -- "$CSV" README.md)" ]]; then
  echo "Değişiklik yok; commit atılmadı, PR açılmadı."
  exit 0
fi

# git, o anda GH_TOKEN'da hangi token varsa onunla bağlanır.
export GIT_TERMINAL_PROMPT=0
uzak_git() {
  git -c credential.helper= -c credential.helper='!gh auth git-credential' "$@"
}

export GH_TOKEN="${PULSE_TOKEN:-$GITHUB_TOKEN}"
tarih="$(tail -n 1 "$CSV" | cut -d, -f1)"
mesaj="istatistik: ${tarih}"
gunluk_dal="pulse/${tarih}"

# Commit'in katkı grafiğinde sayılması ve kişisel e-postanın görünmemesi için
# hesabın noreply adresi kullanılır.
kimlik="$(gh api "users/${GH_USER}" --jq .id)"
if [[ ! "$kimlik" =~ ^[0-9]+$ ]]; then
  echo "::error::Kullanıcı id'si alınamadı."
  exit 1
fi
eposta="${kimlik}+${GH_USER}@users.noreply.github.com"
git config user.name "$GH_USER"
git config user.email "$eposta"

pr_ile_gonder() {
  local url deneme
  uzak_git push origin "HEAD:refs/heads/${gunluk_dal}" || return 1
  url="$(gh pr create --repo "$GITHUB_REPOSITORY" --base "$DAL" --head "$gunluk_dal" \
    --title "$mesaj" \
    --body "Günlük istatistik kaydı. İş akışı tarafından otomatik açıldı.")" || return 1
  echo "PR açıldı: $url"

  # GitHub, PR'ın birleştirilebilirliğini birkaç saniye gecikmeyle hesaplar.
  for deneme in 1 2 3 4 5; do
    if gh pr merge "$url" --merge --author-email "$eposta"; then
      echo "PR merge edildi."
      return 0
    fi
    ((deneme == 5)) || sleep 3
  done
  return 1
}

dogrudan_gonder() {
  # Çalışma sırasında dala başka bir commit gelmiş olabilir.
  uzak_git pull --rebase origin "$DAL"
  uzak_git push origin "HEAD:${DAL}"
}

gunluk_dali_sil() {
  if [[ -n "$(uzak_git ls-remote --heads origin "refs/heads/${gunluk_dal}")" ]]; then
    uzak_git push origin --delete "$gunluk_dal" ||
      echo "::warning::${gunluk_dal} dalı silinemedi."
  fi
}

if [[ -n "${PULSE_TOKEN:-}" ]]; then
  git switch -c "$gunluk_dal"
fi
git add "$CSV"
# README silinmiş olabilir; o durumda yalnızca kayıt gönderilir.
if [[ -f README.md ]]; then
  git add README.md
fi
git commit -m "$mesaj"

if [[ -n "${PULSE_TOKEN:-}" ]]; then
  if pr_ile_gonder; then
    gunluk_dali_sil
    exit 0
  fi
  echo "::warning::PR yolu başarısız oldu, kayıt doğrudan ${DAL} dalına gönderiliyor. PULSE_TOKEN izinlerini kontrol edin (Contents ve Pull requests: Read and write)."
  export GH_TOKEN="$GITHUB_TOKEN"
  dogrudan_gonder
  gunluk_dali_sil
else
  dogrudan_gonder
fi
