#!/bin/zsh
set -eu
cd "${0:A:h}"
F=/Applications/OBS.app/Contents/Frameworks
P="$PWD/GryphonPreview.plugin/Contents"
mkdir -p "$P/MacOS" "$P/Resources" build
cp src/Info.plist "$P/"
cp LICENSE "$P/Resources/LICENSE"
plutil -lint "$P/Info.plist"
clang -O2 -arch arm64 -mmacosx-version-min=14.0 -Wall -Wextra -Werror -fobjc-arc -fblocks -bundle -F"$F" -framework libobs "$F/obs-frontend-api.dylib" -framework AppKit -framework QuartzCore -framework AVFoundation -framework CoreVideo -framework CoreMedia -framework CoreGraphics -Wl,-rpath,@executable_path/../Frameworks src/Preview.m -o "$P/MacOS/GryphonPreview"
codesign --force --sign - --timestamp=none GryphonPreview.plugin
codesign --verify --strict --verbose=2 GryphonPreview.plugin
