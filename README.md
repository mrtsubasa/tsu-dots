<div align="center">

<img src="./.data/assets/screenshots/hero.webp" alt="Tsubasa Catalyst" width="100%">

<br>

### Ton bureau Linux, en verre.

Un shell Quickshell écrit de zéro, du vrai flou compositeur,<br>
des thèmes qui changent en direct et tout en français.

<br>

[**Installer**](#-installer-en-trois-lignes) &nbsp;·&nbsp; [Découvrir](#-glance) &nbsp;·&nbsp; [Fonctionnalités](#-et-bien-plus) &nbsp;·&nbsp; [Doc du shell](quickshell/.config/quickshell/catalyst/README.md)

<br>

<img src="./.data/assets/screenshots/desktop.webp" alt="Bureau" width="100%">

</div>

<br>

<div align="center">

## 🍎 Apple Glass

**Du vrai verre dépoli, pas un effet de transparence.**<br>
Chaque module envoie sa forme exacte au compositeur (`ext-background-effect`, niri 26.04+),<br>
qui floute ce qu'il y a derrière. Un clic dans le Studio pour l'activer, un clic pour revenir.

</div>

<br>

<table>
<tr>
<td width="58%" align="center">

### ◷ Glance

<img src="./.data/assets/screenshots/glance.webp" alt="Glance">

Clic sur l'horloge. L'heure, le mois, tes ressources,<br>
la musique avec son spectre, la météo heure par heure.<br>
**Modifier les widgets** pour ajouter les tiens.

</td>
<td width="42%" align="center">

### ◉ Centre de contrôle

<img src="./.data/assets/screenshots/control.webp" alt="Centre de contrôle">

Réseau, Bluetooth, VPN, Nuit, True Tone,<br>
énergie, écran, son, notifications.<br>
Clic droit pour aller plus loin.

</td>
</tr>
</table>

<br>

<table>
<tr>
<td width="40%" align="center">

### 🎥 Caméra virtuelle

<img src="./.data/assets/screenshots/camera.webp" alt="Caméra">

Plus de 25 filtres en temps réel, dont des fonds flous<br>
ou remplacés par IA. **L'aperçu en direct** montre ce que<br>
voit Discord. Onglet Scène : webcam, écrans<br>
et 14 widgets de stream en verre.

</td>
<td width="60%" align="center">

### ✦ Studio

<img src="./.data/assets/screenshots/studio.webp" alt="Studio">

Thèmes, accents, fonds d'écran (animés ou en ligne),<br>
barre, dock, bureau, clavier, terminal, polices, profils.<br>
Tout s'applique sans rien redémarrer.

</td>
</tr>
</table>

<br>

<table>
<tr>
<td width="50%" align="center">

### ⌕ Launcher

<img src="./.data/assets/screenshots/launcher.webp" alt="Launcher">

Applis et projets. `=` calcul, `>` terminal,<br>
`:` commandes Catalyst.

</td>
<td width="25%" align="center">

### ▤ Système

<img src="./.data/assets/screenshots/sysmon.webp" alt="Moniteur système">

CPU, GPU, RAM,<br>disque, processus.

</td>
<td width="25%" align="center">

### ⏻ Session

<img src="./.data/assets/screenshots/power.webp" alt="Session">

Veille, UEFI,<br>mises à jour.

</td>
</tr>
</table>

<br>

## ✨ Et bien plus

<table>
<tr>
<td width="33%" valign="top">

**🎨 Thèmes en direct**<br>
Apple Glass, Catalyst Dark, Silver Protocol, Neon Pulse, Tokyo Night, Catppuccin, Dracula, Gruvbox, Nord, Rose Pine, et Material You tiré du fond d'écran. Ils s'appliquent aussi à GTK, Qt/KDE, rofi, hyprlock et aux terminaux.

</td>
<td width="33%" valign="top">

**🧰 Outils intégrés**<br>
VPN (WireGuard, OpenVPN, ProtonVPN), machines virtuelles, Arsenal (outils BlackArch, GitHub, PyPI, Flatpak, Docker), conteneurs, presse-papiers, captures façon ShareX.

</td>
<td width="33%" valign="top">

**🎙️ Audio & visio**<br>
Micro traité et mode visio, Sono par appli, widget vocal pour voir qui parle (Discord, TeamSpeak, Mumble), lecteur dans la barre.

</td>
</tr>
<tr>
<td valign="top">

**🧩 Widgets de bureau**<br>
Horloge, calendrier, anneaux système, images, et un compagnon IA avec sa persona, son chat et ses réactions. Les mêmes widgets peuvent aussi aller dans le Glance.

</td>
<td valign="top">

**💻 Terminal**<br>
Bannière en lettres blocs, fastfetch, gadget à l'ouverture (Pokémon, cowsay, bonsaï…). Alacritty, Kitty et Ghostty réglés depuis le Studio.

</td>
<td valign="top">

**🪟 Deux compositeurs**<br>
niri (KDL) ou Hyprland 0.57 (Lua), au choix ou les deux. Même shell, mêmes scripts, aucun chemin en dur.

</td>
</tr>
</table>

<br>

## 📦 Installer en trois lignes

```bash
git clone https://github.com/mrtsubasa/tsu-dots.git ~/.tsu-dots
cd ~/.tsu-dots
./install.sh          # --dry-run pour voir avant, --check pour vérifier après
```

Pour Arch et dérivées (CachyOS, EndeavourOS, Garuda, BlackArch, Manjaro). L'installeur utilise tes dépôts actifs, puis l'AUR. Les catégories VM, VPN, caméra et sécurité sont optionnelles.

> [!WARNING]
> C'est ma config perso (CachyOS, deux écrans 1080p). Lis-la avant de l'installer.

<details>
<summary><b>NixOS, autres distributions</b></summary>

<br>

- **NixOS** : flake avec modules NixOS + home-manager, **expérimental**. Voir [`nix/README.md`](nix/README.md).
- **Autres distributions** : pas de script, la liste des dépendances est dans [`.install/README.md`](.install/README.md#autres-distributions).

Ta bibliothèque de fonds n'est pas suivie par git (`catalyst/wallpapers/` est ignoré). Les fonds d'exemple y sont copiés au premier lancement ([crédits](.data/wallpapers/catalyst/CREDITS.md)).

</details>

<details>
<summary><b>Caméra virtuelle</b></summary>

<br>

La Scène caméra et OBS ont chacun leur périphérique :

```bash
echo 'options v4l2loopback devices=2 video_nr=0,10 exclusive_caps=1,1 card_label="OBS Virtual Camera,Catalyst Cam"' \
  | sudo tee /etc/modprobe.d/v4l2loopback.conf
sudo modprobe -r v4l2loopback && sudo modprobe v4l2loopback
```

L'aperçu en direct utilise QtMultimedia (`qt6-multimedia`, `qt6-multimedia-ffmpeg`, installés avec la catégorie caméra). Les widgets de stream demandent Chromium et Playwright dans `~/.local/share/catalyst/animenv` (`pip install playwright`). Les mêmes pages servent d'overlays OBS : voir `catalyst/overlays/LISEZMOI.md`.

</details>

<details>
<summary><b>niri ou Hyprland</b></summary>

<br>

| Partie | Dossier | Lié à | Contenu |
| --- | --- | --- | --- |
| **niri** | `niri/` | `~/.config/niri` | `config.kdl`, `keyboard.kdl`, `outputs.kdl`, `scripts/` |
| **Hyprland** | `hyprland/` | `~/.config/hypr`, `~/.config/uwsm` | config Lua (`conf.d/*.lua`), hypridle, hyprlock, UWSM |

- **niri** : adapte `outputs.kdl` à tes écrans (`niri msg outputs`). Une sortie absente est ignorée.
- **Hyprland** : les réglages propres à la machine vont dans `~/.config/hypr/local/` (non suivi).
- Le verre réel demande niri 26.04+ ; les règles sont écrites dans `~/.config/niri/glass.kdl` seulement quand un thème verre est actif.

</details>

<details>
<summary><b>Raccourcis</b></summary>

<br>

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

Liste complète : [`keybinds.lua`](hyprland/.config/hypr/conf.d/keybinds.lua), `config.kdl` pour niri, ou `:raccourcis` dans le launcher.

</details>

<details>
<summary><b>Tsu CLI</b></summary>

<br>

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
> `tsu update` fait un `git reset --hard` : commite tes modifications avant.

</details>

<details>
<summary><b>Structure du dépôt</b></summary>

<br>

Chaque dossier à la racine est un paquet Stow lié dans `$HOME`.

| Dossier | Contenu |
| --- | --- |
| `quickshell/` | shell Catalyst (`catalyst/`) + scripts Python / Bash |
| `niri/`, `hyprland/` | les deux compositeurs |
| `nvim/`, `zsh/`, `tmux/`, `kitty/`, `alacritty/`, `ghostty/`, `fastfetch/` | terminal et éditeur |
| `theming/`, `kde/` | GTK 3/4, Qt5/6, kdeglobals |
| `local/` | scripts perso, binaire `tsu` |
| `.install/` | installeur et listes de paquets |
| `nix/`, `flake.nix` | NixOS / home-manager (expérimental) |
| `.data/` | thèmes, templates matugen, fonds par défaut, captures |

Les clés d'API vont dans `~/.config/catalyst/secrets.env`, et le profil dans `~/.config/catalyst/profile.json`, jamais dans le dépôt.

</details>

<br>

<div align="center">

<sub>Parti de <a href="https://github.com/caioax/lyne-dots">lyne-dots</a> (caioax), puis réécrit en grande partie · inspirations <a href="https://github.com/caelestia-dots/shell">caelestia</a> et <a href="https://github.com/Ronin-CK/HyprQuickFrame">HyprQuickFrame</a> · licence <a href="LICENSE">GPL-3.0</a></sub>

</div>
