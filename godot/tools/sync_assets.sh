#!/usr/bin/env bash
# ينسخ مجسمات وصور اللعبة الأصلية (src/assets) لمشروع Godot — نفس الملفات بدون تكرار بالريبو
set -e
cd "$(dirname "$0")/.."
mkdir -p assets
rsync -a --delete ../src/assets/ assets/ 2>/dev/null || { rm -rf assets; cp -r ../src/assets assets; }
touch assets/.gdignore
mkdir -p textures && cp ../src/assets/tex/* textures/
cp ../build/icon.png icon.png 2>/dev/null || true
cp ../build/icon.ico icon.ico 2>/dev/null || true
