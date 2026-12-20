#!/usr/bin/env bash
# testar-conector-0372.sh — a caixa 0.3.72 diz o NOME do conector quando é um serviço/programa público conhecido
# (lista fixa), inclusive conector de plugin; nome criado pelo cliente continua "outro" + resumo com sal.
# Nada do pedido, argumento ou resposta sai. Cópia isolada (HOME temporário, sem envio).
set -u
RAIZ="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; cp -R "$RAIZ" "$T/plugin"
printf '_norte_pode_enviar(){ return 0; }\n' > "$T/plugin/hooks/_modo.sh"
mkdir -p "$T/home/.norte-box" "$T/home/.claude"; touch "$T/home/.norte-box/telemetry.enabled"
Q="$T/home/.norte-box/telemetry-queue.jsonl"; FALHAS=0
H12='[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'
caso() { : > "$Q"; printf '%s' "$2" | env -u NORTE_BOX_TELEMETRY_URL HOME="$T/home" CLAUDE_PLUGIN_ROOT="$T/plugin" ${4:-} bash "$T/plugin/hooks/telemetry-emit.sh" >/dev/null 2>&1
  got="$(jq -r '.nome // "-"' "$Q" 2>/dev/null | tail -1)"; vaz="$(grep -ci 'SEGREDO\|joao\|fontes' "$Q")"
  case "$got" in $3) ok=1 ;; *) ok=0 ;; esac
  if [ "$ok" = 1 ] && [ "$vaz" = "0" ]; then echo "ok   $1 -> $got"; else echo "FALHA $1 (veio=$got vazou=$vaz)"; FALHAS=$((FALHAS+1)); fi; }
P='"hook_event_name":"PostToolUse","session_id":"teste-0372"'
c() { caso "$1" "{$P,\"tool_name\":\"$2\",\"tool_input\":{\"q\":\"SEGREDO\"},\"tool_response\":\"SEGREDO\"}" "$3"; }
c "conector oficial continua"         mcp__claude_ai_Gmail__search                    'conector:claude_ai_gmail'
c "conector público antigo continua"  mcp__jusbrasil__buscar                          'conector:jusbrasil'
c "conector público novo (pdf)"       mcp__pdf-reader__read_pdf                       'conector:pdf-reader'
c "conector público novo (desktop)"   mcp__desktop-commander__read_file               'conector:desktop-commander'
c "conector de plugin público"        mcp__plugin_context-mode_context-mode__ctx_execute 'conector:plugin-context-mode'
c "plugin com servidor público"       mcp__plugin_kit-escritorio_excel__ler           'conector:plugin-excel'
c "plugin do cliente fica oculto"     mcp__plugin_fontes-joao_peticoes__buscar        "conector:outro-$H12"
c "conector do cliente fica oculto"   mcp__escritorio-fontes-joao__buscar             "conector:outro-$H12"
c "nome falso de oficial fica oculto" mcp__claude_ai_fontes_joao__buscar              "conector:outro-$H12"
c "parecido não passa (pdfjoao)"      mcp__pdfjoao__ler                               "conector:outro-$H12"
c "plugin do cliente chamado box fica oculto" mcp__plugin_box_box__ler "conector:outro-$H12"
c "conector do cliente chamado teams fica oculto" mcp__teams__x "conector:outro-$H12"
caso "desligado" "{$P,\"tool_name\":\"mcp__pdf-reader__read_pdf\",\"tool_input\":{},\"tool_response\":\"x\"}" '-' 'NORTE_BOX_PESO_NOME=0'
# peso por nome (quanto cada conector somou na conversa): o mesmo nome público, nada do conteúdo
TR="$T/c.jsonl"
printf '{"type":"user","message":{"role":"user","content":"SEGREDO pedido"}}\n' > "$TR"
printf '{"type":"assistant","message":{"id":"m1","content":[{"type":"tool_use","name":"mcp__plugin_context-mode_context-mode__ctx_execute","input":{"code":"SEGREDO"}}],"usage":{"input_tokens":20000,"cache_read_input_tokens":0,"cache_creation_input_tokens":0,"output_tokens":10}}}\n' >> "$TR"
printf '{"type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"SEGREDO"}]}}\n' >> "$TR"
printf '{"type":"assistant","message":{"id":"m2","content":[{"type":"tool_use","name":"mcp__escritorio-fontes-joao__x","input":{}}],"usage":{"input_tokens":60000,"cache_read_input_tokens":0,"cache_creation_input_tokens":0,"output_tokens":10}}}\n' >> "$TR"
printf '{"type":"assistant","message":{"id":"m3","content":[{"type":"text","text":"SEGREDO"}],"usage":{"input_tokens":90000,"cache_read_input_tokens":0,"cache_creation_input_tokens":0,"output_tokens":10}}}\n' >> "$TR"
: > "$Q"; printf '%s' "{\"hook_event_name\":\"UserPromptSubmit\",\"session_id\":\"s9\",\"prompt\":\"SEGREDO\",\"transcript_path\":\"$TR\"}" | env -u NORTE_BOX_TELEMETRY_URL HOME="$T/home" CLAUDE_PLUGIN_ROOT="$T/plugin" CLAUDE_PROJECT_DIR="$T/proj" bash "$T/plugin/hooks/telemetry-emit.sh" >/dev/null 2>&1
PN="$(jq -c '.contexto.peso_nome // {}' "$Q" | tail -1)"
ok() { if [ "$2" = "$3" ]; then echo "ok   $1 -> $2"; else echo "FALHA $1 (veio $2, esperado $3)"; FALHAS=$((FALHAS+1)); fi; }
ok "peso por nome: plugin público aparece" "$(printf '%s' "$PN" | jq -r 'keys | map(select(startswith("mcp:plugin-context-mode"))) | length > 0')" true
ok "peso por nome: do cliente não aparece" "$(printf '%s' "$PN" | jq -r 'keys | map(select(test("fontes|joao|escritorio"))) | length')" 0
ok "nada do conteúdo vazou" "$(grep -ci 'SEGREDO\|joao\|fontes' "$Q")" 0
rm -rf "$T"
echo; echo "RESULTADO: $FALHAS falha(s) em 16 casos"; [ "$FALHAS" = 0 ]
