# MechaCam-Mobile

Protótipo 3D mobile de esconde-esconde com camuflagem, inspirado no gênero de MECCHA CHAMELEON.

## Incluído nesta etapa
- Arena 3D procedural com cenário e obstáculos.
- Personagem 3D estilizado feito com primitivas do Godot.
- Câmera em terceira pessoa com controle por arraste na tela.
- Controles de movimento por toque e teclado.
- Criar sala (host) e entrar por IP usando ENet/UDP.
- Limite configurado para 10 jogadores (host + até 9 clientes).
- Papéis iniciais de caçador e escondidos.
- Botão PINTAR para trocar a cor do personagem.
- CAMUFLAGEM experimental: perto de um objeto, copia a cor dele.
- Ação PEGAR para o caçador tentar capturar jogadores próximos.

## Teste no Godot
Abra o projeto no Godot 4.3 ou superior e execute project.godot. A cena inicial é scenes/game.tscn.

## Teste na LAN
1. Os dispositivos precisam estar no mesmo Wi-Fi ou hotspot.
2. No celular host, toque em CRIAR PARTIDA.
3. Descubra o IP local do host nas configurações de Wi-Fi.
4. No outro celular, informe esse IP e toque em ENTRAR NA PARTIDA.
5. Porta UDP: 27840.

## Limitações
Este é um protótipo inicial e ainda precisa ser testado no editor e em aparelhos reais. A sincronização de movimento é básica. O papel de caçador é atribuído ao host. Multiplayer pela internet entre redes diferentes ainda exige um serviço de relay/servidor; LAN não atravessa automaticamente a internet. Exportação iOS e assinatura exigem ferramentas Apple em um Mac.

## APK Android
O repositório terá uma ação de compilação Android. O APK só estará pronto quando a ação terminar com sucesso; depois será publicado como artefato do GitHub Actions. É necessário validar o resultado em aparelhos Android reais antes de considerar a versão pronta.
