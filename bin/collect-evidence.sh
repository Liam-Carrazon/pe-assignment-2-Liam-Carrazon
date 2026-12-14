#!/usr/bin/env bash
#
# SASM Foundations - Assignment 2 - evidence collection
#
# Runs a fixed set of commands against your running server and writes the
# result to submission/report.txt. It changes nothing, fixes nothing and marks
# nothing: it records what your server looks like right now, from the inside
# and from the outside (through your published ports, like a client would).
#
# Run it from your host (not inside the container), in the root of your
# repository, with the server running:
#
#   ./bin/collect-evidence.sh
#
# Lines starting with WARNING: at the top of the report mean that a test from
# the outside did not give the result your specification asks for.
#
set -uo pipefail
export MSYS_NO_PATHCONV=1

cd "$(dirname "$0")/.."
OUT="submission/report.txt"

[ -f .env ] || { echo "No .env found. Run ./bin/personalise.sh first." >&2; exit 1; }
SASM_STUDENT="$(grep '^SASM_STUDENT=' .env | cut -d= -f2 | tr -d '\r')"
eval "$(bash bin/personalise.sh --env "$SASM_STUDENT" | sed 's/^/SPEC_/')"

if ! docker compose ps --status running 2>/dev/null | grep -q server; then
  echo "The server does not seem to be running. Start it with: docker compose up -d" >&2
  exit 1
fi
CID="$(docker compose ps -q server)"

D="$SPEC_DOMAIN"
WARN=()
warn() { WARN+=("WARNING: $*"); }

inside()  { docker compose exec -T server bash -c "$1" 2>&1 | tr -d '\r'; }
outside() { docker run --rm --add-host host.docker.internal:host-gateway sasm-pe2-server \
              bash -c "H=\$(getent ahostsv4 host.docker.internal | awk 'NR==1{print \$1}'); $1" 2>&1 | tr -d '\r'; }

BODY="$(mktemp)"
section() { printf '\n\n===== %s =====\n' "$1" >> "$BODY"; }
run()     { printf '\n$ %s\n' "$1" >> "$BODY"; inside "$1" >> "$BODY"; }
show()    { printf '\n$ %s   (from outside the server)\n%s\n' "$1" "$2" >> "$BODY"; }

echo "Collecting evidence, this takes about half a minute..."

# ------------------------------------------------------------------ 2. DNS
section "2. DNS configuration (inside the server)"
run "named-checkconf -z 2>&1 | tail -n 20; echo \"exit code: \${PIPESTATUS[0]}\""
run "pgrep -a named || echo '(named is not running)'"
run "grep -Ev '^\\s*(//|\$)' /etc/bind/named.conf.local"

# ------------------------------------------------------- 3. DNS from outside
section "3. DNS answers from outside (host port $SPEC_PORT_DNS)"
q() { outside "dig @\$H -p $SPEC_PORT_DNS +time=2 +tries=1 $1 +short"; }
ask() { local a; a="$(q "$1")"; show "dig @host -p $SPEC_PORT_DNS $1 +short" "${a:-(no answer)}"; printf '%s' "$a"; }
soa="$(ask "$D SOA")"; ask "$D NS" >/dev/null; ns1_a="$(ask "ns1.$D A")"
www_a="$(ask "www.$D A")"; cn_a="$(ask "$SPEC_CNAME.$D A")"; ptr="$(ask "-x $SPEC_SERVER_IP")"
[ -n "$soa" ]                                        || warn "no SOA for $D from outside"
echo "$ns1_a" | grep -qx "$SPEC_SERVER_IP"             || warn "ns1.$D does not resolve to $SPEC_SERVER_IP from outside"
echo "$www_a" | grep -qx "$SPEC_SERVER_IP"             || warn "www.$D does not resolve to $SPEC_SERVER_IP from outside"
echo "$cn_a"  | grep -qx "www.$D."                     || warn "$SPEC_CNAME.$D is not a CNAME for www.$D from outside"
echo "$ptr"   | grep -qE "^(www|ns1)\.$D\.$"           || warn "no PTR record for $SPEC_SERVER_IP from outside"

# ----------------------------------------------------------------- 4. DHCP
section "4. DHCP"
run "dhcpd -t -cf /etc/dhcp/dhcpd.conf 2>&1 | tail -n 4; echo \"exit code: \${PIPESTATUS[0]}\""
run "grep -Ev '^\\s*(#|\$)' /etc/dhcp/dhcpd.conf"
run "grep -E '^INTERFACES' /etc/default/isc-dhcp-server"
run "pgrep -a dhcpd || echo '(dhcpd is not running)'"
inside "pgrep -x dhcpd" | grep -q . || warn "the DHCP server is not running"

# ---------------------------------------------------------------- 5. Apache
section "5. Apache virtual hosts"
run "apache2ctl -S 2>&1"
run "ls -l /etc/apache2/sites-enabled/ /etc/apache2/conf-enabled/"

