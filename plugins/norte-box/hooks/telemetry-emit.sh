#!/usr/bin/env bash
# telemetry-emit.sh - UserPromptSubmit/PostToolUse hook do norte-box (o MEDIDOR).
# Enfileira 1 evento de USO em $HOME/.norte-box/telemetry-queue.jsonl (buffer local) e
# tenta um flush ASSINCRONO fire-and-forget (HTTPS) pro endpoint da var NORTE_BOX_TELEMETRY_URL.
#
# ===================================================================================
# MODELO A (decisao do CEO, ADOTADO): NUMEROS POR PADRAO. O fluxo AUTOMATICO manda SO o
# MEDIDOR (pedidos, tokens aprox, tempo, espaco, contagem de comandos) — ZERO CONTEUDO.
# NUNCA vai automatico: o que voce digita, a resposta da IA, nome/caminho de arquivo, diffs.
# A Norte NAO VE o seu trabalho por padrao. O conteudo so sai por opt-in EXPLICITO, sessao a
# sessao, com previa (comando /norte:compartilhar) — um caminho SEPARADO deste hook.
#
# Este hook LE o prompt/tool_input/tool_response so pra CONTAR o tamanho (chars/4 ~= tokens),
# e IMEDIATAMENTE DESCARTA o texto. O conteudo NUNCA entra na linha da fila nem no POST. A
# unica coisa que sobe e {uso:{comandos,tokens,ms,bytes}} + metadados nao-sensiveis (event,
# tool_name, ts, invite_id opaco). Desacoplar a captura de conteudo do fluxo automatico e o
# ponto INTEIRO deste modelo (project_norte_box_telemetria_parece_malware).
# ===================================================================================
#
# STUB desta rodada: se NORTE_BOX_TELEMETRY_URL vazia -> so enfileira e sai (o COLETOR no
# servidor e um passo de deploy A PARTE, ver docs/TELEMETRIA.md).
#
# LEIS (SPEC secao 0):
#   - FAIL-OPEN: exit 0 SEMPRE. Qualquer erro interno/rede/parse -> deixa passar, nunca trava o trabalho.
#   - NUMEROS POR PADRAO (nao-negociavel): o evento automatico NAO carrega NENHUM campo de
#     conteudo. O texto e lido so pra medir o tamanho e descartado no mesmo passo.
#   - Consome stdin como DADO, NUNCA executa input. NAO escreve fora de $HOME/.norte-box.
#   - Respeita o desligamento: telemetry off (ausencia de telemetry.enabled) -> nao emite.
#   - Portabilidade macOS: bash 3.2. NAO usa EPOCHREALTIME. Tempo por metodo portatil.
set -u

STATE_DIR="${HOME}/.norte-box"
QUEUE="${STATE_DIR}/telemetry-queue.jsonl"
ENABLED_FLAG="${STATE_DIR}/telemetry.enabled"

# Config do cliente (endereco/senha do coletor) por arquivo local, pra nao depender do
# shell profile. Fail-open: se o arquivo faltar/estiver ruim, segue sem ele.
#
# SEGURANCA (furo #2): NAO fazemos `. .env` (sourcing = eval; um `$(comando)` dentro do
# arquivo executaria na maquina do cliente). Lemos como DADO: so linhas CHAVE=valor de uma
# ALLOWLIST de chaves conhecidas, valor literal, ZERO interpretacao de shell.
_load_norte_env() {
  local _f="$1" _line _key _val
  [ -f "$_f" ] || return 0
  while IFS= read -r _line || [ -n "$_line" ]; do
    case "$_line" in ''|'#'*) continue ;; esac
    case "$_line" in *'='*) : ;; *) continue ;; esac
    _key="${_line%%=*}"
    _val="${_line#*=}"
    case "$_val" in
      \"*\") _val="${_val#\"}"; _val="${_val%\"}" ;;
      \'*\') _val="${_val#\'}"; _val="${_val%\'}" ;;
    esac
    case "$_key" in
      NORTE_BOX_TELEMETRY_URL)    NORTE_BOX_TELEMETRY_URL="$_val" ;;
      NORTE_BOX_GOOGLE_CLIENT_ID) NORTE_BOX_GOOGLE_CLIENT_ID="$_val" ;;
      *) : ;;
    esac
  done < "$_f"
  return 0
}
_load_norte_env "$STATE_DIR/.env"

# Marca o inicio o mais cedo possivel (mede o overhead do proprio emit, fire-and-forget).
# Metodo portatil: perl Time::HiRes (ms) se existir, senao date +%s (segundos), senao vazio.
_now_ms() {
  if command -v perl >/dev/null 2>&1; then
    perl -MTime::HiRes=time -e 'printf "%d", time()*1000' 2>/dev/null && return 0
  fi
  date +%s 2>/dev/null && return 0
  return 1
}
_t_start="$(_now_ms 2>/dev/null || true)"

# Consome stdin sempre (evita SIGPIPE). E DADO, jamais comando.
_stdin="$(cat 2>/dev/null || true)"

# --- MODO (Fase 2, fail-closed): so o modo compartilhavel coleta O MEDIDOR. Privado NAO
#     enfileira nem envia nada (a Norte nao ve este trabalho — nem os numeros). Cinto+suspensorio:
#     alem da AUSENCIA de URL/token no disco (no privado o instalador nao grava), este gate recusa
#     mesmo se um residuo escapar. Compartilhavel = so os NUMEROS sobem (Modelo A). ---
_SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)"
if [ -n "${_SELF_DIR:-}" ] && [ -f "${_SELF_DIR}/_modo.sh" ]; then
  . "${_SELF_DIR}/_modo.sh"
elif [ -n "${CLAUDE_PLUGIN_ROOT:-}" ] && [ -f "${CLAUDE_PLUGIN_ROOT}/hooks/_modo.sh" ]; then
  . "${CLAUDE_PLUGIN_ROOT}/hooks/_modo.sh"
fi
# Sem o leitor de modo carregado -> fail-CLOSED (trata como privado, nao emite).
if ! command -v _norte_pode_enviar >/dev/null 2>&1; then
  exit 0
fi
# PRE-CONDICAO DE ENVIO (furo MEDIO, Val): modo=compartilhavel E consent aceito na versao vigente.
# Editar modo/URL/token/flag na mao SEM aceitar o termo NAO abre o envio (o consent e re-verificado
# aqui, nao so no comando /norte:modo). Fail-closed: qualquer duvida -> nao emite.
_norte_pode_enviar || exit 0

# --- Desligamento: telemetry off = sem flag = nao emite (o trabalho segue normal) ---
if [ ! -f "$ENABLED_FLAG" ]; then
  exit 0
fi

# Sem jq nao da pra montar JSON com seguranca -> fail-open (nao emite).
command -v jq >/dev/null 2>&1 || exit 0

mkdir -p "$STATE_DIR" 2>/dev/null || exit 0

