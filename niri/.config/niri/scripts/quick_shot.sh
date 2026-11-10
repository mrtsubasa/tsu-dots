#!/usr/bin/env bash
# quick_shot.sh MODE [options] — moteur de capture façon ShareX (niri + Hyprland)
#   Modes    region · window · full (écran actif) · all · last (dernière zone)
#            ocr (zone → texte) · qr (zone → code QR décodé)
#   Options  -d N         délai en secondes avant la capture
#            -a "tâches"  remplace SHOT_AFTER pour cette capture, ex. -a "annotate copy upload"
#            -c MODE      remplace SHOT_COPY (image · path · file · none)
#            -u           ajoute « upload » aux tâches
# Réglages : ~/.config/catalyst/shot.conf (créé au premier lancement ou par « init », éditable via shot_menu.sh)
# Les variables SHOT_* de l'environnement l'emportent sur le fichier.
set -u

SCRIPTS="$(dirname "$(readlink -f "$0")")"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/catalyst/shot.conf"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/catalyst"
HIST="$STATE/shots.tsv"
LAST_GEOM="$STATE/shot-last-region"
TMPD="${XDG_RUNTIME_DIR:-/tmp}/catalyst-shots"
mkdir -p "$STATE" "$TMPD"

# ---------- configuration ----------
write_default_conf() {
    mkdir -p "${CONF%/*}"
    cat >"$CONF" <<'EOF'
# Captures d'écran Catalyst — lu par quick_shot.sh (syntaxe shell)
# Modifiable à la main ou via le menu Mod+Alt+S → Réglages.

# --- Fichier ---
SHOT_SAVE=1                         # 0 = pas de fichier gardé (temporaire)
SHOT_DIR="$HOME/Images/Screenshots"
SHOT_SUBDIR="%Y-%m-%d"              # sous-dossier (format date), vide = aucun
SHOT_NAME="Screenshot_%H%M%S"       # nom (format date) ; _1, _2… si doublon
SHOT_FORMAT=png                     # png · jpg · webp
SHOT_QUALITY=90                     # jpg / webp

# --- Après la capture : tâches exécutées dans l'ordre ---
#   copy      presse-papiers (voir SHOT_COPY)
#   annotate  ouvre satty (bloquant : mets-le avant copy pour copier la version annotée)
#   upload    envoie l'image (voir SHOT_UPLOAD)
#   ocr       texte reconnu → presse-papiers
#   pin       épingle l'image à l'écran
#   open      ouvre l'image
#   notify    notification avec actions
SHOT_AFTER="copy notify"
SHOT_COPY=image                     # image · path (chemin) · file (fichier, collable dans Discord/Dolphin) · none

# --- Capture ---
SHOT_REGION_UI=native               # native (UI niri / écran figé sous Hyprland) · slurp
SHOT_FREEZE=1                       # Hyprland : fige l'écran pendant la sélection
SHOT_CURSOR=0                       # inclure le curseur
SHOT_DELAY=0                        # délai par défaut (s)
SHOT_SOUND=0                        # son d'obturateur

# --- Effets ---
SHOT_EFFECT=none                    # none · shadow (coins arrondis + ombre + marge) · border
SHOT_EFFECT_BG="#0a0a0b"            # fond de l'effet shadow
SHOT_EFFECT_COLOR="#c9a24a"         # couleur de l'effet border

# --- Upload ---
SHOT_UPLOAD=none                    # none · catbox · 0x0 · custom
SHOT_UPLOAD_CMD=""                  # custom : commande avec %f, doit afficher l'URL
SHOT_UPLOAD_COPY=1                  # copie l'URL une fois envoyée

# --- Historique ---
SHOT_HISTORY=300                    # nombre d'entrées gardées
EOF
}

[ -f "$CONF" ] || write_default_conf
ENV_OVERRIDES=""
mapfile -t _env_shot < <(compgen -v SHOT_)
[ ${#_env_shot[@]} -gt 0 ] && ENV_OVERRIDES="$(declare -p "${_env_shot[@]}")"
SHOT_SAVE=1 SHOT_DIR="$HOME/Images/Screenshots" SHOT_SUBDIR="%Y-%m-%d" SHOT_NAME="Screenshot_%H%M%S"
SHOT_FORMAT=png SHOT_QUALITY=90 SHOT_AFTER="copy notify" SHOT_COPY=image SHOT_REGION_UI=native
SHOT_FREEZE=1 SHOT_CURSOR=0 SHOT_DELAY=0 SHOT_SOUND=0 SHOT_EFFECT=none SHOT_EFFECT_BG="#0a0a0b"
SHOT_EFFECT_COLOR="#c9a24a" SHOT_UPLOAD=none SHOT_UPLOAD_CMD="" SHOT_UPLOAD_COPY=1 SHOT_HISTORY=300
# shellcheck source=/dev/null
. "$CONF"
eval "$ENV_OVERRIDES"

MODE="${1:-full}"
[ $# -gt 0 ] && shift
[ "$MODE" = init ] && exit 0 # crée seulement la config
while getopts "d:a:c:u" opt; do
    case "$opt" in
        d) SHOT_DELAY="$OPTARG" ;;
        a) SHOT_AFTER="$OPTARG" ;;
        c) SHOT_COPY="$OPTARG" ;;
        u) SHOT_AFTER="$SHOT_AFTER upload" ;;
        *) sed -n '2,10p' "$0"; exit 2 ;;
    esac
