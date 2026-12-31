#!/usr/bin/env bash
# Teste da habilidade contrato-doc (Onda 1 das habilidades, NRT-_1005338) — vai DENTRO do pacote, roda num
# HOME de mentira; nada publicado, nada enviado. Cobre os defeitos que a Val reproduziu em 30/12:
#   descrição com dois-pontos · quebra de linha / espaço duplo no documento · .docx e .pdf · caminho com
#   espaço · 2 provas no mesmo segundo. E o básico: tudo coberto vira verde, faltou item fica amarelo.
set -u
NOVO="${NB_CAIXA:-$(cd "$(dirname "$0")" && pwd)}"
BIN="$NOVO/bin/nb-contrato-doc"
T="$(mktemp -d /tmp/nbcontrato.XXXXXX)"
trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  OK   %s\n' "$1"; }
nok() { FAIL=$((FAIL+1)); printf '  FALHA %s\n' "$1"; }
HM="$T/home"; mkdir -p "$HM/.norte-box"
roda() { HOME="$HM" CLAUDE_PLUGIN_ROOT="$NOVO" bash "$BIN" "$@" 2>&1; }
command -v jq >/dev/null 2>&1 || { echo "sem jq: teste pulado"; exit 0; }
W="$T/w"; mkdir -p "$W"

printf 'CONTRATO\nClausula 1 - Objeto: consultoria.\nClausula 3 - Foro: Brasilia.\nMulta de 10 por cento.\n' > "$W/doc.txt"
printf 'Objeto :: consultoria\nForo :: Brasilia\nMulta :: Multa de 10\n' > "$W/chk.txt"

echo "== 1. O básico"
s="$(roda "$W/doc.txt" "$W/chk.txt")"; rc=$?
[ "$rc" = 0 ] && ok "tudo coberto -> verde (exit 0)" || nok "basico (rc=$rc): $s"
printf 'Rescisao :: rescisao imotivada\n' > "$W/chk-falta.txt"
s="$(roda "$W/doc.txt" "$W/chk-falta.txt")"; rc=$?
[ "$rc" = 1 ] && printf '%s' "$s" | grep -q 'ORFAO' && ok "item que falta -> amarelo (ORFAO)" || nok "orfao (rc=$rc): $s"

echo "== 2. Descrição com dois-pontos"
printf 'Clausula 3: foro :: Brasilia\n' > "$W/chk-dp.txt"
s="$(roda "$W/doc.txt" "$W/chk-dp.txt")"; rc=$?
[ "$rc" = 0 ] && ok "'Clausula 3: foro :: Brasilia' confere pela âncora certa" || nok "dois-pontos (rc=$rc): $s"
printf 'Hora :: 10:30\n' > "$W/chk-hora.txt"; printf 'Audiencia as 10:30 em ponto.\n' > "$W/doc-hora.txt"
s="$(roda "$W/doc-hora.txt" "$W/chk-hora.txt")"; rc=$?
[ "$rc" = 0 ] && ok "âncora com dois-pontos dentro (10:30) continua inteira" || nok "ancora com ':' (rc=$rc): $s"

echo "== 3. Quebra de linha e espaço duplo no documento"
printf 'Fica eleito o Foro:\nBrasilia para dirimir.\n' > "$W/doc-quebra.txt"
printf 'Foro :: Foro: Brasilia\n' > "$W/chk-quebra.txt"
s="$(roda "$W/doc-quebra.txt" "$W/chk-quebra.txt")"; rc=$?
[ "$rc" = 0 ] && ok "âncora partida em 2 linhas confere" || nok "quebra de linha (rc=$rc): $s"
printf 'Multa  de   10 por cento.\n' > "$W/doc-esp.txt"; printf 'Multa :: Multa de 10\n' > "$W/chk-esp.txt"
s="$(roda "$W/doc-esp.txt" "$W/chk-esp.txt")"; rc=$?
[ "$rc" = 0 ] && ok "espaço duplo no documento confere" || nok "espaco duplo (rc=$rc): $s"
printf 'Nao ha clausula de\nforo neste contrato.\n' > "$W/doc-neg.txt"; printf 'Foro :: clausula de foro\n' > "$W/chk-neg.txt"
s="$(roda "$W/doc-neg.txt" "$W/chk-neg.txt")"; rc=$?
[ "$rc" = 1 ] && printf '%s' "$s" | grep -q 'SUSPEIT' && ok "negação partida em 2 linhas continua pega (não vira verde)" || nok "negacao partida (rc=$rc): $s"

