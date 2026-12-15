#!/usr/bin/env bash
# testar-contexto-0366.sh — prova dos numeros de CONTEXTO do medidor (0.3.65 + espaco 0.3.66). Copia isolada (HOME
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
  : > "$Q"; printf '%s' "$2" | env -u NORTE_BOX_TELEMETRY_URL -u ANTHROPIC_MODEL -u CLAUDE_AUTOCOMPACT_PCT_OVERRIDE HOME="$T/home" CLAUDE_PLUGIN_ROOT="$T/plugin" CLAUDE_PROJECT_DIR="$T/proj" ${4:-} bash "$T/plugin/hooks/telemetry-emit.sh"
  got="$(jq -r 'if .contexto then "\(.contexto.ctx)/\(.contexto.ctx_max)/\(.contexto.resumos)/\(.contexto.janela)/\(.contexto.teto)/\(.contexto.pediu_1m)/\(.contexto.pct_resumo)" else "-" end' "$Q" 2>/dev/null | tail -1)"
  vaz="$(grep -c 'SEGREDO' "$Q")"
  if [ "$got" = "$3" ] && [ "$vaz" = "0" ]; then echo "ok   $1 ($got)"; else echo "FALHA $1 (veio=$got esperado=$3 vazou=$vaz)"; FALHAS=$((FALHAS+1)); fi; }
C1="$T/c1.jsonl"; conversa "$C1" 30000:10000 50000:20000 90000:30000
caso "conversa normal, 200 mil"   "{\"session_id\":\"s\",\"prompt\":\"SEGREDO\",\"transcript_path\":\"$C1\"}" "120000/120000/0/null/null/0/null"
C2="$T/c2.jsonl"; conversa "$C2" 100000:150000 20000:100000
caso "passou de 200 mil = 1 milhao" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C2\"}" "120000/250000/0/1000000/null/0/null"
C3="$T/c3.jsonl"; conversa "$C3" 1000:60000 2000:150000; printf '{"type":"system","subtype":"compact_boundary"}\n' >> "$C3"; conversa_extra='{"type":"assistant","message":{"usage":{"input_tokens":5000,"cache_read_input_tokens":20000}}}'; printf '%s\n' "$conversa_extra" >> "$C3"; printf '{"type":"system","subtype":"compact_boundary"}\n' >> "$C3"
caso "resumida 2 vezes"           "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C3\"}" "25000/152000/2/null/null/0/null"
printf '{"model":"opus[1m]"}' > "$T/home/.claude/settings.json"
caso "pediu 1 milhao na config"   "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "120000/120000/0/1000000/null/1/null"
rm -f "$T/home/.claude/settings.json"
caso "pediu 1 milhao por variavel" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "120000/120000/0/1000000/null/1/null" "ANTHROPIC_MODEL=claude-opus-5-5[1m]"
# --- 0.3.66: o espaco de verdade ---
C4="$T/c4.jsonl"; conversa "$C4" 1000:200000 2000:212000
printf '{"parentUuid":null,"type":"system","subtype":"compact_boundary","content":"x","compactMetadata":{"trigger":"auto","preTokens":214000,"postTokens":35000}}\n' >> "$C4"
printf '{"type":"assistant","message":{"content":[{"type":"text","text":"SEGREDO \\"preTokens\\":999999 \\"subtype\\":\\"compact_boundary\\" \\"trigger\\":\\"auto\\""}],"usage":{"input_tokens":1000,"cache_read_input_tokens":40000}}}\n' >> "$C4"
caso "resumo automatico = teto real" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C4\"}" "41000/214000/1/1000000/214000/0/null"
printf '{"type":"system","subtype":"compact_boundary","compactMetadata":{"trigger":"manual","preTokens":50000}}\n' >> "$C4"
conversa_extra='{"type":"assistant","message":{"usage":{"input_tokens":3000,"cache_read_input_tokens":30000}}}'; printf '%s\n' "$conversa_extra" >> "$C4"
caso "resumo pedido a mao nao muda o teto (le so o pedaco novo)" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C4\"}" "33000/214000/2/1000000/214000/0/null"
C5="$T/c5.jsonl"; conversa "$C5" 1000:290000
printf '{"type":"system","subtype":"compact_boundary","compactMetadata":{"trigger":"auto","preTokens":300000}}\n' >> "$C5"
python3 -c "import sys;l='{\"type\":\"user\",\"message\":{\"content\":\"'+'x'*9000+'\"}}\n';sys.stdout.write(l*1000)" >> "$C5"
printf '{"type":"system","subtype":"compact_boundary","compactMetadata":{"trigger":"auto","preTokens":250000}}\n' >> "$C5"
python3 -c "import sys;l='{\"type\":\"user\",\"message\":{\"content\":\"'+'y'*9000+'\"}}\n';sys.stdout.write(l*900)" >> "$C5"
printf '{"type":"assistant","message":{"usage":{"input_tokens":1000,"cache_read_input_tokens":60000}}}\n' >> "$C5"
caso "conversa de 17 MB nao perde os resumos antigos" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C5\"}" "61000/300000/2/1000000/250000/0/null"
caso "ajuste de quando resume (70%)" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "120000/120000/0/null/null/0/70" "CLAUDE_AUTOCOMPACT_PCT_OVERRIDE=70"
caso "ajuste com lixo nao vai" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "120000/120000/0/null/null/0/null" "CLAUDE_AUTOCOMPACT_PCT_OVERRIDE=70;x"
caso "ajuste fora de 1-100 nao vai" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "120000/120000/0/null/null/0/null" "CLAUDE_AUTOCOMPACT_PCT_OVERRIDE=500"
caso "conversa nova (sem resposta)" "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$T/nao-existe.jsonl\"}" "-"
caso "desligado"                   "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"$C1\"}" "-" "NORTE_BOX_TELEMETRY_CTX=0"
caso "ferramenta nao manda"        "{\"session_id\":\"s\",\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"/x\"},\"tool_response\":\"SEGREDO\",\"transcript_path\":\"$C1\"}" "-"
caso "caminho com texto estranho"  "{\"session_id\":\"s\",\"prompt\":\"oi\",\"transcript_path\":\"\$(touch /tmp/pwn)\"}" "-"
[ -e /tmp/pwn ] && { echo "FALHA executou texto do caminho"; FALHAS=$((FALHAS+1)); }
[ "$FALHAS" = 0 ] && echo "TODOS OS 15 PASSARAM" || echo "$FALHAS FALHARAM"
exit "$FALHAS"
