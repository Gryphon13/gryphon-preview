# Como interpretar o comparativo

[Português](../README.md) · [English summary](#method-in-english)

## A pergunta

Quanto muda o atraso de renderização durante uma gravação local se o OBS parar de desenhar a prévia principal? A hipótese surgiu ao observar variações grandes entre sessões e picos na etapa `render_displays`. Esse trecho também processa outras superfícies, como projetores. O registro sozinho não identifica qual janela causou a demora.

## Método

O plugin observa os contadores acumulados do OBS durante seis blocos. Cada bloco dura cerca de 10 segundos. Ele descarta os primeiros 2 segundos de cada bloco para reduzir o efeito das transições e mede cerca de 16 segundos ao todo por modo.

| Tempo aproximado | Modo | Intervalo usado |
| --- | --- | --- |
| 0–10 s | OBS | 2–10 s |
| 10–20 s | Leve | 12–20 s |
| 20–30 s | Sem prévia | 22–30 s |
| 30–40 s | Sem prévia | 32–40 s |
| 40–50 s | Leve | 42–50 s |
| 50–60 s | OBS | 52–60 s |

A ordem simétrica ajuda a distribuir a influência do tempo. Um temporizador da interface determina as bordas dos blocos, por isso o total de quadros pode variar. Uma demora excessiva ou um contador que retrocede interrompe a comparação.

- **Atraso de renderização** é a soma das variações de `obs_get_lagged_frames()` dividida pela soma das variações de `obs_get_total_frames()` no mesmo modo.
- **Fila** é a soma das variações de `video_output_get_skipped_frames()` na saída principal. Esse número não isola o codificador.
- A resposta do sistema, o atraso de áudio e o sinal do dispositivo precisam de observação separada. Se o QuickTime fornecer um quadro preto válido, a miniatura também pode exibi-lo.

No teste com Clash Royale em 28 de dezembro de 2026, os blocos mediram 480, 480, 480, 474, 480 e 480 quadros. Nenhum teve atraso de renderização ou salto na fila. A diferença de seis quadros entre os totais reflete o tamanho da amostra.

Para comparar máquinas, mantenha a mesma cena, jogo, câmera, codificador e resolução. Use um replay repetível se possível. Faça pelo menos duas passagens, guarde todos os resultados e repita separadamente ao trocar de fonte. Uma sequência curta não avalia o aquecimento em uma partida longa.

## Implementação

Na versão 33.0.3 do OBS, [o ciclo gráfico](https://github.com/obsproject/obs-studio/blob/33.0.3/libobs/obs-video.c#L1097-L1142) desenha a saída e as janelas. A [prévia desativada](https://github.com/obsproject/obs-studio/blob/33.0.3/libobs/obs-display.c#L237-L284) evita o desenho daquela superfície. O plugin usa a [API do frontend](https://github.com/obsproject/obs-studio/blob/33.0.3/frontend/OBSStudioAPI.cpp#L554-L566) e a [saída de vídeo bruta](https://github.com/obsproject/obs-studio/blob/33.0.3/libobs/obs.c#L3134-L3151).

O divisor é o arredondamento para cima de FPS ÷ 10. A [seleção de quadros antes da conversão](https://github.com/obsproject/obs-studio/blob/33.0.3/libobs/media-io/video-io.c#L145-L160) permite reduzir o custo da escala. A 60 FPS, um em cada seis quadros segue para a miniatura. O plugin mantém um único quadro recente e descarta a atualização se o buffer estiver ocupado. Se nenhum quadro chegar por cerca de 2,5 s, tenta restaurar a prévia.

## Method in English

Six consecutive ten-second blocks run in this order — native, lightweight, off, off, lightweight, native. The first two seconds of every block are discarded. Rendering lag is the sum of late frame deltas divided by the sum of total frame deltas per mode. Queue skips come from the main video output counter. Timer jitter can change the sample size. Neither counter directly measures desktop responsiveness, audio sync or encoder performance.

Keep inputs fixed and repeat with a replay where possible. Share ties, regressions and improvements. The first iPhone test on December 28, 2026 measured 480, 480, 480, 474, 480 and 480 frames, with no late or skipped frames in any block.