printf 'Neste contrato nao ha clausula de\nforo eleito pelas partes.\n' > "$W/doc-neg2.txt"; printf 'Foro :: foro eleito\n' > "$W/chk-neg2.txt"
s="$(roda "$W/doc-neg2.txt" "$W/chk-neg2.txt")"; rc=$?
[ "$rc" = 1 ] && printf '%s' "$s" | grep -q 'SUSPEIT' && ok "negação na linha de cima da âncora inteira continua pega" || nok "negacao linha de cima (rc=$rc): $s"
printf 'Multa\302\240de 10 por cento.\n' > "$W/doc-nbsp.txt"
s="$(roda "$W/doc-nbsp.txt" "$W/chk-esp.txt")"; rc=$?
[ "$rc" = 0 ] && ok "espaço duro do Word (NBSP) confere" || nok "nbsp (rc=$rc): $s"

printf 'Foro :: foro eleito\nMulta :: multa de 10\n' > "$W/chk-bom.txt"
i=0
for d in 'O pagamento sera feito sem juros.\nForo eleito: Brasilia. Multa de 10 por cento.' \
         'As partes nao se opoem.\nForo eleito: Brasilia. Multa de 10 por cento.' \
         'A taxa pode ou nao\nser cobrada. Foro eleito: Brasilia. Multa de 10 por cento.' \
         'Valor sem\ncorrecao. Multa de 10 por cento. Foro eleito: Brasilia.' \
         'Nao ha taxa extra\n\nForo eleito: Brasilia. Multa de 10 por cento.'; do
  i=$((i+1)); printf "$d\n" > "$W/doc-bom$i.txt"
  s="$(roda "$W/doc-bom$i.txt" "$W/chk-bom.txt")"; rc=$?
  [ "$rc" = 0 ] && ok "documento bom $i: negação de outra frase não suja a cláusula" || nok "documento bom $i (rc=$rc): $s"
done

i=0
for d in 'Nao ha: foro eleito.' 'Nao ha clausula 3.1 de foro eleito.' 'Nao ha, nos termos do art. 63 do CPC, foro eleito.' 'O contrato nao preve multa de R$ 1.000,00 nem foro eleito.'; do
  i=$((i+1)); printf '%s\n' "$d" > "$W/doc-negp$i.txt"; printf 'Foro :: foro eleito\n' > "$W/chk-negp.txt"
  s="$(roda "$W/doc-negp$i.txt" "$W/chk-negp.txt")"; rc=$?
  [ "$rc" = 1 ] && printf '%s' "$s" | grep -q 'SUSPEIT' && ok "negação com ':' / número / abreviação no meio continua pega ($i)" || nok "negacao com pontuacao $i (rc=$rc): $s"
done

echo "== 4. .docx e .pdf"
if command -v python3 >/dev/null 2>&1; then
  python3 - "$W/Contrato.docx" <<'PY'
import sys, zipfile
x = ('<?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="x"><w:body>'
     '<w:p><w:r><w:t>Cl&#225;usula 1 - Objeto: consultoria.</w:t></w:r></w:p>'
     '<w:p><w:r><w:t>Cl&#225;usula 3 - Foro: </w:t></w:r><w:r><w:t>Bras&#237;lia.</w:t></w:r></w:p>'
     '<w:p><w:r><w:t>Multa de 10 por cento &amp; juros.</w:t></w:r></w:p></w:body></w:document>')
