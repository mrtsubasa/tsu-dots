#!/usr/bin/env bash
# shot_menu.sh — Captures façon ShareX : modes, délai, OCR/QR, historique, réglages.
# Le moteur est quick_shot.sh ; les réglages vivent dans ~/.config/catalyst/shot.conf.
# Bind: Mod+Alt+S
set -u
TOOLS_DIR="$HOME/.config/niri/scripts"
# shellcheck source=/dev/null
. "$TOOLS_DIR/tools_lib.sh"

SHOT="$TOOLS_DIR/quick_shot.sh"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/catalyst/shot.conf"
HIST="${XDG_STATE_HOME:-$HOME/.local/state}/catalyst/shots.tsv"
[ -f "$CONF" ] || "$SHOT" init # crée la config par défaut

shot() { sleep 0.2; exec "$SHOT" "$@"; } # 0.2 s : laisse rofi se fermer

conf_get() { # valeur actuelle d'une clé (config sourcée dans un sous-shell)
    # shellcheck source=/dev/null
    (. "$CONF" 2>/dev/null; eval "printf '%s' \"\${$1:-}\"")
}

conf_set() { # conf_set CLÉ VALEUR — garde le commentaire de fin de ligne
    python3 - "$CONF" "$1" "$2" <<'EOF'
import re, shlex, sys
path, key, value = sys.argv[1:]
lines = open(path).read().split("\n")
new = f'{key}={shlex.quote(value) if value and not re.fullmatch(r"[\w.+-]+", value) else value or chr(34) * 2}'
pat = re.compile(rf'^{key}=("[^"]*"|\'[^\']*\'|\S*)(.*)$')
for i, l in enumerate(lines):
    m = pat.match(l)
    if m:
        rest = m.group(2)
        lines[i] = new + (" " * max(1, 36 - len(new)) + rest.strip() if rest.strip() else "")
        break
else:
    lines.append(new)
open(path, "w").write("\n".join(lines))
EOF
}

onoff() { [ "$(conf_get "$1")" = 1 ] && echo "oui" || echo "non"; }
toggle() { [ "$(conf_get "$1")" = 1 ] && conf_set "$1" 0 || conf_set "$1" 1; }

pick_value() { # pick_value CLÉ "Titre" choix…
    local key="$1" title="$2" v
    shift 2
    v="$(printf '%s\n' "$@" | tools_pick "$title" "Actuel : $(conf_get "$key")")"
    [ -n "$v" ] && conf_set "$key" "${v%%  *}"
}

