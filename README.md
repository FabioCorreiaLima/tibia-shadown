# Tibia Shadown na web

Esta branch guarda só a versão do jogo exportada para navegador (Godot 4.7.1, preset "Web").
O Render publica estes arquivos como site estático. O código do jogo fica na branch main.
Para atualizar: exporte o preset "Web" de novo e troque os arquivos desta branch.

Depois de exportar, rode `python3 tools/web/cache_bust.py <pasta>` (do repositório principal).
Ele dá ao pacote do jogo um nome novo a cada versão (index-<hash>.pck), para o navegador
não continuar usando um jogo antigo guardado no cache.
