#!/usr/bin/env bash
# تشغيل اللعبة بشاشة وهمية للفحص: tools/shot.sh --test-world=2 --out=/path.png
cd "$(dirname "$0")/.."
timeout 300 /opt/godot/godot --headless --path . --import >/dev/null 2>&1
VK_ICD_FILENAMES=${VK_ICD:-/opt/lavapipe/lvp_icd.json} timeout ${T:-300} xvfb-run -a -s "-screen 0 1600x900x24" /opt/godot/godot --path . --resolution ${RES:-1600x900} ${GARGS} -- "$@" 2>&1 | grep -E "BUILD|SHOT|SCRIPT ERROR|Parse Error|at: res|Invalid|LOG|TEST" | grep -v "^\s*$" | head -30
