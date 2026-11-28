#!/bin/bash
# =============================================================================
# Core Packages - Window Manager & Session
# =============================================================================
# Essential packages for the Hyprland environment to work
# =============================================================================

CORE_PACKAGES=(
    # Window Manager (config is Lua: Hyprland >= 0.57)
    "hyprland"

    # Session Management
    "uwsm"

    # Hyprland Utilities
    "hypridle"        # idle / screen off
    "hyprlock"        # lock screen
    "hyprpicker"      # color picker
    "hyprsunset"      # night light
    "hyprpolkitagent" # Polkit agent
    "polkit-kde-agent" # Polkit agent started by autostart.lua

    # Display
    "nwg-displays"    # Monitor configuration tool

    # XDG & Portal
    "xdg-desktop-portal-hyprland"
    "xdg-desktop-portal-gtk"
    "xdg-user-dirs-gtk"
    "xdg-utils"
    "qt5-wayland"
    "qt6-wayland"

    # niri (deuxième compositeur, config complète dans niri/)
    "niri"
    "xwayland-satellite"       # applis X11 sous niri
    "xdg-desktop-portal-gnome" # partage d'écran sous niri
    "xdg-desktop-portal-wlr"   # portail wlroots (fallback)
    "swaybg"                   # fond d'écran niri
    "wlr-randr"                # gestion des sorties niri
)

CORE_AUR_PACKAGES=(
    # No mandatory AUR packages for core
)
