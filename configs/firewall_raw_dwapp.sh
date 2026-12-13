/ip firewall raw
# 1. Corte inmediato de tráfico hacia las IPs aprendidas de WhatsApp (debe ir arriba)
add action=drop \
    chain=prerouting \
    comment="DROP WhatsApp" \
    dst-address-list=ips-dwapp \
    src-address-list=DWAPP

# 2. Bloqueo de QUIC (UDP 443) y DNS Privado (853) para forzar negociación TCP TLS
add action=drop \
    chain=prerouting \
    comment="Forzar TCP en WhatsApp (bloquear QUIC)" \
    dst-port=443 protocol=udp \
    src-address-list=DWAPP
add action=drop \
    chain=prerouting \
    comment="Bloquear DoT para evitar evasion" \
    dst-port=853 protocol=tcp \
    src-address-list=DWAPP

# 3. Captura dinámica por SNI (TLS Host) de todos los dominios de WhatsApp
add action=add-dst-to-address-list \
    address-list=ips-dwapp address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS WhatsApp (.net)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DWAPP \
    tls-host=*whatsapp.net
add action=add-dst-to-address-list \
    address-list=ips-dwapp address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS WhatsApp (.com)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DWAPP \
    tls-host=*whatsapp.com
add action=add-dst-to-address-list \
    address-list=ips-dwapp address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS WhatsApp (wa.me)" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DWAPP \
    tls-host=*wa.me
add action=add-dst-to-address-list \
    address-list=ips-dwapp address-list-timeout=1d \
    chain=prerouting \
    comment="Captura TLS WhatsApp CDN" \
    dst-port=443 \
    protocol=tcp \
    src-address-list=DWAPP \
    tls-host=*whatsapp-cdn*