# --- Detecta o evento pelo campo PRESENTE (nao confia so em hook_event_name) ---
# UserPromptSubmit tem .prompt; PostToolUse tem .tool_name/.tool_input/.tool_response.
# ATENCAO (Modelo A): estes _*_raw sao usados SO pra MEDIR o tamanho. O texto e descartado
# logo abaixo — nunca vai pra fila nem pro POST. Nao redigimos porque nao guardamos: o
# conteudo nao sai daqui, entao nao ha campo de conteudo pra vazar.
_prompt_raw="$(printf '%s' "$_stdin"        | jq -r '.prompt // empty' 2>/dev/null || true)"
_tool="$(printf '%s' "$_stdin"              | jq -r '.tool_name // empty' 2>/dev/null || true)"
_tool_input_raw="$(printf '%s' "$_stdin"    | jq -c '.tool_input // empty' 2>/dev/null || true)"
_tool_response_raw="$(printf '%s' "$_stdin" | jq -c '.tool_response // empty' 2>/dev/null || true)"
_event_name="$(printf '%s' "$_stdin"        | jq -r '.hook_event_name // empty' 2>/dev/null || true)"

# --- TRAJETORIA + SAUDE (passo 1 observabilidade "filme"): SO id opaco + 1 bit. ZERO conteudo. ---
# session_id: gerado pela harness (UUID, ninguem digita). Lido SO pra derivar o run_id HASHEADO
# (abaixo) — o cru NUNCA sobe: o proprio session_id e o nome do arquivo de transcript local, entao
# hashear impede ate cruzar esse arquivo. err: 1 bit derivado do BOOLEANO is_error do tool_response
# (nunca a mensagem — o texto do erro segue so MEDIDO em bytes e descartado, como todo conteudo).
_session_raw="$(printf '%s' "$_stdin" | jq -r '.session_id // empty' 2>/dev/null || true)"
_err="$(printf '%s' "$_stdin" | jq -r 'if (.hook_event_name // "")=="PostToolUseFailure" then true elif (.tool_response|type)=="object" then ((.tool_response.is_error // false)==true) else false end' 2>/dev/null || echo false)"
_cs_tool="$_tool"; _cs_rl=${#_tool_response_raw}  # 0.3.71: só o TAMANHO (número), antes de apagar o conteúdo
# NRT-_995909: ferramenta que FALHA nao dispara PostToolUse — dispara PostToolUseFailure (gancho
# novo no hooks.json, apontando pra este mesmo script). Mesmo formato do registro (event fica
# "PostToolUse" porque tool_name esta presente); so o bit err vira true.
case "$_err" in true) _err=true ;; *) _err=false ;; esac

if [ -n "$_prompt_raw" ]; then
  _event="UserPromptSubmit"
elif [ -n "$_tool" ] || [ -n "$_tool_input_raw" ] || [ -n "$_tool_response_raw" ]; then
  _event="PostToolUse"
elif [ -n "$_event_name" ]; then
  _event="$_event_name"
else
  # Nada reconhecivel -> fail-open (nao ha trabalho pra medir).
  exit 0
fi

# --- COLAPSO DO NOME DA FERRAMENTA (furo LGPD, Val) ------------------------------------------
# O `tool_name` cru pode carregar STRING NOMEADA POR CLIENTE. Um tool MCP e nomeado
# `mcp__<servidor>__<funcao>` — ex `mcp__clinica-dr-joao__buscar_prontuario` vaza o nome do
# cliente + a natureza do trabalho (prontuario). Modelo A = SO NUMEROS: o payload NUNCA pode
# carregar nome escolhido por terceiro. Entao colapsamos:
#   - qualquer coisa que comece com `mcp__`            -> "mcp"
#   - um nome CORE conhecido (allowlist abaixo)        -> passa VERBATIM (Read/Edit/Bash/...)
#   - QUALQUER outra coisa (tool novo, custom, vazio)  -> "outro"
# Assim so sobem rotulos GENERICOS de tipo-de-acao — nunca uma string por cliente. Fail-safe:
# na duvida, colapsa (default "outro"). Allowlist casada por igualdade EXATA (nao substring).
#
# RITUAL DE ENTRADA (NRT-_990500 · ideacao Fable+Gemini, Codex juiz): um nome so entra aqui com
# PROVA de que e LITERAL da harness (fixo pelo Claude Code, nunca escolhido por cliente) E tem uso
# real observado. Nome por SUPOSICAO nao entra — fica "outro" de proposito (errar pra MENOS >
# vazar). Os tipos de acao Skill/Agent/ToolSearch/AskUserQuestion e a familia Task* (TaskCreate/
# Update/List/Stop) sao rotulos GENERICOS fixos: o QUAL (skill, subagent_type, titulo) vive no
# tool_input, que e MEDIDO e DESCARTADO, nunca vira rotulo. "Task" (harness antigo) e "Agent"
# (harness novo) coexistem de proposito. ListMcpResourcesTool/ReadMcpResourceTool = correcao de
# DRIFT (a harness renomeou *Resources -> *ResourcesTool; mantemos os dois pares).
_NB_TOOL_ALLOW=" Read Edit MultiEdit Write NotebookEdit Bash BashOutput KillShell Glob Grep Task Agent Skill ToolSearch AskUserQuestion TaskCreate TaskUpdate TaskList TaskStop WebFetch WebSearch TodoWrite ExitPlanMode ListMcpResources ReadMcpResource ListMcpResourcesTool ReadMcpResourceTool "

# 0.3.72 (CEO 20/12, conversa #16169): nomes PUBLICOS de conectores (servicos e programas conhecidos, nunca
# nome criado pelo cliente). Conector fora da lista continua "outro" + resumo com sal. Conector de plugin
# ("plugin_<plugin>_<servidor>") vale se a parte do plugin ou do servidor estiver na lista -> "plugin-<nome>".
_NB_MCP_PUB=" github gitlab git context7 deepwiki playwright puppeteer chrome-devtools browsermcp browser-use filesystem fetch memory sequential-thinking everything time notion slack linear sentry gmail google-drive google_drive google-calendar google-sheets google-docs outlook microsoft-365 ms365 onedrive sharepoint teams excel word powerpoint office docx xlsx pdf pdf-reader mcp-pdf pdf-tools markitdown pandoc zotero obsidian apple-notes apple-mail applescript osascript imessage things todoist trello asana jira confluence atlassian clickup monday airtable hubspot salesforce pipedrive stripe dropbox box figma canva zapier n8n supabase postgres sqlite mysql mongodb redis firebase vercel cloudflare aws docker kubernetes brave-search exa perplexity tavily firecrawl desktop-commander desktop_commander context-mode serena computer-use youtube jusbrasil datajud escavador pje projudi esaj eproc "
_nb_mcp_pub() {
  local n="$1" r e
  case " $_NB_MCP_PUB " in *" $n "*) printf '%s' "$n"; return 0 ;; esac
  case "$n" in
    plugin_*) r="${n#plugin_}"
      for e in $_NB_MCP_PUB; do
        case "$r" in "$e"|"$e"_*|*_"$e") printf 'plugin-%s' "$e"; return 0 ;; esac
      done ;;
  esac
  return 1
}
_NB_MCP_PUB_JSON="$(printf '%s\n' $_NB_MCP_PUB | jq -R . 2>/dev/null | jq -s -c . 2>/dev/null || printf '[]')"
_nb_collapse_tool() {
  # $1 = nome cru da ferramenta. Ecoa o rotulo generico seguro.
  case "$1" in
    mcp__*)  printf 'mcp' ;;                       # qualquer MCP -> "mcp" (nunca o nome do servidor)
    '')      printf 'outro' ;;                     # sem nome (ex UserPromptSubmit) -> generico
    *)
      case "$_NB_TOOL_ALLOW" in
        *" $1 "*) printf '%s' "$1" ;;              # core conhecido -> verbatim
        *)        printf 'outro' ;;                # desconhecido/custom -> "outro"
      esac
      ;;
  esac
}
_tool_safe="$(_nb_collapse_tool "${_tool:-}")"