done

# ---------- utilitaires ----------
have() { command -v "$1" >/dev/null 2>&1; }
is_hypr() { [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; }
notify() { notify-send -a Capture "$@" 2>/dev/null || true; }
fail() { notify -i dialog-error "Capture" "$1"; exit 1; }
cursor_flag() { [ "$SHOT_CURSOR" = 1 ] && echo -c; }

focused_output() {
    if is_hypr; then
        hyprctl monitors -j | jq -r '.[] | select(.focused) | .name'
    else
        niri msg --json focused-output | jq -r '.name // empty'
    fi
}

# niri copie toujours ses captures : on rend le presse-papiers d'avant,
# la tâche « copy » décide ensuite.
CLIP_BAK="$TMPD/clip.bak"
CLIP_TYPE=""
clip_save() { CLIP_TYPE="$(wl-paste -l 2>/dev/null | head -n1)"; [ -n "$CLIP_TYPE" ] && wl-paste -n -t "$CLIP_TYPE" >"$CLIP_BAK" 2>/dev/null; }
clip_restore() { if [ -n "$CLIP_TYPE" ]; then wl-copy -t "$CLIP_TYPE" <"$CLIP_BAK"; else wl-copy --clear; fi; rm -f "$CLIP_BAK"; }

wait_file() { # attend que $1 existe (max $2 dixièmes de seconde)
    for _ in $(seq "$2"); do [ -s "$1" ] && { sleep 0.2; return 0; }; sleep 0.1; done
    return 1
}

FREEZE_PID=""
freeze() {
    [ "$SHOT_FREEZE" = 1 ] && is_hypr && have hyprpicker || return 0
    hyprpicker -r -z -q >/dev/null 2>&1 &
    FREEZE_PID=$!
    sleep 0.15
}
unfreeze() { [ -n "$FREEZE_PID" ] && kill "$FREEZE_PID" 2>/dev/null; FREEZE_PID=""; }
trap 'unfreeze; rm -f "$TMPD"/raw.$$.png "$TMPD"/proc.$$.png' EXIT

countdown() {
    local n="$1" id
    [ "$n" -gt 0 ] 2>/dev/null || return 0
    id="$(notify-send -a Capture -p -t 1100 -i camera-photo "Capture dans $n s" 2>/dev/null)"
    while [ "$n" -gt 1 ]; do
        sleep 1
        n=$((n - 1))
        notify-send -a Capture -r "${id:-0}" -t 1100 -i camera-photo "Capture dans $n s" 2>/dev/null
    done
    sleep 1
}

# ---------- capture : écrit un PNG dans $RAW ----------
RAW="$TMPD/raw.$$.png"

grab_slurp() {
    freeze
    local g
    g="$(slurp -d)" || exit 0
    [ -z "$g" ] && exit 0
    printf '%s\n' "$g" >"$LAST_GEOM"
    is_hypr && sleep 0.1 # animation layersOut de slurp
    grim $(cursor_flag) -g "$g" "$RAW" || fail "Échec de la capture de zone"
    unfreeze
}

grab_region() {
    if ! is_hypr && [ "$SHOT_REGION_UI" = native ]; then
        # UI de niri (figée, ajustable, Espace valide, Échap annule)
        clip_save
        niri msg action screenshot --path "$RAW" --show-pointer "$([ "$SHOT_CURSOR" = 1 ] && echo true || echo false)" \
            >/dev/null 2>&1 || fail "UI de capture indisponible"
        wait_file "$RAW" 1200 || exit 0
        clip_restore
    else
        grab_slurp
    fi
}

grab() {
    case "$MODE" in
        region | ocr | qr) grab_region ;;
        last)
            [ -s "$LAST_GEOM" ] || { notify -i dialog-information "Capture" "Pas encore de zone mémorisée (utilise le mode slurp une fois)"; exit 0; }
            grim $(cursor_flag) -g "$(cat "$LAST_GEOM")" "$RAW" || fail "Échec de la capture"
            ;;
        window)
            if is_hypr; then
                local g
                g="$(hyprctl activewindow -j | jq -r 'select(.at) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')"
                [ -n "$g" ] || fail "Aucune fenêtre active"
                grim $(cursor_flag) -g "$g" "$RAW" || fail "Échec de la capture de fenêtre"
            else
                clip_save
                niri msg action screenshot-window --path "$RAW" --show-pointer "$([ "$SHOT_CURSOR" = 1 ] && echo true || echo false)" \
                    >/dev/null 2>&1 || fail "Aucune fenêtre active"
                wait_file "$RAW" 20 || fail "Échec de la capture de fenêtre"
                clip_restore
            fi
            ;;
        all) grim $(cursor_flag) "$RAW" || fail "Échec de la capture" ;;
        full | screen)
            local out
            out="$(focused_output 2>/dev/null)"
            grim $(cursor_flag) ${out:+-o "$out"} "$RAW" || fail "Échec de la capture d'écran"
            ;;
        *) sed -n '2,10p' "$0"; exit 2 ;;
    esac
}

