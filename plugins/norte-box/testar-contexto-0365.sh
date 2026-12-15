#!/usr/bin/env bash
# testar-contexto-0365.sh — prova dos numeros de CONTEXTO do medidor (0.3.65). Copia isolada (HOME
# temporario, sem envio). Sai 0 so se os casos passarem e nenhuma palavra da conversa vazar.
set -u
RAIZ="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; cp -R "$RAIZ" "$T/plugin"
printf '_norte_pode_enviar(){ return 0; }\n' > "$T/plugin/hooks/_modo.sh"
mkdir -p "$T/home/.norte-box" "$T/home/.claude"; touch "$T/home/.norte-box/telemetry.enabled"
Q="$T/home/.norte-box/telemetry-queue.jsonl"; FALHAS=0
conversa() { # $1 arquivo, depois pares input:cache_read
  f="$1"; shift; : > "$f"
  printf '{"type":"user","message":{"role":"user","content":"SEGREDO do cliente"}}\n' >> "$f"
  for u in "$@"; do i="${u%%:*}"; c="${u##*:}"
    printf '{"type":"assistant","message":{"model":"claude-opus-5-5","content":[{"type":"text","text":"SEGREDO resposta"}],"usage":{"input_tokens":%s,"cache_read_input_tokens":%s,"cache_creation_input_tokens":0,"output_tokens":50}}}\n' "$i" "$c" >> "$f"
  done; }
caso() { # nome, stdin, esperado(ctx/ctx_max/resumos/janela/fonte), env extra
  : > "$Q"; printf '%s' "$2" | env -u NORTE_BOX_TELEMETRY_URL -u ANTHROPIC_MODEL HOME="$T/home" CLAUDE_PLUGIN_ROOT="$T/plugin" CLAUDE_PROJECT_DIR="$T/proj" ${4:-} bash "$T/plugin/hooks/telemetry-emit.sh"
  got="$(jq -r 'if .contexto then "\(.contexto.ctx)/\(.contexto.ctx_max)/\(.contexto.resumos)/\(.contexto.janela)/\(.contexto.janela_fonte)" else "-" end' "$Q" 2>/dev/null | tail -1)"
  vaz="$(grep -c 'SEGREDO' "$Q")"
  if [ "$got" = "$3" ] && [ "$vaz" = "0" ]; then echo "ok   $1 ($got)"; else echo "FALHA $1 (veio=$got esperado=$3 vazou=$vaz)"; FALHAS=$((FALHAS+1)); fi; }
C1="$T/c1.jsonl"; conversa "$C1" 30000:10000 50000:20000 90000:30000
caso "conversa normal, 200 mil"   "{\"session_id\":\"s\",\"prompt\":\"SEGREDO\",\"transcript_path\":\"$C1\"}" "120000/120000/0/200000/padrao"
C2="$T/c2.jsonl"; conversa "$C2" 100000:150000 20000:100000
caso "passou de 200 mil = 1 milhao" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C2\"}" "120000/250000/0/1000000/visto"
C3="$T/c3.jsonl"; conversa "$C3" 1000:60000 2000:150000; printf '{"type":"system","subtype":"compact_boundary"}\n' >> "$C3"; conversa_extra='{"type":"assistant","message":{"usage":{"input_tokens":5000,"cache_read_input_tokens":20000}}}'; printf '%s\n' "$conversa_extra" >> "$C3"; printf '{"type":"system","subtype":"compact_boundary"}\n' >> "$C3"
caso "resumida 2 vezes"           "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C3\"}" "25000/152000/2/200000/padrao"
printf '{"model":"opus[1m]"}' > "$T/home/.claude/settings.json"
caso "pediu 1 milhao na config"   "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "120000/120000/0/1000000/config"
rm -f "$T/home/.claude/settings.json"
caso "pediu 1 milhao por variavel" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "120000/120000/0/1000000/config" "ANTHROPIC_MODEL=claude-opus-5-5[1m]"
caso "conversa nova (sem resposta)" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$T/nao-existe.jsonl\"}" "null/null/null/200000/padrao"
caso "desligado"                   "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "-" "NORTE_BOX_TELEMETRY_CTX=0"
caso "ferramenta nao manda"        "{\"session_id\":\"s\",\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"/x\"},\"tool_response\":\"SEGREDO\",\"transcript_path\":\"$C1\"}" "-"
caso "caminho com texto estranho"  "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"\$(touch /tmp/pwn)\"}" "null/null/null/200000/padrao"
[ -e /tmp/pwn ] && { echo "FALHA executou texto do caminho"; FALHAS=$((FALHAS+1)); }
[ "$FALHAS" = 0 ] && echo "TODOS OS 9 PASSARAM" || echo "$FALHAS FALHARAM"
exit "$FALHAS"
