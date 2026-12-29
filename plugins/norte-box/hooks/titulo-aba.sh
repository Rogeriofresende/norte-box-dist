#!/usr/bin/env bash
# titulo-aba.sh — o nome da conversa no VS Code vira "▲N — objetivo" (0.3.74 · pedido do CEO 28/12, conversa ▲963;
# 0.3.75: sem resumo do Claude usa o objetivo declarado NESTA conversa e, sem ele, fica só "▲N" — CEO 29/12).
# Onde aparece: no topo do painel do Claude Code (onde hoje fica "Claude Code" ou o nome que o Claude deu)
# e na lista de conversas.
#   ▲N       = o número da conversa na caixa (~/.norte-box/conversas.map), o mesmo da barrinha de baixo.
#   objetivo = nesta ordem: o nome que VOCÊ deu (/rename) > o resumo curto que o Claude cria na 1ª
#              resposta > o objetivo que você declarou NESTA conversa com /norte:objetivo (o texto do
#              comando, copiado como está). Sem nenhum dos três, o título fica só "▲N".
#              (O objetivo guardado na fichinha vale pro computador todo, não por conversa — por isso
#              só conta o que foi declarado dentro desta conversa.)
# Roda a cada mensagem; só troca o título quando ele muda (não enche a conversa de linhas iguais).
# Robô (número N.k ou ◷k) não ganha título. Nada sai da máquina; só lê o mapa local e a conversa.
# FAIL-OPEN: sem número ou qualquer erro → não faz nada (fica como hoje). Sai 0 sempre.
# Desligar: NORTE_BOX_TITULO=0 ou touch ~/.norte-box/titulo-off
set -u
[ "${NORTE_BOX_TITULO:-1}" = "0" ] && exit 0
ST="${NORTE_BOX_DIR:-$HOME/.norte-box}"
[ -f "$ST/titulo-off" ] && exit 0
export LC_ALL=C

IN="$(cat 2>/dev/null || true)"
SID="$(printf '%s' "$IN" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([0-9a-zA-Z-]*\)".*/\1/p' | head -1)"
case "$SID" in ''|*[!0-9a-zA-Z-]*) exit 0 ;; esac
TP="$(printf '%s' "$IN" | sed -n 's/.*"transcript_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 | sed 's/\\\\/\\/g')"
[ -n "$TP" ] && [ -f "$TP" ] || exit 0

MAP="$ST/conversas.map"
[ -f "$MAP" ] || exit 0
N="$(awk -F '\t' -v s="$SID" '$1==s {v=$2} END{print v}' "$MAP" 2>/dev/null | tr -d '\r[:space:]')"
case "$N" in ''|*[!0-9]*) exit 0 ;; esac

# Valores ficam como estão no arquivo (já escapados em JSON) — assim voltam iguais na saída.
_ultimo() { grep -a -o -E "\"$1\":\"([^\"\\\\]|\\\\.)*\"" "$TP" 2>/dev/null | tail -n "${2:-1}" | sed -E "s/^\"$1\":\"//; s/\"\$//"; }
PRE="▲$N — "
ATUAL="$(_ultimo customTitle)"
# nome dado por você = o último título que não começa com ▲ (os com ▲ são desta regra)
MANUAL="$(_ultimo customTitle 50 | grep -v '^▲' | tail -n 1)"
NOME="$MANUAL"
[ -n "$NOME" ] || NOME="$(_ultimo aiTitle)"
if [ -z "$NOME" ]; then
  # objetivo declarado nesta conversa: <command-name>/norte:objetivo</command-name>\n<command-args>TEXTO</command-args>
  NOME="$(grep -a -o -E '<command-name>/(norte:|▲-)?objetivo</command-name>\\n<command-args>[^<]+</command-args>' "$TP" 2>/dev/null \
    | tail -n 1 | sed -E 's/^.*<command-args>//; s/<\/command-args>$//; s/\\[nrt]/ /g; s/^ +//; s/ +$//')"
fi
if [ -n "$NOME" ]; then QUERO="$PRE$NOME"; else QUERO="▲$N"; fi
[ "$ATUAL" = "$QUERO" ] && exit 0
printf '{"hookSpecificOutput":{"hookEventName":"UserPromptSubmit","sessionTitle":"%s"}}\n' "$QUERO"
exit 0
