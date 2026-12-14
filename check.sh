#!/usr/bin/env bash
#
# Completeness check for assignment 2.
#
# Only checks that the files you hand in exist, are not empty and are no
# longer the template text. It does NOT check whether your configuration is
# correct, and it does not produce a grade.
#
set -uo pipefail
cd "$(dirname "$0")"

echo "This does not check whether your configuration is correct and does not produce a grade."
echo "Assignment 2 - completeness check"
echo "---------------------------------"
FAIL=0
ok()   { echo "OK   $1"; }
miss() { echo "MISS $1"; [ -n "${2:-}" ] && echo "     -> $2"; FAIL=$((FAIL+1)); }
need() { if [ -s "$1" ]; then ok "$1"; else miss "$1" "${2:-}"; fi; }
some() { if compgen -G "$1" >/dev/null; then ok "$1"; else miss "$1" "${2:-}"; fi; }

need spec.md ".env and spec.md come from ./bin/personalise.sh"
need .env
need submission/named.conf.local "part 1"
some "submission/db.*"           "part 1: your zone files"
need submission/dhcpd.conf       "part 1"
some "submission/*.conf"         "part 2: your virtual host file"
some "submission/*.crt"          "part 2: the certificate (never the key)"
need submission/operations.md    "part 4"
need submission/fault.md         "part 5"
need submission/report.txt       "run ./bin/collect-evidence.sh"

PH='^<[A-Z]|<answer>|^<the command'
grep -Eq "$PH" submission/operations.md 2>/dev/null && miss "submission/operations.md still has <placeholders>"
grep -Eq "$PH" submission/fault.md 2>/dev/null && miss "submission/fault.md still has <placeholders>"
grep -q 'cpus:' docker-compose.yml || miss "docker-compose.yml: no CPU limit in the part 4 block"
if compgen -G "submission/*.key" >/dev/null || compgen -G "submission/*.pem" >/dev/null; then
  miss "a private key is in submission/" "remove it: never hand in a private key"
fi

echo "---------------------------------"
[ $FAIL -eq 0 ] && echo "Nothing missing." || echo "$FAIL item(s) missing."
[ $FAIL -eq 0 ]
