/ip firewall raw
# 1. Corte inmediato de tráfico hacia las IPs aprendidas de WhatsApp (debe ir arriba)
add action=drop \
    chain=prerouting \
    comment="DROP Rethink" \
    dst-address-list=ips-rethink \
    src-address-list=DRTHI

# 2. Bloqueo de QUIC (UDP 443) y DNS Privado (853) para forzar negociación TCP TLS
add action=drop \
    chain=prerouting \
    comment="Forzar TCP en Rethink (bloquear QUIC)" \
    dst-port=443 protocol=udp \
    src-address-list=DRTHI
add action=drop \
    chain=prerouting \
    comment="Bloquear DoT para evitar evasion" \
    dst-port=853 protocol=tcp \
    src-address-list=DRTHI

# 3. Captura dinámica por SNI (TLS Host) de todos los dominios de Rethink
add action=add-dst-to-address-list \
    address-list=ips-rethink address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS Rethink (.net)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DRTHI \
    tls-host=*rethinkdns.net
add action=add-dst-to-address-list \
    address-list=ips-rethink address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS Rethink (.com)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DRTHI \
    tls-host=*rethinkdns.com
add action=add-dst-to-address-list \
    address-list=ips-rethink address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS Rethink (wa.me)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DRTHI \
    tls-host=*rethinkdns.me
add action=add-dst-to-address-list \
    address-list=ips-rethink address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS Rethink CDN" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DRTHI \
    tls-host=*rethinkdns-cdn*