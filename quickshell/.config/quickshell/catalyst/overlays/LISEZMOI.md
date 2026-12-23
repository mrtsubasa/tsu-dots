# Overlays OBS Catalyst (verre façon Apple)

Dossier : `~/.config/quickshell/catalyst/overlays/` (remplace `<toi>` par ton nom d'utilisateur dans les URLs).

Dans OBS : **Sources → + → Navigateur web**, laisse « Fichier local » décoché,
colle l'URL `file://` ci-dessous dans « URL », règle la taille, et vide le CSS
personnalisé d'OBS (le fond est déjà transparent).

| Overlay | URL | Taille |
|---|---|---|
| Ça commence bientôt | `file:///home/<toi>/.config/quickshell/catalyst/overlays/scene.html?mode=soon&min=5&bg=1&links=twitch.tv/ta_chaine` | 1920×1080 |
| Pause | `…/scene.html?mode=brb&bg=1` | 1920×1080 |
| Fin du live | `…/scene.html?mode=end&bg=1` | 1920×1080 |
| Cadre webcam | `…/cam.html?name=Tsu&role=streamer` | taille de ta webcam dans la scène |
| Cadre écran (fenêtre macOS) | `…/screen.html?title=Mon écran&sub=…` (`live=0`, `bar=0`) | taille de ta capture d'écran |
| Chat Twitch | `…/chat.html?channel=ta_chaine` | 460×1000 |
| Bandeau titre | `…/label.html?title=Mon titre&sub=Sous-titre&icon=🎮` | 1920×1080 |
| Musique en cours * | `…/nowplaying.html` | 520×150 |
| Activité * (appli au premier plan) | `…/activity.html?label=Sur&private=appli1,appli2` (`titles=0` : jamais de titre) | 520×150 |
| Stats du PC * | `…/stats.html?title=Mon PC&sub=CachyOS · niri` | 420×190 |
| Horloge | `…/clock.html?seconds=1` | 360×140 |
| Réseaux | `…/socials.html?links=twitch:tsu,discord:catalyst,github:mrtsubasa&every=5` | 520×90 |
| Objectif | `…/goal.html?title=Objectif follows&cur=42&max=100&unit=follows` | 560×120 |
| Annonces | `…/ticker.html?msgs=Message 1\|Message 2&badge=Info&every=7` | 1920×1080 |

\* Données en direct (musique via playerctl, CPU/GPU/RAM) fournies par la Scène
caméra du rice. Dans OBS, ces deux-là n'ont pas de source de données : seulement `demo=1`.

Paramètres utiles :
- `scene.html` : `title=…`, `sub=…`, `min=` (compte à rebours, mode soon), `bg=1` (fond dégradé ; sans, la carte se pose sur ta scène).
- `cam.html` : `live=0` cache « En direct », `radius=28` arrondi du cadre.
- `chat.html` : `max=8` bulles, `fade=60` secondes avant disparition (0 = jamais), `demo=1` messages factices pour la mise en page. Lecture anonyme du chat : aucun compte requis.

## Sans OBS : dans la Scène caméra du rice

Panneau Cam → onglet Scène → « Widgets » : chaque overlay devient un calque
(placement, opacité, réglages, « Verre réel »). Le résultat sort sur la caméra
virtuelle « Catalyst Cam », utilisable directement dans Discord. Là, le verre est
vraiment flouté : le compositeur floute la scène sous les plaques.

Limite : OBS ne floute pas ce qui est derrière une source navigateur. Le verre est
donc translucide (et réellement flouté seulement sur les écrans `bg=1`).
Après une modif d'un fichier : clic droit sur la source → « Actualiser ».
