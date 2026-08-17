#!/bin/bash
# forkbomb.sh — контейнеризированная fork-бомба.
# ⚠️ ТОЛЬКО ДЛЯ УЧЕБНЫХ ЦЕЛЕЙ. Запускать ТОЛЬКО с --pids-limit!

echo "[$(date '+%H:%M:%S')] starting fork bomb, my PID: $$"
echo "[$(date '+%H:%M:%S')] WARNING: без --pids-limit это выест PID-пул всего хоста"

# Классическая fork-бомба: функция ':' бесконечно порождает две свои копии в фоне.
:(){ :|:& };:

# Досюда управление не дойдёт.
echo "this line never prints"
