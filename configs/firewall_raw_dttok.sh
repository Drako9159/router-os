/ip firewall raw
# 1. Corte inmediato de tráfico hacia las IPs aprendidas de TikTok (debe ir arriba)
add action=drop \
    chain=prerouting \
    comment="DROP TikTok" \
    dst-address-list=ips-dttok \
    src-address-list=DTTOK

# 2. Bloqueo de QUIC (UDP 443) y DNS Privado (853) para forzar negociación TCP TLS
add action=drop \
    chain=prerouting \
    comment="Forzar TCP en TikTok (bloquear QUIC)" \
    dst-port=443 protocol=udp \
    src-address-list=DTTOK
add action=drop \
    chain=prerouting \
    comment="Bloquear DoT para evitar evasion" \
    dst-port=853 protocol=tcp \
    src-address-list=DTTOK

# 3. Captura dinámica por SNI (TLS Host) de todos los dominios de TikTok
add action=add-dst-to-address-list \
    address-list=ips-dttok address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS TikTok (.net)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DTTOK \
    tls-host=*tiktok.com
add action=add-dst-to-address-list \
    address-list=ips-dttok address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS TikTok (.com)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DTTOK \
    tls-host=*byteoversea.com
add action=add-dst-to-address-list \
    address-list=ips-dttok address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS TikTok (.com)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DTTOK \
    tls-host=*ibytedtos.com
add action=add-dst-to-address-list \
    address-list=ips-dttok address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS TikTok CDN" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DTTOK \
    tls-host=*tiktokcdn*