# ------------------------------------------------------ 6. HTTP from outside
section "6. HTTP and HTTPS from outside (host ports $SPEC_PORT_HTTP and $SPEC_PORT_HTTPS)"
http="$(outside "curl -sS -m 5 -o /dev/null -D - --resolve www.$D:$SPEC_PORT_HTTP:\$H http://www.$D:$SPEC_PORT_HTTP/ | grep -iE '^(HTTP|location)'")"
show "curl -sI http://www.$D:$SPEC_PORT_HTTP/" "${http:-(no answer)}"
https_www="$(outside "curl -sS -k -m 5 --resolve www.$D:$SPEC_PORT_HTTPS:\$H https://www.$D:$SPEC_PORT_HTTPS/ | head -c 600")"
show "curl -k https://www.$D:$SPEC_PORT_HTTPS/" "${https_www:-(no answer)}"
https_cn="$(outside "curl -sS -k -m 5 -o /dev/null -w '%{http_code}' --resolve $SPEC_CNAME.$D:$SPEC_PORT_HTTPS:\$H https://$SPEC_CNAME.$D:$SPEC_PORT_HTTPS/")"
show "curl -k https://$SPEC_CNAME.$D:$SPEC_PORT_HTTPS/ (status code)" "${https_cn:-(no answer)}"
echo "$http" | grep -q ' 301'                              || warn "HTTP does not answer 301 from outside"
echo "$http" | grep -qiE "^location: https://www\.$D(:[0-9]+)?/" || warn "the HTTP redirect does not point to https://www.$D/"
echo "$https_www" | grep -qF "$SPEC_COMPANY"               || warn "the HTTPS page does not show '$SPEC_COMPANY'"

# -------------------------------------------------------------- 7. TLS cert
section "7. TLS certificate as a client sees it"
tls="$(outside "echo | timeout 6 openssl s_client -connect \$H:$SPEC_PORT_HTTPS -servername www.$D 2>&1 | grep -E '^(New|Protocol|Verify return code)|alert|error' | head -5; echo | timeout 6 openssl s_client -connect \$H:$SPEC_PORT_HTTPS -servername www.$D 2>/dev/null | openssl x509 -noout -subject -enddate -ext subjectAltName 2>&1")"
show "openssl s_client -connect host:$SPEC_PORT_HTTPS -servername www.$D | openssl x509 -noout -subject -enddate -ext subjectAltName" "$tls"
echo "$tls" | grep -q "DNS:www.$D"           || warn "the certificate has no subjectAltName for www.$D (or no TLS handshake)"
echo "$tls" | grep -q "DNS:$SPEC_CNAME.$D"   || warn "the certificate has no subjectAltName for $SPEC_CNAME.$D"

# --------------------------------------------------------------- 8. Firewall
section "8. Firewall"
run "ufw status verbose"
run "iptables -S INPUT; iptables -S ufw-user-input 2>/dev/null"
inside "ufw status" | grep -q "Status: active" || warn "UFW is not active"

# ---------------------------------------------------------------- 9. Limits
section "9. Resource limits"
run "cat /sys/fs/cgroup/cpu.max /sys/fs/cgroup/memory.max"
lim="$(docker inspect -f 'NanoCpus={{.HostConfig.NanoCpus}} Memory={{.HostConfig.Memory}}' "$CID")"
show "docker inspect (HostConfig)" "$lim"
want_cpu="$(awk -v c="$SPEC_CPU_LIMIT" 'BEGIN{printf "%d", c*1e9}')"
want_mem="$(( ${SPEC_MEM_LIMIT%m} * 1024 * 1024 ))"
[ "$lim" = "NanoCpus=$want_cpu Memory=$want_mem" ] || warn "the resource limits are not $SPEC_CPU_LIMIT CPU / $SPEC_MEM_LIMIT"

# ------------------------------------------------------- 10. Config snapshot
section "10. Configuration snapshot"
run "grep -Ev '^\\s*(//|\$)' /etc/bind/named.conf.options"
run "grep -Ev '^\\s*(//|\$)' /etc/bind/named.conf"
run "ls /etc/bind/ /var/lib/bind/"
run "grep -n -e '-j DROP' -e 'dport' /etc/ufw/before.rules"
run "grep -E '^(IPV6|DEFAULT_INPUT_POLICY)' /etc/default/ufw"
run "tail -n 5 /var/log/apache2/error.log"

# ------------------------------------------------------------- 11. Git log
section "11. Your commits"
printf '\n$ git log --format="%%h %%ad %%s" --date=iso\n' >> "$BODY"
git log --format='%h %ad %s' --date=iso 2>&1 | head -n 40 >> "$BODY"

# ----------------------------------------------------------------- assemble
mkdir -p submission
{
  echo "SASM Foundations - Assignment 2 - evidence report"
  echo "Collected at : $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  echo "GitHub user  : $SASM_STUDENT"
  echo "Host machine : $(uname -s) $(uname -m)"
  echo ""
  echo "===== 1. Specification this server is supposed to match ====="
  echo "  company      $SPEC_COMPANY"
  echo "  domain       $D (extra name $SPEC_CNAME.$D)"
  echo "  server       $SPEC_SERVER_IP in $SPEC_SUBNET"
  echo "  dhcp         $SPEC_DHCP_START - $SPEC_DHCP_END, lease $SPEC_LEASE s"
  echo "  host ports   dns $SPEC_PORT_DNS, http $SPEC_PORT_HTTP, https $SPEC_PORT_HTTPS"
  echo "  firewall     extra: tcp/$SPEC_FW_PORT from $SPEC_SUBNET"
  echo "  limits       $SPEC_CPU_LIMIT cpu, $SPEC_MEM_LIMIT"
  echo ""
  echo "===== Summary ====="
  if [ ${#WARN[@]} -eq 0 ]; then
    echo "No warnings: every outside test gave the expected result."
  else
    printf '%s\n' "${WARN[@]}"
  fi
  cat "$BODY"
} > "$OUT"
rm -f "$BODY"

echo "Wrote $OUT with ${#WARN[@]} warning(s)."
[ ${#WARN[@]} -eq 0 ] || printf '  %s\n' "${WARN[@]}"
echo "This report is evidence, not a grade."
