#!/usr/bin/env bash
# =============================================================================
#  install-arsenal-plus.sh
# -----------------------------------------------------------------------------
#  Installeur idempotent "best-effort" pour arsenal-plus — l'outillage moderne
#  non couvert proprement par BlackArch (OSINT / recon / web / cloud / CSINT /
#  AD / mobile / forensic). Basé sur _tools-inventory.json (62 outils).
#
#  Philosophie :
#    - set -u (variables non définies = erreur) mais PAS de set -e global :
#      un échec d'install ne doit JAMAIS arrêter tout le script.
#    - Chaque outil : détection de présence AVANT install, log clair,
#      on continue sur échec (|| true implicite via gestion de code retour).
#    - Idempotent : relançable sans casse, ne réinstalle pas ce qui est présent.
#
#  Usage :
#    ./install-arsenal-plus.sh                 # installe tout (best-effort)
#    ./install-arsenal-plus.sh --list          # liste les outils, n'installe rien
#    ./install-arsenal-plus.sh --check         # rapporte présents / manquants
#    ./install-arsenal-plus.sh --only web      # un seul domaine
#    ./install-arsenal-plus.sh --only ad,recon # plusieurs domaines (CSV)
#
#  Domaines : osint recon web cloud csint ad mobile forensic
#
#  Prérequis détectés : pipx, go, cargo, git, docker (+ make/sudo pour massdns).
#
#  made with 💕 by Miahou 🐾
# =============================================================================

set -u

# --- couleurs -----------------------------------------------------------------
if [ -t 1 ]; then
  C_RST=$'\033[0m'; C_DIM=$'\033[2m'; C_BOLD=$'\033[1m'
  C_RED=$'\033[31m'; C_GRN=$'\033[32m'; C_YEL=$'\033[33m'
  C_BLU=$'\033[34m'; C_CYN=$'\033[36m'; C_MAG=$'\033[35m'
else
  C_RST=; C_DIM=; C_BOLD=; C_RED=; C_GRN=; C_YEL=; C_BLU=; C_CYN=; C_MAG=
fi

# --- compteurs ----------------------------------------------------------------
N_INSTALLED=0
N_FAILED=0
N_PRESENT=0
N_SKIPPED=0
FAILED_LIST=""

# --- log() --------------------------------------------------------------------
log() {
  # log <niveau> <message>
  local lvl="$1"; shift
  local msg="$*"
  local ts; ts="$(date +%H:%M:%S)"
  case "$lvl" in
    info)  printf '%s[%s]%s %s[*]%s %s\n'  "$C_DIM" "$ts" "$C_RST" "$C_BLU" "$C_RST" "$msg" ;;
    ok)    printf '%s[%s]%s %s[+]%s %s\n'  "$C_DIM" "$ts" "$C_RST" "$C_GRN" "$C_RST" "$msg" ;;
    warn)  printf '%s[%s]%s %s[!]%s %s\n'  "$C_DIM" "$ts" "$C_RST" "$C_YEL" "$C_RST" "$msg" ;;
    err)   printf '%s[%s]%s %s[x]%s %s\n'  "$C_DIM" "$ts" "$C_RST" "$C_RED" "$C_RST" "$msg" ;;
    head)  printf '\n%s== %s ==%s\n' "$C_BOLD$C_MAG" "$msg" "$C_RST" ;;
    *)     printf '%s[%s]%s %s\n' "$C_DIM" "$ts" "$C_RST" "$msg" ;;
  esac
}

# --- détection des prérequis --------------------------------------------------
HAS_PIPX=0; HAS_GO=0; HAS_CARGO=0; HAS_GIT=0; HAS_DOCKER=0; HAS_MAKE=0
detect_prereqs() {
  command -v pipx   >/dev/null 2>&1 && HAS_PIPX=1
  command -v go     >/dev/null 2>&1 && HAS_GO=1
  command -v cargo  >/dev/null 2>&1 && HAS_CARGO=1
  command -v git    >/dev/null 2>&1 && HAS_GIT=1
  command -v docker >/dev/null 2>&1 && HAS_DOCKER=1
  command -v make   >/dev/null 2>&1 && HAS_MAKE=1

  log head "Prérequis"
  _pr() { if [ "$2" -eq 1 ]; then log ok "$1 présent"; else log warn "$1 ABSENT (les installs via $1 seront ignorées)"; fi; }
  _pr pipx   "$HAS_PIPX"
  _pr go     "$HAS_GO"
  _pr cargo  "$HAS_CARGO"
  _pr git    "$HAS_GIT"
  _pr docker "$HAS_DOCKER"
  _pr make   "$HAS_MAKE"

  # S'assure que ~/.local/bin et $GOBIN sont joignables pour la détection
  case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH" ;; esac
  local gobin="${GOBIN:-${GOPATH:-$HOME/go}/bin}"
  case ":$PATH:" in *":$gobin:"*) ;; *) PATH="$gobin:$PATH" ;; esac
  case ":$PATH:" in *":$HOME/.cargo/bin:"*) ;; *) PATH="$HOME/.cargo/bin:$PATH" ;; esac
  export PATH
}

