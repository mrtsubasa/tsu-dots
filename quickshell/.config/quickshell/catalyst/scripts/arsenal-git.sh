#!/usr/bin/env bash
# =============================================================================
#  arsenal-git.sh — cloner un dépôt GitHub trouvé dans l'Arsenal et tenter un
#  build « best-effort » (pipx / go / cargo / requirements.txt / Makefile).
#  Lancé dans un terminal visible : l'utilisateur voit et peut arrêter.
#
#  Usage : arsenal-git.sh <url-ou-owner/repo> [nom]
# =============================================================================
set -u

C_RST=$'\033[0m'; C_B=$'\033[1m'; C_MAG=$'\033[1;35m'; C_GRN=$'\033[32m'
C_YEL=$'\033[33m'; C_RED=$'\033[31m'; C_DIM=$'\033[2m'

url="${1:-}"
[ -n "$url" ] || { echo "usage: arsenal-git.sh <url|owner/repo> [nom]"; exit 2; }
# owner/repo -> URL complète
case "$url" in
  http*://*) ;;
  */*)       url="https://github.com/$url" ;;
  *)         echo "${C_RED}URL invalide : $url${C_RST}"; exit 2 ;;
esac
name="${2:-$(basename "$url" .git)}"

root="${XDG_DATA_HOME:-$HOME/.local/share}/catalyst/arsenal-git"
dest="$root/$name"
mkdir -p "$root"

printf '%s== Arsenal · GitHub ==%s\n' "$C_MAG" "$C_RST"
printf '%sDépôt   :%s %s\n' "$C_DIM" "$C_RST" "$url"
printf '%sDossier :%s %s\n\n' "$C_DIM" "$C_RST" "$dest"
printf '%s⚠  Un build de dépôt tiers exécute le code de ce dépôt sur ta machine.%s\n' "$C_YEL" "$C_RST"
printf '   Vérifie que tu fais confiance à la source.\n\n'
read -rp "$(printf '%sEntrée pour cloner et construire, Ctrl-C pour annuler… %s' "$C_B" "$C_RST")" _

# --- clone / mise à jour ------------------------------------------------------
if [ -d "$dest/.git" ]; then
  printf '\n%s[*]%s déjà cloné → git pull\n' "$C_GRN" "$C_RST"
  git -C "$dest" pull --ff-only || printf '%s[!]%s pull échoué, on garde la version locale\n' "$C_YEL" "$C_RST"
else
  printf '\n%s[*]%s git clone --depth 1\n' "$C_GRN" "$C_RST"
  git clone --depth 1 "$url" "$dest" || { printf '%s[x]%s clone échoué\n' "$C_RED" "$C_RST"; read -n1 -rs -p 'Touche pour fermer…'; exit 1; }
fi
cd "$dest" || exit 1

# --- détection du type de build ----------------------------------------------
built=0
try() { printf '\n%s[build]%s %s\n' "$C_GRN" "$C_RST" "$*"; "$@" && built=1; }

if [ -f pyproject.toml ] || [ -f setup.py ]; then
  if command -v pipx >/dev/null 2>&1; then
    try pipx install --force .
  else
    printf '%s[!]%s pipx absent — essaie: pip install --user .\n' "$C_YEL" "$C_RST"
  fi
fi

if [ "$built" -eq 0 ] && [ -f requirements.txt ]; then
  printf '\n%s[build]%s requirements.txt → venv dédié\n' "$C_GRN" "$C_RST"
  python3 -m venv .venv && ./.venv/bin/pip install -r requirements.txt && {
    printf '%s[+]%s venv prêt. Lance l’outil via : %s/.venv/bin/python <script.py>%s\n' "$C_GRN" "$C_RST" "$dest" "$C_RST"
    built=1
  }
fi

if [ "$built" -eq 0 ] && [ -f go.mod ] && command -v go >/dev/null 2>&1; then
  try go install ./...
fi

if [ "$built" -eq 0 ] && [ -f Cargo.toml ] && command -v cargo >/dev/null 2>&1; then
  try cargo install --path .
fi

if [ "$built" -eq 0 ] && [ -f Makefile ] && command -v make >/dev/null 2>&1; then
  try make
fi

echo
if [ "$built" -eq 1 ]; then
  printf '%s[+] terminé.%s Dépôt dans %s\n' "$C_GRN" "$C_RST" "$dest"
else
  printf '%s[!] aucun build auto reconnu.%s Dépôt cloné dans %s — consulte son README.\n' "$C_YEL" "$C_RST" "$dest"
fi
echo
read -n1 -rs -p 'Touche pour fermer…'