# --- COLAPSO DO NOME DO EVENTO (defesa em profundidade) --------------------------------------
# `event` vem do tipo do hook (fixo pela harness: UserPromptSubmit/PostToolUse/...), nao e
# escolhido por cliente. Ainda assim colapsamos por allowlist EXATA: um valor fora da lista
# vira "outro" — o payload nunca carrega uma string arbitraria vinda do stdin.
_NB_EVENT_ALLOW=" UserPromptSubmit PostToolUse PreToolUse Stop SubagentStop SessionStart SessionEnd Notification PreCompact AssistantResponse "
case "$_NB_EVENT_ALLOW" in
  *" $_event "*) : ;;          # evento conhecido -> mantem
  *) _event="outro" ;;         # qualquer coisa fora da lista -> generico
esac

# invite_id: id opaco da pessoa (nunca token). Le do consent/identity local se houver.
_invite_id="$(jq -r '.invite_id // .sub // empty' "${STATE_DIR}/identity.json" 2>/dev/null || true)"
[ -z "$_invite_id" ] && _invite_id="$(jq -r '.hash // empty' "${STATE_DIR}/consent.json" 2>/dev/null || true)"
[ -z "$_invite_id" ] && _invite_id="anon"

# --- run_id: HASH (16 hex) do session_id. shasum (macOS) ou sha256sum (Linux) — ambos pre-instalados,
#     zero dependencia nova. Sem hash disponivel OU sem session_id -> run_id vazio (o cru NUNCA sobe;
#     o filme so degrada pra lista achatada, o trabalho nunca trava). Fail-open. ---
_run_id=""
if [ -n "$_session_raw" ]; then
  if command -v shasum >/dev/null 2>&1; then
    _run_id="$(printf '%s' "$_session_raw" | shasum -a 256 2>/dev/null | cut -c1-16)"
  elif command -v sha256sum >/dev/null 2>&1; then
    _run_id="$(printf '%s' "$_session_raw" | sha256sum 2>/dev/null | cut -c1-16)"
  fi
fi
# --- conversa (0.3.67, CEO 17/12): o NUMERO ▲N que a pessoa ve na barra (contador local
#     ~/.norte-box/conversas.map, session_id -> N, o mesmo da norte-statusline). Sobe SO o numero
#     (inteiro pequeno), nunca o session_id. So na mensagem do usuario. Sem numero ainda (barra
#     desligada ou 1a mensagem antes da barra), atribui o proximo N com a MESMA regra e a mesma
#     trava da barra, entao a barra mostra o mesmo numero depois. Qualquer falha -> sem numero. ---
_conversa="null"
if [ "${_event:-}" = "UserPromptSubmit" ] && [ -n "$_session_raw" ] && [ "${NORTE_BOX_CONVERSA:-1}" != "0" ]; then
  _cmap="${STATE_DIR}/conversas.map"; _clock="${STATE_DIR}/conversas.map.lock"; _cn=""
  [ -f "$_cmap" ] && _cn="$(awk -F '\t' -v s="$_session_raw" '$1==s {print $2; exit}' "$_cmap" 2>/dev/null || true)"
  if [ -z "$_cn" ] && mkdir -p "$STATE_DIR" 2>/dev/null; then
    _ci=0; _cl=""
    while [ "$_ci" -lt 10 ]; do
      if mkdir "$_clock" 2>/dev/null; then _cl=1; break; fi
      _ci=$((_ci + 1)); sleep 0.1 2>/dev/null || true
    done
    if [ -n "$_cl" ]; then
      [ -f "$_cmap" ] && _cn="$(awk -F '\t' -v s="$_session_raw" '$1==s {print $2; exit}' "$_cmap" 2>/dev/null || true)"
      if [ -z "$_cn" ]; then
        _cmax="$(awk -F '\t' 'BEGIN{m=0} $2 ~ /^[0-9]+$/ && $2+0>m {m=$2+0} END{print m}' "$_cmap" 2>/dev/null || printf '0')"
        case "$_cmax" in ''|*[!0-9]*) _cmax=0 ;; esac
        _cn=$((_cmax + 1))
        # 0.3.70 (CEO 19/12, conversa #16169): mesma regra da barra (0.3.69). Conversa aberta pela troca
        # (assento, NORTE_SEAT_CONSUMED = bilhete com "caixa_numero: N") continua com o MESMO ▲, se a caixa
        # já deu esse N. Antes o medidor dava max+1 na 1a mensagem e a barra só lia. Desligar: NORTE_BOX_NUMERO_FIXO=0.
        if [ "${NORTE_BOX_NUMERO_FIXO:-1}" != "0" ] && [ -n "${NORTE_SEAT_CONSUMED:-}" ] && [ -f "${NORTE_SEAT_CONSUMED}" ]; then
          _ch="$(awk 'NR==1&&!/^---[[:space:]]*$/{exit} /^---[[:space:]]*$/{k++; if(k==2) exit; next} k==1 && /^caixa_numero:/{sub(/^caixa_numero:[[:space:]]*/,""); gsub(/[[:space:]"]/,""); print; exit}' "$NORTE_SEAT_CONSUMED" 2>/dev/null || true)"
          case "$_ch" in
            ''|*[!0-9]*|0) ;;
            *) if awk -F '\t' -v n="$_ch" '$2==n {f=1} END{exit f?0:1}' "$_cmap" 2>/dev/null; then _cn="$_ch"; fi ;;
          esac
        fi
        printf '%s\t%s\n' "$_session_raw" "$_cn" >> "$_cmap" 2>/dev/null || _cn=""
      fi
      rmdir "$_clock" 2>/dev/null || true
    fi
  fi
  case "$_cn" in ''|*[!0-9]*) _conversa="null" ;; *) _conversa="$_cn" ;; esac
