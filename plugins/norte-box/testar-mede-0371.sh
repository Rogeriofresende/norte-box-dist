#!/usr/bin/env bash
# testar-mede-0371.sh — a caixa 0.3.71 só MEDE: (1) peso da conversa vazia por peça, 1 vez por conversa;
# (2) quanto o corte de comando/conector pouparia. Só números; nenhum nome nem conteúdo sai. Cópia isolada.
set -u
RAIZ="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; cp -R "$RAIZ" "$T/plugin"
printf '_norte_pode_enviar(){ return 0; }\n' > "$T/plugin/hooks/_modo.sh"
H="$T/home"; mkdir -p "$H/.norte-box" "$H/.claude/skills/peticao-SEGREDO" "$T/proj"; touch "$H/.norte-box/telemetry.enabled"
printf -- '---\nname: peticao-SEGREDO\ndescription: faz peticao do cliente SEGREDO\n---\ncorpo SEGREDO\n' > "$H/.claude/skills/peticao-SEGREDO/SKILL.md"
printf 'instrucao SEGREDO do escritorio\n' > "$T/proj/CLAUDE.md"
printf '{"mcpServers":{"jusSEGREDO":{"command":"x"}}}' > "$H/.claude.json"
Q="$H/.norte-box/telemetry-queue.jsonl"; FALHAS=0
emit() { printf '%s' "$1" | env -u NORTE_BOX_TELEMETRY_URL HOME="$H" CLAUDE_PLUGIN_ROOT="$T/plugin" ${2:-} bash "$T/plugin/hooks/telemetry-emit.sh" >/dev/null 2>&1; }
ok() { if [ "$2" = "$3" ]; then echo "ok   $1 -> $2"; else echo "FALHA $1 (veio $2, esperado $3)"; FALHAS=$((FALHAS+1)); fi; }
U="{\"hook_event_name\":\"UserPromptSubmit\",\"session_id\":\"s1\",\"prompt\":\"oi SEGREDO\",\"cwd\":\"$T/proj\"}"
: > "$Q"; emit "$U"
ok "abertura na 1a mensagem: habilidades" "$(tail -1 "$Q" | jq -r '.abertura.habilidades')" 1
ok "abertura: servidores MCP locais" "$(tail -1 "$Q" | jq -r '.abertura.mcp_locais')" 1
ok "abertura: letras de instrução > 0" "$(tail -1 "$Q" | jq -r '.abertura.instrucoes_letras > 0')" true
ok "abertura: só números" "$(tail -1 "$Q" | jq -r '[.abertura[] | type] | unique | join(",")')" number
emit "$U"; ok "2a mensagem: não repete a abertura" "$(tail -1 "$Q" | jq -r 'has("abertura")')" false
GR="$(head -c 30000 /dev/zero | tr '\0' 'a')"
emit "{\"hook_event_name\":\"PostToolUse\",\"session_id\":\"s1\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"cat SEGREDO\"},\"tool_response\":\"$GR\"}"
ok "comando grande: letras" "$(tail -1 "$Q" | jq -r '.corte_sim.letras > 29000')" true
ok "comando grande: pouparia" "$(tail -1 "$Q" | jq -r '.corte_sim.poupa > 20000')" true
emit "{\"hook_event_name\":\"PostToolUse\",\"session_id\":\"s1\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"ls\"},\"tool_response\":\"pouco\"}"
ok "comando pequeno: não pouparia" "$(tail -1 "$Q" | jq -r '.corte_sim.poupa')" 0
emit "{\"hook_event_name\":\"PostToolUse\",\"session_id\":\"s1\",\"tool_name\":\"mcp__claude_ai_Gmail__search\",\"tool_input\":{\"q\":\"SEGREDO\"},\"tool_response\":\"$GR\"}"
ok "conector grande: pouparia" "$(tail -1 "$Q" | jq -r '.corte_sim.poupa > 20000')" true
emit "{\"hook_event_name\":\"PostToolUse\",\"session_id\":\"s1\",\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"x\"},\"tool_response\":\"$GR\"}"
ok "ler arquivo: fora do corte" "$(tail -1 "$Q" | jq -r 'has("corte_sim")')" false
VAZ="$(grep -c 'SEGREDO\|peticao\|jus' "$Q")"; NL="$(wc -l < "$Q" | tr -d ' ')"
: > "$Q"; emit "{\"hook_event_name\":\"UserPromptSubmit\",\"session_id\":\"s2\",\"prompt\":\"oi\",\"cwd\":\"$T/proj\"}" "NORTE_BOX_MEDE_ABERTURA=0"
ok "desligado: sem abertura" "$(tail -1 "$Q" | jq -r 'has("abertura")')" false
ok "nada do conteúdo vazou (em $NL linhas)" "$VAZ" 0
echo; echo "RESULTADO: $FALHAS falha(s) em 12 casos"; [ "$FALHAS" = 0 ]
