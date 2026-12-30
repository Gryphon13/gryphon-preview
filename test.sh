#!/bin/zsh
set -eu
cd "${0:A:h}"
F=/Applications/OBS.app/Contents/Frameworks
mkdir -p build
clang -O2 -Wall -Wextra -Werror -arch arm64 -F"$F" -framework libobs -framework CoreMedia -framework CoreVideo -framework CoreFoundation -Wl,-rpath,"$F" tests/video.c -o build/video
./build/video
clang -O2 -Wall -Wextra -Werror -arch arm64 -fobjc-arc -fblocks -framework AppKit -framework CoreGraphics tests/session.m -o build/session
./build/session
clang -O2 -Wall -Wextra -Werror -arch arm64 -framework CoreVideo -framework CoreMedia -framework CoreFoundation tests/nv12.c -o build/nv12
./build/nv12
clang -O2 -Wall -Wextra -Werror tests/pacing.c -o build/pacing
./build/pacing
clang -O2 -Wall -Wextra -Werror -arch arm64 -fobjc-arc -fblocks -framework AVFoundation -framework CoreMedia -framework CoreVideo -framework Foundation tests/delivery.m -o build/delivery
./build/delivery