# --- prérequis requis pour une commande d'install -----------------------------
# Renvoie 0 si le prérequis déduit de la commande est dispo, sinon 1 (+ raison dans REASON)
REASON=""
prereq_ok() {
  local cmd="$1"
  REASON=""
  case "$cmd" in
    pipx\ *)   [ "$HAS_PIPX" -eq 1 ]   || { REASON="pipx manquant"; return 1; } ;;
    go\ install*) [ "$HAS_GO" -eq 1 ]  || { REASON="go manquant"; return 1; } ;;
    cargo\ *)  [ "$HAS_CARGO" -eq 1 ]  || { REASON="cargo manquant"; return 1; } ;;
    docker\ *) [ "$HAS_DOCKER" -eq 1 ] || { REASON="docker manquant"; return 1; } ;;
    git\ clone*)
      [ "$HAS_GIT" -eq 1 ] || { REASON="git manquant"; return 1; }
      case "$cmd" in *make*) [ "$HAS_MAKE" -eq 1 ] || { REASON="make manquant"; return 1; } ;; esac
      ;;
  esac
  return 0
}

# --- install_tool: détecter → installer → logguer -----------------------------
# install_tool <name> <detect-cmd> <install-cmd>
install_tool() {
  local name="$1" detect="$2" install="$3"

  if eval "$detect" >/dev/null 2>&1; then
    log ok "$name déjà présent — skip"
    N_PRESENT=$((N_PRESENT+1))
    return 0
  fi

  if ! prereq_ok "$install"; then
    log warn "$name ignoré ($REASON)"
    N_SKIPPED=$((N_SKIPPED+1))
    return 0
  fi

  log info "Installation de ${C_BOLD}$name${C_RST} …  ${C_DIM}$install${C_RST}"
  if ( eval "$install" ) >/dev/null 2>&1; then
    if eval "$detect" >/dev/null 2>&1; then
      log ok "$name installé"
      N_INSTALLED=$((N_INSTALLED+1))
    else
      # install a réussi mais binaire non détecté (PATH / renommage) : succès best-effort
      log warn "$name installé mais non détecté (vérifier le PATH)"
      N_INSTALLED=$((N_INSTALLED+1))
    fi
  else
    log err "$name : échec de l'installation (on continue)"
    N_FAILED=$((N_FAILED+1))
    FAILED_LIST="$FAILED_LIST $name"
  fi
}

# =============================================================================
#  Domaines — chaque entrée : "name|detect|install"
#  (noms de repos/paquets réels tirés de _tools-inventory.json)
# =============================================================================

install_osint() {
  log head "OSINT"
  install_tool holehe            "command -v holehe"            "pipx install holehe"
  install_tool maigret           "command -v maigret"           "pipx install maigret"
  install_tool sherlock          "command -v sherlock"          "pipx install sherlock-project"
  install_tool blackbird         "command -v blackbird"         "pipx install git+https://github.com/p1ngul1n0/blackbird"
  install_tool socialscan        "command -v socialscan"        "pipx install socialscan"
  install_tool toutatis          "command -v toutatis"          "pipx install toutatis"
  install_tool ghunt             "command -v ghunt"             "pipx install ghunt"
  install_tool phoneinfoga       "command -v phoneinfoga"       "go install github.com/sundowndev/phoneinfoga/v2@latest"
  install_tool ignorant          "command -v ignorant"          "pipx install ignorant"
  install_tool masto             "command -v masto"             "pipx install git+https://github.com/C3n7ral051nt4g3ncy/Masto"
  install_tool gitfive           "command -v gitfive"           "pipx install gitfive"
  install_tool mosint            "command -v mosint"            "go install github.com/alpkeskin/mosint/v3/cmd/mosint@latest"
  install_tool email2phonenumber "ls email2phonenumber/email2phonenumber.py" \
      "git clone https://github.com/martinvigo/email2phonenumber && pip install -r email2phonenumber/requirements.txt"
}