# ---------- modes texte (pas de fichier gardé) ----------
text_result() { # $1 titre · $2 texte
    if [ -z "$2" ]; then notify -i edit-find "$1" "Rien de reconnu."; return; fi
    printf '%s' "$2" | wl-copy
    case "$2" in
        http://* | https://*)
            setsid bash -c 'a="$(notify-send -a Capture -i edit-copy -A open=Ouvrir "$1" "$2")"; [ "$a" = open ] && xdg-open "$2"' _ "$1 · copié" "$2" >/dev/null 2>&1 &
            ;;
        *) notify -i edit-copy "$1 · copié" "$(printf '%s' "$2" | head -c 300)" ;;
    esac
}

ocr_text() {
    local langs
    langs="$(tesseract --list-langs 2>/dev/null | grep -xE 'fra|eng|spa|jpn' | paste -sd+)"
    tesseract "$1" - -l "${langs:-eng}" 2>/dev/null | sed -e 's/[[:space:]]*$//' -e '/./,$!d'
}

# ---------- traitement ----------
apply_effect() { # $1 entrée png · $2 sortie png
    case "$SHOT_EFFECT" in
        shadow)
            magick "$1" -alpha set \( +clone -alpha extract \
                -draw 'fill black polygon 0,0 0,14 14,0 fill white circle 14,14 14,0' \
                \( +clone -flip \) -compose Multiply -composite \( +clone -flop \) -compose Multiply -composite \) \
                -alpha off -compose CopyOpacity -composite -compose over \
                \( +clone -background black -shadow 55x22+0+16 \) +swap -background none -layers merge +repage \
                -bordercolor none -border 40 -background "$SHOT_EFFECT_BG" -flatten "$2"
            ;;
        border) magick "$1" -bordercolor "$SHOT_EFFECT_COLOR" -border 3 "$2" ;;
        *) cp "$1" "$2" ;;
    esac
}

out_path() {
    local ext dir base f n=1
    ext="$SHOT_FORMAT"; [ "$ext" = jpeg ] && ext=jpg
    if [ "$SHOT_SAVE" = 1 ]; then
        dir="$SHOT_DIR${SHOT_SUBDIR:+/$(date +"$SHOT_SUBDIR")}"
    else
        dir="$TMPD/files"
        find "$dir" -type f -mmin +1440 -delete 2>/dev/null
    fi
    mkdir -p "$dir" || fail "Dossier inaccessible : $dir"
    base="$dir/$(date +"$SHOT_NAME")"
    f="$base.$ext"
    while [ -e "$f" ]; do f="${base}_$n.$ext"; n=$((n + 1)); done
    printf '%s' "$f"
}

encode() { # $1 png · $2 sortie
    case "${2##*.}" in
        png) cp "$1" "$2" ;;
        jpg) magick "$1" -background "$SHOT_EFFECT_BG" -flatten -quality "$SHOT_QUALITY" "$2" ;;
        webp) magick "$1" -quality "$SHOT_QUALITY" -define webp:method=4 "$2" ;;
    esac
}

copy_out() {
    case "$SHOT_COPY" in
        image) wl-copy --type image/png <"$PNG" ;;
        path) printf '%s' "$F" | wl-copy ;;
        file) printf 'file://%s\n' "$F" | wl-copy --type text/uri-list ;;
    esac
}

