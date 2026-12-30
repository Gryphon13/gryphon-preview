![Gryphon Preview. A cada seis quadros de uma saída em 60 FPS, um vai para a miniatura.](docs/preview.svg)

**Português** · [English](docs/README.en.md) · [Baixar a prévia 0.1.1](https://github.com/Gryphon13/gryphon-preview/releases/tag/v0.1.1) · [Compartilhar um teste](https://github.com/Gryphon13/gryphon-preview/issues/new/choose)

# Gryphon Preview

**Branch de testes** · [Evolução de 0.1.0 a 0.1.9](docs/history/README.md) · [Compilar no Mac](CONTRIBUTING.md)

O download da versão 0.1.1 mantém o comportamento original. Para testar a prévia HD, compile o código desta branch.

Plugin experimental para comparar o desempenho do OBS Studio em gravações locais no Mac. Você pode manter a prévia normal, acompanhar o enquadramento em uma prévia de 10, 30 ou 60 FPS na compilação local ou desligar a prévia durante a gravação. A taxa de quadros configurada para o vídeo permanece igual.

Criei o Gryphon Preview para resolver um problema no meu próprio setup do **Clã Souza Games**. Em algumas gravações, até o resto do Mac ficava lento. Em outras, a mesma máquina gravava sem dificuldade. Como jogo pela TV ou pelo iPhone, só preciso olhar o OBS de vez em quando para conferir a captura e a câmera. Quis medir quanto custa manter aquela janela atualizada a cada quadro.

> **Teste de Fortnite na 0.1.6** · Em uma gravação de 88,60 s em 1080p60, o modo HD 60 entregou 59,95 imagens/s ao renderizador. A maior pausa foi de 164 ms. O OBS registrou 0 atrasos de renderização e 29 saltos na fila. Na 0.1.6 a opção era temporária. [Medições e limites](docs/measurements.md#entrega-em-fila-serial-na-016).

> **Teste de Fortnite na 0.1.5** · O plugin recebeu a saída 1080p60 em NV12 e enviou, em média, 28,3 e 39,2 imagens por segundo ao renderizador nos modos HD 30 e HD 60. O HD 60 continua experimental. Veja [resultados e limites](docs/measurements.md#fortnite-no-ps5).

> **Histórico** — O primeiro teste real com Clash Royale terminou empatado. A lentidão não apareceu em nenhum dos três modos. No PS5 com Elgato 4K X, a prévia de 30 FPS da versão 0.1.2 teve 17.181 atualizações em 577,23 s. O OBS registrou 6 atrasos de renderização em 34.642 tentativas e 33 quadros pulados pela codificação em 34.648. Não há diagnóstico confirmado de falha nos chips M4 nem ganho de desempenho demonstrado.

## Meu equipamento e o que já testei

| Uso | Equipamento e configuração | Estado |
| --- | --- | --- |
| Gravação | MacBook Air M4, 24 GB, macOS 27.2.1, OBS Studio 33.0.3 nativo, OpenGL, Apple VT H.264, 1080p60 SDR | Ambiente de desenvolvimento |
| Clash Royale, vertical | iPhone 17 Pro Max ligado por USB-C ao Mac, janela do QuickTime Player capturada pelo OBS | Comparação concluída na 0.1.0, sem câmera |
| Brawl Stars, horizontal | Mesmo iPhone e captura da janela do QuickTime | Teste planejado |
| Fortnite | PS5, Elgato 4K X, SteelSeries e MacBook Air M4 | Amostras em 1080p60 e 1080p30, sem facecam |
| GTA VI | PS5 → Elgato 4K X → LG OLED C6 de 55″, com a Elgato conectada por USB-C ao Mac | Comparação pendente, com e sem câmera |
| Câmera e áudio | Câmera integrada do MacBook Air, Bowers & Wilkins Px8 S2 no mobile e SteelSeries Arctis Nova Pro Omni Wireless no console | Contexto de uso. Nenhum desses acessórios é obrigatório |

O plugin só atua no OBS. Não altera o sinal HDMI que chega à TV, o codificador, as cenas nem as trilhas de áudio. O modo leve tem seu próprio custo de conversão e cópia. Pode até piorar o desempenho em algumas máquinas.

## Instalação

A versão 0.1.1 é para **Apple Silicon (arm64), macOS 14 ou posterior e OBS Studio 33.0.3** em Aplicativos. O instalador confere essa versão exata. A interface está em português. O pacote usa assinatura local ad hoc e não tem notarização da Apple.

1. Encerre o OBS com **⌘ Q**. Baixe o arquivo **GryphonPreview-0.1.1-macOS-arm64.zip** em [Releases](https://github.com/Gryphon13/gryphon-preview/releases/tag/v0.1.1). Os arquivos automáticos “Source code” servem para compilar.
2. Descompacte e abra **Instalar.command** dentro da pasta extraída, mantendo o pacote `GryphonPreview.plugin` ao lado dele. O instalador usa a pasta de plugins do usuário e dispensa `sudo`. Se o macOS bloquear o pacote, mantenha as proteções ativas. Consulte a [compilação local](CONTRIBUTING.md).
3. Abra **Ferramentas → Gryphon Preview…**. O plugin começa inativo a cada sessão. Prepare uma gravação de teste antes de usá-lo em uma partida importante.

Para desinstalar, encerre o OBS e abra **Remover.command**. Ele move o pacote para uma pasta de backup em Downloads. O instalador também preserva a versão 0.1.0 original ao atualizar.

## Branch experimental 0.1.9

Se o renderizador HD 60 ficar ocupado por meio segundo, o plugin tenta recuperar a prévia uma vez por bloqueio. O limite existente de 2,5 s sem atualizações continua valendo. Os contadores da janela de gravação podem incluir uma transmissão simultânea. Evite somar os dois resultados.

No menu **Ferramentas → Gryphon Preview…**, marque **Abrir com este perfil** e escolha **Full HD (60 FPS)**, **HD (30 FPS)** ou **Prévia fluida (30 FPS)**. Os perfis com uma opção de 30 FPS continuam como estavam até você escolher outra. Desmarcar a caixa ao escolher um modo desativa a abertura automática. A imagem ocupa o visor central antes, durante e depois de gravar, preservando a proporção. Se o visor não estiver disponível, o plugin tenta uma janela flutuante. A prévia contínua usa recursos mesmo quando você não está gravando.

**Testar 360p (60 FPS)** vale para a sessão. Deixe a caixa marcada para preservar a escolha automática anterior. Para editar a cena, escolha **Padrão do OBS**. Isso também cancela a abertura automática para esse perfil. Nenhuma opção inicia a gravação ou transmissão.

**Transmissão e gravação juntas** · Espere a imagem de **Full HD (60 FPS)** aparecer antes de iniciar a transmissão. O registro do OBS deve indicar a ativação automática em HD 60. A abertura fica suspensa no Modo Estúdio e durante uma transmissão já em curso. Apenas essa opção mantém a prévia do plugin ao entrar ao vivo. O registro mede entregas da prévia e contadores de vídeo do OBS entre os eventos de início e fim da conexão. A estatística de rede deve ser consultada separadamente. Para comparar com uma gravação simultânea, mantenha a janela visível e não troque de modo durante o ensaio.

## Comparação em 70 segundos

1. Use uma cena SDR com a prévia ligada e o Modo Estúdio desligado. Feche projetores extras e não inicie uma live. Capture a janela do jogo ou a placa de captura. A captura da tela inteira pode incluir a janela do plugin.
2. Selecione **Ferramentas → Gryphon Preview… → Comparar 60 s** e clique em **Iniciar gravação**.
3. Jogue por 70 segundos mantendo o OBS em primeiro plano. Use a TV ou o celular para jogar. Evite pausar, trocar de cena ou abrir o menu do plugin.
4. Clique em **Interromper gravação**. Na 0.1.1, o plugin solicita uma janela com o resultado. Você também pode reabrir o menu na mesma sessão ou procurar `[GryphonPreview]` no registro local do OBS.
5. Compare o resultado com a fluidez do Mac e do arquivo gravado. Repita com a mesma cena para verificar se a diferença se mantém.

| Escolha | O que acontece |
| --- | --- |
| Padrão do OBS | Desarma o plugin. |
| Prévia fluida (30 FPS) | A partir da compilação local 0.1.2, mostra até 30 FPS e sincroniza as atualizações com o monitor. |
| HD (30 FPS) | Recebe NV12 SDR Rec. 709 diretamente até 1080p. Outros formatos SDR compatíveis usam a conversão anterior até 720p. |
| Full HD (60 FPS) | Requer saída NV12 SDR Rec. 709 até 1080p. Respeita a resolução e a taxa da saída, até 60 FPS. |
| Testar 360p (60 FPS) | Atualiza a prévia de 640 × 360 até 60 vezes por segundo nesta sessão. |
| Prévia leve (10 FPS) | Mostra até 10 FPS. A janela leve usa até 640 pixels no lado maior. |
| Sem prévia | Desliga a prévia durante a gravação e tenta restaurá-la ao final. |
| Comparar 60 s | Compara o padrão, a prévia de 10 FPS e o modo sem prévia. A gravação segue até você pará-la. |

Reabrir o menu interrompe o modo ativo. Fechar sem escolher restaura a prévia contínua. Pausa e Modo Estúdio encerram a prévia do plugin. Iniciar transmissão também a encerra, exceto no teste HD 60. A miniatura serve para conferir o enquadramento. Ela não permite editar a cena e não é adequada para jogar ou avaliar sincronismo fino.

## Primeiro resultado real

**Clash Royale · QuickTime · 1080p60 · sem câmera · 0.1.0**

| Modo | Quadros com atraso de renderização | Quadros pulados na fila |
| --- | ---: | ---: |
| OBS | 0 de 960 | 0 |
| Leve | 0 de 960 | 0 |
| Sem prévia | 0 de 954 | 0 |

A amostra cobre os intervalos medidos. Os contadores não medem a resposta do macOS inteiro. A nova janela de resultados foi testada em simulação e ainda precisa de validação visual no OBS. Veja o [método, as limitações e o código do OBS](docs/measurements.md).

## Colabore

[Envie uma medição ou relate uma falha](https://github.com/Gryphon13/gryphon-preview/issues/new/choose) em português ou inglês. Empates e regressões também ajudam. O plugin não envia dados pela rede. Revise qualquer informação antes de publicá-la.

[Código e testes](CONTRIBUTING.md) · [Histórico](CHANGELOG.md) · [GPL-2.0-or-later](LICENSE)

Projeto independente do Gryphon Studio, sem vínculo oficial com o OBS Project ou com os fabricantes e estúdios citados.
