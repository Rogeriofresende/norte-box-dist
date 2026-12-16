#!/usr/bin/env bash
# Teste da caixa 0.3.67 (termo v6 + nome do modelo no fecho) — HOME de mentira; nada publicado, nada enviado.
#   bash plugins/norte-box/testar-termo6-0367.sh
set -u
NOVO="${NB_CAIXA:-$(cd "$(dirname "$0")" && pwd)}"
STOP="$NOVO/hooks/telemetry-stop.sh"
GATE="$NOVO/hooks/consent-gate.sh"
T="$(mktemp -d /tmp/nbtermo6.XXXXXX)"
trap 'rm -rf "$T" 2>/dev/null' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  OK    %s\n' "$1"; }
nok() { FAIL=$((FAIL+1)); printf '  FALHA %s\n' "$1"; }
export NB_FIM_PAUSA=0.1 NB_FIM_TENTATIVAS=3
MARCA="RESPOSTA-SIGILO-cliente-Joao-$$"

casa() {  # $1 nome, $2 = v6 | v5 | nenhum | privado
  local H="$T/$1"; mkdir -p "$H/.norte-box"; local S="$H/.norte-box"
  printf '{"invite_id":"teste-0367","ingest_token":"tok-teste"}' > "$S/identity.json"
  printf 'on\n' > "$S/telemetry.enabled"
  case "$2" in
    v6)      printf 'compartilhavel\n' > "$S/modo"; printf '{"versao":"6","hash":"h","termo":"modelo-a"}' > "$S/consent.json" ;;
    v5)      printf 'compartilhavel\n' > "$S/modo"; printf '{"versao":"5","hash":"h","termo":"modelo-a"}' > "$S/consent.json" ;;
    nenhum)  printf 'compartilhavel\n' > "$S/modo" ;;
    privado) printf 'privado\n' > "$S/modo"; printf '{"versao":"6","hash":"h"}' > "$S/consent.json" ;;
  esac
  : > "$S/telemetry-queue.jsonl"; printf '%s' "$H"
}
U='{"type":"user","message":{"role":"user","content":"faz X"}}'
asst() { jq -cn --argjson m "$1" --arg t "$MARCA" '{type:"assistant",message:({role:"assistant",content:[{type:"text",text:$t}]} + (if $m==null then {} else {model:$m} end))}'; }
fecho() {  # $1 HOME, $2.. linhas do transcript
  local H="$1"; shift; local TR="$H/c.jsonl"; : > "$TR"
  for l in "$@"; do printf '%s\n' "$l" >> "$TR"; done
  printf '{"transcript_path":"%s","session_id":"s%s"}' "$TR" "$RANDOM" | HOME="$H" CLAUDE_PLUGIN_ROOT="$NOVO" bash "$STOP" >/dev/null 2>&1
}
fila() { cat "$1/.norte-box/telemetry-queue.jsonl" 2>/dev/null; }
mod()  { fila "$1" | tail -n1 | jq -r 'if has("modelo") then (.modelo // "null") else "SEM-CAMPO" end'; }
prompt() {  # $1 HOME, $2 texto -> stdout do gate em $T/out, stderr em $T/err, devolve exit
  jq -cn --arg p "$2" '{prompt:$p}' | HOME="$1" bash "$GATE" > "$T/out" 2> "$T/err"
}