install_recon() {
  log head "RECON"
  install_tool subfinder   "command -v subfinder"   "go install github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest"
  install_tool dnsx        "command -v dnsx"        "go install github.com/projectdiscovery/dnsx/cmd/dnsx@latest"
  install_tool naabu       "command -v naabu"       "go install github.com/projectdiscovery/naabu/v2/cmd/naabu@latest"
  install_tool httpx       "command -v httpx && httpx -version 2>&1 | grep -qi projectdiscovery" \
      "go install github.com/projectdiscovery/httpx/cmd/httpx@latest"   # ! conflit avec httpx (python)
  install_tool katana      "command -v katana"      "go install github.com/projectdiscovery/katana/cmd/katana@latest"
  install_tool uncover     "command -v uncover"     "go install github.com/projectdiscovery/uncover/cmd/uncover@latest"
  install_tool asnmap      "command -v asnmap"      "go install github.com/projectdiscovery/asnmap/cmd/asnmap@latest"
  install_tool cdncheck    "command -v cdncheck"    "go install github.com/projectdiscovery/cdncheck/cmd/cdncheck@latest"
  install_tool tlsx        "command -v tlsx"        "go install github.com/projectdiscovery/tlsx/cmd/tlsx@latest"
  install_tool mapcidr     "command -v mapcidr"     "go install github.com/projectdiscovery/mapcidr/cmd/mapcidr@latest"
  install_tool shuffledns  "command -v shuffledns"  "go install github.com/projectdiscovery/shuffledns/cmd/shuffledns@latest"
  install_tool puredns     "command -v puredns"     "go install github.com/d3mondev/puredns/v2@latest"
  install_tool gau         "command -v gau"         "go install github.com/lc/gau/v2/cmd/gau@latest"
  install_tool waybackurls "command -v waybackurls" "go install github.com/tomnomnom/waybackurls@latest"
  install_tool hakrawler   "command -v hakrawler"   "go install github.com/hakluke/hakrawler@latest"
  install_tool massdns     "command -v massdns" \
      "git clone https://github.com/blechschmidt/massdns && make -C massdns && sudo cp massdns/bin/massdns /usr/local/bin/"
  install_tool amass       "command -v amass"       "go install -v github.com/owasp-amass/amass/v4/...@master"
  install_tool assetfinder "command -v assetfinder" "go install github.com/tomnomnom/assetfinder@latest"
}

install_web() {
  log head "WEB"
  install_tool feroxbuster "command -v feroxbuster" "cargo install feroxbuster"
  install_tool ffuf        "command -v ffuf"        "go install github.com/ffuf/ffuf/v2@latest"
  install_tool gobuster    "command -v gobuster"    "go install github.com/OJ/gobuster/v3@latest"
  install_tool dalfox      "command -v dalfox"      "go install github.com/hahwul/dalfox/v2@latest"
  install_tool nuclei      "command -v nuclei"      "go install github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest"
  install_tool arjun       "command -v arjun"       "pipx install arjun"
  install_tool paramspider "command -v paramspider" "pipx install git+https://github.com/devanshbatham/ParamSpider"
  install_tool gf          "command -v gf"          "go install github.com/tomnomnom/gf@latest"
  install_tool kxss        "command -v kxss"        "go install github.com/Emoe/kxss@latest"
  install_tool qsreplace   "command -v qsreplace"   "go install github.com/tomnomnom/qsreplace@latest"
  install_tool wafw00f     "command -v wafw00f"     "pipx install wafw00f"
  install_tool nikto       "command -v nikto" \
      "git clone https://github.com/sullo/nikto && ln -sf \$(pwd)/nikto/program/nikto.pl /usr/local/bin/nikto"
}

# Cloud : évaluation de posture / énumération de buckets
install_cloud() {
  log head "CLOUD"
  install_tool cloud_enum "command -v cloud_enum" "pipx install git+https://github.com/initstring/cloud_enum"
  install_tool s3scanner  "command -v s3scanner"  "go install github.com/sa7mon/s3scanner@latest"
  install_tool scoutsuite "command -v scout"      "pipx install scoutsuite"      # binaire = scout
  install_tool prowler    "command -v prowler"    "pipx install prowler"
}

# CSINT : code/secret intelligence (git, dorking, secret scanning, breach)
install_csint() {
  log head "CSINT (code / secret intel)"
  install_tool trufflehog        "command -v trufflehog"        "go install github.com/trufflesecurity/trufflehog/v3@latest"
  install_tool gitleaks          "command -v gitleaks"          "go install github.com/gitleaks/gitleaks/v8@latest"
  install_tool cariddi           "command -v cariddi"           "go install github.com/edoardottt/cariddi/cmd/cariddi@latest"
  install_tool github-subdomains "command -v github-subdomains" "go install github.com/gwen001/github-subdomains@latest"
  install_tool gitdorker         "ls GitDorker/GitDorker.py" \
      "git clone https://github.com/obheda12/GitDorker && pip install -r GitDorker/requirements.txt"
  install_tool h8mail            "command -v h8mail"            "pipx install h8mail"
}

