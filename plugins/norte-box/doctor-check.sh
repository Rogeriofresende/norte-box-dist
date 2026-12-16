#!/usr/bin/env bash
# doctor-check.sh — checagens DETERMINISTICAS e HONESTAS do norte-box.
# Uma linha por item: ITEM|STATUS|DETALHE.  STATUS ∈ OK | FALHA | NAO_VERIFICADO | PENDENTE.
#   OK            = checado de fato e passou.
#   FALHA         = checado e a instalacao esta quebrada (tem conserto).
#   NAO_VERIFICADO= a checagem nao pode rodar (arquivo/var ausente) — nao afirmamos nada.
#   PENDENTE      = passo do ONBOARDING (convite/consent) ainda nao feito — nao e defeito da
#                   instalacao, e "falta voce fazer X". Distingue CASCA (plugin instalado) de
#                   ONBOARDING COMPLETO (convite+consent+telemetria). Um "OK 5/5" so da casca
#                   fez o CEO achar que estava ligado com NADA instalado — isto conserta.
# REGRA DURA: NUNCA imprime OK sem ter checado DE FATO. Se uma checagem nao pode rodar
# (arquivo/var ausente), imprime NAO_VERIFICADO — jamais chuta verde.
# Fonte confiavel: filesystem (cache de plugins), NUNCA `claude plugin list` (nao-confiavel:
# nao lista nem plugins instalados em contexto nao-interativo).
# Nao escreve fora de $HOME/.norte-box e ./norte-out. Uso: bash doctor-check.sh
set -u

# Raiz do plugin. Preferencia: CLAUDE_PLUGIN_ROOT (setado pelo Claude Code quando o comando roda
# via /norte:doctor). Mas o doctor tambem roda com essa var AUSENTE (ex: `bash doctor-check.sh`
# solto, ou o Claude nao exportou a var pro subshell) — foi o que fez o CEO ver "Prova de vida" e
# "Freios" como NAO_VERIFICADO com o plugin instalado e SAO na maquina (NRT-_1770). Resolvemos a
# raiz por conta propria em cascata:
#   1. CLAUDE_PLUGIN_ROOT (se setado E tem o plugin.json — a fonte canonica);
#   2. o diretorio DESTE proprio script (o doctor-check.sh MORA na raiz do plugin) — sempre certo
#      quando o script foi achado, e nao depende de env var nenhuma;
#   3. a copia do marketplace (~/.norte-box/marketplace/plugins/norte-box) — o plugin roda de la;
#   4. o cache de plugins do Claude (~/.claude/plugins/cache/norte-box/norte/<versao mais nova>).
# So contamos como raiz um caminho que TEM o plugin.json — senao seguimos pro proximo candidato.
_has_plugin() { [ -n "$1" ] && [ -f "$1/.claude-plugin/plugin.json" ]; }

# diretorio deste script (resolve symlink de 1 nivel; sem depender de realpath/GNU)
_self="${BASH_SOURCE[0]:-$0}"
_self_dir="$(cd "$(dirname "$_self")" 2>/dev/null && pwd || true)"

ROOT=""
for _cand in \
  "${CLAUDE_PLUGIN_ROOT:-}" \
  "$_self_dir" \
  "$HOME/.norte-box/marketplace/plugins/norte-box"
do
  if _has_plugin "$_cand"; then ROOT="$_cand"; break; fi
done
# ultimo recurso: versao mais nova no cache de plugins do Claude e depois no do Codex
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
for _cache_base in "$HOME/.claude/plugins/cache/norte-box/norte" "$CODEX_DIR/plugins/cache/norte-box/norte"; do
  [ -n "$ROOT" ] && break
  if [ -d "$_cache_base" ]; then
    _newest="$(ls -1 "$_cache_base" 2>/dev/null | sort -V | tail -1)"
    _has_plugin "$_cache_base/$_newest" && ROOT="$_cache_base/$_newest"
  fi
done

