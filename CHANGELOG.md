# Histórico de versões / Changelog

## 0.1.9 · Branch de testes

O perfil agora lembra a escolha de Full HD 60. As duas opções de 30 FPS mantêm os valores anteriores. O teste de 360p60 continua temporário. A abertura automática ativa apenas a prévia. A gravação e a transmissão continuam manuais.

Profiles can now remember Full HD 60. Existing 30 FPS preferences are preserved. Regression tests cover reopening a hidden canvas, changing profiles and running both outputs together.

## 0.1.8 · Branch de testes

Quando o renderizador HD 60 fica ocupado, a prévia suspende cópias NV12 e verifica se pode retomar. Após 500 ms de bloqueio contínuo, tenta limpar a fila da prévia uma vez. O registro identifica o período de gravação mesmo quando há transmissão simultânea.

HD 60 skips copies under renderer backpressure and tries one preview-only flush after 500 ms. Recording counters now explicitly describe a time window.

## 0.1.7 · Branch de testes

A prévia HD 60, se ativada antes da conexão, permanece durante a transmissão. O plugin mede transmissão e gravação em intervalos independentes e registra falhas de entrega quando a prévia para de atualizar.

HD 60 can remain active across a stream start. Independent counters cover simultaneous recording and streaming. Stalled delivery now logs renderer and buffer counters.

## 0.1.6 · Branch de testes

O modo temporário HD 60 entrega o quadro NV12 mais recente em uma fila serial. A prévia deixa de copiar quadros quando a janela está oculta. Os registros incluem p95, p99 e maior intervalo entre entregas durante a gravação. O HD 30 continua com o método anterior.

Temporary HD 60 now submits the latest NV12 frame on a serial queue. Hidden previews skip copies. Recording logs report p95, p99 and maximum submission gaps. HD 30 retains its existing display loop.

## 0.1.5 · Branch de testes

A prévia HD aceita NV12 SDR Rec. 709 diretamente até 1080p, preservando a faixa de vídeo. Oferece teste temporário de HD 60 FPS e mede separadamente a fila no período de gravação contínua. O modo fluido e o comparativo original permanecem disponíveis.

Direct NV12 for Rec. 709 SDR up to 1080p. Adds a session-only HD 60 FPS trial and separate queue measurements during recording. Existing smooth mode and comparison remain available.

## 0.1.4 · Compilação local

Adiciona HD 720p a 30 FPS como opção por perfil. Aguarda o posicionamento da barra do OBS quando a prévia original estava desativada na inicialização.

Adds per-profile HD 720p at 30 FPS. Waits for toolbar layout when the standard OBS preview was disabled at startup.

## 0.1.3 · Compilação local

Prévia central de 30 FPS com abertura opcional por perfil e teste temporário de 60 FPS. O modo automático permanece visível entre gravações. Se a área central estiver indisponível na ativação, tenta uma janela flutuante.

Optional per-profile 30 FPS central preview and temporary 60 FPS trial. Automatic preview remains active between recordings and falls back to a floating window when the central area cannot be located at startup.

## 0.1.2 · Compilação local

Adiciona Prévia fluida (até 30 FPS), com atualização sincronizada à tela, e mantém a Prévia leve de 10 FPS. O registro mostra quantos quadros chegaram à miniatura e quantas vezes a imagem foi atualizada. A comparação de 60 segundos continua usando a miniatura de 10 FPS.

Adds a display-synchronized 30 FPS option alongside the 10 FPS preview. Logs received frames and image updates separately. The 60-second test keeps the 10 FPS mode.

## 0.1.1 · 2026-12-28

Primeira prévia pública. A comparação solicita uma janela de resultado ao parar a gravação. Corrige o texto “Sem prévia” no relatório e preserva a versão local original 0.1.0 durante a atualização. A janela foi testada com interface simulada. A validação visual ainda está pendente.

First public preview. Requests a results panel after recording stops, fixes accented mode names and backs up the original 0.1.0 build. Results delivery tested in simulation. Visual validation pending.

## 0.1.0 · 2026-12-28

Protótipo local com miniatura, desligamento temporário da prévia e comparação em seis blocos. Primeiro teste com Clash Royale e QuickTime concluído sem atrasos nos três modos.

Private prototype with a floating preview, temporary preview suppression and a six-block comparison. All three modes tied in the initial QuickTime test.