# ---------- réglages ----------
settings_menu() {
    while :; do
        local c
        c="$(
            printf '%s\n' \
                "↩  Retour" \
                "󰐊  Après la capture : $(conf_get SHOT_AFTER)" \
                "󰅇  Presse-papiers : $(conf_get SHOT_COPY)" \
                "󰈟  Format : $(conf_get SHOT_FORMAT) (qualité $(conf_get SHOT_QUALITY))" \
                "󰆓  Garder le fichier : $(onoff SHOT_SAVE)" \
                "󰉋  Dossier : $(conf_get SHOT_DIR | sed "s|^$HOME|~|")" \
                "󰑕  Nom : $(conf_get SHOT_SUBDIR)/$(conf_get SHOT_NAME)" \
                "󰃣  Effet : $(conf_get SHOT_EFFECT)" \
                "󰩬  Sélection de zone : $(conf_get SHOT_REGION_UI)" \
                "󰔛  Délai par défaut : $(conf_get SHOT_DELAY) s" \
                "󰇀  Curseur visible : $(onoff SHOT_CURSOR)" \
                "󰗹  Figer l'écran (Hyprland) : $(onoff SHOT_FREEZE)" \
                "󰕾  Son : $(onoff SHOT_SOUND)" \
                "󰅧  Upload : $(conf_get SHOT_UPLOAD)" \
                "󰌷  Copier le lien après upload : $(onoff SHOT_UPLOAD_COPY)" \
                "󰷈  Éditer shot.conf" \
                "󰑓  Réinitialiser" \
            | tools_pick "󰒓 Réglages capture"
        )"
        case "$c" in
            "" | *Retour*) return ;;
            *"Après la capture"*)
                local p
                p="$(printf '%s\n' \
                    "copy notify  — copie instantanée" \
                    "annotate copy notify  — annoter, puis copier" \
                    "copy annotate notify  — copier, puis annoter" \
                    "copy pin notify  — copier + épingler" \
                    "copy upload notify  — copier + envoyer (lien)" \
                    "upload notify  — envoyer seulement" \
                    "notify  — ne rien copier" \
                    "Personnalisé…" \
                    | tools_pick "󰐊 Tâches" "Exécutées dans l'ordre · actuel : $(conf_get SHOT_AFTER)")"
                case "$p" in
                    "") ;;
                    Personnalisé*)
                        p="$(tools_ask "copy annotate upload ocr pin open notify" "$(conf_get SHOT_AFTER)")"
                        [ -n "$p" ] && conf_set SHOT_AFTER "$p"
                        ;;
                    *) conf_set SHOT_AFTER "${p%%  —*}" ;;
                esac
                ;;
            *Presse-papiers*) pick_value SHOT_COPY "󰅇 Presse-papiers" \
                "image  — l'image" "path  — le chemin du fichier" "file  — le fichier (collable dans Discord, Dolphin…)" "none  — rien" ;;
            *Format*)
                pick_value SHOT_FORMAT "󰈟 Format" "png  — sans perte" "jpg  — léger" "webp  — très léger"
                [ "$(conf_get SHOT_FORMAT)" = png ] || {
                    local q
                    q="$(tools_ask "Qualité (1-100)" "$(conf_get SHOT_QUALITY)")"
                    [[ "$q" =~ ^[0-9]+$ ]] && conf_set SHOT_QUALITY "$q"
                }
                ;;
            *"Garder le fichier"*) toggle SHOT_SAVE ;;
            *Dossier*)
                local d
                d="$(zenity --file-selection --directory --title="Dossier des captures" --filename="$(conf_get SHOT_DIR)/" 2>/dev/null)"
                [ -n "$d" ] && conf_set SHOT_DIR "$d"
                ;;
            *"Nom :"*)
                local s n
                s="$(tools_ask "Sous-dossier (format date, vide = aucun)" "$(conf_get SHOT_SUBDIR)")" || continue
                n="$(tools_ask "Nom (format date : %Y %m %d %H %M %S)" "$(conf_get SHOT_NAME)")"
                conf_set SHOT_SUBDIR "$s"
                [ -n "$n" ] && conf_set SHOT_NAME "$n"
                ;;
            *Effet*) pick_value SHOT_EFFECT "󰃣 Effet" \
                "none  — aucun" "shadow  — coins arrondis + ombre + marge" "border  — liseré or" ;;
            *"Sélection de zone"*) pick_value SHOT_REGION_UI "󰩬 Sélection" \
                "native  — UI niri / écran figé sous Hyprland" "slurp  — slurp partout (mémorise la zone pour « Dernière zone »)" ;;
            *Délai*) pick_value SHOT_DELAY "󰔛 Délai" "0" "3" "5" "10" ;;
            *Curseur*) toggle SHOT_CURSOR ;;
            *Figer*) toggle SHOT_FREEZE ;;
            *"Son :"*) toggle SHOT_SOUND ;;
            *"Upload :"*)
                pick_value SHOT_UPLOAD "󰅧 Upload" \
                    "none  — désactivé" "catbox  — catbox.moe (public, permanent)" "0x0  — 0x0.st (public, expire)" "custom  — ta commande"
                if [ "$(conf_get SHOT_UPLOAD)" = custom ]; then
                    local cmd
                    cmd="$(tools_ask "Commande (%f = fichier, doit afficher l'URL)" "$(conf_get SHOT_UPLOAD_CMD)")"
                    [ -n "$cmd" ] && conf_set SHOT_UPLOAD_CMD "$cmd"
                fi
                ;;
            *"Copier le lien"*) toggle SHOT_UPLOAD_COPY ;;
            *Éditer*) tools_term "shot.conf" "\${EDITOR:-nvim} '$CONF'"; return ;;
            *Réinitialiser*)
                tools_confirm "Remettre les réglages par défaut ?" && rm -f "$CONF" && "$SHOT" init
                ;;
        esac
    done
}