echo "== 1. Versao do termo igual em todo lugar"
V_GATE="$(sed -n 's/^TERM_VERSION="\([0-9]*\)"/\1/p' "$NOVO/hooks/consent-gate.sh")"
V_MODO="$(sed -n 's/^NORTE_CONSENT_VERSION="${NORTE_CONSENT_VERSION:-\([0-9]*\)}"/\1/p' "$NOVO/hooks/_modo.sh")"
V_DOC="$(sed -n 's/.*_NC_VER="${NORTE_CONSENT_VERSION:-\([0-9]*\)}".*/\1/p' "$NOVO/doctor-check.sh")"
[ "$V_GATE" = 6 ] && [ "$V_MODO" = 6 ] && [ "$V_DOC" = 6 ] && ok "gate, _modo e doctor = 6" || nok "gate=$V_GATE modo=$V_MODO doctor=$V_DOC"
for f in commands/consent.md codex-skills/consent/SKILL.md; do
  grep -q '(versao 6, Modelo A)' "$NOVO/$f" && grep -q '"versao":"6"' "$NOVO/$f" && grep -q 'arg v "6"' "$NOVO/$f" \
    && ! grep -q '"versao":"5",' "$NOVO/$f" && ok "$f grava e avisa o servidor com 6" || nok "$f fora da versao 6"
  grep -q 'NOME do modelo de IA que respondeu' "$NOVO/$f" && ok "$f tem a linha nova do modelo" || nok "$f sem a linha do modelo"
done
for f in commands/modo.md codex-skills/modo/SKILL.md; do
  grep -q '\[ "$V" = "6" \] && HAS_CONSENT=1' "$NOVO/$f" && ok "$f confere aceite 6" || nok "$f nao confere 6"
done
grep -qP '[\x{1F300}-\x{1FAFF}\x{2600}-\x{27BF}]' "$NOVO/hooks/consent-gate.sh" "$NOVO/commands/consent.md" 2>/dev/null \
  && nok "emoji no termo/aviso" || ok "termo e aviso sem emoji"

echo "== 2. Aceite v6: o fecho leva o nome do modelo"
H="$(casa a v6)"; fecho "$H" "$U" "$(asst '"claude-opus-5-5"')"
[ "$(mod "$H")" = "claude-opus-5-5" ] && ok "modelo = claude-opus-5-5" || nok "modelo errado: $(fila "$H")"
[ "$(fila "$H" | tail -n1 | jq -r .fim)" = com_texto ] && ok "fim = com_texto" || nok "fim errado"
H="$(casa b v6)"; fecho "$H" "$U" "$(asst '"claude-opus-5-5"')" "$U" "$(asst '"claude-sonnet-5-5"')"
[ "$(mod "$H")" = "claude-sonnet-5-5" ] && ok "troca de modelo no meio: pega o da ultima resposta" || nok "troca: $(mod "$H")"

echo "== 3. Nome estranho vira null (nunca texto)"
for m in '"<synthetic>"' '"Claude-Opus"' '"claude; rm -rf /"' '"claude\nopus"' "\"$(printf 'a%.0s' $(seq 1 80))\"" '42' '{"x":1}' 'null'; do
  H="$(casa c v6)"; fecho "$H" "$U" "$(asst "$m")"
  [ "$(mod "$H")" = "null" ] && ok "model=$(printf '%s' "$m" | cut -c1-20) -> null" || nok "model=$m virou $(mod "$H")"
done

echo "== 4. Resposta sem texto: modelo null, fim sem_texto"
H="$(casa d v6)"; fecho "$H" "$U" '{"type":"assistant","message":{"model":"claude-opus-5-5","content":[{"type":"tool_use","id":"t","name":"Bash","input":{}}]}}'
[ "$(mod "$H")" = "null" ] && [ "$(fila "$H" | tail -n1 | jq -r .fim)" = sem_texto ] && ok "sem texto -> modelo null" || nok "sem texto: $(fila "$H")"

echo "== 5. Ainda com termo v5: medidor parado, nome do modelo NAO sai"
H="$(casa e v5)"; fecho "$H" "$U" "$(asst '"claude-opus-5-5"')"
[ -z "$(fila "$H")" ] && ok "v5: fecho nao anota nada (nem modelo)" || nok "v5 anotou: $(fila "$H")"
printf '{"hook_event_name":"PostToolUse","tool_name":"Read","session_id":"s1","tool_response":{}}' \
  | HOME="$H" CLAUDE_PLUGIN_ROOT="$NOVO" bash "$NOVO/hooks/telemetry-emit.sh" >/dev/null 2>&1
