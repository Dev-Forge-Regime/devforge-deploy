#!/usr/bin/env bash
# Brings up compose.example.yaml with a made-up FlowMat and tries what README.md says: one sign-in for the three, both screens, both
# APIs, and each part stopped and started again alone. Under a project name of its own and on a free port; all of it is removed at the end.
#   products/try.sh        needs Docker and Node, and the images flowmat-crm:local and flowmat-mes:local (or CRM_IMAGE and MES_IMAGE)
set -euo pipefail
cd "$(dirname "$0")"

work=$(mktemp -d)
port=$(node -e "const s=require('net').createServer().listen(0,'127.0.0.1',()=>{console.log(s.address().port);s.close()})")
secret() { head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
cat >"$work/env" <<EOF
CRM_DB_PASSWORD=$(secret)
MES_DB_PASSWORD=$(secret)
CRM_IMAGE=${CRM_IMAGE:-flowmat-crm:local}
MES_IMAGE=${MES_IMAGE:-flowmat-mes:local}
FLOWMAT_ORIGIN=http://flowmat:8080
SITE=http://localhost
HTTP_PORT=127.0.0.1:$port
HTTPS_PORT=127.0.0.1:0
EOF
compose="docker compose -p products-try-$$ -f compose.example.yaml -f test/fake-flowmat.yaml --env-file $work/env"
cleanup() { status=$?; [ $status = 0 ] || $compose logs --tail 30 crm mes proxy; $compose down -v --timeout 5 >/dev/null 2>&1 || true; rm -rf "$work"; exit $status; }
trap cleanup EXIT

site="http://localhost:$port"
jar="$work/cookies"
fail() { echo "FAILED: $*" >&2; exit 1; }
# check <what> <expected> <actual>
check() { [ "$2" = "$3" ] || fail "$1: expected $2, got $3"; echo "ok: $1"; }
code() { curl -s -m 20 -o /dev/null -w '%{http_code}' "$@"; }
title() { curl -s -m 20 "$site$1" | grep -o '<title>[^<]*' | sed 's/<title>//'; }
token() { node -p "JSON.parse(require('fs').readFileSync(0)).data.accessToken"; }
renew() { curl -fs -m 20 -b "$jar" -c "$jar" -X POST -H 'X-XSRF-TOKEN: csrf' "$site/api/auth/refresh" | token; }
CRM_LIST="/api/opportunities?projectId=p1"
MES_LIST="/mes-api/equipments?projectId=p1"
# The three APIs with one token, such as "200 200 200" for FlowMat, the CRM and the MES.
apis() { echo "$(code -H "Authorization: Bearer $1" "$site/api/users/me") $(code -H "Authorization: Bearer $1" "$site$CRM_LIST") $(code -H "Authorization: Bearer $1" "$site$MES_LIST")"; }

$compose up -d --wait
check "FlowMat is at /" "made-up FlowMat" "$(title /)"
check "the CRM is at /crm/" "영업 관리" "$(title /crm/)"
check "the MES is at /mes/" "FlowMat MES" "$(title /mes/)"
for product in crm mes; do
  asset=$(curl -fs "$site/$product/" | grep -o "/$product/assets/[^\"]*\.js" | head -1)
  check "the script of /$product/ is its own" 200 "$(code "$site$asset")"
done
check "nobody is let in without a sign-in" "401 401 401" "$(apis nonsense)"

curl -fs -c "$jar" -X POST "$site/api/auth/login" >/dev/null
first=$(renew)
check "one sign-in is good for the three" "200 200 200" "$(apis "$first")"
second=$(renew)
check "and is renewed for the three" "200 200 200" "$(apis "$second")"
curl -fs -H "Authorization: Bearer $second" -H 'Content-Type: application/json' -d '{"projectId":"p1","equipmentName":"Press","equipmentType":"machine"}' "$site/mes-api/equipments" >/dev/null

# without <service> <what the three APIs answer then> [<path whose page is gone>]
without() {
  $compose stop --timeout 20 "$1" >/dev/null 2>&1
  check "without $1 the others go on" "$2" "$(apis "$second")"
  [ -z "${3:-}" ] || check "and only $3 is gone" "502 200" "$(code "$site$3") $(code "$site${4}")"
  $compose up -d --wait "$1" >/dev/null 2>&1
  check "$1 is back, with the same sign-in" "200 200 200" "$(apis "$second")"
}
without crm "200 502 200" /crm/ /mes/
without mes "200 200 502" /mes/ /crm/
# A database that is away is a fault of that product only. The service finds it again without being started anew.
without crm-db "200 500 200"
without mes-db "200 200 500"
$compose restart --timeout 5 proxy >/dev/null 2>&1
for _ in $(seq 20); do [ "$(code "$site/")" = 200 ] && break; sleep 0.5; done
check "the proxy is back" "200 200 200" "$(apis "$second")"

# FlowMat last: the made-up one forgets who is signed in when it starts again.
$compose stop --timeout 5 flowmat >/dev/null 2>&1
check "without FlowMat nobody can work" "502 502 502" "$(apis "$second")"
check "but both screens open and say so" "200 200" "$(code "$site/crm/") $(code "$site/mes/")"
check "and neither product is started anew for it" "healthy healthy" "$($compose ps --format '{{.Service}} {{.Health}}' | grep -E '^(crm|mes) ' | sort | cut -d' ' -f2 | xargs)"
$compose up -d flowmat >/dev/null 2>&1
for _ in $(seq 20); do curl -fs -c "$jar" -X POST "$site/api/auth/login" >/dev/null && break; sleep 0.5; done
third=$(renew)
check "FlowMat is back, and a new sign-in is good for the three" "200 200 200" "$(apis "$third")"
check "what the MES had is still there" Press "$(curl -fs -H "Authorization: Bearer $third" "$site$MES_LIST" | node -p "JSON.parse(require('fs').readFileSync(0)).data[0].equipmentName")"

curl -fs -b "$jar" -c "$jar" -X POST "$site/api/auth/logout" >/dev/null
check "signing out ends the sign-in of all three" 401 "$(code -b "$jar" -X POST "$site/api/auth/refresh")"
echo "All good."