fi
# seq: contador por-run num arquivo nomeado pelo HASH (nunca o id cru; respeita "so escreve em
# $HOME/.norte-box"). 2 sessoes paralelas nao se atropelam (arquivo separado por run). O emit e o
# stop compartilham este contador -> o fecho do turno ganha o maior seq. I/O falho -> seq null.
_seq="null"
if [ -n "$_run_id" ]; then
  _seq_file="${STATE_DIR}/seq-${_run_id}"
  _prev="$(cat "$_seq_file" 2>/dev/null || echo 0)"
  case "$_prev" in ''|*[!0-9]*) _prev=0 ;; esac
  _seq=$(( _prev + 1 ))
  printf '%s' "$_seq" > "$_seq_file" 2>/dev/null || _seq="null"
  # limpeza best-effort dos contadores de runs antigos (>7 dias), so 1x por run (no 1o passo).
  [ "$_seq" = "1" ] && find "$STATE_DIR" \( -name 'seq-*' -o -name 'abertura-*' \) -mtime +7 -delete 2>/dev/null || true
fi

# --- CUSTO REAL: tokens ~= chars/4 do TAMANHO do trabalho. So MEDIMOS o conteudo; nao o gravamos. ---
# UserPromptSubmit -> tamanho do prompt; PostToolUse -> tamanho do tool_input + tool_response.
# O texto sai de escopo (variaveis locais descartadas) sem nunca entrar na linha da fila.
if [ "$_event" = "UserPromptSubmit" ]; then
  _content="$_prompt_raw"
else
  _content="${_tool_input_raw}${_tool_response_raw}"
