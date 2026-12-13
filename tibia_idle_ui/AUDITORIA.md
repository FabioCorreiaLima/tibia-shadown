# Auditoria do projeto — Tibia Idle UI

Data: 10/12/2026 · Engine alvo: Godot 4.3 (GL Compatibility) · Plataformas: celular e tablet em retrato

---

## 1. Resumo executivo

| Área | Status |
|---|---|
| Interface (telas e layout) | Implementada; execução headless validada no Godot 4.7.2 |
| Login e cadastro | Implementado, senha com salt |
| Mochila, mercado, clã | Implementados, dados **locais** (sem servidor) |
| Caça com energia e cronômetro | Implementado |
| Responsividade (celular/tablet retrato) | Implementada por escala, não por reflow |
| Arte (sprites) | **Pendente**: nenhum recorte feito |
| Build Android (APK) | **Pendente**: sem export presets |
| Servidor / multiplayer | **Pendente** |
| Testes automatizados | Smoke test de navegação entre as duas interfaces |

**Verificação inicial (10/12/2026):** estática; foi feita uma varredura por grep dos helpers `UI.*`, `Bus.*` e `GameState.*`.

**Verificação atualizada (11/12/2026):** o projeto independente e a cena principal foram importados e executados em modo headless com Godot 4.7.2, sem erros de parse ou execução. Ainda não houve validação visual em aparelho, teste Android nem execução com a versão-alvo original Godot 4.3.

---

## 2. Linha do tempo das entregas

1. **Análise das capturas** — leitura das duas telas enviadas (seleção de personagem e Tumba do Faraó).
2. **Base do projeto (zip v1)** — `project.godot`, `main.tscn`, `main.gd` com as duas telas recriadas em posições absolutas (base 1080x2400).
3. **Tentativa de instalar o Godot** — o download do binário 4.3 foi **bloqueado pela verificação de segurança do ambiente**. Não houve tentativa de contornar o bloqueio. Só será retentado se você pedir numa nova mensagem.
4. **Login, mochila, mercado e clã (zip v2)** — autoload `GameState`, `OverlayPanel` base, `LoginScreen`, `InventoryScreen`, `MarketScreen`, `GuildScreen`, roteador.
5. **Responsividade (zip v3)** — palco de 1080x2400 escalado e centralizado; fundo preenche o resto; `stretch/mode="disabled"`.
6. **Pergunta sobre sprites** — respondido: é possível recortar das capturas (PIL disponível), mas **nenhum recorte foi feito**. Aguarda confirmação de direitos sobre a arte e a lista de sprites.
7. **Melhorias de produção (zip v4, atual)** — barramento de eventos, notificações, confirmações, feedback de toque, energia e caça em tempo real, senha com salt, área segura, botão voltar do Android, transições.
8. **Correção de integridade de dados (esta rodada)** — escrita atômica do save e proteção contra sobrescrever um save corrompido (ver seção 5, item A1).
9. **Integração no Tibia Shadown (11/12/2026)** — a UI Idle passou a ser uma opção na tela de login atual; a tela de login Idle também oferece retorno à interface original. As duas interfaces continuam separadas.

---

## 3. Inventário de arquivos

| Arquivo | Função |
|---|---|
| `project.godot` | Configuração: resolução 1080x2400, retrato, stretch desativado, autoloads `Bus` e `GameState` |
| `main.tscn` | Cena raiz (Control em tela cheia com `main.gd`) |
| `main.gd` | Roteador de telas, layout responsivo, área segura, botão voltar, camadas |
| `bus.gd` | Autoload. Sinais `toast` e `confirm_requested` |
| `game_state.gd` | Autoload. Contas, senha com salt, energia, caça, inventário, mercado, guildas, salvamento |
| `ui.gd` | Helpers estáticos: caixas, rótulos, botões, feedback de toque, formatação de números e tempo |
| `login_screen.gd` | Login e cadastro |
| `hunt_screen.gd` | Tela principal "Tumba do Faraó", seletor de personagem, cronômetros em tempo real |
| `overlay_panel.gd` | Base dos painéis (moldura, X, lista com rolagem, `report`, `ask`) |
| `inventory_screen.gd` | Mochila: vender e anunciar |
| `market_screen.gd` | Mercado: loja fixa e anúncios de jogadores |
| `guild_screen.gd` | Clã: criar, entrar, ver membros, sair |
| `toast.gd` | Notificação discreta (sucesso, erro, info) |
| `confirm_dialog.gd` | Caixa de confirmação para ações irreversíveis |

---

## 4. Funcionalidades e regras de jogo

### Conta
- Usuário com 3+ caracteres, senha com 4+.
- Senha guardada como `SHA-256(salt + senha)`. Contas criadas antes desta rodada (sem salt) continuam funcionando.
- Conta nova começa com: 1000 de ouro, 10 gemas, energia cheia (55), inventário vazio, sem guilda.
- Sair da conta pede confirmação.

