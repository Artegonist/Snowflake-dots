#!/usr/bin/env bash
set -euo pipefail
dir="${XDG_DATA_HOME:-$HOME/.local/share}/snowflake/gestures"
url="https://storage.googleapis.com/mediapipe-models/gesture_recognizer/gesture_recognizer/float16/1/gesture_recognizer.task"
mkdir -p "$dir"
python3 -m venv "$dir/venv" || { echo "Нужен пакет python3-venv"; exit 1; }
"$dir/venv/bin/pip" install mediapipe==1.5.0
curl -fL --retry 3 -o "$dir/model.task.part" "$url"
mv "$dir/model.task.part" "$dir/model.task"
"$dir/venv/bin/python" -c "import cv2, mediapipe"
echo "Готово. Включить: Super+G или Хаб → Настройки → Эффекты"
