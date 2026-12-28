#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-or-later
set -eu
cd "${0:A:h}"
fail() { print -u2 -- "$1"; exit 1; }
if /usr/bin/pgrep -x OBS >/dev/null 2>&1; then fail 'Encerre o OBS com Command + Q e tente novamente.'; fi
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' /Applications/OBS.app/Contents/Info.plist) || fail 'OBS.app não encontrado na pasta Aplicativos.'
[[ "$version" == 33.0.3 ]] || fail "Versão $version encontrada. Este protótipo foi preparado para OBS 33.0.3."
[[ "$(/usr/bin/uname -m)" == arm64 ]] || fail 'É necessário um Mac com Apple Silicon.'
bundle=GryphonPreview.plugin
folder="$HOME/Library/Application Support/obs-studio/plugins"
dest="$folder/$bundle"
[[ -d "$bundle" && ! -L "$bundle" ]] || fail "Mantenha $bundle na mesma pasta deste instalador."
/usr/bin/codesign --verify --strict "$bundle" || fail 'Falha na verificação da assinatura local.'
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$bundle/Contents/Info.plist")" == br.com.gryphonstudio.preview ]] || fail 'Identificador inesperado.'
backup=""
if [[ -e "$dest" || -L "$dest" ]]; then
    [[ -d "$dest" && ! -L "$dest" ]] || fail 'Destino inesperado. Nada foi substituído.'
    /usr/bin/codesign --verify --strict "$dest" || fail 'A instalação existente foi modificada.'
    previous=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$dest/Contents/Info.plist")
    [[ "$previous" == 0.1.0 ]] || fail "Já existe a versão $previous. Nada foi substituído."
    digest=$(/usr/bin/shasum -a 256 "$dest/Contents/MacOS/GryphonPreview" | /usr/bin/cut -d ' ' -f 1)
    [[ "$digest" == e292ad39708ca24ec571361fc6b7d483f966df98f399c5005af285d60b8db10f ]] || fail 'A versão anterior é diferente da original. Nada foi substituído.'
    /bin/mkdir -p "$HOME/Downloads"
    backup=$(/usr/bin/mktemp -d "$HOME/Downloads/GryphonPreview-0.1.0-backup.XXXXXXXX")
fi
/bin/mkdir -p "$folder"
staging=$(/usr/bin/mktemp -d "$folder/.gryphon.XXXXXXXX")
/usr/bin/ditto "$bundle" "$staging/$bundle"
/usr/bin/codesign --verify --strict "$staging/$bundle"
if [[ -n "$backup" ]]; then
    /bin/mv -n "$dest" "$backup/$bundle"
    print -- "Versão anterior guardada em $backup"
fi
if ! /bin/mv -n "$staging/$bundle" "$dest"; then
    if [[ -n "$backup" && ! -e "$dest" ]]; then /bin/mv -n "$backup/$bundle" "$dest"; fi
    fail 'Falha ao instalar. Verifique a pasta de plugins.'
fi
/bin/rmdir "$staging"
print -- 'Instalado. Abra o OBS e procure Gryphon Preview no menu Ferramentas.'