### Energia
- Máximo de **55**. Regenera **1 ponto a cada 5 minutos**, com base no relógio do aparelho.
- Continua regenerando com o app fechado, desde que o relógio esteja certo.

### Caça
- Custa **5 de energia**. Dura **6 horas**. Ao terminar, paga **2000 de ouro**.
- Pode ser iniciada pelo botão "Caça" (meio) ou pelo botão grande de baixo.
- A recompensa é entregue pelo timer da tela, com aviso. Se o app estiver fechado na hora do fim, a recompensa é entregue na próxima abertura da tela principal.

### Mercado e mochila
- Loja fixa: 6 itens com preços de 100 a 9000.
- Vender: recebe **metade** do preço de loja. Pede confirmação.
- Anunciar: fixa o preço em **2x** o preço de loja. Pede confirmação. O item sai da mochila.
- Comprar anúncio de outro jogador: paga o preço, e o vendedor recebe o ouro. Pede confirmação.
- Cancelar anúncio próprio: devolve o item à mochila.

### Clã
- Criar (nome com 3+ caracteres, sem guilda prévia), entrar, ver membros, sair.
- Sair pede confirmação. Se o líder sai, a liderança passa ao primeiro membro. Se não sobra ninguém, a guilda é apagada.

### Interface
- Notificações: sucesso (verde), erro (vermelho), informação. Somem em cerca de 2 segundos.
- Botões encolhem ao toque. No celular, vibram levemente.
- Telas e painéis entram com fade.
- Botões ainda não implementados mostram "Em breve".

---

## 5. Problemas conhecidos e riscos

Ordenados por severidade.

### Críticos (bloqueiam a primeira execução confiável)

- **C1 — Validação limitada.** A importação e execução headless foram aprovadas no Godot 4.7.2; ainda falta abrir visualmente no Godot 4.3 e testar em celular/tablet para detectar problemas de layout ou diferenças de API.
- **C2 — Sem export para Android.** Não há `export_presets.cfg`. Não é possível gerar APK ainda. **Ação:** configurar o export (SDK, keystore e permissões) no editor.

### Altos

- **A1 — Perda de dados com save corrompido (corrigido nesta rodada).** Antes, um JSON ilegível fazia o jogo começar vazio e o próximo salvamento sobrescrevia o arquivo original. Agora o arquivo é copiado para `save.json.corrompido.bak` e as gravações ficam bloqueadas na sessão. **Pendente:** testar esse caminho de propósito.
- **A2 — Escrita atômica não testada no Windows.** O salvamento grava em `save.json.tmp` e renomeia para `save.json`. Em alguns sistemas, renomear sobre um arquivo existente pode falhar. **Ação:** testar no Windows e no Android. Se falhar, remover o arquivo antes do rename.
- **A3 — Save editável.** O `save.json` é texto puro. Quem tiver acesso ao arquivo pode alterar ouro e itens. Para o jogo local isso é aceitável. Para qualquer modo online, a autoridade precisa estar num servidor.
- **A4 — Mercado e clã são só locais.** Contas em aparelhos diferentes não se veem. Isso é a limitação central para um jogo social.
- **A5 — HUD com dados fixos.** Estes valores não vêm dos dados do jogador: "Nv. 466", "Trimera", "Sapo Xamã", "Perigo 11 (02d 12h)", "Finalizado", "Caça em andamento...", "01d 13h" e a lista de personagens. **Ação:** ligar cada um a um campo real.
- **A6 — Personagem selecionado não é salvo.** O seletor muda a seleção só na sessão. A lista de personagens é fixa no código.

### Médios

- **M1 — Sem limite de tentativas no login.** Qualquer um pode testar senhas à vontade.
- **M2 — Hash SHA-256 com salt é insuficiente para produção.** Serve para protótipo. Produção exige servidor e algoritmo de derivação de senha (PBKDF2, bcrypt ou argon2).
- **M3 — Responsividade por escala, não por reflow.** Em tablet, a interface fica menor e centralizada, com faixas nas laterais. Em paisagem, o palco fica pequeno. O app está travado em retrato.
- **M4 — Texto em escala não inteira pode ficar pouco nítido** em alguns aparelhos.
- **M5 — Área segura não testada em aparelho real.** O cálculo usa `DisplayServer.get_display_safe_area()`, que depende do fabricante.
- **M6 — Sem fonte pixel.** Usa a fonte padrão com contorno. Visualmente diferente da referência.
- **M7 — Textos em português fixos no código.** Sem sistema de tradução.
- **M8 — Caixa de confirmação não cobre as faixas laterais.** Ao abrir confirmação pelo menu principal, a área fora do palco não escurece.

