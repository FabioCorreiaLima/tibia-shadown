# Documentação do Tibia Shadown

Comece por aqui. Cada página cuida de um assunto e diz em que arquivo do código estão os números.

## O jogo

| Página | O que tem |
|---|---|
| [Como jogar](COMO_JOGAR.md) | Da conta à primeira fase: controles, partida, chefe, stamina e modo offline |
| [Sistemas](SISTEMAS.md) | Cidade, moradores, forja, encantamentos, baús, roleta, banco, mercado, guildas, eventos, com os números |
| [Combate e equilíbrio](COMBATE.md) | Dano, elementos, raridade, dificuldade das fases, duelos e arena |

## Listas geradas dos dados do jogo

| Página | O que tem |
|---|---|
| [Itens](catalogo/itens.md) | Todos os itens, com nível, atributos, elemento, proteção e preço |
| [Fases](catalogo/fases.md) | Nível, chefe e monstros de cada fase |
| [Monstros](catalogo/monstros.md) | Elemento, resistência, fraqueza e fases de cada um |
| [Chefes](catalogo/chefes.md) | Vida, defesa, resistências e história |
| [Vocações e magias](catalogo/magias.md) | As magias de cada vocação |
| [Talentos](catalogo/talentos.md) | A árvore de talentos |

Mudou um item, fase, monstro, chefe, magia ou talento? Rode de novo:

```bash
godot --headless --path . --audio-driver Dummy --script res://tools/docs/build_catalog.gd
```

O teste `tests/docs_catalog_test.gd` falha quando uma dessas páginas fica velha.

## Para quem mexe no projeto

| Página | O que tem |
|---|---|
| [Publicar o jogo](PUBLICACAO.md) | Servidor, site, aplicativo de Android e o que falta para as lojas |
| [Arquitetura do jogo](../ARQUITETURA_PROJETO.md) | Pastas, classes base e como criar vocações, monstros, chefes e magias |
| [Servidor e API](../tibia-back-end/README.md) | Como rodar, rotas, mundo online, segurança e migrações |
| [Banco de dados](../tibia-back-end/docs/ESQUEMA_BANCO.md) | Todas as tabelas e colunas, e quem usa cada uma |
| [Regras para a IA](../CLAUDE.md) | O que o Claude deve seguir no projeto |
| [Licenças de arte](../licenses/pacotes_de_arte.md) | De onde veio cada pacote de desenhos |

## Histórico

Registros de um momento do projeto. Podem estar desatualizados.

- [Próximos passos](../PROXIMOS_PASSOS.md), de 19/12/2026
- [Plano de escalabilidade](../PLANO_ESCALABILIDADE.md)
- [Auditoria do projeto](../AUDITORIA_PROJETO.md)
- [Auditoria da interface](AUDITORIA_TIBIA_IDLE_UI.md)
