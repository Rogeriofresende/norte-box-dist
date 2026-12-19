#!/usr/bin/env bash
# testar-numero-0370.sh — o ▲ fixo na troca também quando a 1a mensagem chega antes da barra (0.3.70):
# o medidor dava max+1 na conversa nova aberta pela troca. Roda numa cópia isolada (HOME temporário, sem envio).
set -u
RAIZ="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; cp -R "$RAIZ" "$T/plugin"
printf '_norte_pode_enviar(){ return 0; }\n' > "$T/plugin/hooks/_modo.sh"
H="$T/home"; M="$H/.norte-box/conversas.map"; FALHAS=0
prepara() { mkdir -p "$H/.norte-box"; touch "$H/.norte-box/telemetry.enabled"; printf 'velha-a\t5\nvelha-b\t9\n' > "$M"; }
bilhete() { printf -- '---\nslug: x\ncaixa_numero: %s\n---\ncorpo\n' "$1" > "$T/bilhete.md"; }
msg() { printf '{"hook_event_name":"UserPromptSubmit","session_id":"%s","prompt":"oi"}' "$1" | env -u NORTE_BOX_TELEMETRY_URL HOME="$H" CLAUDE_PLUGIN_ROOT="$T/plugin" "${@:2}" bash "$T/plugin/hooks/telemetry-emit.sh" >/dev/null 2>&1; }
num() { awk -F '\t' -v s="$1" '$1==s {print $2; exit}' "$M"; }
confere() { if [ "$2" = "$3" ]; then echo "ok   $1 -> ▲$2"; else echo "FALHA $1 (veio ▲$2, esperado ▲$3)"; FALHAS=$((FALHAS+1)); fi; }

prepara; bilhete 5; msg nova-1 NORTE_SEAT_CONSUMED="$T/bilhete.md"; confere "troca com bilhete ▲5: mesmo ▲" "$(num nova-1)" 5
prepara; msg nova-2; confere "conversa nova sem bilhete: próximo número" "$(num nova-2)" 10
prepara; bilhete 77; msg nova-3 NORTE_SEAT_CONSUMED="$T/bilhete.md"; confere "bilhete com ▲ que a caixa não deu: próximo" "$(num nova-3)" 10
prepara; bilhete abc; msg nova-4 NORTE_SEAT_CONSUMED="$T/bilhete.md"; confere "bilhete com número estragado: próximo" "$(num nova-4)" 10
prepara; bilhete 5; msg nova-5 NORTE_SEAT_CONSUMED="$T/bilhete.md" NORTE_BOX_NUMERO_FIXO=0; confere "desligado (NORTE_BOX_NUMERO_FIXO=0): próximo" "$(num nova-5)" 10
prepara; msg nova-6 NORTE_SEAT_CONSUMED="$T/nao-existe.md"; confere "bilhete sumiu: próximo" "$(num nova-6)" 10
prepara; bilhete 5; msg nova-7 NORTE_SEAT_CONSUMED="$T/bilhete.md"; msg nova-7 NORTE_SEAT_CONSUMED="$T/bilhete.md"; confere "2a mensagem da mesma conversa: não muda nem duplica" "$(num nova-7)/$(grep -c '^nova-7' "$M")" "5/1"
prepara; bilhete 5; msg nova-8 NORTE_SEAT_CONSUMED="$T/bilhete.md"; msg outra-9; confere "depois da troca, conversa nova de verdade ganha número novo" "$(num outra-9)" 10
prepara; bilhete 5; printf 'sem cabecalho\ncaixa_numero: 5\n' > "$T/bilhete.md"; msg nova-10 NORTE_SEAT_CONSUMED="$T/bilhete.md"; confere "caixa_numero fora do cabeçalho não vale" "$(num nova-10)" 10
echo; echo "RESULTADO: $FALHAS falha(s) em 9 casos"; [ "$FALHAS" = 0 ]
