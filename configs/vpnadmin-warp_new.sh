# Configuration script for MikroTik RouterOS v7 (Cloudflare WARP - Sin conflicto con WAN 172.16.x.x)

# 1. Crear la interfaz WireGuard
/interface wireguard
add name=WG-WARP \
    private-key=""

# 2. Configurar el Peer
/interface wireguard peers
add interface=WG-WARP \
    name=WARP \
    public-key="" \
    endpoint-address=engage.cloudflareclient.com \
    endpoint-port=2408 \
    allowed-address=0.0.0.0/0,::/0 \
    persistent-keepalive=25s

# NOTA CRITICA: No se agrega /ip address 172.16.0.2/32 ni network=172.16.0.1 en la tabla main,
# porque tu ISP en ether1 usa el rango 172.16.0.0/12 (ej. 172.16.7.168) y gateway 172.16.0.1.
# La IP 172.16.0.2 del túnel se aplica únicamente al tráfico saliente por WG-WARP via src-nat.

# 3. Crear la tabla de ruteo separada
/routing table
add name=WARP-CLOUDFLARE fib

# 4. Crear la ruta por defecto en la tabla WARP-CLOUDFLARE + killswitch (evita leak a main si cae el túnel)
/ip route
add dst-address=0.0.0.0/0 \
    gateway=WG-WARP \
    routing-table=WARP-CLOUDFLARE \
    comment="Ruta VPN WARP"
add dst-address=0.0.0.0/0 \
    blackhole \
    distance=250 \
    routing-table=WARP-CLOUDFLARE \
    comment="Killswitch WARP"

# 5. Asegurar todas las subredes locales en RedesLAN (idempotente)
/ip firewall address-list
:if ([:len [find list=RedesLAN address=192.168.88.0/24]] = 0) do={ add address=192.168.88.0/24 list=RedesLAN comment="LAN Principal" }
:if ([:len [find list=RedesLAN address=192.168.77.0/24]] = 0) do={ add address=192.168.77.0/24 list=RedesLAN comment="LAN Confiables" }
:if ([:len [find list=RedesLAN address=192.168.33.0/24]] = 0) do={ add address=192.168.33.0/24 list=RedesLAN comment="LAN Cancelados" }

# Ejemplo para asignar un cliente a esta VPN:
# /ip firewall address-list
# add address=192.168.88.10 list=WARP

# 6. Marcado de ruteo solo para tráfico proveniente de LAN hacia fuera de RedesLAN
/ip firewall mangle
add action=mark-routing \
    chain=prerouting \
    in-interface-list=LAN \
    src-address-list=WARP \
    dst-address-list=!RedesLAN \
    new-routing-mark=WARP-CLOUDFLARE \
    passthrough=no \
    comment="Mark-Routing WARP"

add action=change-mss \
    chain=forward \
    out-interface=WG-WARP \
    new-mss=clamp-to-pmtu \
    passthrough=yes \
    protocol=tcp \
    tcp-flags=syn \
    comment="MSS Clamp WARP" \
    place-before=0

# 7. NAT saliente con IP fija del túnel (sin tocar la tabla main ni chocar con ether1)
/ip firewall nat
add chain=srcnat \
    out-interface=WG-WARP \
    action=src-nat \
    to-addresses=172.16.0.2 \
    comment="NAT WARP VPN" \
    place-before=0

# Opcional: evitar DNS leak forzando DNS del cliente WARP a 1.1.1.1 por el túnel (no usar 172.16.0.1)
# add chain=dstnat in-interface-list=LAN src-address-list=WARP dst-address=!1.1.1.1 dst-port=53 protocol=udp action=dst-nat to-addresses=1.1.1.1 to-ports=53 comment="DNS WARP (UDP)" place-before=0
# add chain=dstnat in-interface-list=LAN src-address-list=WARP dst-address=!1.1.1.1 dst-port=53 protocol=tcp action=dst-nat to-addresses=1.1.1.1 to-ports=53 comment="DNS WARP (TCP)" place-before=0

# 8. Bypass de FastTrack para el tráfico de la VPN
/ip firewall filter
add action=accept chain=forward \
    out-interface=WG-WARP \
    comment="BYPASS FASTTRACKING VPN (Salida) WG-WARP" \
    place-before=[find where action=fasttrack-connection]
add action=accept chain=forward \
    in-interface=WG-WARP \
    comment="BYPASS FASTTRACKING VPN (Retorno) WG-WARP" \
    place-before=[find where action=fasttrack-connection]