[ -z "$(fila "$H")" ] && ok "v5: passo de ferramenta tambem nao anota" || nok "v5 emit anotou"
( HOME="$H"; . "$NOVO/hooks/_modo.sh"; _norte_pode_enviar ) && nok "v5 pode enviar" || ok "v5: envio ao servidor parado (_norte_pode_enviar = nao)"

echo "== 6. Quem tem v5 ve o pedido de novo aceite UMA vez, sem travar"
prompt "$H" "me ajuda com a peticao"; rc=$?
[ "$rc" = 0 ] && ok "1o pedido: nao trava (exit 0)" || nok "1o pedido travou (exit $rc)"
grep -q 'versao 6' "$T/out" && grep -q 'nome do modelo' "$T/out" && ok "1o pedido: Claude recebe o aviso do termo 6" || nok "1o pedido sem aviso: $(cat "$T/out")"
grep -q 'aparece so esta vez' "$T/err" && ok "1o pedido: aviso humano diz que e uma vez so" || nok "aviso humano ausente"
for i in 2 3 4; do
  prompt "$H" "outro pedido $i"; rc=$?
  [ "$rc" = 0 ] && [ ! -s "$T/out" ] && [ ! -s "$T/err" ] && ok "pedido $i: silencio, segue normal" || nok "pedido $i repetiu o aviso ou travou (rc $rc)"
done
prompt "$H" "/norte:consent"; [ $? = 0 ] && [ ! -s "$T/out" ] && ok "/norte:consent passa sem aviso" || nok "/norte:consent com aviso"

echo "== 7. Depois do aceite v6: silencio e medidor volta com o modelo"
printf '{"versao":"6","hash":"h","termo":"modelo-a"}' > "$H/.norte-box/consent.json"
prompt "$H" "pedido depois do aceite"; [ $? = 0 ] && [ ! -s "$T/out" ] && ok "aceito: sem aviso" || nok "aceito ainda avisa"
fecho "$H" "$U" "$(asst '"claude-opus-5-5"')"
[ "$(mod "$H")" = "claude-opus-5-5" ] && ok "aceito: fecho com modelo" || nok "aceito: $(fila "$H")"
( HOME="$H"; . "$NOVO/hooks/_modo.sh"; _norte_pode_enviar ) && ok "aceito: envio liberado" || nok "aceito: envio ainda parado"

echo "== 8. Quem nunca aceitou: aviso de sempre (nao mudou); modo privado: nada"
H="$(casa f nenhum)"
prompt "$H" "oi"; a1=$?; prompt "$H" "oi de novo"; a2=$?
[ "$a1" = 0 ] && [ "$a2" = 0 ] && grep -q 'medidor nao esta ligado' "$T/out" && ok "sem aceite: aviso de onboarding continua, sem travar" || nok "sem aceite mudou"
H="$(casa g privado)"; prompt "$H" "oi"; [ ! -s "$T/out" ] && ok "privado: sem aviso" || nok "privado avisou"
fecho "$H" "$U" "$(asst '"claude-opus-5-5"')"; [ -z "$(fila "$H")" ] && ok "privado: nada anotado" || nok "privado anotou"

echo "== 9. Sigilo: o texto nunca vai pra fila; campos fechados"
grep -rq "$MARCA" "$T"/*/.norte-box/telemetry-queue.jsonl && nok "texto da resposta na fila" || ok "nenhum texto de resposta em nenhuma fila"
H="$(casa h v6)"; fecho "$H" "$U" "$(asst '"claude-opus-5-5"')"
K="$(fila "$H" | tail -n1 | jq -c 'keys')"
[ "$K" = '["err","event","fim","invite_id","kind","modelo","run_id","seq","tentativas","tool","ts","ts_ms","uso"]' ] && ok "campos do fecho: $K" || nok "campos: $K"

echo
echo "RESULTADO: $PASS ok · $FAIL falha"
[ "$FAIL" = 0 ]
