#!/usr/bin/env bash
# Trava velha do mapa dos números (24/12/2026 11h41: presa 8 h, conversas novas sem ▲).
# Prova: trava com mais de 60 s é solta e anotada; trava fresca é respeitada e anotada.
set -u
D="$(cd "$(dirname "$0")" && pwd)"; F=0; N=0
ok() { N=$((N+1)); if [ "$1" = "$2" ]; then echo "ok    $3"; else echo "FALHA $3 (veio '$1', esperado '$2')"; F=$((F+1)); fi; }
novo() { T="$(mktemp -d)"; mkdir -p "$T/.norte-box"; printf 'a\t369\nsid-x\t960\n' > "$T/.norte-box/conversas.map"; }
velha() { mkdir -p "$T/.norte-box/conversas.map.lock"; touch -t 202612241141 "$T/.norte-box/conversas.map.lock"; }

# nb-caixa-numero herda com trava velha
novo; velha; printf -- '---\ncaixa_numero: 369\n---\n' > "$T/b.md"
env -i HOME="$T" PATH="$PATH" CLAUDE_CODE_SESSION_ID=sid-x bash "$D/bin/nb-caixa-numero" herda "$T/b.md" >/dev/null
ok "$(awk -F '\t' '$1=="sid-x"{print $2}' "$T/.norte-box/conversas.map")" 369 "herda com trava velha -> ▲369"
ok "$([ -d "$T/.norte-box/conversas.map.lock" ] && echo sim || echo nao)" nao "trava velha foi solta"
ok "$(grep -c 'trava velha' "$T/.norte-box/numero-trava.log")" 1 "anotado no numero-trava.log"

# nb-caixa-numero com trava fresca: respeita e anota
novo; mkdir "$T/.norte-box/conversas.map.lock"; printf -- '---\ncaixa_numero: 369\n---\n' > "$T/b.md"
env -i HOME="$T" PATH="$PATH" CLAUDE_CODE_SESSION_ID=sid-x bash "$D/bin/nb-caixa-numero" herda "$T/b.md" >/dev/null
ok "$(awk -F '\t' '$1=="sid-x"{print $2}' "$T/.norte-box/conversas.map")" 960 "trava fresca respeitada"
ok "$(grep -c 'nao consegui a trava' "$T/.norte-box/numero-trava.log")" 1 "sem trava: anotado, não calado"

# norte-statusline com trava velha dá número
novo; velha
echo '{"session_id":"sb-1","workspace":{"current_dir":"/tmp"}}' | env -i HOME="$T" PATH="$PATH" bash "$D/bin/norte-statusline" >/dev/null 2>&1
ok "$(awk -F '\t' '$1=="sb-1"{print $2}' "$T/.norte-box/conversas.map")" 961 "barra com trava velha -> ▲961"

# 20 barras ao mesmo tempo com trava velha: 1 só solta, nenhum número repetido (pedido do conselho caixa0373)
novo; velha
for i in $(seq 1 20); do (echo "{\"session_id\":\"p$i\",\"workspace\":{\"current_dir\":\"/tmp\"}}" | env -i HOME="$T" PATH="$PATH" bash "$D/bin/norte-statusline" >/dev/null 2>&1) & done; wait
ok "$(grep -c 'trava velha' "$T/.norte-box/numero-trava.log")" 1 "20 juntas: a trava velha é solta 1 vez só"
ok "$(cut -f2 "$T/.norte-box/conversas.map" | sort | uniq -d | wc -l | tr -d ' ')" 0 "20 juntas: nenhum número repetido"

echo; echo "RESULTADO: $F falha(s) em $N casos"; [ "$F" = 0 ]