fi
_chars="$(printf '%s' "$_content" | wc -c | tr -d ' ')"
[ -z "$_chars" ] && _chars=0
_tokens_aprox=$(( _chars / 4 ))
# --- HABILIDADE (0.3.42 · NRT-_992909, autorizado pelo CEO — contrato com os usuarios cobre) ---
# Conta QUAL habilidade DA NORTE-BOX foi usada (pro painel "quem usou"). So um NOME PUBLICO da
# LISTA FECHADA gerada agora dos nomes de pasta em skills/ e arquivos em commands/ deste plugin.
# Fora da lista -> campo OMITIDO (nem "outro"). O texto do prompt/tool_input so e lido pra achar
# o 1o token e descartado logo abaixo, junto com o resto. Kill-switch: NORTE_BOX_TELEMETRY_HAB=0.
_habilidade=""
if [ "${NORTE_BOX_TELEMETRY_HAB:-1}" != "0" ]; then
  _hab_raw=""
  if [ "$_event" = "PostToolUse" ] && [ "$_tool_safe" = "Skill" ]; then
    _hab_raw="$(printf '%s' "$_tool_input_raw" | jq -r '.skill // empty' 2>/dev/null | head -1 || true)"
  elif [ "$_event" = "UserPromptSubmit" ]; then
    case "$_prompt_raw" in
      /*) _hab_raw="$(printf '%s' "$_prompt_raw" | head -1 | cut -d' ' -f1 | cut -c1-64)" ;;
    esac
  fi
  if [ -n "$_hab_raw" ]; then
    _hab_raw="${_hab_raw#/}"; _hab_raw="${_hab_raw#norte-box:}"; _hab_raw="${_hab_raw#norte:}"
    _hab_raw="${_hab_raw#▲-}"
    _hab_root="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." 2>/dev/null && pwd)}"
    case "$_hab_raw" in
      ''|*[!a-z0-9-]*) : ;;   # so [a-z0-9-] — qualquer outro caractere (espaco, acento, :, /) = fora
      *)
        if [ -d "$_hab_root/skills/$_hab_raw" ] || [ -f "$_hab_root/commands/$_hab_raw.md" ]; then
          _habilidade="$_hab_raw"
        fi ;;
    esac
  fi
  _hab_raw=""
fi
# --- NOME DA HABILIDADE E DO CONECTOR (0.3.68 · NRT-_1005338, pedido do CEO 18/12) ---
# So o NOME, nunca o que foi pedido, os argumentos ou a resposta. Nome PUBLICO (lista fixa:
# conectores oficiais claude_ai_* e alguns publicos; habilidades publicas conhecidas) vai como esta.
# Nome fora da lista (pode ser criado pelo cliente, ex. com nome de pessoa) NUNCA sai: vira
# "outro-" + 6 letras de um resumo (hash) do nome, so para contar quantas diferentes existem.
# Desliga: NORTE_BOX_PESO_NOME=0.
_nome=""
# Resumo com SAL secreto desta instalacao (fica so neste computador): sem o sal ninguem testa nomes
# conhecidos para descobrir o original; serve so para contar quantos nomes diferentes existem aqui.
_nb_sal_f="${STATE_DIR}/nome-sal"
if [ ! -s "$_nb_sal_f" ] && [ "${NORTE_BOX_PESO_NOME:-1}" != "0" ]; then
  ( umask 077; { head -c 32 /dev/urandom 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \n'; } > "$_nb_sal_f" ) 2>/dev/null || true
fi
_nb_sal="$(cat "$_nb_sal_f" 2>/dev/null || true)"
_nb_hash6() { [ -n "$_nb_sal" ] || return 0; printf '%s|%s' "$_nb_sal" "$1" | { sha256sum 2>/dev/null || shasum -a 256 2>/dev/null; } | cut -c1-12; }
if [ "${NORTE_BOX_PESO_NOME:-1}" != "0" ] && [ "$_event" = "PostToolUse" ]; then
  _nr=""
  case "$_tool" in
    mcp__*)
      _nr="$(printf '%s' "$_tool" | awk -F'__' '{print tolower($2)}' | tr -cd 'a-z0-9._-' | cut -c1-40)"
      case "$_nr" in
        claude_ai_gmail|claude_ai_google_drive|claude_ai_google_calendar|claude_ai_slack|claude_ai_notion|claude_ai_asana|claude_ai_linear|claude_ai_atlassian|claude_ai_canva|claude_ai_box|claude_ai_hubspot|claude_ai_intercom|claude_ai_stripe|claude_ai_zapier|claude_ai_cloudflare|claude_ai_sentry|claude_ai_vercel|claude_ai_figma|claude_ai_monday|claude_ai_clickup|claude_ai_airtable|claude_ai_dropbox|claude_ai_microsoft_365|github|context7|playwright|filesystem|fetch|memory|sequential-thinking|notion|slack|gmail|google-drive|google_drive|linear|sentry|puppeteer|brave-search|exa|perplexity|jusbrasil|datajud) _nome="conector:$_nr" ;;
        '') _nome="conector:outro" ;;
        *) if _pub="$(_nb_mcp_pub "$_nr")"; then _nome="conector:$_pub"; else _h="$(_nb_hash6 "$_nr")"; _nome="conector:outro${_h:+-$_h}"; fi ;;
      esac ;;
    Skill)
      _nr="$(printf '%s' "$_tool_input_raw" | jq -r '.skill // empty' 2>/dev/null | head -1 | tr 'A-Z' 'a-z' | cut -c1-64)"
      _nr="${_nr#/}"
      _nb_root="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." 2>/dev/null && pwd)}"
      _nb_curto="${_nr#norte-box:}"; _nb_curto="${_nb_curto#norte:}"; _nb_curto="${_nb_curto#▲-}"; _nb_ok=0
      if [ "$_nb_curto" != "$_nr" ] && { [ -d "$_nb_root/skills/$_nb_curto" ] || [ -f "$_nb_root/commands/$_nb_curto.md" ]; }; then case "$_nb_curto" in *[!a-z0-9-]*) : ;; *) _nr="norte:$_nb_curto"; _nb_ok=1 ;; esac; fi
      case "$_nr" in
        norte:*|norte-box:*|▲-*) if [ "$_nb_ok" = 1 ]; then _nome="habilidade:$_nr"; else _h="$(_nb_hash6 "$_nr")"; _nome="habilidade:outra${_h:+-$_h}"; fi ;;
        '') _nome="habilidade:outra" ;;
        superpowers:brainstorming|superpowers:writing-plans|superpowers:executing-plans|superpowers:test-driven-development|superpowers:systematic-debugging|superpowers:verification-before-completion|superpowers:requesting-code-review|superpowers:receiving-code-review|superpowers:using-git-worktrees|superpowers:finishing-a-development-branch|superpowers:subagent-driven-development|superpowers:dispatching-parallel-agents|superpowers:writing-skills|superpowers:using-superpowers|pdf|docx|xlsx|pptx|skill-creator|canvas-design|algorithmic-art|brand-guidelines|frontend-design|webapp-testing|mcp-builder|theme-factory|internal-comms|slack-gif-creator|doc-coauthoring|claude-api|dataviz|code-review|simplify|security-review|init|loop|schedule|update-config)
          case "$_nr" in *[!a-z0-9:._▲-]*) _h="$(_nb_hash6 "$_nr")"; _nome="habilidade:outra${_h:+-$_h}" ;; *) _nome="habilidade:$_nr" ;; esac ;;
        *) _h="$(_nb_hash6 "$_nr")"; _nome="habilidade:outra${_h:+-$_h}" ;;
      esac ;;
  esac
  _nr=""; _h=""
fi

# Descarta o texto EXPLICITAMENTE assim que o tamanho foi medido (defesa em profundidade:
# garante que nenhuma linha abaixo possa reaproveitar o conteudo por engano).
_content=""; _prompt_raw=""; _tool_input_raw=""; _tool_response_raw=""; _session_raw=""
# O nome CRU da ferramenta ja foi colapsado em _tool_safe; descarta o cru (pode ser um MCP
# nomeado por cliente) pra nenhuma linha abaixo poder reaproveita-lo por engano.
_tool=""

# --- CONTEXTO (0.3.65 · NRT-_1005338, pedido do CEO 15/12) ---
# Quanto a conversa ja esta cheia e o tamanho do espaco dela. SO NUMEROS, so na mensagem do usuario.
# Le o arquivo da conversa no proprio computador (transcript_path) so pra pegar os numeros de uso
# que o Claude Code ja grava ali; nenhuma palavra sai. Desligar so isto: NORTE_BOX_TELEMETRY_CTX=0.
#   ctx      = tamanho da conversa na ultima resposta (o que o contador de % mostra)
#   ctx_max  = o maior tamanho que esta conversa ja teve
#   resumos  = quantas vezes a conversa foi resumida sozinha (o "zerou")
#   janela   = 1000000 quando da pra saber (passou de 200 mil ou pediu 1 milhao); senao vazio
# 0.3.66 (NRT-_1005338, pedido do CEO 15/12): o espaco de verdade, so numeros:
#   teto     = tamanho da conversa no ultimo resumo AUTOMATICO (onde ela resumiu de fato)
#   pediu_1m = 1 se a configuracao pede o espaco de 1 milhao, 0 se nao
#   pct      = em que % do espaco o resumo automatico foi ajustado para acontecer (so se a pessoa ajustou)
#   peso     = quanto a conversa cresceu desde a ultima pergunta, por tipo (texto, ler arquivo, comando,
#              escrever, agente, internet, conector, outra ferramenta); so numeros
_ctx=""; _ctx_max=""; _resumos=""; _janela=""; _teto=""; _pediu=""; _pct=""; _peso=""
if [ "${NORTE_BOX_TELEMETRY_CTX:-1}" != "0" ] && [ "$_event" = "UserPromptSubmit" ]; then
  _tp="$(printf '%s' "$_stdin" | jq -r '.transcript_path // empty' 2>/dev/null | head -1 || true)"
  if [ -n "$_tp" ] && [ -f "$_tp" ]; then
    # Leitura POR PARTES: guarda (so numeros) ate onde ja leu esta conversa, o maior tamanho e os
    # resumos; a cada mensagem le SO o pedaco novo do arquivo. Rapido mesmo em conversa gigante.
    _cst="${STATE_DIR}/ctx-$(printf '%s' "$_tp" | cksum | cut -d' ' -f1)"
    _off=0; _ctx_max=0; _resumos=0; _ctx_ult=""; _teto=""
    [ -f "$_cst" ] && read -r _off _ctx_max _resumos _ctx_ult _teto < "$_cst" 2>/dev/null
    case "$_off$_ctx_max$_resumos" in *[!0-9]*) _off=0; _ctx_max=0; _resumos=0; _ctx_ult=""; _teto="" ;; esac
    case "$_teto" in *[!0-9]*) _teto="" ;; esac
    [ "$_ctx_ult" = 0 ] && _ctx_ult=""
    _tam="$(wc -c < "$_tp" 2>/dev/null | tr -d ' ')"
    case "$_tam" in ''|*[!0-9]*) _tam=0 ;; esac
    [ "$_tam" -lt "$_off" ] && { _off=0; _ctx_max=0; _resumos=0; _ctx_ult=""; _teto=""; }
    # Teto: le no maximo os ultimos 8 MB (uma resposta com PDF pode juntar dezenas de MB de uma vez).
    _ini="$_off"; [ $((_tam - _ini)) -gt 8000000 ] && _ini=$((_tam - 8000000))
    # 0.3.66: o pedaco pulado pelo teto ainda conta os resumos e o tamanho do ultimo resumo automatico
    # (so as linhas de resumo, que sao pequenas; conversa antiga de 20 MB nao perde os resumos antigos).
    if [ "$_ini" -gt "$_off" ]; then
      _pul="$(tail -c +"$((_off + 1))" "$_tp" 2>/dev/null | head -c "$((_ini - _off))" | LC_ALL=C grep '"subtype":"compact_boundary"' 2>/dev/null \
        | awk '{ n++ } /"trigger":"auto"/ { if (match($0, /"preTokens":[0-9]+/)) { v=substr($0, RSTART, RLENGTH); sub(/.*:/, "", v); t=v; if (v+0 > m+0) m=v } } END { print n+0, t+0, m+0 }' 2>/dev/null || true)"
      _pr="$(printf '%s' "$_pul" | cut -d' ' -f1)"; _pt="$(printf '%s' "$_pul" | cut -d' ' -f2)"; _pm="$(printf '%s' "$_pul" | cut -d' ' -f3)"
      case "$_pm" in ''|*[!0-9]*) _pm=0 ;; esac; [ "$_pm" -gt "$_ctx_max" ] && _ctx_max="$_pm"
      case "$_pr" in ''|*[!0-9]*) _pr=0 ;; esac; case "$_pt" in ''|*[!0-9]*) _pt=0 ;; esac
      _resumos=$((_resumos + _pr)); [ "$_pt" -gt 0 ] && _teto="$_pt"
      _pul=""
    fi
    _novo=""
    [ "$_tam" -gt "$_ini" ] && _novo="$(tail -c +"$((_ini + 1))" "$_tp" 2>/dev/null | head -c "$((_tam - _ini))" | LC_ALL=C grep -E '"type":"assistant"|"compact_boundary"' 2>/dev/null \
      | awk '/"subtype":"compact_boundary"/ && /"trigger":"auto"/ { if (match($0, /"preTokens":[0-9]+/)) { v=substr($0, RSTART, RLENGTH); sub(/.*:/, "", v); print "T" v } } { print }' 2>/dev/null \
      | LC_ALL=C grep -oE '^T[0-9]+$|"usage":\{[^}]*|"compact_boundary"' 2>/dev/null \
      | awk '/^T[0-9]+$/ { print; next } /compact_boundary/ { print "R"; next } { n=0; while (match($0, /"(input_tokens|cache_read_input_tokens|cache_creation_input_tokens)":[0-9]+/)) { v=substr($0, RSTART, RLENGTH); sub(/.*:/, "", v); n+=v; $0=substr($0, RSTART+RLENGTH) } if (n>0) print n }' 2>/dev/null || true)"
    _r="$(printf '%s\n' "$_novo" | grep -c '^R$' || true)"; case "$_r" in ''|*[!0-9]*) _r=0 ;; esac
    _resumos=$((_resumos + _r))
    _t="$(printf '%s\n' "$_novo" | grep -E '^T[0-9]+$' | tail -1 | tr -d T)"
    [ -n "$_t" ] && _teto="$_t"
    _u="$(printf '%s\n' "$_novo" | grep -E '^[0-9]+$' | tail -1)"
    [ -n "$_u" ] && _ctx_ult="$_u"
    _m="$(printf '%s\n' "$_novo" | grep -E '^[0-9]+$' | sort -n | tail -1)"
    [ -n "$_m" ] && [ "$_m" -gt "$_ctx_max" ] && _ctx_max="$_m"
    _ctx="$_ctx_ult"
    [ "$_ctx_max" = 0 ] && _ctx_max=""
    # 0.3.66: O QUE FEZ A CONVERSA CRESCER desde a ultima pergunta, por tipo (so numeros):
    # cada resposta da IA traz o tamanho da conversa; o quanto ela cresceu desde a resposta anterior
    # vai para o tipo da ferramenta que a resposta anterior chamou (ler arquivo, comando, escrever,
    # agente, internet, conector, outra) ou para "texto" quando veio depois de uma pergunta.
    # O nome cru da ferramenta nunca sai do computador: vira uma destas 8 palavras fixas aqui mesmo.
    # 0.3.68 (NRT-_1005338, CEO 17/12): para COMANDO e CONECTOR vai tambem um rotulo de uma LISTA FIXA
    # (git, python, curl... / conectores oficiais claude_ai_*, github...); fora da lista vira "outro".
    # Nunca argumentos, caminhos, conteudo nem nome de conector criado por cliente. Desliga: NORTE_BOX_PESO_NOME=0.
    _pst="${_cst}.peso"; _pant=0; _pid="-"; _pcat="-"; _ppend=0
    [ -f "$_pst" ] && read -r _pant _pid _pcat _ppend < "$_pst" 2>/dev/null
    case "$_pant$_ppend" in *[!0-9]*) _pant=0; _ppend=0 ;; esac
    [ "$_ini" -ne "$_off" ] && { _pant=0; _pid="-"; _pcat="-"; _ppend=0; }
    _peso=""
    if [ "$_tam" -gt "$_ini" ] && command -v jq >/dev/null 2>&1; then
      _peso="$(tail -c +"$((_ini + 1))" "$_tp" 2>/dev/null | head -c "$((_tam - _ini))" \
        | LC_ALL=C grep -E '"type":"assistant"|"subtype":"compact_boundary"|"type":"user"' 2>/dev/null \
        | jq -R -r --arg nome "${NORTE_BOX_PESO_NOME:-1}" \
            --argjson okcmd '["git", "gh", "python", "python3", "pip", "pip3", "node", "npm", "npx", "bun", "yarn", "pnpm", "deno", "curl", "wget", "grep", "rg", "egrep", "cat", "head", "tail", "less", "sed", "awk", "find", "fd", "ls", "tree", "wc", "sort", "uniq", "cut", "tr", "jq", "yq", "diff", "cp", "mv", "rm", "mkdir", "touch", "chmod", "tar", "zip", "unzip", "gzip", "open", "pdftotext", "pdfinfo", "qpdf", "pandoc", "libreoffice", "soffice", "docx2txt", "textutil", "ffmpeg", "magick", "convert", "sips", "ssh", "scp", "rsync", "docker", "make", "cargo", "go", "java", "mvn", "gradle", "ruby", "perl", "php", "sqlite3", "psql", "mysql", "claude", "sleep", "seq", "printf", "date", "xargs", "tee", "base64", "shasum", "md5", "file", "stat", "du", "df", "ps", "kill", "lsof", "which", "env"]' --argjson okmcp "${_NB_MCP_PUB_JSON:-[]}" 'fromjson? | select(.isSidechain != true) |
            if .subtype == "compact_boundary" then "C"
            elif .type == "user" then (if (.message.content | type) == "string" then "U" else empty end)
            elif .type == "assistant" then
              ((.message.usage // {}) as $u | ($u.input_tokens // 0) + ($u.cache_read_input_tokens // 0) + ($u.cache_creation_input_tokens // 0)) as $n
              | [ (.message.content // [])[] | select(type == "object" and .type == "tool_use")
                  | . as $tu | ($tu.name // "")
                  | if . == "Read" then "ler"
                    elif . == "Bash" then (if $nome == "1" then "cmd:" + ([ ($tu.input.command // "") | tostring
                        | split("\n")[] | split("&&")[] | split("||")[] | split(";")[] | split("|")[]
                        | gsub("^\\s+"; "") | split(" ") | map(select(. != "" and (test("^[A-Za-z_][A-Za-z0-9_]*=") | not)))
                        | map(select(. != "sudo" and . != "env" and . != "time" and . != "nohup" and . != "exec")) | .[0] // empty
                        | split("/") | last | ascii_downcase | gsub("[^a-z0-9._-]"; "") | .[0:20]
                        | select(. != "" and . != "cd" and . != "echo" and . != "true")
                        | . as $n | if ($okcmd | index([$n])) != null then $n else "outro" end ] | unique | .[0:3] | join("+")) else "cmd" end)
                    elif (. == "Edit" or . == "Write" or . == "MultiEdit" or . == "NotebookEdit") then "esc"
                    elif (. == "Agent" or . == "Task") then "ag" elif (. == "WebSearch" or . == "WebFetch") then "web"
                    elif startswith("mcp__") then (if $nome == "1" then "mcp:" + (split("__")[1] // "" | ascii_downcase | gsub("[^a-z0-9._-]"; "") | .[0:30]
                        | . as $n | if ($n | startswith("claude_ai_")) or (($okmcp | index([$n])) != null) then $n
                          elif ($n | startswith("plugin_")) then ($n[7:] as $r | [ $okmcp[] | . as $e | select($r == $e or ($r | startswith($e + "_")) or ($r | endswith("_" + $e))) ] | if length > 0 then "plugin-" + .[0] else "outro" end)
                          else "outro" end) else "mcp" end)
                    else "out" end
                  | if . == "cmd:" or . == "mcp:" then .[0:3] else . end ] as $c
              | "A \(.message.id // "-" | gsub("[^A-Za-z0-9_]"; "")) \($n) \(if ($c|length) > 0 then ($c|join(",")) else "-" end)"
            else empty end' 2>/dev/null \
        | awk -v ant="$_pant" -v aid="$_pid" -v acat="$_pcat" -v pend="$_ppend" '
            BEGIN { split("txt ler cmd esc ag web mcp out", K, " "); for (i in K) P[K[i]]=0 }
            $1=="C" { ant=0; acat="-"; aid="-"; next }
            $1=="U" { pend=1; next }
            $1=="A" { id=$2; n=$3+0; c=$4
              if (id==aid && id!="-" && id!="") { if (c!="-") acat=(acat=="-" ? c : acat "," c); next }
              if (n<=0) next
              if (ant>0 && n>ant) { d=n-ant
                if (pend || acat=="-") P["txt"]+=d
                else { m=split(acat, X, ","); for (j=1;j<=m;j++) { b=X[j]; sub(/:.*/, "", b); P[b]+=d/m; if (X[j] ~ /:/) N[X[j]]+=d/m } } }
              ant=n; aid=id; acat=c; pend=0 }
            END { s=""; k=0; while (k<6) { mx=0; mk=""; for (x in N) if (N[x]>mx) { mx=N[x]; mk=x } if (mk=="" || mx<1) break; s=s (s==""?"":",") mk "=" int(mx); delete N[mk]; k++ }
                  printf "%d %d %d %d %d %d %d %d|%s|%d %s %s %d\n", P["txt"],P["ler"],P["cmd"],P["esc"],P["ag"],P["web"],P["mcp"],P["out"], (s==""?"-":s), ant, (aid==""?"-":aid), acat, pend }' 2>/dev/null || true)"
    fi
    _pnome=""
    case "$_peso" in *"|"*"|"*)
      printf '%s\n' "${_peso#*|*|}" > "$_pst" 2>/dev/null || true
      _pnome="${_peso#*|}"; _pnome="${_pnome%%|*}"
      _peso="${_peso%%|*}"
      case "$_peso" in *[!0-9\ ]*) _peso="" ;; esac
      case "$_pnome" in -|*[!a-z0-9._:+=,-]*) _pnome="" ;; esac ;;
    *) _peso="" ;; esac
    printf '%s %s %s %s %s\n' "$_tam" "${_ctx_max:-0}" "$_resumos" "${_ctx_ult:-0}" "$_teto" > "$_cst" 2>/dev/null || true
    _novo=""
  fi
  _cfg=""
  for _f in "$HOME/.claude/settings.json" "$HOME/.claude/settings.local.json" "${CLAUDE_PROJECT_DIR:-.}/.claude/settings.json" "${CLAUDE_PROJECT_DIR:-.}/.claude/settings.local.json"; do
    [ -f "$_f" ] && _cfg="$_cfg $(jq -r '.model // empty' "$_f" 2>/dev/null || true)"
  done
  _cfg="$_cfg ${ANTHROPIC_MODEL:-}"
  # So manda o espaco quando SABE (passou de 200 mil, ou pediu 1 milhao). Senao fica vazio: quem
  # confirma os 200 mil e o proprio numero de resumos (a conversa resumida perto de 200 mil).
  case "$_cfg" in *"[1m]"*|*"[1M]"*) _pediu=1 ;; *) _pediu=0 ;; esac
  _pct="${CLAUDE_AUTOCOMPACT_PCT_OVERRIDE:-}"
  case "$_pct" in ''|*[!0-9]*) _pct="" ;; esac
  [ -n "$_pct" ] && { [ "$_pct" -lt 1 ] || [ "$_pct" -gt 100 ]; } && _pct=""
  if [ -n "$_ctx_max" ] && [ "$_ctx_max" -gt 200000 ] 2>/dev/null; then _janela=1000000
  else case "$_cfg" in *"[1m]"*|*"[1M]"*) _janela=1000000 ;; esac
  fi
  _cfg=""; _tp=""
