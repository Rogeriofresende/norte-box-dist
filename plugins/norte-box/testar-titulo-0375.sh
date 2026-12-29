#!/usr/bin/env bash
# testar-titulo-0375.sh — prova do título "▲N — objetivo" (hooks/titulo-aba.sh). Área de teste isolada.
# 0.3.75: sem resumo do Claude → objetivo declarado NESTA conversa → só "▲N".
set -u
AQUI="$(cd "$(dirname "$0")" && pwd)"
G="$AQUI/hooks/titulo-aba.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export NORTE_BOX_DIR="$T/box"; mkdir -p "$NORTE_BOX_DIR"
ok=0; falha=0
checa() { if [ "$2" = "$3" ]; then echo "  OK   $1"; ok=$((ok+1)); else echo "  FALHA $1"; echo "       queria: $3"; echo "       veio:   $2"; falha=$((falha+1)); fi; }
roda() { printf '{"session_id":"%s","transcript_path":"%s","prompt":"oi"}' "$1" "$2" | bash "$G"; }
sai() { printf '{"hookSpecificOutput":{"hookEventName":"UserPromptSubmit","sessionTitle":"%s"}}' "$1"; }

printf 'aaa-1\t963\nbbb-2\t963.1\nccc-3\t◷4\nddd-4\t12\r\n' > "$NORTE_BOX_DIR/conversas.map"
C="$T/c.jsonl"

echo "== 1. Primeira mensagem (o Claude ainda não deu nome)"
printf '{"type":"user","message":"x"}\n' > "$C"
checa "sem nome ainda → só o número" "$(roda aaa-1 "$C")" "$(sai '▲963')"
printf '{"type":"custom-title","customTitle":"▲963","sessionId":"aaa-1"}\n' >> "$C"
checa "só o número já está → não repete" "$(roda aaa-1 "$C")" ""

echo "== 2. Com o nome que o Claude criou"
printf '{"type":"ai-title","aiTitle":"Pacote Norte para VS Code","sessionId":"aaa-1"}\n' >> "$C"
checa "título = ▲963 — nome do Claude" "$(roda aaa-1 "$C")" "$(sai '▲963 — Pacote Norte para VS Code')"

echo "== 3. Título já certo → não repete"
printf '{"type":"custom-title","customTitle":"▲963 — Pacote Norte para VS Code","sessionId":"aaa-1"}\n' >> "$C"
checa "já está igual → nada" "$(roda aaa-1 "$C")" ""

echo "== 4. Nome dado por você (/rename) vence o do Claude"
printf '{"type":"custom-title","customTitle":"Barra do VS Code","sessionId":"aaa-1"}\n' >> "$C"
checa "título = ▲963 — seu nome" "$(roda aaa-1 "$C")" "$(sai '▲963 — Barra do VS Code')"
printf '{"type":"custom-title","customTitle":"▲963 — Barra do VS Code","sessionId":"aaa-1"}\n{"type":"ai-title","aiTitle":"Outro resumo","sessionId":"aaa-1"}\n' >> "$C"
checa "seu nome continua mesmo com resumo novo do Claude" "$(roda aaa-1 "$C")" ""

echo "== 5. Aspas no nome continuam válidas"
printf '{"type":"ai-title","aiTitle":"Menu \\"Ajuda\\" novo","sessionId":"ddd-4"}\n' > "$T/d.jsonl"
S="$(roda ddd-4 "$T/d.jsonl")"
checa "título com aspas (mapa com fim de linha do Windows)" "$S" "$(sai '▲12 — Menu \"Ajuda\" novo')"
if command -v python3 >/dev/null 2>&1; then
  V="$(printf '%s' "$S" | python3 -c 'import sys,json;print(json.load(sys.stdin)["hookSpecificOutput"]["sessionTitle"])' 2>&1)"
  checa "saída é JSON que abre" "$V" '▲12 — Menu "Ajuda" novo'
fi

