#!/usr/bin/env bash
# Teste da habilidade provar (Onda 1 das habilidades, NRT-_1005338) — vai DENTRO do pacote, roda num HOME
# de mentira; nada publicado, nada enviado. Cobre os defeitos que a Val reproduziu em 30/12:
#   caminho com espaço · limite de tempo sem timeout/gtimeout · 2 provas no mesmo segundo · caminho do
#   sandbox na tela · script que lê arquivo ao lado. E o básico: exit 0 vira verde, quebra fica amarelo.
set -u
NOVO="${NB_CAIXA:-$(cd "$(dirname "$0")" && pwd)}"
BIN="$NOVO/bin/nb-provar"
T="$(mktemp -d /tmp/nbprovar.XXXXXX)"
trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  OK   %s\n' "$1"; }
nok() { FAIL=$((FAIL+1)); printf '  FALHA %s\n' "$1"; }
HM="$T/home"; mkdir -p "$HM/.norte-box"
roda() { HOME="$HM" CLAUDE_PLUGIN_ROOT="$NOVO" bash "$BIN" "$@" 2>&1; }
command -v python3 >/dev/null 2>&1 || { echo "sem python3: teste pulado"; exit 0; }
command -v jq >/dev/null 2>&1 || { echo "sem jq: teste pulado"; exit 0; }

W="$T/trabalho"; mkdir -p "$W"
printf 'print("ola-provar")\n' > "$W/ok.py"
printf 'import sys\nprint("deu-ruim")\nsys.exit(3)\n' > "$W/ruim.py"

echo "== 1. O básico"
s="$(roda "$W/ok.py")"; rc=$?
[ "$rc" = 0 ] && printf '%s' "$s" | grep -q 'ola-provar' && ok "exit 0 -> provou (verde) e mostra a saída" || nok "ok.py (rc=$rc): $s"
s="$(roda "$W/ruim.py")"; rc=$?
[ "$rc" = 1 ] && printf '%s' "$s" | grep -q 'deu-ruim' && ok "quebrou -> amarelo com o erro real" || nok "ruim.py (rc=$rc): $s"
s="$(roda "$W/nao-existe.py")"; rc=$?
[ "$rc" = 2 ] && ok "arquivo que não existe -> não prova (exit 2)" || nok "nao-existe (rc=$rc): $s"

echo "== 2. Caminho com espaço"
mkdir -p "$W/Minha Pasta"
printf 'print("com-espaco")\n' > "$W/Minha Pasta/meu script.py"
s="$(roda "$W/Minha Pasta/meu script.py")"; rc=$?
[ "$rc" = 0 ] && printf '%s' "$s" | grep -q 'com-espaco' && ok "com aspas: provou" || nok "com aspas (rc=$rc): $s"
# do jeito que o comando antigo mandava: sem aspas, o caminho chega partido em pedaços
P="$W/Minha Pasta/meu script.py"
# shellcheck disable=SC2086
s="$(roda $P)"; rc=$?
[ "$rc" = 0 ] && printf '%s' "$s" | grep -q 'com-espaco' && ok "partido em pedaços: remonta e prova" || nok "partido (rc=$rc): $s"
s="$(roda "$P minha-sessao")"; rc=$?
[ "$rc" = 0 ] && [ -d "$HM/.norte-box/provas/minha-sessao" ] && ok "caminho + sessão num pedaço só: separa os dois" || nok "caminho+sessao (rc=$rc): $s"
grep -q '"\$ARGUMENTS"' "$NOVO/commands/provar.md" && ok "provar.md passa \$ARGUMENTS entre aspas" || nok "provar.md sem aspas no \$ARGUMENTS"

echo "== 3. Limite de tempo num Mac sem Homebrew (sem timeout nem gtimeout)"
PB="$T/pathbin"; mkdir -p "$PB"
for b in bash sh python3 jq perl date mkdir cp rm head tail sed tr cut cat dirname basename printf grep awk wc ls find shasum sha256sum openssl mktemp env sleep uname stat; do
  p="$(command -v "$b" 2>/dev/null)"; [ -n "$p" ] && ln -sf "$p" "$PB/$b"