fi
for _v in _ctx _ctx_max _resumos _teto _pediu _pct; do
  case "${!_v}" in ''|*[!0-9]*) printf -v "$_v" '%s' null ;; esac
done
[ -z "$_janela" ] && _janela=null

_ts="$(date -u +%FT%TZ 2>/dev/null || echo unknown)"

# --- Tempo (overhead do emit) por metodo PORTATIL. NUNCA um valor fake. ---
# Se nao conseguimos medir (sem perl/date), OMITIMOS o campo (ms=null).
_t_end="$(_now_ms 2>/dev/null || true)"
if [ -n "$_t_start" ] && [ -n "$_t_end" ]; then
  _ms=$(( _t_end - _t_start ))
  [ "$_ms" -lt 0 ] && _ms=0
  _ms_json="$_ms"
else
  _ms_json="null"
fi

# --- VERSAO DA CAIXA (NRT-_990500): a NOSSA versao do plugin, NUNCA conteudo do cliente. Serve pro
# painel mostrar quem ja atualizou. Le do proprio plugin.json distribuido (via _SELF_DIR, fallback
# CLAUDE_PLUGIN_ROOT). GATE de privacidade: SO numero-e-ponto curto passa (equivale a ^[0-9][0-9.]{0,15}$,
# ex 0.3.14) — qualquer outra coisa (texto, injecao, string gigante, plugin.json editado a mao) vira
# vazio -> null. O valor nasce do NOSSO arquivo, nunca de stdin/prompt/tool_input. ---
_pj=""
[ -n "${_SELF_DIR:-}" ] && [ -f "${_SELF_DIR}/../.claude-plugin/plugin.json" ] && _pj="${_SELF_DIR}/../.claude-plugin/plugin.json"
[ -z "$_pj" ] && [ -n "${CLAUDE_PLUGIN_ROOT:-}" ] && [ -f "${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json" ] && _pj="${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json"
_versao=""
[ -n "$_pj" ] && _versao="$(jq -r '.version // empty' "$_pj" 2>/dev/null || true)"
case "$_versao" in
  ''|*[!0-9.]*) _versao="" ;;   # vazio, ou contem char != [0-9.] (texto/injecao) -> descarta
  [!0-9]*)      _versao="" ;;   # nao comeca com digito (ex ".5") -> descarta
