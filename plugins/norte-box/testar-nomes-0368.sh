#!/usr/bin/env bash
# testar-nomes-0368.sh — prova do campo "nome" do medidor (0.3.68): nome PUBLICO de habilidade e
# conector vai como esta; nome criado pelo cliente vira "outro-<6 letras>"; nada do pedido vaza.
# Roda numa copia isolada (HOME temporario, sem envio).
set -u
RAIZ="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; cp -R "$RAIZ" "$T/plugin"
printf '_norte_pode_enviar(){ return 0; }\n' > "$T/plugin/hooks/_modo.sh"
mkdir -p "$T/home/.norte-box"; touch "$T/home/.norte-box/telemetry.enabled"
Q="$T/home/.norte-box/telemetry-queue.jsonl"; FALHAS=0
caso() { : > "$Q"; printf '%s' "$2" | env -u NORTE_BOX_TELEMETRY_URL HOME="$T/home" CLAUDE_PLUGIN_ROOT="$T/plugin" ${4:-} bash "$T/plugin/hooks/telemetry-emit.sh"
  got="$(jq -r '.nome // "-"' "$Q" 2>/dev/null | tail -1)"; vaz="$(grep -ci 'SEGREDO\|joao\|prontuario\|fontes\|clinica' "$Q")"
  case "$got" in $3) ok=1 ;; *) ok=0 ;; esac
  if [ "$ok" = 1 ] && [ "$vaz" = "0" ]; then echo "ok   $1 -> $got"; else echo "FALHA $1 (veio=$got vazou=$vaz)"; FALHAS=$((FALHAS+1)); fi; }
P='"hook_event_name":"PostToolUse","session_id":"teste-0368"'
caso "conector oficial"           "{$P,\"tool_name\":\"mcp__claude_ai_Gmail__search\",\"tool_input\":{\"q\":\"SEGREDO\"},\"tool_response\":\"SEGREDO\"}" 'conector:claude_ai_gmail'
caso "conector publico"           "{$P,\"tool_name\":\"mcp__jusbrasil__buscar\",\"tool_input\":{\"q\":\"SEGREDO\"},\"tool_response\":\"x\"}" 'conector:jusbrasil'
caso "conector criado por cliente" "{$P,\"tool_name\":\"mcp__clinica-dr-joao__buscar_prontuario\",\"tool_input\":{\"id\":\"SEGREDO\"},\"tool_response\":\"SEGREDO\"}" 'conector:outro-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'
caso "habilidade publica"         "{$P,\"tool_name\":\"Skill\",\"tool_input\":{\"skill\":\"pdf\",\"args\":\"SEGREDO\"},\"tool_response\":\"x\"}" 'habilidade:pdf'
caso "habilidade de plugin publico" "{$P,\"tool_name\":\"Skill\",\"tool_input\":{\"skill\":\"superpowers:brainstorming\"},\"tool_response\":\"x\"}" 'habilidade:superpowers:brainstorming'
caso "habilidade da Norte"        "{$P,\"tool_name\":\"Skill\",\"tool_input\":{\"skill\":\"norte:obrigado\"},\"tool_response\":\"x\"}" 'habilidade:norte:obrigado'
caso "habilidade do cliente"      "{$P,\"tool_name\":\"Skill\",\"tool_input\":{\"skill\":\"peticao-escritorio-fontes\",\"args\":\"SEGREDO\"},\"tool_response\":\"x\"}" 'habilidade:outra-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'
A1="$(jq -r .nome "$Q")"
caso "mesma do cliente, mesmo codigo" "{$P,\"tool_name\":\"Skill\",\"tool_input\":{\"skill\":\"peticao-escritorio-fontes\"},\"tool_response\":\"x\"}" "$A1"
SEMSAL="$(printf 'peticao-escritorio-fontes' | { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-12)"
case "$A1" in *"$SEMSAL"*) echo "FALHA resumo sem sal (da para adivinhar)"; FALHAS=$((FALHAS+1)) ;; *) echo "ok   resumo usa sal secreto (nao bate com resumo sem sal)" ;; esac
caso "conector com nome falso de oficial" "{$P,\"tool_name\":\"mcp__claude_ai_clinica_dr_joao__buscar\",\"tool_input\":{},\"tool_response\":\"x\"}" 'conector:outro-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'
caso "habilidade com nome falso da Norte" "{$P,\"tool_name\":\"Skill\",\"tool_input\":{\"skill\":\"norte:peticao-joao\"},\"tool_response\":\"x\"}" 'habilidade:outra-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'
caso "habilidade com nome falso de plugin" "{$P,\"tool_name\":\"Skill\",\"tool_input\":{\"skill\":\"superpowers:caso-joao\"},\"tool_response\":\"x\"}" 'habilidade:outra-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'

caso "comando nao ganha nome"     "{$P,\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"cat SEGREDO\"},\"tool_response\":\"x\"}" '-'
caso "desligado"                  "{$P,\"tool_name\":\"mcp__claude_ai_Gmail__search\",\"tool_input\":{},\"tool_response\":\"x\"}" '-' 'NORTE_BOX_PESO_NOME=0'
rm -rf "$T"
echo "RESULTADO: $FALHAS falha(s) em 14 casos"
[ "$FALHAS" = 0 ]
