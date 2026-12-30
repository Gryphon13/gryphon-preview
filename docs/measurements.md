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

Uma amostra adicional da 0.1.5 com **saída e prévia a 30 FPS** teve 3.159 entregas em 109,65 s (28,8/s), 0 atrasos em 3.290 tentativas e 6 saltos na fila. A saída diferente impede uma comparação direta com 1080p60.

## Entrega em fila serial na 0.1.6

O teste temporário HD 60 passou a entregar a imagem ao renderizador quando o libobs envia um quadro. Uma fila serial trabalha fora da interface. Enquanto uma entrega está em curso, um único aviso pode ficar pendente. Novos quadros substituem o último quadro à espera. Quando o OBS está oculto, o callback pula a cópia após a detecção pelo temporizador da interface. O HD 30 continua ligado à atualização da tela. Nenhuma dessas opções muda a saída do PS5.

Fortnite em 30 de dezembro de 2026, no mesmo Mac e com a mesma configuração de captura 1080p60 descrita acima. O perfil reabriu em HD 30 e o HD 60 foi ativado manualmente para a sessão.

| Medida | Resultado |
| --- | --- |
| Entregas ao renderizador durante a gravação | 5.312 em 88,60 s (59,95/s) |
| Intervalos entre entregas | p95 até 32 ms, p99 até 34 ms, máximo 164,46 ms |
| Intervalos superiores a 33,33 ms | 61 |
| Renderizador ocupado | 4 ocorrências |
| Sem buffer novo, falhas de criação, entradas ocultas, avisos agrupados | 0 em cada contador |
| Renderização do OBS | 0 atrasos em 5.316 tentativas pelo plugin |
| Fila de vídeo do OBS | 29 saltos (aprox. 0,55% das tentativas) |
| Estado térmico do macOS | Nominal nas 16 amostras, em intervalos de aproximadamente 5 s |
| Uso médio do sistema nas amostras | CPU 51,8%, GPU 71,5% |
| Arquivo local | H.264, 1920 × 1080, 5.306 quadros em 88,43 s, 60 FPS, três trilhas AAC |

A prévia pareceu fluida e o usuário relatou que o Mac respondeu normalmente. O decodificador leu os 5.306 quadros sem erros. A comparação do brilho a cada 12 pixels nos dois eixos encontrou 8 pares consecutivos iguais na amostra e 245 quase iguais, incluindo os iguais (diferença média inferior a 0,1 em 255). Movimento reduzido também pode gerar essa semelhança. Esses números não identificam sozinhos quadros perdidos.

O histograma usa o relógio monotônico após a entrega, com limites superiores em milissegundos e 251 para valores superiores a 250 ms. As entregas físicas da tela não foram medidas. Um intervalo de oclusão detectada interrompe a série. Compare modos mantendo o visor visível. A média inclui o tempo de gravação inteiro. A taxa de saltos na fila foi um pouco maior que na amostra HD 60 anterior (0,45%). As partidas e a carga de outros aplicativos variaram. Este ensaio curto não demonstra estabilidade em sessões longas.

### Conferência dos trechos com pouco movimento

Uma segunda leitura do mesmo MOV, com espaçamento de 4 pixels, encontrou 12 intervalos quase estáticos perto de 00:27,3 e 13 perto de 01:07. O primeiro coincide com a tela de ressurgimento do Fortnite, com a interface do jogo desenhada sobre o fundo preto. No segundo, diante do painel de itens, a comparação de todos os pixels dos três planos YUV confirmou seis repetições consecutivas do quadro anterior, equivalentes a 100 ms. A contagem de pares iguais depende do espaçamento da amostra. O arquivo, por si só, não permite atribuir cada repetição à captura, ao jogo ou ao OBS. Para comparar versões, vale repetir o mesmo percurso com movimento contínuo.

## 0.1.7 com câmera e transmissão privada

Em 30 de dezembro de 2026, testamos Fortnite no PS5 via Elgato 4K X com o OBS 33.0.3 no MacBook Air M4 (24 GB). A câmera integrada usou a predefinição de 1920 × 1080, com recorte na cena. Ativamos a prévia HD 60 antes de iniciar cada gravação. Usamos H.264 por hardware via Apple VideoToolbox em 1080p60, com 20 Mb/s para o arquivo local e uma segunda sessão a 12 Mb/s para a transmissão privada no YouTube.

| Medida | Gravação com câmera | Gravação com câmera e live |
| --- | ---: | ---: |
| Entregas à prévia durante a gravação | 5.261 em 88,08 s (59,73/s) | 9.012 em 150,26 s (59,98/s) |
| Intervalos p95 / p99 / máximo em ms | 31 / 42 / 171,31 | 30 / 35 / 310,85 |
| Intervalos acima de 33,33 ms | 99 | 100 |
| Atrasos de renderização / tentativas pelo plugin | 0 / 5.285 | 1 / 9.016 |
| Saltos na fila de vídeo / tentativas | 118 (2,23%) | 635 (7,04%) |
| Amostras térmicas nominais | 16 de 16 | 25 de 25 |
| CPU / GPU médias do sistema nas amostras | 50,3% / 71,4% | 42,5% / 69,8% |
| Quadros H.264 no MOV / duração de vídeo | 5.274 / 87,90 s | 9.002 / 150,03 s |