install_ad() {
  log head "ACTIVE DIRECTORY"
  install_tool netexec           "command -v nxc || command -v netexec"               "pipx install git+https://github.com/Pennyw0rth/NetExec"
  install_tool bloodhound-python "command -v bloodhound-python"                        "pipx install bloodhound"
  install_tool certipy           "command -v certipy"                                  "pipx install certipy-ad"
  install_tool kerbrute          "command -v kerbrute"                                 "go install github.com/ropnop/kerbrute@latest"
  install_tool ldapdomaindump    "command -v ldapdomaindump"                           "pipx install ldapdomaindump"
  install_tool impacket          "command -v impacket-secretsdump || command -v secretsdump.py" "pipx install impacket"
}

install_mobile() {
  log head "MOBILE"
  install_tool apkleaks "command -v apkleaks"            "pipx install apkleaks"
  install_tool mobsf    "docker images | grep -qi mobsf" "docker pull opensecurity/mobile-security-framework-mobsf:latest"
}

install_forensic() {
  log head "FORENSIC"
  install_tool volatility3 "command -v vol || command -v vol.py" "pipx install volatility3"
}

# =============================================================================
#  Orchestration
# =============================================================================
ALL_DOMAINS="osint recon web cloud csint ad mobile forensic"

run_domain() {
  case "$1" in
    osint)    install_osint ;;
    recon)    install_recon ;;
    web)      install_web ;;
    cloud)    install_cloud ;;
    csint)    install_csint ;;
    ad)       install_ad ;;
    mobile)   install_mobile ;;
    forensic) install_forensic ;;
    *) log err "Domaine inconnu : $1 (valides : $ALL_DOMAINS)"; return 1 ;;
  esac
}

# --- mode liste (déclaratif, pas d'install) -----------------------------------
# Lignes "name|detect|install" par domaine, sans effet de bord.
list_mode() {
  LIST_ONLY=1
  # On réutilise install_tool en mode liste via override
  install_tool() {
    printf '  %s%-22s%s %s%s%s\n' "$C_CYN" "$1" "$C_RST" "$C_DIM" "$3" "$C_RST"
  }
  for d in ${DOMAINS:-$ALL_DOMAINS}; do run_domain "$d"; done
}

# --- mode check (présents / manquants) ----------------------------------------
check_mode() {
  install_tool() {
    local name="$1" detect="$2"
    if eval "$detect" >/dev/null 2>&1; then
      printf '  %s[✓]%s %s\n' "$C_GRN" "$C_RST" "$name"
      N_PRESENT=$((N_PRESENT+1))
    else
      printf '  %s[ ]%s %s\n' "$C_RED" "$C_RST" "$name"
      N_FAILED=$((N_FAILED+1))   # réutilise FAILED comme "manquants"
    fi
  }
  for d in ${DOMAINS:-$ALL_DOMAINS}; do run_domain "$d"; done
  printf '\n%sPrésents : %d  |  Manquants : %d%s\n' "$C_BOLD" "$N_PRESENT" "$N_FAILED" "$C_RST"
}

# --- résumé final -------------------------------------------------------------
summary() {
  log head "Résumé"
  printf '  %sInstallés%s : %d\n'   "$C_GRN" "$C_RST" "$N_INSTALLED"
  printf '  %sDéjà présents%s : %d\n' "$C_BLU" "$C_RST" "$N_PRESENT"
  printf '  %sIgnorés (prérequis)%s : %d\n' "$C_YEL" "$C_RST" "$N_SKIPPED"
  printf '  %sÉchoués%s : %d\n'     "$C_RED" "$C_RST" "$N_FAILED"
  [ -n "$FAILED_LIST" ] && printf '    %séchecs:%s%s\n' "$C_DIM" "$C_RST" "$FAILED_LIST"
  printf '\n%smade with 💕 by Miahou 🐾%s\n' "$C_MAG" "$C_RST"
}

# --- parsing des arguments ----------------------------------------------------
MODE="install"
DOMAINS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --list)  MODE="list" ;;
    --check) MODE="check" ;;
    --only)  shift; DOMAINS="$(printf '%s' "${1:-}" | tr ',' ' ')" ;;
    --only=*) DOMAINS="$(printf '%s' "${1#--only=}" | tr ',' ' ')" ;;
    -h|--help)
      sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) log err "Argument inconnu : $1 (voir --help)"; exit 2 ;;
  esac
  shift
done

# --- main ---------------------------------------------------------------------
main() {
  printf '%s%sarsenal-plus installer%s — %d domaines, best-effort idempotent\n' \
    "$C_BOLD" "$C_CYN" "$C_RST" "$(echo $ALL_DOMAINS | wc -w)"

  case "$MODE" in
    list)
      log info "Mode --list : aucun outil ne sera installé"
      list_mode
      ;;
    check)
      log info "Mode --check : rapport présents/manquants"
      detect_prereqs
      check_mode
      ;;
    install)
      detect_prereqs
      for d in ${DOMAINS:-$ALL_DOMAINS}; do run_domain "$d"; done
      summary
      ;;
  esac
}

main