upload() { # affiche l'URL
    local url=""
    case "$SHOT_UPLOAD" in
        catbox) url="$(curl -sf -F reqtype=fileupload -F "fileToUpload=@$F" https://catbox.moe/user/api.php)" ;;
        0x0) url="$(curl -sf -A "catalyst-shot/1.0" -F "file=@$F" https://0x0.st)" ;;
        custom) [ -n "$SHOT_UPLOAD_CMD" ] && url="$(bash -c "${SHOT_UPLOAD_CMD//%f/\"\$1\"}" _ "$F" | tail -n1)" ;;
        *) notify -i dialog-information "Upload" "Aucun hébergeur configuré (SHOT_UPLOAD)"; return 1 ;;
    esac
    case "$url" in http*) printf '%s' "$url" ;; *) return 1 ;; esac
}

history_add() { # mode · fichier · url
    printf '%s\t%s\t%s\t%s\n' "$(date +%s)" "$1" "$2" "${3:-}" >>"$HIST"
    if [ "$(wc -l <"$HIST")" -gt "$SHOT_HISTORY" ]; then
        tail -n "$SHOT_HISTORY" "$HIST" >"$HIST.tmp" && mv "$HIST.tmp" "$HIST"
    fi
}

notify_done() {
    local body="${F#"$HOME"/}"
    case "$SHOT_COPY" in
        image) body="Image copiée · $body" ;;
        path | file) body="Chemin copié · $body" ;;
    esac
    [ -n "$URL" ] && body="$URL"$'\n'"$body"
    setsid bash -c '
        F="$1" PNG="$2" SCRIPTS="$3" BODY="$4" URL="$5"
        set -- -A annotate=Annoter -A pin=Épingler -A open=Dossier
        [ -z "$URL" ] && set -- "$@" -A upload=Envoyer
        ACT="$(notify-send -a Capture -i "$PNG" -h "string:image-path:$PNG" "$@" "Capture" "$BODY" 2>/dev/null)"
        case "$ACT" in
            annotate) satty --filename "$F" --output-filename "$F" --early-exit --copy-command "wl-copy --type image/png" ;;
            pin) exec python3 "$SCRIPTS/shot_pin.py" "$F" ;;
            open) xdg-open "${F%/*}" ;;
            upload) exec "$SCRIPTS/quick_shot.sh" upload-file "$F" ;;
        esac
    ' _ "$F" "$PNG" "$SCRIPTS" "$body" "$URL" >/dev/null 2>&1 &
}

# ---------- envoi d'un fichier existant (historique, notification) ----------
if [ "$MODE" = upload-file ]; then
    F="${1:-}"; [ -s "$F" ] || fail "Fichier introuvable"
    URL="$(upload)" || fail "Échec de l'upload"
    printf '%s' "$URL" | wl-copy
    history_add upload "$F" "$URL"
    notify -i emblem-shared "Envoyé · lien copié" "$URL"
    exit 0
fi

# ---------- déroulé ----------
countdown "$SHOT_DELAY"
grab
[ -s "$RAW" ] || exit 0
[ "$SHOT_SOUND" = 1 ] && have canberra-gtk-play && { canberra-gtk-play -i screen-capture >/dev/null 2>&1 & }

case "$MODE" in
    ocr) text_result "Texte" "$(ocr_text "$RAW")"; exit 0 ;;
    qr) text_result "QR code" "$(zbarimg -q --raw "$RAW" 2>/dev/null | head -n1)"; exit 0 ;;
esac

PNG="$TMPD/proc.$$.png"
apply_effect "$RAW" "$PNG" || cp "$RAW" "$PNG"
F="$(out_path)"
encode "$PNG" "$F" || fail "Échec de l'encodage $SHOT_FORMAT"
# PNG gardé pour le presse-papiers, la notification et l'épingle (jpg/webp : copie d'aperçu)
if [ "${F##*.}" = png ]; then
    PNG="$F"
else
    mkdir -p "$TMPD/previews"
    mv "$PNG" "$TMPD/previews/$(basename "$F").png"
    PNG="$TMPD/previews/$(basename "$F").png"
fi

URL=""
for task in $SHOT_AFTER; do
    case "$task" in
        copy) copy_out ;;
        annotate)
            satty --filename "$F" --output-filename "$F" --early-exit >/dev/null 2>&1
            [ "${F##*.}" = png ] || magick "$F" "$PNG"
            ;;
        upload)
            if URL="$(upload)"; then
                [ "$SHOT_UPLOAD_COPY" = 1 ] && printf '%s' "$URL" | wl-copy
            else
                URL=""; notify -i dialog-error "Upload" "Échec de l'envoi ($SHOT_UPLOAD)"
            fi
            ;;
        ocr) text_result "Texte" "$(ocr_text "$PNG")" ;;
        pin) setsid python3 "$SCRIPTS/shot_pin.py" "$PNG" >/dev/null 2>&1 & ;;
        open) xdg-open "$F" >/dev/null 2>&1 & ;;
        notify) notify_done ;;
    esac
done

history_add "$MODE" "$F" "$URL"
