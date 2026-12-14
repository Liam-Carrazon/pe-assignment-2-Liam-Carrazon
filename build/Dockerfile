# SASM Foundations - Assignment 2 - the company's new server.
# All packages you need are already installed; none of the services is
# configured or started.
FROM debian:bookworm

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      bind9 bind9-dnsutils isc-dhcp-server apache2 openssl ca-certificates \
      ufw iptables curl procps iproute2 python3 less nano vim-tiny \
 && rm -rf /var/lib/apt/lists/* \
 && sed -i 's/^INTERFACESv4=.*/INTERFACESv4="eth0"/' /etc/default/isc-dhcp-server

COPY gen_access_log.py /usr/local/lib/sasm/gen_access_log.py
