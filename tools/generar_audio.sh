#!/bin/sh
# Regenera toda la música y el ambiente del juego (necesita python3 con numpy/scipy y ffmpeg).
set -e
cd "$(dirname "$0")/.."
TMP=$(mktemp -d)
python3 tools/generar_musica_mundos.py "$TMP"
python3 tools/generar_ambiente.py "$TMP"
for f in "$TMP"/*.wav; do
  n=$(basename "$f" .wav)
  case "$n" in amb_*) dst="assets/audio/ambiente/$n.ogg"; q=3 ;; *) dst="assets/audio/musica/$n.ogg"; q=4 ;; esac
  mkdir -p "$(dirname "$dst")"
  ffmpeg -loglevel error -y -i "$f" -c:a libvorbis -q:a $q "$dst"
done
rm -rf "$TMP"
echo listo
