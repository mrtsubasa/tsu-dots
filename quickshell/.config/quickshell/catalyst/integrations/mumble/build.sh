#!/bin/sh
# Compile et installe le plugin Mumble « Catalyst Voice ».
# Ensuite : Mumble → Configurer → Plugins → cocher « Catalyst Voice ».
set -e
cd "$(dirname "$0")"
dest="${XDG_DATA_HOME:-$HOME/.local/share}/Mumble/Mumble/Plugins"
cc -std=c11 -O2 -Wall -Wextra -fPIC -shared -fvisibility=hidden -D_GNU_SOURCE \
	-o libcatalyst_voice.so catalyst_voice.c -lpthread
mkdir -p "$dest"
install -m 644 libcatalyst_voice.so "$dest/libcatalyst_voice.so"
rm -f libcatalyst_voice.so
echo "installé : $dest/libcatalyst_voice.so"
