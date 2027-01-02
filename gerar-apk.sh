#!/bin/sh
# Gera saida/brecha.apk (Git Bash). Antes de mandar uma versão nova, suba version/code em godot/export_presets.cfg e config/version em godot/project.godot.
# Usa Godot, JDK 17 e Android SDK em ~/Ferramentas. A chave de lá é só de teste; trocar de chave obriga a desinstalar o jogo.
cd "$(dirname "$0")" || exit 1
F="$HOME/Ferramentas"; command -v cygpath >/dev/null && F="$(cygpath -m "$F")"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${CHAVE:-$F/brecha-teste.keystore}" GODOT_ANDROID_KEYSTORE_RELEASE_USER="${CHAVE_NOME:-androiddebugkey}" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${CHAVE_SENHA:-android}"
mkdir -p saida; rm -f saida/brecha.apk
"$F/godot-4.8/Godot_v4.8-stable_win64_console.exe" --headless --path godot --export-release Android ../saida/brecha.apk 2>&1 | grep ERROR
ls -l saida/brecha.apk
