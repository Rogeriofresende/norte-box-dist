#!/usr/bin/env bash
# testar-numero-0369.sh — prova do ▲ fixo (0.3.69): a conversa que continua por bilhete fica com o MESMO ▲;
# conversa nova de verdade ganha número novo; nada repete sem querer. Roda num HOME temporário (o mapa real não é tocado).
set -u
RAIZ="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; H="$T/home"; mkdir -p "$H/.norte-box" "$T/b"
MAP="$H/.norte-box/conversas.map"; F=0; N=0
SL="$RAIZ/bin/norte-statusline"; CX="$RAIZ/bin/nb-caixa-numero"
ok() { N=$((N+1)); if [ "$2" = "$3" ]; then echo "ok    $1 ($2)"; else echo "FALHA $1 (veio '$2', esperava '$3')"; F=$((F+1)); fi; }
barra() { printf '{"session_id":"%s"}' "$1" | env -i HOME="$H" PATH="$PATH" ${2:-} bash "$SL" >/dev/null 2>&1; awk -F '\t' -v s="$1" '$1==s{print $2}' "$MAP" | tail -1; }
bilhete() { printf -- '---\nfio: X\nrelay: true\n---\n\n# bilhete %s\ncaixa_numero: 999 (no corpo nao vale)\n' "$1" > "$T/b/$1.md"; echo "$T/b/$1.md"; }
cx() { env -i HOME="$H" PATH="$PATH" CLAUDE_CODE_SESSION_ID="$1" ${4:-} bash "$CX" "$2" "$3"; }
linhas() { awk -F '\t' -v n="$1" '$2==n' "$MAP" | wc -l | tr -d ' '; }

printf 'aaa-1\t1\nbbb-2\t2\n' > "$MAP"
ok "conversa nova sem bilhete ganha o próximo"      "$(barra sid-a)" 3
B1="$(bilhete b1)"; cx sid-a carimba "$B1" >/dev/null
ok "carimbo guarda o ▲ no cabeçalho"                 "$(awk '/^caixa_numero:/{print $2; exit}' "$B1")" 3
ok "carimbo não mexe no corpo"                       "$(grep -c 'no corpo nao vale' "$B1")" 1
ok "1a troca no lugar: mesmo ▲"                      "$(barra sid-b "NORTE_SEAT_CONSUMED=$B1")" 3
B2="$(bilhete b2)"; cx sid-b carimba "$B2" >/dev/null
ok "2a troca no lugar: mesmo ▲"                      "$(barra sid-c "NORTE_SEAT_CONSUMED=$B2")" 3
B3="$(bilhete b3)"; cx sid-c carimba "$B3" >/dev/null
ok "3a troca no lugar: mesmo ▲"                      "$(barra sid-d "NORTE_SEAT_CONSUMED=$B3")" 3
ok "retomada da mesma conversa reusa"                "$(barra sid-d)" 3
ok "conversa nova de verdade não pega o ▲ herdado"   "$(barra sid-novo)" 4
ok "/norte:retomar fora do assento: nasce com novo"  "$(barra sid-fora)" 5
cx sid-fora herda "$B3" >/dev/null
ok "... e o retomar devolve o mesmo ▲"               "$(awk -F '\t' '$1=="sid-fora"{print $2}' "$MAP")" 3
ok "linha única da conversa depois de herdar"        "$(awk -F '\t' '$1=="sid-fora"' "$MAP" | wc -l | tr -d ' ')" 1
ok "herdar de novo não duplica"                      "$(cx sid-fora herda "$B3" >/dev/null; awk -F '\t' '$1=="sid-fora"' "$MAP" | wc -l | tr -d ' ')" 1
ok "número abandonado não volta a ser dado"          "$(barra sid-x)" 6
BX="$T/b/falso.md"; printf -- '---\ncaixa_numero: 777\n---\n' > "$BX"
ok "bilhete com ▲ que a caixa nunca deu: ignora"     "$(barra sid-y "NORTE_SEAT_CONSUMED=$BX")" 7
cx sid-y herda "$BX" >/dev/null
ok "herdar ▲ inventado: não muda"                    "$(awk -F '\t' '$1=="sid-y"{print $2}' "$MAP")" 7
BL="$T/b/lixo.md"; printf -- '---\ncaixa_numero: 3; rm -rf /\n---\n' > "$BL"
ok "bilhete com lixo: ignora"                        "$(barra sid-z "NORTE_SEAT_CONSUMED=$BL")" 8
ok "desligado: volta ao próximo número"              "$(barra sid-off "NORTE_SEAT_CONSUMED=$B3 NORTE_BOX_NUMERO_FIXO=0")" 9
cx sid-off herda "$B3" "NORTE_BOX_NUMERO_FIXO=0" >/dev/null
ok "desligado: retomar não herda"                    "$(awk -F '\t' '$1=="sid-off"{print $2}' "$MAP")" 9
mkdir "$H/.norte-box/conversas.map.lock"; cx sid-z herda "$B3" >/dev/null; rmdir "$H/.norte-box/conversas.map.lock"
ok "trava ocupada: não mexe (sem travar)"            "$(awk -F '\t' '$1=="sid-z"{print $2}' "$MAP")" 8
# 2 janelas abrindo o MESMO bilhete ao mesmo tempo: as duas mostram o mesmo ▲, nenhum número novo some do mapa
( barra sid-p1 "NORTE_SEAT_CONSUMED=$B3" >/dev/null & barra sid-p2 "NORTE_SEAT_CONSUMED=$B3" >/dev/null & wait )
ok "bilhete aberto 2x ao mesmo tempo: as 2 com o ▲"  "$(awk -F '\t' '$1=="sid-p1"||$1=="sid-p2"{print $2}' "$MAP" | sort -u | tr -d '\n')" 3
ok "mapa sem linha repetida por conversa"            "$(cut -f1 "$MAP" | sort | uniq -d | wc -l | tr -d ' ')" 0
ok "a conversa 3 tem todas as suas trocas"           "$(linhas 3)" 7
rm -rf "$T"
echo "RESULTADO: $F falha(s) em $N casos"
[ "$F" = 0 ]
