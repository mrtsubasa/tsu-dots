<div align="center">

# ◆ Tsubasa Catalyst

**Rice Hyprland / niri + Quickshell, du cyber-anime au verre façon macOS, entièrement en français.**

Hyprland 0.57 (config Lua) · niri · Quickshell · thèmes appliqués en direct · CachyOS / Arch

![Bureau](./.data/assets/screenshots/desktop.webp)

</div>

> Basé sur [lyne-dots](https://github.com/caioax/lyne-dots) de caioax, puis largement réécrit : le shell **Catalyst** (`quickshell/.config/quickshell/catalyst/`) remplace la barre d'origine.

---

## 📸 Aperçu

<table>
  <tr>
    <td width="50%"><img src="./.data/assets/screenshots/glance.webp" alt="Glance"><br><b>Glance</b> — clic sur l'horloge : heure, calendrier, télémétrie, média, météo</td>
    <td width="50%"><img src="./.data/assets/screenshots/control.webp" alt="Centre de contrôle"><br><b>Centre de contrôle</b> — réseau, Bluetooth, True Tone, énergie, mode visio, VPN, volumes, notifications</td>
  </tr>
  <tr>
    <td><img src="./.data/assets/screenshots/launcher.webp" alt="Launcher"><br><b>Launcher</b> — applis, projets, <code>=</code> calcul, <code>&gt;</code> terminal, <code>:</code> commandes Catalyst</td>
    <td><img src="./.data/assets/screenshots/studio.webp" alt="Studio"><br><b>Studio</b> — thèmes, fonds d'écran, barre, dock, widgets du bureau, profils</td>
  </tr>
  <tr>
    <td><img src="./.data/assets/screenshots/sysmon.webp" alt="Moniteur système"><br><b>Moniteur système</b> — CPU, RAM, GPU, disque, réseau, top processus</td>
    <td><img src="./.data/assets/screenshots/power.webp" alt="Session"><br><b>Session</b> — verrouiller, veille, redémarrer, UEFI, extinction programmée, mises à jour</td>
  </tr>
</table>

---

## 🍎 Thème Apple Glass

Un thème complet façon macOS, à choisir dans **Studio → Thèmes** (et à quitter en un clic) :

- **Vrai verre dépoli** : le shell envoie au compositeur la forme exacte de chaque surface (protocole `ext-background-effect`, niri 26.04+) — barre, panneaux, notifications, OSD, dock, vue d'ensemble, widgets du bureau. Les règles niri sont écrites dans `~/.config/niri/glass.kdl` seulement quand un thème verre est actif.
- **Palette système** macOS (gris, bleu `#0A84FF`), propagée à GTK, Qt/KDE, rofi, hyprlock et aux terminaux.
- **Interfaces repensées** : notifications en cartes séparées (actions et × au survol), Sono en listes groupées façon Réglages, Arsenal en trois colonnes façon Finder, tuiles rondes du centre de contrôle, titres de section discrets.
- **Fenêtres niri** : filet clair au lieu de l'anneau néon, grande ombre douce, terminaux et Vesktop floutés.

Les autres thèmes gardent exactement leur look d'origine : tout le verre est conditionné au pack d'identité (`chrome.glassBlur`).

---

## 🖼️ Fonds d'écran d'exemple

Installés dans `catalyst/wallpapers/sfw/` au premier lancement, à côté de ta propre bibliothèque. Sources dans [CREDITS.md](.data/wallpapers/catalyst/CREDITS.md).

<table>
  <tr>
    <td width="33%"><img src="./.data/wallpapers/catalyst/glitch-hoodie.webp" alt="glitch-hoodie"></td>
    <td width="33%"><img src="./.data/wallpapers/catalyst/neon-city.webp" alt="neon-city"></td>
    <td width="33%"><img src="./.data/wallpapers/catalyst/night-crew.webp" alt="night-crew"></td>
  </tr>
  <tr>
    <td width="33%"><img src="./.data/wallpapers/catalyst/silver-wolf.webp" alt="silver-wolf"></td>
    <td width="33%"><img src="./.data/wallpapers/catalyst/arch-linux.webp" alt="arch-linux"></td>
    <td width="33%"><img src="./.data/wallpapers/catalyst/old-terminal.webp" alt="old-terminal"></td>
  </tr>
  <tr>
    <td width="33%"><img src="./.data/wallpapers/catalyst/night-bridge.webp" alt="night-bridge"></td>
    <td></td>
    <td></td>
  </tr>
</table>

---

## ✨ Ce qu'il y a dedans

- **Shell Catalyst** (Quickshell/QML) — barre, launcher, centre de contrôle, Studio, glance, calendrier, moniteur système, session, vue d'ensemble, dock, widgets de bureau, OSD et notifications. Tout passe par un design system commun (`kit/`, `rice/Theme`, `Tokens`, `Motion`) avec animations à ressort.
- **Thèmes en direct** — Apple Glass, Catalyst Dark, Silver Protocol, Neon Pulse, les palettes classiques (Tokyo Night, Catppuccin, Dracula, Gruvbox, Nord, Rose Pine) et Material You depuis le fond d'écran (matugen). Appliqués sans redémarrage au shell, aux bordures Hyprland, à GTK 3/4, Qt/KDE (Dolphin), rofi et hyprlock.
- **Fonds d'écran** — bibliothèque avec recadrage, fonds animés, et navigateur en ligne (Wallhaven…) intégré au Studio.
- **Outils intégrés** — VPN (WireGuard/OpenVPN, ProtonVPN), machines virtuelles (libvirt), gestionnaire de paquets et dépôts, Arsenal (navigateur d'outils de sécurité BlackArch, dépôts, GitHub, crates.io, PyPI, Flatpak, Docker), micro traité + mode visio, presse-papiers, conteneurs Podman/Docker.
- **Scène caméra & stream** — compositeur de caméra virtuelle (« Catalyst Cam ») : webcam, écrans, images et **14 widgets de stream** en verre (Ça commence / Pause / Fin, cadres webcam et écran façon fenêtre macOS, chat Twitch, musique en cours, activité de l'appli au premier plan, stats du PC, horloge, réseaux, objectif, annonces, bandeau), floutés pour de vrai. Les mêmes pages servent d'overlays OBS (`catalyst/overlays/`, voir son `LISEZMOI.md`).
- **Hyprland 0.57 en Lua** — config modulaire dans `hyprland/.config/hypr/conf.d/*.lua`, workspaces dynamiques.
- **niri** — config complète en KDL (`niri/.config/niri/config.kdl`), portée sur `$HOME` : binds, règles de fenêtres, animations, panneaux Catalyst. Les sorties écrans sont isolées dans `outputs.kdl` (à adapter à tes moniteurs).
- **Terminal** — page dédiée du Studio : bannière (texte, 6 styles, couleur bleue / accent / arc-en-ciel), fastfetch, gadget à l'ouverture (Pokémon précis ou au hasard, shiny, citation, cowsay et ses personnages, bonsaï, au hasard) ; pour Alacritty, Kitty et Ghostty : police, taille, interligne, opacité, marges, curseur, historique, copie à la sélection, couleurs du terminal ou du thème du rice.
- **Profil** — carte façon réseau social (bannière, avatar, pronoms, statut, bio, site, centres d'intérêt, liens GitHub / Discord / X / YouTube / Twitch / Instagram / Bluesky / Reddit / Steam), ouverte en cliquant sur l'avatar du centre de contrôle ; les infos restent hors du dépôt (`~/.config/catalyst/profile.json`).
- **Polices** — police de l'interface, des titres et mono du rice (n'importe quelle police installée, avec aperçu), taille globale du texte, report vers les applis GTK.
- **Le reste** — Neovim (lazy.nvim, LSP), Zsh + Powerlevel10k, Tmux, Kitty, Fastfetch.

La doc détaillée du shell (surfaces, architecture, IPC, thèmes, rollback) est dans [`catalyst/README.md`](quickshell/.config/quickshell/catalyst/README.md).

---

## 🖥️ Hyprland ou niri : deux parties séparées

Le dépôt contient **deux configurations complètes**, une par compositeur, et tu peux utiliser celle que tu veux (ou les deux) — elles partagent le même shell Catalyst et les mêmes scripts :

| Partie | Dossier | Contenu |
| --- | --- | --- |
| **Hyprland** | `hyprland/` | `hyprland.conf` + modules `conf.d/*.conf` / `*.lua`, `hypridle`, `hyprlock`, UWSM |
| **niri** | `niri/` | `config.kdl` (KDL), `keyboard.kdl` (clavier), `outputs.kdl` (écrans), `scripts/` (menus, captures, audio…) |

- La partie **Hyprland** est liée à `~/.config/hypr` + `~/.config/uwsm`.
- La partie **niri** est liée à `~/.config/niri` (`config.kdl`, `keyboard.kdl`, `outputs.kdl`, `scripts/`).
- Stow installe les deux sans conflit : le shell Quickshell (`quickshell/`) est commun, seules les configs de compositeur diffèrent.
- **niri** : adapte `niri/.config/niri/outputs.kdl` à tes écrans (`niri msg outputs` pour les noms). Un `output` pour un écran absent est simplement ignoré, donc ça fonctionne même sans le modifier.

Les deux configs sont **portables** : les chemins passent par `$HOME` (via `sh -c`), il n'y a pas de `/home/<user>` en dur.

---

## 📦 Installation

> ⚠️ **C'est ma config perso.** Elle tourne sur CachyOS avec deux écrans 1080p et suppose pas mal d'outils installés (rofi, alacritty, awww, mpvpaper…). Lis la config avant de l'installer.

**Arch et dérivées** (Arch, CachyOS, EndeavourOS, Garuda, BlackArch, Manjaro) :

```bash
git clone https://github.com/mrtsubasa/tsu-dots.git ~/.tsu-dots
cd ~/.tsu-dots
./install.sh --dry-run   # optionnel : voir ce qui sera installé
./install.sh
```

L'installeur détecte la distribution, utilise les dépôts déjà actifs (CachyOS, Chaotic-AUR, BlackArch) et passe par l'AUR pour le reste. Les catégories VM, VPN, caméra et sécurité (dépôt BlackArch) sont optionnelles. `./install.sh --check` vérifie après coup qu'il ne manque rien.

**NixOS** : flake avec modules NixOS + home-manager, **expérimental** → [`nix/README.md`](nix/README.md).

**Autres distributions** : pas de script, la liste des dépendances est dans [.install/README.md](.install/README.md#autres-distributions).

Ta bibliothèque de fonds n'est pas suivie par git (`catalyst/wallpapers/` est ignoré) : l'installeur y copie les fonds d'exemple, ajoute les tiens dans `catalyst/wallpapers/sfw/`.

**Caméra virtuelle** : la Scène caméra et OBS ont chacun leur périphérique. Avec un seul, ils se battent pour le même flux :

```bash
echo 'options v4l2loopback devices=2 video_nr=0,10 exclusive_caps=1,1 card_label="OBS Virtual Camera,Catalyst Cam"' \
  | sudo tee /etc/modprobe.d/v4l2loopback.conf
sudo modprobe -r v4l2loopback && sudo modprobe v4l2loopback
```

Les widgets de stream de la Scène caméra demandent Chromium et Playwright dans l'environnement Python de la caméra (`~/.local/share/catalyst/animenv`, `pip install playwright`).

---

## ⌨️ Raccourcis principaux

| Raccourci | Action |
| --- | --- |
| `Super + Return` / `Super + T` | Terminal |
| `` Super + ` `` | Terminal déroulant |
| `Super + E` | Neovim |
| `Super + Shift + E` | Gestionnaire de fichiers (Dolphin) |
| `Super + D` / `Super + G` | Launcher |
| `Super + Y` | Centre de contrôle |
| `Super + Shift + ,` | Studio |
| `Super + Shift + O` | Vue d'ensemble |
| `Super + X` | Presse-papiers |
| `Super + Shift + S` / `Print` | Capture zone / plein écran |
| `Super + Ctrl + M` | Couper le micro |
| `Super + Alt + V` | Mode visio |
| `Super + Alt + L` | Verrouiller |
| `Super + Alt + R` | Relancer le shell |
| `Super + Q` | Fermer la fenêtre |
| `Super + H J K L` | Focus |
| `Super + Ctrl + H / L` | Déplacer la fenêtre |
| `Super + ← / →` | Workspace précédent / suivant |
| `Super + Alt + ← / →` | Écran gauche / droite |

La liste complète est dans [`keybinds.lua`](hyprland/.config/hypr/conf.d/keybinds.lua), ou dans le launcher avec `:raccourcis`.

---

## 🔧 Tsu CLI

`tsu` gère les dotfiles depuis le terminal (chargé par `.zshrc`).

| Commande | Rôle |
| --- | --- |
| `tsu theme` | thème actuel, `list`, `set <nom>`, `auto` (Material You), `scheme light/dark` |
| `tsu state` | éditer / synchroniser `state.json` |
| `tsu migrate` | migrations (`list`, `run`, `done`) |
| `tsu update` | récupérer les mises à jour et lancer les migrations |
| `tsu git …` | git dans le dossier des dotfiles |
| `tsu reload` | recharger Quickshell |
| `tsu banner [texte]` | afficher la bannière du terminal (ou prévisualiser un autre texte) |

La bannière en lettres blocs affichée à l'ouverture d'un terminal se règle dans **Studio → Profil & interface → Bannière du terminal**.

> `tsu update` fait un `git reset --hard` avant de mettre à jour : commite tes modifications avant.

---

## 📁 Structure

Chaque dossier à la racine est un paquet Stow lié dans `$HOME`.

| Dossier | Contenu |
| --- | --- |
| `quickshell/` | shell Catalyst (`catalyst/`) + scripts Python/Bash |
| `hyprland/` | Hyprland (Lua), hypridle, hyprlock, UWSM |
| `nvim/` | Neovim |
| `zsh/`, `tmux/`, `kitty/`, `alacritty/`, `ghostty/`, `fastfetch/` | terminal |
| `theming/`, `kde/` | GTK 3/4, Qt5/6, kdeglobals |
| `local/` | scripts perso, binaire `tsu` |
| `niri/` | config niri complète (`config.kdl`), clavier (`keyboard.kdl`), sorties écrans (`outputs.kdl`) + scripts (`~/.config/niri/scripts/` : menus rofi, fonds d'écran, captures, audio…) |
| `.install/` | scripts d'installation et listes de paquets |
| `nix/`, `flake.nix` | support NixOS / home-manager (expérimental) |
| `.data/` | thèmes, templates matugen, tsu-cli, fonds par défaut |

Les clés d'API (ex. Gelbooru) vont dans `~/.config/catalyst/secrets.env`, jamais dans le dépôt.

Les réglages propres à la machine (écrans, autostart, variables, raccourcis locaux) vont dans `~/.config/hypr/local/` et ne sont pas suivis par git. Côté niri, les écrans se règlent dans `niri/.config/niri/outputs.kdl` (suivi, à adapter à ta machine).

---

## 🙏 Crédits

- [lyne-dots](https://github.com/caioax/lyne-dots) par caioax — la base de départ
- [HyprQuickFrame](https://github.com/Ronin-CK/HyprQuickFrame) — inspiration de l'outil de capture
- [caelestia](https://github.com/caelestia-dots/shell) — inspiration des animations et widgets

Licence [GPL-3.0](LICENSE).