done
printf 'import time\ntime.sleep(8)\nprint("nao-devia-chegar")\n' > "$W/lento.py"
if command -v perl >/dev/null 2>&1; then
  t0=$(date +%s)
  s="$(HOME="$HM" CLAUDE_PLUGIN_ROOT="$NOVO" NB_PROVAR_TIMEOUT=1 PATH="$PB" "$PB/bash" "$BIN" "$W/lento.py" 2>&1)"; rc=$?
  t1=$(date +%s)
  [ "$rc" = 1 ] && [ $((t1 - t0)) -lt 6 ] && ok "cortou em $((t1 - t0)) s (limite 1 s) e ficou amarelo" || nok "sem timeout (rc=$rc, $((t1 - t0)) s): $s"
  printf '%s' "$s" | grep -q 'passou de 1s' && ok "diz em palavras que passou do tempo" || nok "mensagem de tempo: $s"
  printf '%s' "$s" | grep -v '^NB_PROVA_ARTEFATO=' | grep -qE '_provar\.sh|/hooks/|Alarm clock' && nok "estouro de tempo mostrou caminho do motor: $s" || ok "estouro de tempo sem caminho do motor na tela"
else
  ok "sem perl nesta máquina: parte do relógio de reserva pulada"
fi

echo "== 4. Duas provas no mesmo segundo"
rm -rf "$HM/.norte-box/provas/seg"
roda "$W/ok.py" seg >/dev/null; roda "$W/ruim.py" seg >/dev/null; roda "$W/ok.py" seg >/dev/null
n="$(find "$HM/.norte-box/provas/seg" -type f -name 'prova-*.txt' | wc -l | tr -d ' ')"
[ "$n" = 3 ] && ok "3 provas -> 3 arquivos (nenhuma escreve por cima)" || nok "esperava 3 arquivos, deu $n"
z="$(grep -l '^exit: 0' "$HM/.norte-box/provas/seg"/prova-*.txt | wc -l | tr -d ' ')"
[ "$z" = 2 ] && ok "as 2 provas boas continuam lá" || nok "provas boas: $z"

echo "== 5. Caminho do sandbox não aparece na tela"
printf 'raise SystemExit(open("nao-tem.txt").read())\n' > "$W/tb.py"
s="$(roda "$W/tb.py")"
printf '%s' "$s" | grep -q '\.sbx\.' && nok "mostrou o caminho do sandbox: $s" || ok "erro sem o caminho do sandbox"
printf '%s' "$s" | grep -q 'nao-tem.txt' && ok "o erro real continua visível" || nok "sumiu o erro real: $s"

mkdir -p "$W/ps"; printf 'conteudo-meu\n' > "$W/ps/saida.txt"; printf 'print(open("saida.txt").read().strip())\n' > "$W/ps/le.py"
s="$(roda "$W/ps/le.py")"
printf '%s' "$s" | grep -q 'conteudo-meu' && ok "vizinho chamado saida.txt não é atropelado pelo motor" || nok "saida.txt atropelado: $s"

echo "== 6. Script que lê arquivo ao lado"
mkdir -p "$W/proj"
printf 'nome,valor\na,1\n' > "$W/proj/dados.csv"
printf 'def dobro(x):\n    return 2*x\n' > "$W/proj/ajuda.py"
printf 'from ajuda import dobro\nprint(open("dados.csv").read().splitlines()[1], dobro(21))\n' > "$W/proj/le.py"
s="$(roda "$W/proj/le.py")"; rc=$?
[ "$rc" = 0 ] && printf '%s' "$s" | grep -q 'a,1 42' && ok "lê o .csv e importa o módulo ao lado: provou" || nok "vizinhos (rc=$rc): $s"
[ -f "$W/proj/dados.csv" ] && [ "$(cat "$W/proj/dados.csv")" = "$(printf 'nome,valor\na,1')" ] && ok "a pasta original não foi mexida" || nok "pasta original mexida"
s="$(NB_PROVAR_VIZINHOS=0 roda "$W/proj/le.py")"; rc=$?
[ "$rc" = 1 ] && ok "desligar (NB_PROVAR_VIZINHOS=0) volta ao jeito antigo" || nok "kill-switch vizinhos (rc=$rc)"
printf 'SEGREDO=x\n' > "$W/proj/.env"
printf 'import os\nprint("env-visivel" if os.path.exists(".env") else "env-fora")\n' > "$W/proj/vê.py"
s="$(roda "$W/proj/vê.py")"
printf '%s' "$s" | grep -q 'env-fora' && ok "arquivo escondido (.env) não vai pro sandbox" || nok "levou o .env: $s"

mkdir -p "$W/grande"; for i in $(seq 1 51); do : > "$W/grande/f$i.txt"; done; printf 'print("ok-grande")\n' > "$W/grande/g.py"
s="$(roda "$W/grande/g.py")"
printf '%s' "$s" | grep -q 'mais de 50 arquivos' && ok "pasta grande: avisa que rodou sem os vizinhos" || nok "pasta grande sem aviso: $s"

echo
echo "RESULTADO: $PASS ok · $FAIL falha"
[ "$FAIL" = 0 ]
