# MechaCam-Mobile

Protótipo mobile multiplayer inspirado no gênero de esconde-esconde com camuflagem.

## Estado atual

- Projeto inicial Godot 4 (GDScript).
- Menu para criar sala ou entrar por endereço IP.
- Host LAN via ENet na porta UDP 27840.
- Limite configurado para 10 jogadores (1 host + até 9 clientes).
- Arena 2D provisória com controles de toque por botões.
- Base preparada para evoluir para personagens, pintura/camuflagem, caçador e mapas 3D.

## Como testar

1. Abra o projeto com Godot 4.3 ou superior.
2. Execute o projeto.
3. No celular host, toque em CRIAR PARTIDA.
4. No outro dispositivo, informe o IP local do host e toque em ENTRAR NA PARTIDA.
5. Os dois dispositivos precisam estar na mesma rede Wi-Fi ou hotspot e a rede deve permitir tráfego UDP na porta 27840.

O multiplayer desta primeira versão é apenas uma base de conexão LAN. A sincronização de posição, regras completas de partida, descoberta automática de salas e sistema de retransmissão para partidas pela internet ainda serão implementados. Para internet entre redes diferentes, será necessário configurar encaminhamento de porta ou adicionar um serviço de relay/servidor.

## Plataformas

Godot permite exportar para Android e iOS. O APK Android exige templates de exportação Android e configuração do SDK/JDK. Para iOS é necessário exportar e assinar o app usando as ferramentas da Apple em um Mac.

## Próximas etapas

1. Personagem 3D e câmera de terceira pessoa.
2. Movimento sincronizado entre jogadores.
3. Sistema de equipes: escondidos e caçador.
4. Pintura e camuflagem por cor.
5. Mapas, cronômetro e vitória/derrota.
6. LAN com descoberta de salas e multiplayer pela internet com relay.
7. Exportação Android e iOS.