Na janela da live, que durou 146,99 s dentro da segunda gravação, a prévia recebeu 8.817 entregas (59,98/s). O plugin mediu um atraso de renderização em 8.819 tentativas e os mesmos 635 saltos. A linha de log “Somente gravação” delimita o intervalo da gravação inteira, inclusive quando há uma live simultânea. Os dois totais se sobrepõem. O [contador de vídeo do OBS](https://github.com/obsproject/obs-studio/blob/33.0.3/libobs/media-io/video-io.c) é compartilhado. Dividimos a variação desse contador pelas tentativas do plugin para comparar a carga entre sessões. Esse percentual não mede a perda de rede nem a fração de quadros ausentes no replay. O OBS não registrou descartes de rede e o YouTube confirmou um replay privado de 2 min 26 s.

Decodificamos as amostras de vídeo dos dois MOVs ignorando a lista de edição do contêiner. A comparação de luminância a cada quatro pixels nos dois eixos encontrou 0 e 12 pares consecutivos iguais, respectivamente. No segundo teste, o maior trecho de igualdade exata na grade durou um intervalo de quadro. Com diferença média inferior a 0,1 em 255, foram 689 e 947 pares quase iguais. A facecam pode mudar quando o jogo está parado e vice-versa. A contagem não isola a fluidez do jogo. Não detectamos quadros pretos pelo critério de luminância média abaixo de 23 e menos de 1% da grade acima de 36.

A referência sem câmera da 0.1.6 teve 0,55% de saltos na fila. As partidas, versões e cargas de fundo variaram. Os testes foram curtos e as amostras térmicas cobriram parte de cada sessão. Para isolar o custo da câmera, repetir com a mesma sequência primeiro em 1080p e depois em 720p30, mantendo a saída em 1080p60. Comparar em seguida a prévia HD 30 com HD 60 sob a mesma carga de transmissão.

## 0.1.8 com câmera a 720p30 e saída a 1080p60

Teste de Fortnite em 30 de dezembro de 2026, no mesmo MacBook Air M4 com PS5 e Elgato 4K X. O log de captura confirmou NV12 1280 × 720 a 30 FPS na câmera integrada. A área de 392 × 392 pixels após o recorte ocupou cerca de 161 × 161 na composição. A prévia e as duas saídas permaneceram em 1920 × 1080 a 60 FPS. Usamos H.264 por hardware com 20 Mb/s no arquivo e 12 Mb/s na transmissão privada.

| Medida | Gravação inteira | Período da live dentro da gravação |
| --- | ---: | ---: |
| Duração medida pelo plugin | 199,24 s | 192,76 s |
| Entregas da prévia | 11.941 (59,93/s) | 11.554 (59,94/s) |
| Atrasos de renderização / tentativas | 3 / 11.953 | 3 / 11.566 |
| Saltos na fila de vídeo / tentativas | 408 (3,41%) | 322 (2,78%) |

Os intervalos de entrega na gravação tiveram p95 de 28 ms, p99 de 41 ms e máximo de 384,65 ms. Houve 231 intervalos acima de 33,33 ms, três ocorrências de renderizador ocupado e nenhuma tentativa de recuperação. A nova rotina de recuperação foi exercitada em teste automatizado. Não foi necessária nesta partida.

O macOS indicou estado térmico nominal nas 30 amostras, coletadas a cada cinco segundos a partir de cerca de 46 segundos de gravação. CPU e GPU do sistema tiveram médias de 49,0% e 70,8%. O OBS não registrou descartes de rede. O YouTube listou o replay como privado, com 3 min 11 s e processamento pendente.

O MOV contém 11.936 quadros de vídeo em 198,93 s. Todos foram decodificados sem erros. Pelo mesmo critério de luminância da 0.1.7, houve zero quadros pretos, 26 pares consecutivos iguais na grade e 1.070 quase iguais. A maior sequência teve 23 repetições na grade (cerca de 383 ms), terminando em 198,45 s, após a parada da transmissão. O pico da mistura AAC decodificada atingiu +0,9 dBFS. As fontes já chegam misturadas pela entrada analógica.

Na gravação simultânea anterior, a fila registrou 7,04% de saltos na janela de gravação. Nesta, foram 3,41%. Esse indicador compartilhado não representa perdas no arquivo ou na rede. A fila melhorou, mas o p99 da prévia passou de 35 para 41 ms e a pausa máxima aumentou. A versão, a câmera e a partida mudaram juntas, impedindo atribuir a diferença a um único fator.

## Áudio do PS5 com o GameHub

Configuração de referência do Gryphon Studio para Fortnite, confirmada em 30/12/2026. Este ajuste é feito no SteelSeries Arctis Nova Pro Omni Wireless e na capturadora. O plugin de prévia não controla o áudio.

1. No PS5, selecione **Headset USB (Arctis Nova Pro Omni)** em **Dispositivo de saída** e **Todos os áudios** em **Saída para fones de ouvido**.
2. No GameHub, abra **LINE OUT → STREAM → STREAM MIX**. Ajuste os três canais conforme a tabela e confirme os valores no visor.
3. Conecte a saída **Line-Out** do GameHub à entrada **Analog Audio In** da Elgato 4K X com um cabo P2 estéreo TRS de 3,5 mm. Selecione **Analog Audio** no Elgato Studio.
4. No OBS, deixe **Captura de entrada de áudio** da Elgato 4K X em **0,0 dB**, com monitoramento desligado e **Mic/Aux** no mudo. O P2 já leva jogo e voz juntos. Para alterar o equilíbrio entre eles, ajuste MAIN ou MIC no GameHub.

| Canal do Stream Mix | Nível |
| --- | ---: |
| MAIN — jogo | 95% |
| AUX — auxiliar | 0% |
| MIC — microfone do headset | 40% |

**Teste local de 61 segundos, sem câmera nem transmissão.** Na escuta, os efeitos do jogo ficaram audíveis e a fala continuou clara. O pico da mistura AAC decodificada foi de −6,6 dBFS. Nenhuma amostra atingiu 0 dBFS. Esta foi uma calibração posterior à live privada da versão 0.1.8.
