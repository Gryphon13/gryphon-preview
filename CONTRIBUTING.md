# Como contribuir / Contributing

Abra uma [issue](https://github.com/Gryphon13/gryphon-preview/issues/new/choose) em português ou inglês. Informe as versões, o caminho de captura, os três números e a sensação de uso. Não publique registros inteiros, endereços de e-mail, caminhos pessoais, chaves de transmissão ou gravações da sua casa.

Issues and pull requests in Portuguese or English are welcome. Include steps to reproduce, expected and actual behavior, and any test results. Remove private details. Contributions are licensed under GPL-2.0-or-later.

## Compilar no Mac / Local build

Use an Apple Silicon Mac running macOS 14 or newer with Xcode command line tools and the native OBS 33.0.3 application at `/Applications/OBS.app`. Review the scripts before running them. The build links to your installed OBS libraries and signs the resulting bundle locally.

```sh
git clone https://github.com/Gryphon13/gryphon-preview.git
cd gryphon-preview
git switch preview/hd-nv12
./build.sh
./test.sh
```

Para reproduzir a versão publicada, use `git switch --detach v0.1.1` no lugar da seleção da branch de testes. Se já houver um plugin instalado, use `./Remover.command` com o OBS fechado para guardar um backup antes de instalar a versão de teste. Para instalar, feche o OBS e execute `./Instalar.command`. Para remover, feche o OBS e execute `./Remover.command`. O pacote fica em `~/Library/Application Support/obs-studio/plugins/GryphonPreview.plugin`.

The commands above build the experimental branch. Use tag v0.1.1 to reproduce the release. Use the removal script to back up a previous installation before installing an experimental build. Quit OBS before running either installer or removal script. The installer preserves the original 0.1.0 binary when recognized and refuses to overwrite other builds. Backups go to Downloads. Do not turn off Gatekeeper.

## Tests

- `tests/pacing.c` checks interval accounting, histogram boundaries and visibility changes. `tests/delivery.m` uses a simulated renderer to check backpressure, occlusion, shutdown and burst coalescing. Run both locally with `./test.sh`.
- `tests/nv12.c` checks the pixel buffer pool, strides, color ranges, contention and newest-frame policy.
- `tests/session.m` uses a simulated clock, OBS frontend and display to check mode transitions, cancellation, timeout, preview restoration and report delivery. GitHub Actions also checks the shell scripts, plist and Objective-C syntax. This job does not launch OBS.
- `tests/video.c` loads the plugin with the installed libobs, then feeds synthetic NV12 frames to full-rate and scaled consumers. Because there is no GUI frontend, the loader can report missing menu and event callbacks. The assertions exercise frame delivery and the scaler separately from the GUI. No recording is encoded.
- For UI changes, test a disposable SDR recording in OBS. Verify the panel, cancellation, stop, returning to the native preview and starting a second recording. Report which checks you actually ran. Check [the measurement method](docs/measurements.md) before making performance claims.

## Code map

| File | Responsibility |
| --- | --- |
| [Preview.m](src/Preview.m) | OBS callbacks, AppKit panels, timers and comparisons |
| [core.h](src/core.h) | Sample size, frame divisor, phases and counters |
| [nv12.h](src/nv12.h) | NV12 mailbox and Core Video buffer pool |
| [delivery.h](src/delivery.h) | HD 60 serial consumer and recording snapshots |
| [pacing.h](src/pacing.h) | Fixed-size submission interval histogram |
| [layout.h](src/layout.h) | Locate the preview area in the OBS window |
| [frames.h](src/frames.h) | Single-frame buffer between video and UI threads |
| [obs33.h](src/obs33.h) | Small public C ABI subset pinned to OBS 33.0.3 |

Check declarations, enum values and struct layouts against the target OBS tag before supporting other versions. Keep recordings, full logs and compiled binaries out of commits. The release archive contains the binary alongside the corresponding source and build scripts.
