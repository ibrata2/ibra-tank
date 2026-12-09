#!/usr/bin/env bash
# يفحص أخطاء كل السكربتات بدون تشغيل
cd "$(dirname "$0")/.."
for f in scripts/*.gd tools/*.gd; do
  out=$(timeout 60 /opt/godot/godot --headless --path . --check-only --script "res://$f" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR: .*\.gd" | grep -vE "autoload|Identifier not found: (Data|Save|Sfx|Art)|depended scripts|Compilation failed" | head -3)
  [ -n "$out" ] && echo "== $f" && echo "$out"
done
echo CHECK_DONE
