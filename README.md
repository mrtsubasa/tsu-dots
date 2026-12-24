<div align="center">

# ◆ Tsubasa Catalyst

**Un rice Linux complet autour d'un shell Quickshell maison : du cyber-anime au verre façon macOS, entièrement en français.**

![Hyprland](https://img.shields.io/badge/Hyprland-0.57%20·%20Lua-58e1ff?style=flat-square)
![niri](https://img.shields.io/badge/niri-26.04+-a78bfa?style=flat-square)
![Quickshell](https://img.shields.io/badge/Quickshell-QML-0a84ff?style=flat-square)
![Arch](https://img.shields.io/badge/Arch%20·%20CachyOS-1793d1?style=flat-square&logo=archlinux&logoColor=white)
![Licence](https://img.shields.io/badge/licence-GPL--3.0-lightgrey?style=flat-square)

![Bureau](./.data/assets/screenshots/desktop.webp)

[Aperçu](#-aperçu) · [Fonctionnalités](#-fonctionnalités) · [Installation](#-installation) · [Raccourcis](#️-raccourcis) · [Structure](#-structure)

</div>

> Parti de [lyne-dots](https://github.com/caioax/lyne-dots) (caioax), puis réécrit en grande partie : le shell **Catalyst** (`quickshell/.config/quickshell/catalyst/`) remplace la barre d'origine et pilote tout le reste.

---

## 📸 Aperçu

<table>
  <tr>
    <td width="50%"><img src="./.data/assets/screenshots/glance.webp" alt="Glance"><br><b>Glance</b> : clic sur l'horloge, avec calendrier, ressources, média, météo et tes propres widgets</td>
    <td width="50%"><img src="./.data/assets/screenshots/control.webp" alt="Centre de contrôle"><br><b>Centre de contrôle</b> : réseau, Bluetooth, VPN, Nuit / True Tone, énergie, volumes, notifications</td>
  </tr>
  <tr>
    <td><img src="./.data/assets/screenshots/launcher.webp" alt="Launcher"><br><b>Launcher</b> : applis, projets, <code>=</code> calcul, <code>&gt;</code> terminal, <code>:</code> commandes Catalyst</td>
    <td><img src="./.data/assets/screenshots/studio.webp" alt="Studio"><br><b>Studio</b> : thèmes, fonds d'écran, barre, dock, widgets, terminal, profil</td>
  </tr>
  <tr>
    <td><img src="./.data/assets/screenshots/sysmon.webp" alt="Moniteur système"><br><b>Moniteur système</b> : CPU, RAM, GPU, disque, réseau, top processus</td>
    <td><img src="./.data/assets/screenshots/power.webp" alt="Session"><br><b>Session</b> : verrouiller, veille, redémarrer, UEFI, extinction programmée, mises à jour</td>
  </tr>
</table>

---

## ✨ Fonctionnalités

### Le shell Catalyst

Barre, launcher, centre de contrôle, Glance, Studio, calendrier, moniteur système, session, vue d'ensemble, dock, widgets de bureau, OSD et notifications. Tout repose sur un design system commun (`kit/`, `rice/Theme`, `Tokens`, `Motion`) avec des animations à ressort, et se pilote aussi en IPC (`qs ipc … call panels open <panneau>`).

### 🍎 Thème Apple Glass

Un thème macOS complet, activable et désactivable en un clic dans **Studio → Thèmes** :

- **Vrai verre dépoli.** Le shell envoie au compositeur la forme exacte de chaque surface (protocole `ext-background-effect`, niri 26.04+). Chaque module flottant a son propre flou.
- **Glance façon widgets macOS.** Cartes de verre séparées : heure, calendrier du mois, anneaux CPU / RAM / GPU / disque avec débit réseau, lecteur avec spectre cava, météo avec ciel animé et prévisions heure par heure et sur 5 jours. Le mode **Modifier les widgets** permet d'ajouter, déplacer, redimensionner ou retirer ses propres widgets (compagnons, images, calendrier…).
- **Centre de contrôle façon macOS.** Bloc connectivité (Ethernet / Wi-Fi, Bluetooth, VPN, Silence) avec pastilles rondes, modules Nuit et True Tone, carrés Énergie et Jeu, curseurs Écran et Son, lecteur compact, notifications. Les sous-pages s'ouvrent dans un module de verre.
- **Palette système** (gris, bleu `#0A84FF`) propagée à GTK, Qt/KDE, rofi, hyprlock et aux terminaux.
- **Fenêtres niri** : filet clair au lieu de l'anneau néon, grande ombre douce, terminaux et Vesktop floutés.

Les autres thèmes gardent exactement leur look d'origine : tout le verre dépend du pack d'identité (`chrome.glassBlur`).

### 🎨 Thèmes en direct

Apple Glass, Catalyst Dark, Silver Protocol, Neon Pulse, des palettes classiques (Tokyo Night, Catppuccin, Dracula, Gruvbox, Nord, Rose Pine) et Material You généré depuis le fond d'écran (matugen). Ils s'appliquent sans redémarrage au shell, aux bordures du compositeur, à GTK 3/4, Qt/KDE (Dolphin), rofi et hyprlock.

### 🎥 Caméra virtuelle & stream

- **Filtres temps réel** sur la webcam, exposés sur une caméra virtuelle « Catalyst Cam » : rendu (Cyberpunk, Noir & blanc, Retouche…), fond flou ou remplacé par IA (GPU), fond vert, dessin (Anime IA, Cartoon, Manga…), déformations et effets.
- **Aperçu en direct** dans le panneau : tu vois exactement ce que reçoivent Discord ou le navigateur.
- **Scène multi-sources** : webcam, écrans, images et **14 widgets de stream** en verre (Ça commence / Pause / Fin, cadres webcam et écran, chat Twitch, musique en cours, activité, stats du PC, horloge, réseaux, objectif, annonces, bandeau). Les calques se déplacent et se redimensionnent à la souris. Les mêmes pages servent d'overlays OBS (`catalyst/overlays/`, voir `LISEZMOI.md`).

### 🧰 Outils intégrés

VPN (WireGuard / OpenVPN, ProtonVPN), machines virtuelles (libvirt), paquets et dépôts, **Arsenal** (outils BlackArch, GitHub, crates.io, PyPI, Flatpak, Docker), micro traité et mode visio, presse-papiers, conteneurs Podman / Docker, captures façon ShareX, widget vocal (qui parle sur Discord / TeamSpeak / Mumble), compagnon IA de bureau.

### 💻 Terminal, profil, polices

- **Terminal** : bannière (texte, 6 styles, couleurs), fastfetch, gadget à l'ouverture (Pokémon, citation, cowsay, bonsaï…). Pour Alacritty, Kitty et Ghostty : police, opacité, marges, curseur et couleurs du thème.
- **Profil** : carte façon réseau social (bannière, avatar, statut, bio, liens). Les infos restent hors du dépôt, dans `~/.config/catalyst/profile.json`.
- **Polices** : interface, titres et mono, avec aperçu, taille globale et report vers GTK.
- **Le reste** : Neovim (lazy.nvim, LSP), Zsh + Powerlevel10k, Tmux, Fastfetch.

La doc technique du shell (surfaces, architecture, IPC, thèmes, rollback) est dans [`catalyst/README.md`](quickshell/.config/quickshell/catalyst/README.md).

---

## 🖼️ Fonds d'écran d'exemple

Copiés dans `catalyst/wallpapers/sfw/` au premier lancement, à côté de ta bibliothèque. Sources dans [CREDITS.md](.data/wallpapers/catalyst/CREDITS.md). Le Studio gère aussi le recadrage, les fonds animés et un navigateur en ligne (Wallhaven…).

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

## 📦 Installation

> [!WARNING]
> **C'est ma config perso.** Elle tourne sur CachyOS avec deux écrans 1080p et suppose pas mal d'outils (rofi, alacritty, awww, mpvpaper…). Lis-la avant de l'installer.

**Arch et dérivées** (Arch, CachyOS, EndeavourOS, Garuda, BlackArch, Manjaro) :

```bash
git clone https://github.com/mrtsubasa/tsu-dots.git ~/.tsu-dots
cd ~/.tsu-dots
./install.sh --dry-run   # optionnel : voir ce qui sera installé
./install.sh
./install.sh --check     # après coup : vérifier qu'il ne manque rien
```

L'installeur détecte la distribution, utilise les dépôts déjà actifs (CachyOS, Chaotic-AUR, BlackArch) et passe par l'AUR pour le reste. Les catégories VM, VPN, caméra et sécurité sont optionnelles.

- **NixOS** : flake avec modules NixOS + home-manager, **expérimental**. Voir [`nix/README.md`](nix/README.md).
- **Autres distributions** : pas de script, la liste des dépendances est dans [`.install/README.md`](.install/README.md#autres-distributions).

Ta bibliothèque de fonds n'est pas suivie par git (`catalyst/wallpapers/` est ignoré).

<details>
<summary><b>Caméra virtuelle (v4l2loopback)</b></summary>

La Scène caméra et OBS ont chacun leur périphérique, sinon ils se battent pour le même flux :

```bash
echo 'options v4l2loopback devices=2 video_nr=0,10 exclusive_caps=1,1 card_label="OBS Virtual Camera,Catalyst Cam"' \
  | sudo tee /etc/modprobe.d/v4l2loopback.conf
sudo modprobe -r v4l2loopback && sudo modprobe v4l2loopback
```

L'aperçu en direct utilise QtMultimedia (`qt6-multimedia` + `qt6-multimedia-ffmpeg`, installés avec la catégorie caméra). Les widgets de stream demandent Chromium et Playwright dans l'environnement Python de la caméra (`~/.local/share/catalyst/animenv`, `pip install playwright`).

</details>

---

## 🖥️ Hyprland ou niri

Le dépôt contient **deux configurations complètes**, une par compositeur. Elles partagent le même shell Catalyst et les mêmes scripts, et Stow installe les deux sans conflit.

| Partie | Dossier | Lié à | Contenu |
| --- | --- | --- | --- |
| **Hyprland** | `hyprland/` | `~/.config/hypr`, `~/.config/uwsm` | config Lua modulaire (`conf.d/*.lua`), hypridle, hyprlock, UWSM |
| **niri** | `niri/` | `~/.config/niri` | `config.kdl`, `keyboard.kdl`, `outputs.kdl`, `scripts/` (menus, captures, audio…) |

- **niri** : adapte `outputs.kdl` à tes écrans (`niri msg outputs` pour les noms). Une sortie absente est simplement ignorée.
- **Hyprland** : les réglages propres à la machine vont dans `~/.config/hypr/local/` (non suivi).
- Les deux configs sont **portables** : les chemins passent par `$HOME`, il n'y a aucun `/home/<user>` en dur.

---

## ⌨️ Raccourcis

| Raccourci | Action | | Raccourci | Action |
| --- | --- | --- | --- | --- |
| `Super + Return` / `T` | Terminal | | `Super + X` | Presse-papiers |
| `` Super + ` `` | Terminal déroulant | | `Super + Shift + S` / `Print` | Capture zone / plein écran |
| `Super + E` | Neovim | | `Super + Ctrl + M` | Couper le micro |
| `Super + Shift + E` | Dolphin | | `Super + Alt + V` | Mode visio |
| `Super + D` / `G` | Launcher | | `Super + Alt + L` | Verrouiller |
| `Super + Y` | Centre de contrôle | | `Super + Alt + R` | Relancer le shell |
| `Super + Shift + ,` | Studio | | `Super + Q` | Fermer la fenêtre |
| `Super + Shift + O` | Vue d'ensemble | | `Super + H J K L` | Focus |
| `Super + ← / →` | Workspace précédent / suivant | | `Super + Ctrl + H / L` | Déplacer la fenêtre |
| `Super + Alt + ← / →` | Écran gauche / droite | | | |

La liste complète est dans [`keybinds.lua`](hyprland/.config/hypr/conf.d/keybinds.lua) (ou `config.kdl` pour niri), et dans le launcher avec `:raccourcis`.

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
| `tsu banner [texte]` | afficher (ou prévisualiser) la bannière du terminal |

> [!CAUTION]
> `tsu update` fait un `git reset --hard` avant de mettre à jour : commite tes modifications d'abord.

---

## 📁 Structure

Chaque dossier à la racine est un paquet Stow lié dans `$HOME`.

| Dossier | Contenu |
| --- | --- |
| `quickshell/` | shell Catalyst (`catalyst/`) + scripts Python / Bash |
| `hyprland/` | Hyprland (Lua), hypridle, hyprlock, UWSM |
| `niri/` | config niri + scripts |
| `nvim/` | Neovim |
| `zsh/`, `tmux/`, `kitty/`, `alacritty/`, `ghostty/`, `fastfetch/` | terminal |
| `theming/`, `kde/` | GTK 3/4, Qt5/6, kdeglobals |
| `local/` | scripts perso, binaire `tsu` |
| `.install/` | scripts d'installation et listes de paquets |
| `nix/`, `flake.nix` | support NixOS / home-manager (expérimental) |
| `.data/` | thèmes, templates matugen, tsu-cli, fonds par défaut |

Les clés d'API (ex. Gelbooru) vont dans `~/.config/catalyst/secrets.env`, jamais dans le dépôt.

---

## 🙏 Crédits

- [lyne-dots](https://github.com/caioax/lyne-dots) par caioax : la base de départ
- [HyprQuickFrame](https://github.com/Ronin-CK/HyprQuickFrame) : inspiration de l'outil de capture
- [caelestia](https://github.com/caelestia-dots/shell) : inspiration des animations et widgets

Licence [GPL-3.0](LICENSE).
