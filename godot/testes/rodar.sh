#!/bin/bash
# Confere os scripts sem janela; se estiverem certos, tira as fotos e mede. uso: testes/rodar.sh pasta ["rua,sala" ou ""] [opções do godot]
G="$HOME"/Ferramentas/godot-4.8/Godot_v4.8-stable_win64_console.exe
D="$(cd "$(dirname "$0")/.." && pwd -W)"; mkdir -p "$1"
E=$(timeout 20 $G --headless --path "$D" --quit-after 20 2>&1 | grep -E "ERROR|WARNING|at:" | sort | uniq | head -20)
if [ -n "$E" ]; then echo "$E"; exit 1; fi
P="$1"; SO="$2"; shift; shift
timeout 45 $G --path "$D" --resolution 1280x720 "$@" -- --teste=res://testes/fotos.gd --pasta="$P" --so="$SO" 2>&1 | grep -v "^$" | awk '!v[$0]++' | head -40
