#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-or-later
set -eu
if /usr/bin/pgrep -x OBS >/dev/null 2>&1; then print -u2 'Encerre o OBS com Command + Q e tente novamente.'; exit 1; fi
bundle=GryphonPreview.plugin
dest="$HOME/Library/Application Support/obs-studio/plugins/$bundle"
if [[ ! -d "$dest" || -L "$dest" ]]; then print 'Nenhuma instalação local reconhecida.'; exit 1; fi
id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$dest/Contents/Info.plist")
[[ "$id" == br.com.gryphonstudio.preview ]] || { print -u2 'Identificador inesperado. Nada foi movido.'; exit 1; }
/bin/mkdir -p "$HOME/Downloads"
backup=$(/usr/bin/mktemp -d "$HOME/Downloads/GryphonPreview-desativado.XXXXXXXX")
/bin/mv -n "$dest" "$backup/$bundle"
print -- "Plugin removido do OBS e guardado em $backup"