with zipfile.ZipFile(sys.argv[1], 'w') as z:
    z.writestr('[Content_Types].xml', '<Types/>')
    z.writestr('word/document.xml', x)
PY
  s="$(roda "$W/Contrato.docx" "$W/chk.txt")"; rc=$?
  [ "$rc" = 0 ] && ok ".docx é lido (texto de dentro do Word confere)" || nok "docx (rc=$rc): $s"
  s="$(roda "$W/Contrato.docx" "$W/chk-falta.txt")"; rc=$?
  [ "$rc" = 1 ] && ok ".docx com item faltando -> amarelo de verdade" || nok "docx orfao (rc=$rc): $s"
else
  ok "sem python3: montagem do .docx de teste pulada"
fi
printf '%%PDF-1.4\n%s\n' "$(printf 'x%.0s' 1 2 3)" > "$W/Contrato.pdf"; printf '\000\001' >> "$W/Contrato.pdf"
PB="$T/pathbin"; mkdir -p "$PB"
for b in bash sh jq date mkdir cp rm head tail sed tr cut cat dirname basename printf grep awk wc ls find shasum sha256sum openssl mktemp env uname stat unzip python3 cmp od; do
  p="$(command -v "$b" 2>/dev/null)"; [ -n "$p" ] && ln -sf "$p" "$PB/$b"
done
s="$(HOME="$HM" CLAUDE_PLUGIN_ROOT="$NOVO" PATH="$PB" "$PB/bash" "$BIN" "$W/Contrato.pdf" "$W/chk.txt" 2>&1)"; rc=$?
[ "$rc" = 2 ] && printf '%s' "$s" | grep -qi 'pdf' && ok "PDF sem leitor na máquina -> diz que não consegue ler (não finge órfão)" || nok "pdf (rc=$rc): $s"
printf 'abc\000def\001' > "$W/coisa.bin"
s="$(roda "$W/coisa.bin" "$W/chk.txt")"; rc=$?
[ "$rc" = 2 ] && ok "arquivo binário desconhecido -> não prova (exit 2)" || nok "binario (rc=$rc): $s"

echo "== 5. Caminho com espaço"
mkdir -p "$W/Pasta Cliente"
cp "$W/doc.txt" "$W/Pasta Cliente/Contrato final.txt"; cp "$W/chk.txt" "$W/Pasta Cliente/minha lista.txt"
D="$W/Pasta Cliente/Contrato final.txt"; C="$W/Pasta Cliente/minha lista.txt"
s="$(roda "$D" "$C")"; rc=$?
[ "$rc" = 0 ] && ok "com aspas: confere" || nok "aspas (rc=$rc): $s"
# shellcheck disable=SC2086
s="$(roda $D $C)"; rc=$?
[ "$rc" = 0 ] && ok "partido em pedaços: remonta os 2 caminhos" || nok "partido (rc=$rc): $s"
# shellcheck disable=SC2086
s="$(roda $D $C sess-x)"; rc=$?
[ "$rc" = 0 ] && [ -d "$HM/.norte-box/provas/sess-x" ] && ok "partido + sessão: separa os 3" || nok "partido+sessao (rc=$rc): $s"
grep -q '"<documento>" "<checklist>"' "$NOVO/commands/contrato-doc.md" && ok "contrato-doc.md manda cada caminho entre aspas" || nok "contrato-doc.md sem aspas"

echo "== 6. Duas provas no mesmo segundo"
roda "$W/doc.txt" "$W/chk.txt" seg >/dev/null; roda "$W/doc.txt" "$W/chk-falta.txt" seg >/dev/null; roda "$W/doc.txt" "$W/chk.txt" seg >/dev/null
n="$(find "$HM/.norte-box/provas/seg" -type f -name 'prova-*.txt' | wc -l | tr -d ' ')"
[ "$n" = 3 ] && ok "3 provas -> 3 arquivos" || nok "esperava 3 arquivos, deu $n"

echo
echo "RESULTADO: $PASS ok · $FAIL falha"
[ "$FAIL" = 0 ]
