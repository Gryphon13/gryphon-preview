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

## NV12 direto no Mac

Em SDR Rec. 709 NV12 de até 1920 × 1080 ou 1080 × 1920, a versão 0.1.5 pede ao libobs exatamente o formato de saída. O callback copia os dois planos para um buffer reutilizável. A interface troca o buffer pelo mais recente e entrega a imagem ao AVSampleBufferDisplayLayer. A prévia não precisa da conversão para BGRA a cada quadro. A imagem continua sendo redimensionada ao tamanho do visor.

O callback usa uma tentativa de adquirir o bloqueio e pode descartar um quadro da prévia se o buffer estiver ocupado. O pool limita as alocações a cinco buffers. Não há uma fila crescente de imagens no plugin. O modo de 30 FPS solicita um quadro em cada dois de uma saída de 60 FPS. A opção de 60 FPS solicita todos. A apresentação depende também do ritmo do monitor e da visibilidade da janela.

O registro **Durante gravação** conta entregas ao renderizador, sem confirmar quantos quadros distintos o painel físico exibiu. O registro **Somente gravação** mede a diferença entre os contadores do início e do fim da gravação contínua. Para medir, mantenha a mesma prévia, sem pausa ou troca de modo. A linha do OBS ao encerrar a prévia inclui também os intervalos com a gravação parada. A taxa nominal do arquivo pode permanecer em 60 FPS mesmo quando há repetições.

O teste sintético usa NV12 com uma barra móvel. O teste do pool cobre stride, saturação, descarte, crominância e reutilização, sem medir a composição na tela. Mensagens sobre callbacks do frontend indisponíveis durante a carga isolada do libobs são esperadas. O teste de sessão simula o frontend separadamente.

## Fortnite no PS5

Testes locais de 30 de dezembro de 2026. MacBook Air M4 de 24 GB, OBS 33.0.3, Elgato 4K X, saída 1920 × 1080 a 60 FPS, SDR Rec. 709 parcial, sem facecam. O jogo continuou na TV. O áudio da base SteelSeries chegou pela entrada analógica. Cada modo foi medido uma vez, primeiro HD 30 e depois HD 60.

| Modo 0.1.5 | Intervalo de gravação | Entregas ao renderizador da prévia | Atrasos de renderização do OBS | Saltos na fila durante a gravação |
| --- | ---: | ---: | ---: | ---: |
| HD 30 | 108,30 s | 3.066 (28,3/s) | 4 de 6.498 | 39 (aprox. 0,60%) |
| HD 60 | 107,73 s | 4.224 (39,2/s) | 6 de 6.464 | 29 (aprox. 0,45%) |

Os denominadores são as variações dos contadores observados pelo plugin. O contador próprio da saída do OBS registrou uma tentativa a menos na segunda amostra. Os dois MOV continham vídeo H.264 em 1080p60 e três trilhas AAC. O estado térmico consultado no macOS ficou nominal nas amostras. Não medimos a temperatura interna do chip.

Para comparar com a 0.1.4, o contador mais amplo, incluindo o tempo de prévia antes e depois de gravar, registrou 475/7.553 (6,3%) em HD 720p30 na versão anterior, 40/7.808 (0,5%) em HD 30 e 33/8.107 (0,4%) em HD 60 na 0.1.5. Não misture essas janelas com as linhas da tabela. O conteúdo, a atividade de outros aplicativos e o estado inicial do Mac variaram. As amostras curtas não demonstram superioridade do modo de 60 FPS, estabilidade em partidas longas ou defeito específico da família M4.