### Baixos

- **B1 — Itens sem ícones.** Mostram só o nome.
- **B2 — Preços, itens e valores de caça são exemplos.** Não há balanceamento.
- **B3 — Texto "Caça em andamento..." do cartão do mapa é fixo.** Não reflete a caça real.
- **B4 — Ação de excluir personagem é placeholder.**
- **B5 — Contagem de energia depende do relógio do aparelho.** Relógio errado distorce a regeneração.
- **B6 — Cobertura automatizada parcial.** A navegação entre interfaces tem smoke test; a lógica de ouro, energia e caça continua sem cobertura.

---

## 6. Premissas que eu assumi (validar com você)

| Premissa | Valor usado | Onde mudar |
|---|---|---|
| Energia máxima | 55 | `GameState.ENERGY_MAX` |
| Regeneração de energia | 1 a cada 5 min | `GameState.ENERGY_REGEN_SEC` |
| Custo da caça | 5 de energia | `GameState.HUNT_COST` |
| Duração da caça | 6 horas | `GameState.HUNT_HOURS` |
| Recompensa da caça | 2000 de ouro | `GameState.HUNT_REWARD_GOLD` |
| Venda | 50% do preço de loja | `GameState.sell_item` |
| Anúncio | 200% do preço de loja | `OverlayPanel` / `InventoryScreen._on_list` |
| Ouro inicial | 1000 | `GameState._new_data` |
| Mapeamento da barra inferior | mercado, mochila, batalha, clã, stats | `HuntScreen._build_hunt_screen` |

---

## 7. Pendências e decisões que dependem de você

1. **Direitos da arte.** A arte vem das suas capturas de um jogo existente. Confirme que você tem direito de usá-la antes de recortar.
2. **Sprites.** Escolha quais recortar: personagens, monstros, ícones do menu ou tudo. Só dá para extrair o que aparece nas capturas.
3. **Servidor.** Quer mercado e clã entre aparelhos? Isso exige backend, e é o maior passo técnico.
4. **Tablet em paisagem.** Precisa de suporte? Exige um layout horizontal separado.
5. **Plataformas.** Só Android, ou também iOS? iOS exige conta de desenvolvedor Apple e um Mac para o build.
6. **Execução.** Confirme se quer que eu tente novamente baixar o Godot, ou se prefere instalá-lo e me mandar o log de erros da primeira execução.

---

## 8. Roteiro de teste manual

Use esta lista na primeira execução. Marque o que passou e o que falhou.

- [ ] Projeto abre no Godot 4.3 sem erros no painel *Output*.
- [ ] Tela de login aparece. Cadastro com usuário e senha válidos entra direto na tela principal.
- [ ] Cadastro com usuário repetido mostra erro.
- [ ] Login com senha errada mostra "Senha incorreta".
- [ ] Sair da conta pede confirmação. Cancelar mantém a sessão. Confirmar volta ao login.
- [ ] Fechar e reabrir o app mantém a conta e os dados.
- [ ] Mochila: vender pede confirmação, paga metade do preço e mostra aviso verde.
- [ ] Mercado: comprar item da loja debita o ouro e adiciona à mochila.
- [ ] Mercado: anunciar tira o item da mochila. Cancelar devolve o item.
- [ ] Clã: criar guilda, sair (com confirmação) e entrar em outra guilda.
- [ ] Caça: inicia com energia suficiente, debita 5 e mostra o cronômetro.
- [ ] Caça: com energia insuficiente, mostra erro.
- [ ] Energia regenera 1 ponto após o tempo esperado.
- [ ] Botão voltar do Android fecha a confirmação primeiro, depois o painel.
- [ ] Rotação e troca de tamanho de janela mantêm o layout centralizado.
- [ ] Save corrompido: o app não apaga o arquivo e cria o `.corrompido.bak`.
- [ ] Em tablet, o layout continua legível e centralizado.
- [ ] Em celular, a área segura não corta botões nem textos.

O smoke test `tests/idle_ui_navigation_test.gd` valida a ida e volta entre a tela de login original e a UI Idle; ele não cobre a lógica de economia, energia ou caça.

## 9. Integração no Tibia Shadown

- A tela de login original continua sendo a entrada padrão.
- O link **Abrir interface Tibia Idle** abre `tibia_idle_ui/main.tscn`.
- A tela de login Idle oferece **Voltar para a interface atual**, retornando a `scenes/ui/LoginScreen.tscn`.
- Os autoloads `Bus` e `GameState` são registrados no `project.godot` principal. O save Idle (`user://save.json`) permanece separado do save do jogo de arena (`user://game.save`).
- O modo Idle permanece um protótipo local independente: mercado/clãs não são online e o botão Batalha ainda não inicia a arena existente.
