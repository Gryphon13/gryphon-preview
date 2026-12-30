# Histórico reproduzível

A linha estável começa em [v0.1.1](https://github.com/Gryphon13/gryphon-preview/releases/tag/v0.1.1). A branch de testes preserva os marcos locais em commits retrospectivos. Os números são versões do plugin. Só a 0.1.1 foi lançada publicamente como pacote neste histórico.

| Versão | Mudança | O que foi preservado |
| --- | --- | --- |
| 0.1.0 | Janela de 10 FPS, comparação e modo sem prévia | Diferença verificada do código original em relação à 0.1.1 |
| 0.1.1 | Resultado ao encerrar a gravação | Tag e pacote original |
| 0.1.2 | Prévia fluida 360p30 sincronizada com a tela | Fontes e testes recuperados do backup |
| 0.1.3 | Área central, abertura por perfil, teste temporário de 60 FPS | Descrição e implementação herdada pela 0.1.4. Sem cópia isolada confirmada |
| 0.1.4 | HD 720p30 por conversão para BGRA e correção de abertura | Código e testes completos do ponto de partida |
| 0.1.5 | NV12 direto até 1080p, teste HD 60 e contadores por gravação | Referência anterior à fila serial |
| 0.1.6 | Entrega de HD 60 fora da interface, suspensão quando oculta e métricas de intervalo | Implementação, testes e medição com Fortnite |
| 0.1.7 | HD 60 durante transmissão iniciada pelo usuário | Contadores independentes e testes com gravação simultânea |
| 0.1.8 | Controle de cópias sob bloqueio do renderizador HD 60 | Testes de recuperação limitada e retomada com imagem nova |
| 0.1.9 | Abertura automática em Full HD 60 por perfil | Testes de reabertura, preferências anteriores e gravação simultânea à transmissão |

## Recuperar o protótipo

Na raiz desta branch, extraia o código e os testes em uma pasta vazia. O comando não muda sua instalação do OBS.

```sh
out=$(mktemp -d)
git archive v0.1.1 src tests build.sh test.sh | tar -x -C "$out"
patch -d "$out" -p1 < docs/history/prototype-0.1.0.patch
printf '%s\n' "$out"
```

O resultado foi comparado com a cópia preservada dos diretórios src e tests e dos dois scripts. Não inclui instalador nem binário. Consulte também o [método de medição](../measurements.md).
