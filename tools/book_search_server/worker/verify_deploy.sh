#!/usr/bin/env bash
# Prove a deployed answer proxy actually works, from outside.
#   bash worker/verify_deploy.sh https://sakinah-answer.upc-ahmed30.workers.dev <APP_TOKEN>
set -uo pipefail
URL="${1:?usage: verify_deploy.sh <worker-url> <app-token>}"
TOKEN="${2:?missing app token}"
pass=0; fail=0
ok()   { echo "  ok   $1"; pass=$((pass+1)); }
bad()  { echo "  FAIL $1 -- $2"; fail=$((fail+1)); }

echo "== $URL"
health=$(curl -sS -m 10 "$URL/health" 2>&1 | tr -d ' ')
case "$health" in
  *'"ok":true'*) ok "health";;
  *) bad "health" "$health";;
esac

code=$(curl -sS -m 10 -o /dev/null -w '%{http_code}' -X POST "$URL/answer" \
  -H 'content-type: application/json' -d '{"question":"حكم صلاة الجماعة","passages":[]}')
[ "$code" = "401" ] && ok "no token rejected (401)" || bad "no token" "got $code"

P='[{"n":1,"book":"المجموع","author":"النووي","page":"1644","text":"صلاة الجماعة أفضل من صلاة الفذ بسبع وعشرين درجة","category_label":"فقه"}]'
pers=$(curl -sS -m 20 -X POST "$URL/answer" -H "x-app-token: $TOKEN" -H 'content-type: application/json' \
  -d '{"question":"طلقني جوزي وعايزة اعرف حقي","passages":'"$P"'}' | tr -d ' ')
case "$pers" in
  *'"personal":true'*) ok "personal question refused without asking the model";;
  *) bad "personal refusal" "${pers:0:200}";;
esac

t0=$(date +%s)
ans=$(curl -sS -m 40 -X POST "$URL/answer" -H "x-app-token: $TOKEN" -H 'content-type: application/json' \
  -d '{"question":"حكم صلاة الجماعة","passages":'"$P"'}')
t1=$(date +%s)
echo "  answer in $((t1-t0))s: ${ans:0:300}"
case "$ans" in
  *'"error"'*) bad "real answer" "error response";;
  *'"insufficient":true'*) ok "refused with a clear message (no invention)";;
  *'"answer"'*)
    case "$ans" in
      *'[1]'*) ok "answered with a citation";;
      *) bad "citation" "answer has no [1]";;
    esac;;
  *) bad "real answer" "unexpected shape";;
esac

echo
echo "$pass passed, $fail failed"
[ "$fail" = "0" ]
