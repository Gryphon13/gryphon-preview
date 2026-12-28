#!/bin/zsh
set -eu
cd "${0:A:h}"
F=/Applications/OBS.app/Contents/Frameworks
mkdir -p build
clang -O2 -Wall -Wextra -Werror -arch arm64 -F"$F" -framework libobs -Wl,-rpath,"$F" tests/video.c -o build/video
./build/video
clang -O2 -Wall -Wextra -Werror -arch arm64 -fobjc-arc -fblocks -framework AppKit -framework CoreGraphics tests/session.m -o build/session
./build/session