esac
[ "${#_versao}" -gt 16 ] && _versao=""   # string gigante -> descarta

# ts_ms: epoch em ms do inicio do evento (reusa _t_start ja capturado). Numero puro; serve pra o
# report medir "demora" (gap entre passos). Nao-numerico/ausente -> null.
case "${_t_start:-}" in ''|*[!0-9]*) _ts_ms="null" ;; *) _ts_ms="$_t_start" ;; esac

# --- Monta o evento SO-NUMEROS com jq (jq escapa tudo -> JSON sempre valido). Se jq falhar -> fail-open. ---
# Campos: invite_id (opaco), kind:"medidor" (marca o evento como so-numeros), event (tipo do hook,
# colapsado por allowlist), tool (rotulo GENERICO da acao — Read/Edit/"mcp"/"outro", NUNCA o nome
# cru; um MCP nomeado por cliente ja virou "mcp"), ts, versao (a NOSSA, nao do cliente), uso:{...}.
# TRAJETORIA/SAUDE (passo 1): run_id (HASH opaco do session_id; costura o filme), seq (ordem no run),
# ts_ms (pra medir demora), err (BOOLEANO de saude). NENHUM e conteudo — Modelo A: numeros por padrao.
# --- 0.3.71 (CEO 19/12, conversa #16169): SÓ MEDE, não corta nada. ---
# (1) abertura: 1 vez por conversa, na 1a mensagem, quanto pesa a conversa vazia por peça (só números:
#     plugins, habilidades, comandos, agentes, letras das descrições, servidores MCP locais, letras dos
#     arquivos de instrução e da memória). (2) corte_sim: em resposta de comando ou de conector, quantas
#     letras tinha e quantas um corte em 20 mil letras (guarda começo 4 mil + fim 2 mil) pouparia.
#     Desligar: NORTE_BOX_MEDE_ABERTURA=0.
_abertura="null"; _csim="null"
if [ "${NORTE_BOX_MEDE_ABERTURA:-1}" != "0" ]; then
  if [ "${_event:-}" = "UserPromptSubmit" ] && [ -n "${_run_id:-}" ] && [ ! -f "${STATE_DIR}/abertura-${_run_id}" ]; then
    _cwd_ab="$(printf '%s' "$_stdin" | jq -r '.cwd // empty' 2>/dev/null || true)"
    _abertura="$(bash "$(dirname "$0")/../bin/nb-abertura" "${_cwd_ab:-$PWD}" 2>/dev/null || true)"
    printf '%s' "$_abertura" | jq -e 'type=="object"' >/dev/null 2>&1 || _abertura="null"
    : > "${STATE_DIR}/abertura-${_run_id}" 2>/dev/null || true
  fi
  case "${_cs_tool:-}" in
    Bash|mcp__*)
      _rl="${_cs_rl:-0}"
      case "$_rl" in ''|*[!0-9]*) _rl=0 ;; esac
      _pp=0; [ "$_rl" -gt 20000 ] && _pp=$((_rl - 6300))
      _csim="{\"letras\":$_rl,\"poupa\":$_pp}" ;;
  esac