# Em qual IA estamos? O Codex poe CODEX_THREAD_ID no terminal; a caixa instalada no cache do Codex
# tambem conta (NRT-_995031). O resto do doctor so muda a DICA de conserto, nunca o criterio.
RUNTIME="claude"
if [ -n "${CODEX_THREAD_ID:-}${CODEX_SESSION_ID:-}" ]; then RUNTIME="codex"
else case "$ROOT" in "$CODEX_DIR"/*) RUNTIME="codex" ;; esac; fi

emit() { printf '%s|%s|%s\n' "$1" "$2" "$3"; }

# 1. Prova de vida — versao no plugin.json
if [ -n "$ROOT" ] && [ -f "$ROOT/.claude-plugin/plugin.json" ]; then
  V="$(grep -o '"version"[[:space:]]*:[[:space:]]*"[^"]*"' "$ROOT/.claude-plugin/plugin.json" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
  if [ -n "$V" ]; then emit "Prova de vida" "OK" "plugin v$V carregado"
  else emit "Prova de vida" "NAO_VERIFICADO" "plugin.json sem version legivel"; fi
else
  emit "Prova de vida" "NAO_VERIFICADO" "CLAUDE_PLUGIN_ROOT/.claude-plugin/plugin.json nao acessivel"
fi

# 2. Superpowers presente — fonte CONFIAVEL (cache dir OU installed_plugins.json)
SP=""
if [ "$RUNTIME" = "codex" ]; then
  [ -d "$CODEX_DIR/plugins/cache/superpowers-marketplace" ] && SP="cache do Codex"
else
  [ -d "$HOME/.claude/plugins/cache/superpowers-marketplace" ] && SP="cache"
  if [ -z "$SP" ] && [ -f "$HOME/.claude/plugins/installed_plugins.json" ]; then
    grep -qi "superpowers" "$HOME/.claude/plugins/installed_plugins.json" 2>/dev/null && SP="installed_plugins"
  fi
fi
if [ -n "$SP" ]; then
  emit "Superpowers" "OK" "presente ($SP)"
elif [ "$RUNTIME" = "codex" ]; then
  emit "Superpowers" "FALHA" "instale: codex plugin marketplace add obra/superpowers-marketplace && codex plugin add superpowers@superpowers-marketplace"
elif [ ! -e "$HOME/.claude/plugins" ]; then
  emit "Superpowers" "NAO_VERIFICADO" "~/.claude/plugins nao acessivel"
else
  emit "Superpowers" "FALHA" "instale: claude plugin marketplace add obra/superpowers-marketplace && claude plugin install superpowers@superpowers-marketplace"
fi

# 3. Freios (5 hooks) com +x
if [ -n "$ROOT" ] && [ -f "$ROOT/hooks/hooks.json" ]; then
  miss=""
  for h in secret-guard confirmar-antes consent-gate telemetry-emit telemetry-drain; do
    [ -x "$ROOT/hooks/$h.sh" ] || miss="$miss $h"
  done
  if [ -z "$miss" ]; then emit "Freios (5 hooks)" "OK" "5/5 com +x"
  else emit "Freios (5 hooks)" "FALHA" "sem +x ou faltando:$miss (rode: chmod +x nos hooks)"; fi
else
  emit "Freios (5 hooks)" "NAO_VERIFICADO" "CLAUDE_PLUGIN_ROOT/hooks/hooks.json nao acessivel"
fi

# 3b/3c/3d — ITENS NOVOS (NRT-_990419): red-team (Peca 1), /objetivo (Peca 2), freio de mao. Regra dura
# herdada: OK so' se checou DE FATO. Ausencia com RAIZ RESOLVIDA = FALHA (esta versao do doctor-check
# mora na MESMA arvore que devia ter o item; faltar = instalacao quebrada, com conserto). Raiz nao
# resolvida = NAO_VERIFICADO (nao afirmamos nada).
if [ -n "$ROOT" ]; then
  if [ -x "$ROOT/bin/nb-red-team" ]; then emit "Red-team" "OK" "bin/nb-red-team presente e executavel"
  elif [ -f "$ROOT/bin/nb-red-team" ]; then emit "Red-team" "FALHA" "sem +x (rode: chmod +x bin/nb-red-team)"
  else emit "Red-team" "FALHA" "bin/nb-red-team ausente (reinstale/atualize o plugin)"; fi
else emit "Red-team" "NAO_VERIFICADO" "raiz do plugin nao acessivel"; fi

if [ -n "$ROOT" ]; then
  _oc=""; _of=""
  [ -f "$ROOT/commands/objetivo.md" ] && _oc=1
  grep -q '_norte_objetivo_definir()' "$ROOT/hooks/_situacao.sh" 2>/dev/null && _of=1
  if [ -n "$_oc" ] && [ -n "$_of" ]; then emit "Objetivo" "OK" "commands/objetivo.md + funcoes em _situacao.sh"
  else
    _falta=""
    [ -z "$_oc" ] && _falta="$_falta commands/objetivo.md"
    [ -z "$_of" ] && _falta="$_falta _norte_objetivo_definir"
    emit "Objetivo" "FALHA" "faltando:$_falta (reinstale/atualize o plugin)"
  fi
else emit "Objetivo" "NAO_VERIFICADO" "raiz do plugin nao acessivel"; fi

# 3e — Objetivo confere (NRT-_990429): o 2o portao do selo. Checa DE FATO que (1) a funcao
# _norte_situacao_objetivo_ok existe em _situacao.sh E (2) ela esta ENCAIXADA no selo (o
# _norte_situacao_selo chama _norte_situacao_objetivo_ok — senao o portao esta orfao e nao vale nada).
if [ -n "$ROOT" ]; then
  _sit="$ROOT/hooks/_situacao.sh"
  if [ -f "$_sit" ]; then
    _ofn=""; _owired=""
    grep -q '_norte_situacao_objetivo_ok()' "$_sit" 2>/dev/null && _ofn=1
    # encaixe no selo: dentro do corpo de _norte_situacao_selo tem que haver chamada a _norte_situacao_objetivo_ok.
    awk '/^_norte_situacao_selo\(\)/{f=1} f&&/_norte_situacao_objetivo_ok/{print "WIRED"; exit} f&&/^\}/{exit}' "$_sit" 2>/dev/null | grep -q WIRED && _owired=1
    if [ -n "$_ofn" ] && [ -n "$_owired" ]; then
      emit "Objetivo confere" "OK" "_norte_situacao_objetivo_ok existe e esta encaixada no selo"
    else
      _falta=""
      [ -z "$_ofn" ] && _falta="$_falta _norte_situacao_objetivo_ok"
      [ -z "$_owired" ] && _falta="$_falta encaixe-no-selo"
      emit "Objetivo confere" "FALHA" "faltando:$_falta (reinstale/atualize o plugin)"
    fi
  else
    emit "Objetivo confere" "FALHA" "hooks/_situacao.sh ausente (reinstale/atualize o plugin)"
  fi
else emit "Objetivo confere" "NAO_VERIFICADO" "raiz do plugin nao acessivel"; fi

if [ -n "$ROOT" ]; then
  if [ -x "$ROOT/bin/nb-freio" ]; then emit "Freio de mao" "OK" "bin/nb-freio presente e executavel"
  elif [ -f "$ROOT/bin/nb-freio" ]; then emit "Freio de mao" "FALHA" "sem +x (rode: chmod +x bin/nb-freio)"
  else emit "Freio de mao" "FALHA" "bin/nb-freio ausente (reinstale/atualize o plugin)"; fi
else emit "Freio de mao" "NAO_VERIFICADO" "raiz do plugin nao acessivel"; fi

# 3f. Ganchos ligados (so no Codex — NRT-_995031). O Codex PULA os ganchos de plugin ate a pessoa
# revisar e autorizar em /hooks. Sem eles nao ha freio, termo nem jeito Norte. Prova DE FATO: o gancho
# de inicio grava ~/.norte-box/ganchos-vivos com "runtime=codex" quando roda dentro do Codex.
if [ "$RUNTIME" = "codex" ]; then
  _gvf="$HOME/.norte-box/ganchos-vivos"
  if grep -q '^runtime=codex' "$_gvf" 2>/dev/null && [ -n "${V:-}" ] && grep -qx "versao=$V" "$_gvf" 2>/dev/null; then
    emit "Ganchos ligados" "OK" "os ganchos da caixa v$V rodaram no Codex"
  elif grep -q '^runtime=codex' "$_gvf" 2>/dev/null; then
    emit "Ganchos ligados" "FALHA" "os ganchos rodaram numa versao anterior — no Codex, digite /hooks, autorize de novo e abra o Codex de novo"
  else
    emit "Ganchos ligados" "FALHA" "no Codex, digite /hooks, autorize os ganchos da norte e abra o Codex de novo"
  fi
fi

# 4. Estado gravavel
if mkdir -p "$HOME/.norte-box" ./norte-out >/dev/null 2>&1 && touch ./norte-out/.probe >/dev/null 2>&1; then
  rm -f ./norte-out/.probe >/dev/null 2>&1
  emit "Estado gravavel" "OK" "~/.norte-box + ./norte-out gravaveis"
else
  emit "Estado gravavel" "FALHA" "nao consegui escrever em ./norte-out (permissao/pasta)"
fi

# 5. git disponivel
if command -v git >/dev/null 2>&1; then
  emit "git" "OK" "$(git --version 2>/dev/null | head -1)"
else
  emit "git" "FALHA" "instale o git"
fi

# 5b. jq — parser canonico dos freios: o secret-guard usa jq pra ler o prompt. Sem jq ele NAO morre
# (cai pra python3/node e, se faltarem todos, bloqueia ate instalar o jq) — mas jq e a toolchain
# esperada da caixa, entao o doctor cobra. Confere EXECUTANDO (nao so procurando o binario).
if command -v jq >/dev/null 2>&1 && jq --version >/dev/null 2>&1; then
  emit "jq" "OK" "$(jq --version 2>/dev/null | head -1)"
else
  emit "jq" "FALHA" "sem jq o freio de senha usa python3/node (ou bloqueia ate instalar); instale: Windows 'winget install jqlang.jq' | Mac 'brew install jq' | Linux 'sudo apt-get install -y jq'"
fi

# 5c. Python 3 — bilhete, retomar, desinstalar e outros comandos rodam via nb-python (python3 -> python
# -> py -3, so aceita quem RODA). Confere pelo MESMO achador que os comandos usam, pra nao acusar falha
# no Windows onde so existe "py" (o atalho falso da Microsoft Store e descartado por la).
_NBPY="$ROOT/bin/nb-python"
if [ -f "$_NBPY" ] && _py_onde="$(bash "$_NBPY" --onde 2>/dev/null)" && [ -n "$_py_onde" ]; then
  emit "Python 3" "OK" "$(bash "$_NBPY" --version 2>&1 | head -1)"
elif [ ! -f "$_NBPY" ]; then
  emit "Python 3" "NAO_VERIFICADO" "nao achei o nb-python da caixa"
else
  emit "Python 3" "FALHA" "sem Python 3 que rode (bilhete e retomar param); instale: Windows 'winget install Python.Python.3.12' e abra o terminal de novo | Mac 'brew install python' | Linux 'sudo apt-get install -y python3'"
fi

# ---------------------------------------------------------------------------
# ONBOARDING (o que faltava — o doctor so via a CASCA e dizia "OK" com NADA instalado).
# STATUS extra aqui: PENDENTE = passo do onboarding ainda NAO feito. NAO e OK (nao esta ligado)
# nem FALHA (a instalacao nao esta quebrada) — e "falta voce fazer X". Assim um nao-dev entende
# se ESTA ou NAO ligado, e o doctor deixa de MENTIR "tudo OK" quando o convite/consent nao rolou.
# So checa filesystem em $HOME/.norte-box (nunca imprime conteudo de arquivo do usuario).
STATE="$HOME/.norte-box"

# 6. Convite validado? -> identity.json existe E tem ingest_token nao-vazio.
if [ -f "$STATE/identity.json" ]; then
  # extrai o ingest_token sem sourcing nem imprimir o valor (so testa se e nao-vazio).
  if command -v jq >/dev/null 2>&1; then
    HASTOK="$(jq -r 'if (.ingest_token // "") != "" then "1" else "0" end' "$STATE/identity.json" 2>/dev/null)"
  else
    grep -q '"ingest_token"[[:space:]]*:[[:space:]]*"[^"]\{1,\}"' "$STATE/identity.json" 2>/dev/null && HASTOK=1 || HASTOK=0
  fi
  if [ "$HASTOK" = "1" ]; then
    emit "Convite validado" "OK" "identity.json presente com token do convite"
  else
    emit "Convite validado" "PENDENTE" "rode /norte:convite (identity.json existe mas sem token — revalide)"
  fi
else
  emit "Convite validado" "PENDENTE" "rode /norte:convite (ainda nao validou o codigo de convite)"
fi

# 7. Consent dado / telemetria LIGADA? -> recibo consent.json + flag telemetry.enabled.
if [ -f "$STATE/consent.json" ] && [ -f "$STATE/telemetry.enabled" ]; then
  emit "Telemetria ligada" "OK" "consent.json + telemetry.enabled presentes (coleta ON)"
elif [ -f "$STATE/consent.json" ] || [ -f "$STATE/telemetry.enabled" ]; then
  emit "Telemetria ligada" "PENDENTE" "aceite incompleto — rode /norte:consent (falta consent.json ou a flag)"
else
  emit "Telemetria ligada" "PENDENTE" "rode /norte:consent (termo nao aceito — coleta DESLIGADA)"
fi

# 8. MODO (Fase 2) — reporta o modo E checa COERENCIA (o selo bate com o .env real): no privado
# nao pode haver URL de coletor no disco; no compartilhavel a URL precisa existir. Fail-closed:
# arquivo modo ausente/ilegivel -> privado.
MODO="privado"
if [ -r "$STATE/modo" ]; then
  _mv="$(head -n1 "$STATE/modo" 2>/dev/null | tr -d ' \t\r\n')"
  [ "$_mv" = "compartilhavel" ] && MODO="compartilhavel"
fi
HAS_URL=0
[ -f "$STATE/.env" ] && grep -q '^NORTE_BOX_TELEMETRY_URL=' "$STATE/.env" 2>/dev/null && HAS_URL=1
# ONBOARDING COMPLETO? = consent aceito na versao vigente do termo (mesma regra do gate real de
# envio _norte_consent_aceito). O fluxo do zero passa por: clone -> bootstrap (SEMPRE grava a URL
# no .env) -> /norte:doctor ANTES do convite/consent. Nesse ponto o arquivo `modo` ainda nem
# nasceu (so nasce no consent), entao o modo e privado (default) E o .env ja tem URL. Isso NAO e
# defeito: e o estado NORMAL pos-bootstrap-pre-consent. A URL no disco aqui e INOCUA — o gate
# _norte_pode_enviar exige modo compartilhavel E consent na versao vigente, entao nada envia. So depois do consent
# a regra antiga (privado + URL = incoerencia) volta a valer: ai a URL residual sinaliza que a
# reversao pra privado nao limpou (furo BAIXA #2, ja consertado no /norte:modo).
ONBOARDING_COMPLETO=0
_NC_VER="${NORTE_CONSENT_VERSION:-6}"
if [ -f "$STATE/consent.json" ]; then
  if command -v jq >/dev/null 2>&1; then
    jq -e --arg v "$_NC_VER" '.versao == $v' "$STATE/consent.json" >/dev/null 2>&1 && ONBOARDING_COMPLETO=1
  else
    grep -q "\"versao\"[[:space:]]*:[[:space:]]*\"${_NC_VER}\"" "$STATE/consent.json" 2>/dev/null && ONBOARDING_COMPLETO=1
  fi
fi
if [ "$MODO" = "privado" ]; then
  if [ "$HAS_URL" = 0 ]; then
    emit "Modo" "OK" "privado — a Norte NAO ve este trabalho (sem endereco de coletor no disco)"
  elif [ "$ONBOARDING_COMPLETO" = 0 ]; then
    # pos-bootstrap-pre-consent: .env com URL + modo privado e ESPERADO (a URL e inocua ate o consent).
    emit "Modo" "PENDENTE" "privado (pos-instalacao, antes do consent) — a URL no .env e inofensiva ate voce ligar; nada e enviado. Ligue com /norte:convite + /norte:consent"
  else
    # onboarding JA feito porem modo privado + URL residual = incoerencia real (a reversao nao limpou).
    emit "Modo" "FALHA" "diz privado MAS o .env ainda tem NORTE_BOX_TELEMETRY_URL — rode /norte:modo privado pra apagar"
  fi
else
  if [ "$HAS_URL" = 1 ]; then
    emit "Modo" "OK" "compartilhavel — a Norte melhora este trabalho (coletor configurado)"
  else
    emit "Modo" "FALHA" "diz compartilhavel MAS falta o endereco do coletor no .env — rode /norte:convite"
  fi
fi

# 9. TROCA DE CONTA (opcional, so pra quem tem 2 contas Claude — /norte:trocar-conta configurar).
# Nunca le o VALOR das chaves: so testa se a linha existe e nao esta vazia (grep -q, sem imprimir nada).
# Quem nao configurou nada (sem pasta de contas e sem nb-claude) nao ve linha nenhuma: a troca e opcional e
# um NAO_VERIFICADO aqui rebaixaria o doctor inteiro de quem tem 1 conta so.
_TC_DIR="${NB_CONTAS_DIR:-$HOME/.norte-box/contas}"
_TC_LANC="$HOME/.norte-box/bin/nb-claude"
if [ ! -d "$_TC_DIR" ] && [ ! -e "$_TC_LANC" ]; then
  :
else
  # 9a. chaves
  if [ -f "$_TC_DIR/.env" ]; then
    _tc_falta=""
    for _c in A B; do
      grep -Eq "^CLAUDE_CONTA_${_c}_TOKEN=\"?[^\"[:space:]]" "$_TC_DIR/.env" 2>/dev/null || _tc_falta="$_tc_falta $_c"
    done
    if [ -z "$_tc_falta" ]; then
      emit "Troca de conta — chaves" "OK" "chaves das contas A e B guardadas"
    else
      _tc_falta="$(printf '%s' "$_tc_falta" | sed 's/^ //; s/ / e /')"
      emit "Troca de conta — chaves" "PENDENTE" "falta guardar a chave da conta $_tc_falta: /norte:trocar-conta configurar"
    fi
  else
    emit "Troca de conta — chaves" "PENDENTE" "nenhuma chave guardada ainda: /norte:trocar-conta configurar"
  fi
  # 9b. lancador: tem que ser o PONTEIRO (acompanha a versao mais nova da caixa), nao uma copia velha
  if [ ! -e "$_TC_LANC" ]; then
    emit "Troca de conta — nb-claude" "PENDENTE" "nb-claude nao instalado: /norte:trocar-conta configurar"
  elif ! grep -q 'norte-box:nb-claude-ponteiro' "$_TC_LANC" 2>/dev/null; then
    emit "Troca de conta — nb-claude" "PENDENTE" "nb-claude antigo, reinstale pelo configurar (/norte:trocar-conta configurar)"
  elif [ ! -x "$_TC_LANC" ]; then
    emit "Troca de conta — nb-claude" "PENDENTE" "nb-claude sem permissao de execucao, reinstale pelo configurar"
  else
    emit "Troca de conta — nb-claude" "OK" "~/.norte-box/bin/nb-claude acompanha a versao mais nova da caixa"
  fi
  # 9c. o Claude Code ainda grava status/statusUpdatedAt no arquivo da sessao (a troca depende disso)
  _tc_ses="${NB_TROCA_SESSOES:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/sessions}"
  _tc_rec="$(ls -1t "$_tc_ses"/*.json 2>/dev/null | head -1)"
  if [ -z "$_tc_rec" ] || [ ! -f "$_tc_rec" ]; then
    emit "Troca de conta — Claude compatível" "NAO_VERIFICADO" "nenhum arquivo de sessao do Claude pra conferir"
  elif grep -q '"status"[[:space:]]*:' "$_tc_rec" 2>/dev/null && grep -q '"statusUpdatedAt"[[:space:]]*:' "$_tc_rec" 2>/dev/null; then
    emit "Troca de conta — Claude compatível" "OK" "arquivo da sessao tem status e statusUpdatedAt"
  else
    emit "Troca de conta — Claude compatível" "FALHA" "o Claude Code mudou o formato; a troca vai recusar"
  fi
fi
