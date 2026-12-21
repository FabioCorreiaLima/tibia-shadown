#!/usr/bin/env bash
# Deploys the server on Render when the running one is behind this commit, and
# waits until /health answers with the new version.
# Needs: API_URL, a full git history, and HOOK (the Render deploy hook; without
# it only warns). WAIT_TRIES and WAIT_SECONDS change how long it waits.
set -uo pipefail

want=$(git rev-parse HEAD)
folder=tibia-back-end

running_commit() {
  curl -fsS -m 60 "$API_URL/health" 2>/dev/null | grep -oE '"commit":"[0-9a-f]{40}"' | cut -d'"' -f4
}

# True when the commit given has every server change of the wanted one.
up_to_date() {
  [ -n "$1" ] || return 1
  [ "$1" = "$want" ] && return 0
  git cat-file -e "$1^{commit}" 2>/dev/null || git fetch -q origin "$1" 2>/dev/null || return 1
  # A newer main already contains it.
  git merge-base --is-ancestor "$want" "$1" && return 0
  git merge-base --is-ancestor "$1" "$want" && git diff --quiet "$1" "$want" -- "$folder"
}

now=$(running_commit)
echo "Servidor no ar: ${now:-versão desconhecida}. Commit a publicar: $want."
if up_to_date "$now"; then
  echo "O servidor já tem todas as mudanças."
  exit 0
fi
if [ -z "${HOOK:-}" ]; then
  echo "::warning::Sem o segredo RENDER_API_DEPLOY_HOOK: o servidor só atualiza se o deploy automático do Render estiver ligado."
  exit 0
fi
# The hook address is a secret, so curl's own error text stays out of the log.
if ! curl -fsS -m 60 -X POST "$HOOK" >/dev/null 2>&1; then
  echo "::error::O Render recusou o pedido de deploy. Confira o segredo RENDER_API_DEPLOY_HOOK."
  exit 1
fi
echo "Deploy pedido ao Render; esperando a versão nova."
for _ in $(seq 1 "${WAIT_TRIES:-80}"); do
  sleep "${WAIT_SECONDS:-15}"
  now=$(running_commit)
  if up_to_date "$now"; then
    echo "Servidor no ar com $now."
    exit 0
  fi
done
echo "::error::O servidor não atualizou a tempo. Veja a aba Events do serviço no Render."
exit 1