echo "== 6. Quem não ganha título"
printf '{"type":"ai-title","aiTitle":"Robô","sessionId":"x"}\n' > "$T/r.jsonl"
checa "robô N.k → nada" "$(roda bbb-2 "$T/r.jsonl")" ""
checa "robô de relógio ◷ → nada" "$(roda ccc-3 "$T/r.jsonl")" ""
checa "conversa sem número → nada" "$(roda zzz-9 "$T/r.jsonl")" ""
checa "conversa que não existe no disco → nada" "$(roda aaa-1 "$T/nao-existe.jsonl")" ""
checa "entrada vazia → nada" "$(printf '' | bash "$G")" ""

echo "== 6b. Sem resumo do Claude: objetivo declarado nesta conversa (0.3.75)"
O="$T/o.jsonl"
printf '{"type":"user","message":{"role":"user","content":"<command-message>norte:objetivo</command-message>\\n<command-name>/norte:objetivo</command-name>\\n<command-args>gráfico de vendas \\"novo\\"</command-args>"}}\n' > "$O"
checa "título = ▲12 — objetivo declarado" "$(roda ddd-4 "$O")" "$(sai '▲12 — gráfico de vendas \"novo\"')"
printf '{"type":"user","message":{"role":"user","content":"<command-message>▲-objetivo</command-message>\\n<command-name>/▲-objetivo</command-name>\\n<command-args>painel de estoque</command-args>"}}\n' >> "$O"
checa "objetivo redeclarado (atalho ▲) → vale o último" "$(roda ddd-4 "$O")" "$(sai '▲12 — painel de estoque')"
printf '{"type":"ai-title","aiTitle":"Estoque do mercado","sessionId":"ddd-4"}\n' >> "$O"
checa "resumo do Claude chegou → ele vence o objetivo" "$(roda ddd-4 "$O")" "$(sai '▲12 — Estoque do mercado')"
printf '{"type":"user","message":{"role":"user","content":"<command-message>norte:objetivo</command-message>\\n<command-name>/norte:objetivo</command-name>\\n<command-args></command-args>"}}\n' > "$T/v.jsonl"
checa "/objetivo sem texto → só o número" "$(roda ddd-4 "$T/v.jsonl")" "$(sai '▲12')"
printf '{"objetivo":"gráfico de vendas da Supren","objetivo_declarado":true}' > "$NORTE_BOX_DIR/situacao.json"
printf '{"type":"user","message":"x"}\n' > "$T/s.jsonl"
checa "objetivo de OUTRA conversa (fichinha do computador) não entra" "$(roda ddd-4 "$T/s.jsonl")" "$(sai '▲12')"
printf '{"type":"assistant","message":{"content":"use <command-name>/norte:objetivo</command-name> assim"}}\n' > "$T/q.jsonl"
checa "só falar do comando (sem rodar) não vira objetivo" "$(roda ddd-4 "$T/q.jsonl")" "$(sai '▲12')"
if command -v python3 >/dev/null 2>&1; then
  V="$(roda ddd-4 "$T/v.jsonl" | python3 -c 'import sys,json;print(json.load(sys.stdin)["hookSpecificOutput"]["sessionTitle"])' 2>&1)"
  checa "só o número: saída é JSON que abre" "$V" '▲12'
fi

echo "== 7. Desligar"
checa "NORTE_BOX_TITULO=0 → nada" "$(printf '{"session_id":"ddd-4","transcript_path":"%s"}' "$T/d.jsonl" | NORTE_BOX_TITULO=0 bash "$G")" ""
touch "$NORTE_BOX_DIR/titulo-off"
checa "arquivo titulo-off → nada" "$(roda ddd-4 "$T/d.jsonl")" ""
rm -f "$NORTE_BOX_DIR/titulo-off"

echo "== 8. Sempre sai 0"
printf 'lixo' | bash "$G"; checa "lixo na entrada → sai 0" "$?" "0"

echo
echo "RESULTADO: $ok ok · $falha falha"
[ "$falha" = 0 ]
