# Publicar o jogo

## As partes

| Parte | Onde fica | Como atualiza |
|---|---|---|
| Servidor (API e mundo online) | Render, `tibia-back-end` | Manual Deploy |
| Site do jogo | Render, `tibia-shadown-jogo`, da branch `web-build` | O GitHub monta depois de cada merge; publicar é Manual Deploy |
| Banco | Neon (PostgreSQL) | As migrações rodam sozinhas quando o servidor inicia |
| Aplicativo | Android, `Shadown.apk` | `tools/app/build_android.sh` |

O jogo se chama **Sombraval**. O arquivo `Shadown.apk`, o pacote `br.com.shadown.jogo` e os endereços guardam o nome antigo de propósito: com outros, quem já instalou não atualiza.

## Passo a passo depois de um merge

1. Se o PR tem migração, crie uma branch de backup no Neon.
2. Espere o workflow **Site** terminar em Actions.
3. No Render, faça o Manual Deploy de `tibia-back-end`.
4. Confira `https://tibia-back-end.onrender.com/health`: `commit` deve ser o do merge.
5. Faça o Manual Deploy de `tibia-shadown-jogo`.
6. Confira `https://tibia-shadown-jogo.onrender.com/version.txt`.

O deploy automático já está pronto no workflow; falta só cadastrar os segredos. Veja [Servidor e API](../tibia-back-end/README.md#deploy-automático-do-servidor-e-do-site).

## Voltar atrás

- **Site:** Actions > Site > Run workflow, com o commit desejado, e depois Manual Deploy.
- **Banco:** cada migração de conteúdo tem o seu desfazer em `tibia-back-end/migrations/undo/`, para rodar à mão. Se algo der muito errado, use a branch de backup do Neon.

## Segredos

Nunca vão para o repositório, nem com ele privado.

| Nome | Onde | Para quê |
|---|---|---|
| `DATABASE_URL`, `JWT_SECRET` | Render | Banco e login |
| `RESEND_API_KEY`, `MAIL_FROM` | Render | E-mail do "Esqueci a senha" |
| `MERCADO_PAGO_ACCESS_TOKEN`, `MERCADO_PAGO_WEBHOOK_SECRET` | Render | Pix da [venda de gemas](../tibia-back-end/README.md#venda-de-gemas-por-pix) |
| `RENDER_API_DEPLOY_HOOK`, `RENDER_SITE_DEPLOY_HOOK` | GitHub | Deploy automático |
| `ANDROID_KEYSTORE`, `ANDROID_KEYSTORE_PASSWORD` | GitHub | Assinar o aplicativo |

Guarde bem a chave do Android: sem ela, quem já instalou o aplicativo não consegue atualizar.

## Deixar o repositório privado

No GitHub: **Settings > General > Danger Zone > Change visibility > Make private**. Só o dono consegue. O que muda:

- **Render:** precisa estar ligado à conta do GitHub. Se os serviços foram criados pelo endereço público, o próximo deploy falha até conectar.
- **Aplicativo:** o aviso de versão nova (`ui/scripts/update_notice.gd`) baixa o APK das Releases, que deixam de abrir para os jogadores. Mude o endereço antes.
- **Actions:** repositório privado gasta a cota grátis de minutos. O workflow do aplicativo roda de hora em hora: diminua antes.

## O que falta para as lojas

- [x] Nome e logo novos: Sombraval.
- [ ] Pesquisar "Sombraval" no INPI e na Play Store.
- [ ] Trocar o endereço do site no Render, que ainda tem "tibia".
- [ ] Trocar os desenhos do Feiticeiro, do Druida e dos moradores, que são da Elusion Studios. A licença deles não permite este uso.
- [x] Sons de combate e do baú: gravações CC0 (Kenney, OpenGameArt e FSD50K), pelo pacote `game-sound-effects` 0.2.5. Uso livre, sem crédito obrigatório.
- [ ] Trocar os 64 ícones de magia e dar nomes próprios às magias: os de hoje são de outro jogo.
- [ ] Conferir a origem das músicas, dos outros sons e das figuras dos itens.
- [ ] Apagar a conta de dentro do jogo e uma página de privacidade.
- [ ] Plano pago no Render: no grátis o servidor dorme e a primeira entrada demora.
- [ ] Conta de desenvolvedor na Play Store e um grupo de testadores.