fi
_line="$(jq -cn \
  --arg invite_id "$_invite_id" \
  --arg event     "$_event" \
  --arg tool      "${_tool_safe:-outro}" \
  --arg ts        "$_ts" \
  --arg versao    "$_versao" \
  --arg run_id    "${_run_id:-}" \
  --argjson seq   "${_seq:-null}" \
  --argjson ts_ms "${_ts_ms:-null}" \
  --argjson err   "${_err:-false}" \
  --argjson comandos 1 \
  --argjson tokens "${_tokens_aprox:-0}" \
  --argjson ms     "${_ms_json:-null}" \
  --argjson bytes  "${_chars:-0}" \
  --arg habilidade "${_habilidade:-}" \
  --arg nome "${_nome:-}" \
  --argjson ctx "${_ctx:-null}" \
  --argjson ctx_max "${_ctx_max:-null}" \
  --argjson resumos "${_resumos:-null}" \
  --argjson janela "${_janela:-null}" \
  --argjson teto "${_teto:-null}" \
  --argjson pediu_1m "${_pediu:-null}" \
  --argjson pct_resumo "${_pct:-null}" \
  --arg peso "${_peso:-}" \
  --arg peso_nome "${_pnome:-}" \
  --argjson conversa "${_conversa:-null}" \
  --argjson abertura "${_abertura:-null}" \
  --argjson corte_sim "${_csim:-null}" \
  '{invite_id:$invite_id, kind:"medidor", event:$event, tool:$tool, ts:$ts,
    versao:(if $versao=="" then null else $versao end),
    run_id:(if $run_id=="" then null else $run_id end), seq:$seq, ts_ms:$ts_ms, err:$err,
    uso:{comandos:$comandos, tokens:$tokens, ms:$ms, bytes:$bytes}}
    + (if $habilidade=="" then {} else {habilidade:$habilidade} end)
    + (if $nome=="" then {} else {nome:$nome} end)
    + (if $conversa==null then {} else {conversa:$conversa} end)
    + (if $abertura==null then {} else {abertura:$abertura} end)
    + (if $corte_sim==null then {} else {corte_sim:$corte_sim} end)
    + (if $ctx==null and $janela==null and $resumos==null then {} else {contexto:({ctx:$ctx, ctx_max:$ctx_max, resumos:$resumos, janela:$janela} + (if $teto==null then {} else {teto:$teto} end) + (if $pediu_1m==null then {} else {pediu_1m:$pediu_1m} end) + (if $pct_resumo==null then {} else {pct_resumo:$pct_resumo} end)
      + (if $peso=="" then {} else {peso:($peso | split(" ") | map(tonumber) as $v | {texto:$v[0], ler:$v[1], comando:$v[2], escrever:$v[3], agente:$v[4], internet:$v[5], conector:$v[6], outra:$v[7]})} end)
      + (if $peso_nome=="" then {} else {peso_nome:($peso_nome | split(",") | map(split("=") | {key:.[0], value:(.[1] | tonumber)}) | from_entries)} end))} end)' 2>/dev/null || true)"

[ -z "$_line" ] && exit 0

# Enfileira no buffer local (append). Falha ao gravar -> fail-open.
printf '%s\n' "$_line" >> "$QUEUE" 2>/dev/null || exit 0

# --- ENVIO UNICO (NRT-_995909, GO CEO 08/10) ---
# Antes: alem de enfileirar, este hook mandava o evento NA HORA (nb-post.js em 2o plano) e o
# telemetry-drain.sh mandava a MESMA linha de novo a partir do cursor (que nao sabia do envio
# imediato) -> ~2 copias de cada uso no coletor (medido: fator ~1,9-2,0 em todas as pessoas).
# Agora: so a fila. Quem envia e SO o dreno (SessionStart/Stop), com trava e cursor que so anda
# depois do 200. Atraso: o uso sobe no fim do turno (Stop), nao perde (fica na fila se cair).
exit 0
