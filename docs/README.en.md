![Gryphon Preview samples one of every six frames at 60 FPS.](preview.svg)

[Português](../README.md) · **English** · [Download 0.1.1](https://github.com/Gryphon13/gryphon-preview/releases/tag/v0.1.1) · [Share results](https://github.com/Gryphon13/gryphon-preview/issues/new/choose)

# Gryphon Preview

**Test branch 0.1.9** · Select HD 60 before connecting to a streaming service to keep the preview during streaming. Only an already active HD 60 session can continue. The plugin never starts a stream. Network drops must be checked separately.

**Version 0.1.6** · Select **Ferramentas → Gryphon Preview… → Testar HD (60 FPS)** for a temporary trial. The new serial queue submitted 59.95 samples/s in one short Fortnite recording on an M4 MacBook Air. The longest gap was 164 ms. See the [test conditions](measurements.md#entrega-em-fila-serial-na-016). The published 0.1.1 download remains unchanged.

An experimental OBS Studio plugin for local SDR recording on Apple Silicon. Compare the standard OBS preview, a small floating preview capped at 10 FPS (or 30 FPS in local build 0.1.2), and no preview. The plugin leaves your recording frame rate setting alone. Copying and scaling video has a cost, so the small preview can be slower on some systems.

I built this for my **Clã Souza Games** setup. Sometimes my entire Mac felt sluggish during recording. I play on the TV or phone and only need an occasional look at framing. I wanted to measure how much the preview contributed.

**Early results** — All three modes tied in the first Clash Royale run. The slowdown did not occur. A common M4 defect and a performance improvement remain unconfirmed.

## Reference setup

- MacBook Air M4 with 24 GB, macOS 27.2.1, OBS 33.0.3 running natively, OpenGL, Apple VT H.264, 1080p60 SDR.
- iPhone 17 Pro Max connected over USB-C with QuickTime Player window capture. Clash Royale tested in portrait without a facecam. Brawl Stars in landscape is planned.
- GTA VI on PS5 through an Elgato 4K X to a 55-inch LG OLED C6 with USB-C capture on the Mac. Comparison with and without the built-in camera is pending.
- Bowers & Wilkins Px8 S2 for mobile and SteelSeries Arctis Nova Pro Omni Wireless for console. No particular headset, game or capture device is required.

## Try it

Requires Apple Silicon, macOS 14 or later and **OBS Studio 33.0.3** in Applications. The installer checks this exact OBS version. The plugin is ad hoc signed and has no Apple notarization. The interface is in Brazilian Portuguese.

The [experimental branch](../CONTRIBUTING.md) includes a central preview. Version 0.1.5 receives native Rec. 709 NV12 up to 1080p. In two short Fortnite tests on PS5 the renderer received about 28.3 and 39.2 updates per second in HD 30 and HD 60 respectively. Both recordings had a nominal 60 FPS timeline. [Details](measurements.md#fortnite-no-ps5) · [Version history](history/README.md) In **Ferramentas → Gryphon Preview…**, check **Abrir com este perfil** and choose **Full HD (60 FPS)**, **Prévia fluida (30 FPS)** or **HD (30 FPS)**. Existing 30 FPS settings remain unchanged. Wait for the preview to open before streaming. Auto-open is skipped in Studio Mode or during an existing stream. The 360p60 trial is temporary and preserves the saved choice if checked. HD 30 can fall back to the previous 720p BGRA path. HD 60 requires compatible NV12. The continuous preview also uses resources when idle. Choose **Padrão do OBS** to edit scenes and clear the startup preference. The comparison still uses 10 FPS.

### Original 0.1.1 release without HD

1. Quit OBS. Download **GryphonPreview-0.1.1-macOS-arm64.zip** from the [release](https://github.com/Gryphon13/gryphon-preview/releases/tag/v0.1.1). Extract the archive. Keep the plugin and scripts together.
2. Open **Instalar.command** to install for the current user. If macOS blocks the package, keep system protections enabled and review the [local build guide](../CONTRIBUTING.md). To uninstall, quit OBS and open **Remover.command**. It moves the plugin to a backup folder in Downloads.
3. In OBS, enable the preview and disable Studio Mode. Close projectors and keep streaming off. Use window or capture card input. Full-display capture can record the preview panel.
4. Choose **Tools → Gryphon Preview… → Comparar 60 s** and start a disposable local recording. Keep OBS in front and play on the phone or TV for 70 seconds. Do not pause or change scenes. Reopening the menu while the plugin is active cancels the intervention.
5. Stop recording manually. Version 0.1.1 requests a result window after stopping. This new window still needs visual validation in OBS. Reopen the menu in the same session or look for `[GryphonPreview]` in the OBS log.

**Prévia leve** shows a floating preview up to 640 pixels on its longer edge. It hides when OBS loses focus. **Sem prévia** turns off preview for local recordings and attempts to restore it afterwards. **Padrão do OBS** disarms the plugin. Automatic startup is off by default.

The first 0.1.0 comparison recorded zero late frames across all three modes (0/960, 0/960 and 0/954) and zero queue skips. These counters cannot measure system responsiveness or audio sync. See [measurement notes](measurements.md) and [contribution guide](../CONTRIBUTING.md). The plugin sends no telemetry. Please remove personal data before sharing results.

[GPL-2.0-or-later](../LICENSE) · Independent community project by Gryphon Studio. No affiliation with the OBS Project, game studios or device manufacturers.
