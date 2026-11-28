#!/usr/bin/env bash
# Fait passer tout le son du PC dans la sono de VoxMix, en pointant la sortie par
# défaut vers « VoxMix Desktop ». EasyEffects et les applis suivent la sortie par défaut.
#   on    active et le retient     off   désactive et le retient
#   auto  à l'allumage : active, sauf si désactivé la dernière fois
#   stop  à l'extinction : remet la sortie d'origine sans changer le choix
set -u
STATE="$HOME/.cache/catalyst"
PREV="$STATE/sono-prev-sink"
OFF="$STATE/sono-system-off"
PREV_MIC="$STATE/sono-prev-source"
GUARD="$STATE/sono-mic-guard.pid"
mkdir -p "$STATE"

desktop_sink() {
    pactl list sinks | awk '/^\s*(Name|Nom) ?:/ {name=$2} /Description ?: VoxMix Desktop$/ {print name; exit}'
}

enable() {
    local sink="" current
    # Le moteur vient peut-être de démarrer : sa sortie virtuelle arrive un peu après.
    for _ in $(seq 1 25); do
        sink=$(desktop_sink)
        [ -n "$sink" ] && break
        sleep 0.2
    done
    if [ -z "$sink" ]; then
        echo "sortie « VoxMix Desktop » introuvable" >&2
        return 1
    fi
    current=$(pactl get-default-sink)
    case "$current" in
        voxmix_*) ;;
        *) printf '%s\n' "$current" > "$PREV" ;;
    esac
    pactl set-default-sink "$sink"
}

restore() {
    case "$(pactl get-default-sink)" in
        voxmix_*) ;;
        *) return 0 ;;
    esac
    local prev=""
    [ -r "$PREV" ] && prev=$(cat "$PREV")
    if [ -n "$prev" ] && pactl list short sinks | awk '{print $2}' | grep -Fxq "$prev"; then
        pactl set-default-sink "$prev"
    else
        # Sortie d'origine débranchée : la première sortie matérielle fera l'affaire.
        pactl set-default-sink "$(pactl list short sinks | awk '$2 ~ /^alsa_output/ {print $2; exit}')"
    fi
}

# Le micro n'a qu'un chemin : PD200X → VoxMix → « VoxMix Micro » → applis.
# Easy Effects ne traite que la sortie (processAllInputs=false) : s'il touchait aussi au
# micro, la voix arriverait deux fois avec deux délais différents (voix « en double »).

# Applis restées sur le micro de secours d'Easy Effects → VoxMix Micro. Jamais les flux
# alsa_input : VoxMix lui-même capte le PD200X, le déplacer bouclerait le micro sur lui-même.
mic_move_apps() {
    local sources id src
    sources=$(pactl list short sources | awk '{print $1, $2}')
    pactl list short source-outputs | while read -r id src _; do
        case "$(printf '%s\n' "$sources" | awk -v i="$src" '$1 == i {print $2}')" in
            easyeffects_source) pactl move-source-output "$id" voxmix_mic 2>/dev/null ;;
        esac
    done
}

# Ancienne sentinelle (rebranchait Easy Effects toutes les 2 s) : on l'arrête si elle tourne encore.
guard_stop() {
    [ -r "$GUARD" ] && kill "$(cat "$GUARD")" 2>/dev/null
    rm -f "$GUARD"
}

# Micro par défaut sur VoxMix, pour les applis qui suivent le micro par défaut.
mic_enable() {
    local current
    guard_stop
    for _ in $(seq 1 25); do
        pactl list short sources | awk '{print $2}' | grep -Fxq voxmix_mic && break
        sleep 0.2
    done
    current=$(pactl get-default-source)
    case "$current" in
        voxmix_* | easyeffects_source) ;;
        *) printf '%s\n' "$current" > "$PREV_MIC" ;;
    esac
    pactl set-default-source voxmix_mic
    mic_move_apps
}

mic_restore() {
    guard_stop
    case "$(pactl get-default-source)" in
        voxmix_*) ;;
        *) return 0 ;;
    esac
    local prev=""
    [ -r "$PREV_MIC" ] && prev=$(cat "$PREV_MIC")
    [ -n "$prev" ] && pactl set-default-source "$prev"
}

case "${1:-}" in
    on) rm -f "$OFF"; enable ;;
    off) : > "$OFF"; restore ;;
    auto) [ -e "$OFF" ] || enable; mic_enable ;;
    stop) restore; mic_restore ;;
    guard) guard_stop ;; # ancienne commande : ne fait plus que l'arrêter
    *) echo "usage: $0 on|off|auto|stop" >&2; exit 2 ;;
esac