# ---------- historique ----------
history_menu() {
    [ -s "$HIST" ] || { tools_notify "Historique" "Aucune capture pour l'instant"; return; }
    local sel n line f url act
    sel="$(
        tac "$HIST" | head -n 60 | awk -F'\t' '{
            cmd = "date -d @" $1 " +\"%d/%m %H:%M\""; cmd | getline d; close(cmd)
            n = split($3, p, "/"); gone = (system("test -e \"" $3 "\"") ? " (supprimé)" : "")
            printf "%d │ %s · %-7s · %s%s%s\n", NR, d, $2, p[n], ($4 != "" ? "  󰌷" : ""), gone
        }' | tools_pick "󰋚 Historique"
    )"
    [ -z "$sel" ] && return
    n="${sel%% │*}"
    line="$(tac "$HIST" | sed -n "${n}p")"
    IFS=$'\t' read -r _ _ f url <<<"$line"
    [ -e "$f" ] || { tools_notify "Historique" "Fichier introuvable : $f" dialog-error; return; }

    act="$(
        {
            printf '%s\n' "󰅇  Copier l'image" "󰆏  Copier le chemin"
            [ -n "$url" ] && printf '%s\n' "󰌷  Copier le lien"
            printf '%s\n' "󰏫  Annoter" "󰐃  Épingler à l'écran" "󰈈  Ouvrir" "󰉋  Ouvrir le dossier" "󰒨  OCR" "󰅧  Envoyer (upload)" "󰆴  Supprimer"
        } | tools_pick "󰋚 ${f##*/}"
    )"
    case "$act" in
        *"Copier l'image"*) magick "$f" png:- | wl-copy --type image/png ;;
        *"Copier le chemin"*) printf '%s' "$f" | wl-copy ;;
        *"Copier le lien"*) printf '%s' "$url" | wl-copy ;;
        *Annoter*) tools_spawn "satty --filename '$f' --output-filename '$f' --early-exit" ;;
        *Épingler*) tools_spawn "python3 '$TOOLS_DIR/shot_pin.py' '$f'" ;;
        *"Ouvrir le dossier"*) xdg-open "${f%/*}" >/dev/null 2>&1 & ;;
        *Ouvrir*) xdg-open "$f" >/dev/null 2>&1 & ;;
        *OCR*)
            local text
            text="$(tesseract "$f" - -l "$(tesseract --list-langs 2>/dev/null | grep -xE 'fra|eng|spa|jpn' | paste -sd+)" 2>/dev/null | sed -e 's/[[:space:]]*$//')"
            [ -n "$text" ] && printf '%s' "$text" | wl-copy && tools_notify "OCR · copié" "$(printf '%s' "$text" | head -c 300)" \
                || tools_notify "OCR" "Aucun texte détecté"
            ;;
        *Envoyer*) exec "$SHOT" upload-file "$f" ;;
        *Supprimer*) tools_confirm "Supprimer ${f##*/} ?" && rm -f -- "$f" && tools_notify "Historique" "Capture supprimée" ;;
    esac
}

# ---------- menu principal ----------
CHOICE="$(
    printf '%s\n' \
        "↩  Retour au hub" \
        "󰹞  Zone (sélection)" \
        "󰖯  Fenêtre active" \
        "󰊠  Écran entier" \
        "󰍺  Tous les écrans" \
        "󰆓  Dernière zone (refaire)" \
        "󰔛  Capture avec délai…" \
        "󰏫  Zone → annoter avant de copier" \
        "󰐃  Zone → épingler à l'écran" \
        "󰅧  Zone → envoyer + copier le lien" \
        "󰒨  OCR d'une zone → presse-papiers" \
        "󰐲  Lire un QR code (zone)" \
        "󰋚  Historique" \
        "󰏆  Annoter la dernière capture (satty)" \
        "󰅭  Vidéo : enregistrer (wf-recorder)" \
        "󰒓  Réglages" \
    | tools_pick "󰹞 Captures"
)"

[ -z "$CHOICE" ] && exit 0

case "$CHOICE" in
    *Retour*) tools_menu_hub ;;

    *"Zone (sélection)"*) shot region ;;
    *"Fenêtre"*) shot window ;;
    *"Écran entier"*) shot full ;;
    *"Tous les écrans"*) shot all ;;
    *"Dernière zone"*) shot last ;;
    *"avec délai"*)
        D="$(printf '%s\n' "3" "5" "10" | tools_pick "󰔛 Délai (s)")"
        [ -z "$D" ] && exit 0
        M="$(printf '%s\n' "region  — zone" "window  — fenêtre" "full  — écran" | tools_pick "󰔛 Capturer")"
        [ -n "$M" ] && shot "${M%%  *}" -d "$D"
        ;;
    *"annoter avant"*) shot region -a "annotate copy notify" ;;
    *"épingler"*) shot region -a "copy pin" ;;
    *"envoyer + copier"*) shot region -u ;;
    *"OCR d'une zone"*) shot ocr ;;
    *"QR code"*) shot qr ;;
    *Historique*) history_menu ;;

    *"Annoter la dernière"*)
        F="$(tac "$HIST" 2>/dev/null | cut -f3 | while read -r p; do [ -e "$p" ] && { echo "$p"; break; }; done)"
        [ -n "$F" ] || F="$(tools_last_screenshot)"
        if [ -z "$F" ]; then
            tools_notify "Annotation" "Aucune capture trouvée" dialog-error
            exit 0
        fi
        satty --filename "$F" --output-filename "$F" --early-exit >/dev/null 2>&1 &
        ;;

    *"Vidéo"*)
        if pgrep -x wf-recorder >/dev/null 2>&1; then
            pkill -INT -x wf-recorder
            tools_notify "Vidéo" "Enregistrement arrêté (~/Videos)"
        else
            GEOM="$(slurp)" || exit 0
            [ -z "$GEOM" ] && exit 0
            mkdir -p "$HOME/Videos"
            OUT="$HOME/Videos/$(date +capture_%Y-%m-%d_%H-%M-%S).mkv"
            wf-recorder -g "$GEOM" -f "$OUT" >/dev/null 2>&1 &
            tools_notify "Vidéo" "Enregistrement démarré — relance pour arrêter" "$OUT"
        fi
        ;;

    *Réglages*) settings_menu; exec "$0" ;;
esac
