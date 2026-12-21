#!/bin/bash
# Généré par le Studio Catalyst (session-helper.py). Ne pas éditer à la main.
pkill -x hypridle 2>/dev/null
pkill -x swayidle 2>/dev/null
sleep 0.2
exec swayidle -w \
  timeout 300 'brightnessctl -s set 10%' resume 'brightnessctl -r' \
  timeout 600 "pidof hyprlock >/dev/null || hyprlock" \
  timeout 900 '/home/tsu/.config/niri/scripts/idle-dpms.sh off' resume '/home/tsu/.config/niri/scripts/idle-dpms.sh on' \
  timeout 1800 'systemctl suspend' \
  before-sleep "pidof hyprlock >/dev/null || hyprlock"
