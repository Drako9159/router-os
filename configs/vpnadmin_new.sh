# Configuration script for MikroTik RouterOS v7 (Proton MX - Aislado sin conflictos en tabla main)

# 1. Crear la interfaz WireGuard
/interface wireguard
add name=WG-PROTON-MX \
    private-key="x"

# 2. Configurar el Peer
/interface wireguard peers
add interface=WG-PROTON-MX \
    name=PROTON-MX \
    public-key="x" \
    endpoint-address=149.102.224.33 \
    endpoint-port=51820 \
    allowed-address=0.0.0.0/0,::/0 \
    persistent-keepalive=25s

# NOTA: No se asigna /ip address ni network=10.2.0.1 en la tabla main para evitar
# conflictos/duplicados entre WG-PROTON-MX y WG-PROTON-USA. La IP interna 10.2.0.2
# del túnel se aplica mediante src-nat en /ip firewall nat.

# 3. Crear la tabla de ruteo separada
/routing table
add name=PROTON-MX fib

# 4. Crear la ruta por defecto en la tabla PROTON-MX + killswitch (evita leak a main si cae el túnel)
/ip route
add dst-address=0.0.0.0/0 \
    gateway=WG-PROTON-MX \
    routing-table=PROTON-MX \
    comment="Ruta VPN Proton MX"
add dst-address=0.0.0.0/0 \
    blackhole=yes \
    distance=250 \
    routing-table=PROTON-MX \
    comment="Killswitch Proton MX"

# 5. Asegurar todas las subredes locales en RedesLAN (idempotente)
/ip firewall address-list
:if ([:len [find list=RedesLAN address=192.168.88.0/24]] = 0) do={ add address=192.168.88.0/24 list=RedesLAN comment="LAN Principal" }
:if ([:len [find list=RedesLAN address=192.168.77.0/24]] = 0) do={ add address=192.168.77.0/24 list=RedesLAN comment="LAN Confiables" }
:if ([:len [find list=RedesLAN address=192.168.33.0/24]] = 0) do={ add address=192.168.33.0/24 list=RedesLAN comment="LAN Cancelados" }

# Ejemplo para asignar un cliente a esta VPN:
# /ip firewall address-list
# add address=192.168.88.10 list=VPN-PROTON-MX

# 6. Marcado de ruteo solo para tráfico proveniente de LAN hacia fuera de RedesLAN
/ip firewall mangle
add action=mark-routing \
    chain=prerouting \
    in-interface-list=LAN \
    src-address-list=VPN-PROTON-MX \
    dst-address-list=!RedesLAN \
    new-routing-mark=PROTON-MX \
    passthrough=no \
    comment="Mark-Routing Proton MX"

add action=change-mss \
    chain=forward \
    out-interface=WG-PROTON-MX \
    new-mss=clamp-to-pmtu \
    passthrough=yes \
    protocol=tcp \
    tcp-flags=syn \
    comment="MSS Clamp Proton MX" \
    place-before=0

# 7. NAT saliente con IP fija del túnel (sin contaminar /ip address en main)
/ip firewall nat
add chain=srcnat \
    out-interface=WG-PROTON-MX \
    action=src-nat \
    to-addresses=10.2.0.2 \
    comment="NAT Proton MX" \
    place-before=0

# Opcional: evitar DNS leak forzando DNS del cliente VPN por el túnel (descomentar si lo deseas)
# add chain=dstnat in-interface-list=LAN src-address-list=VPN-PROTON-MX dst-address=!10.2.0.1 dst-port=53 protocol=udp action=dst-nat to-addresses=10.2.0.1 to-ports=53 comment="DNS Proton MX (UDP)" place-before=0
# add chain=dstnat in-interface-list=LAN src-address-list=VPN-PROTON-MX dst-address=!10.2.0.1 dst-port=53 protocol=tcp action=dst-nat to-addresses=10.2.0.1 to-ports=53 comment="DNS Proton MX (TCP)" place-before=0

# 8. Bypass de FastTrack para el tráfico de la VPN
/ip firewall filter
add action=accept chain=forward \
    out-interface=WG-PROTON-MX \
    comment="BYPASS FASTTRACKING VPN (Salida) WG-PROTON-MX" \
    place-before=[find where action=fasttrack-connection]
add action=accept chain=forward \
    in-interface=WG-PROTON-MX \
    comment="BYPASS FASTTRACKING VPN (Retorno) WG-PROTON-MX" \
    place-before=[find where action=fasttrack-connection]
