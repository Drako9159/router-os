# Script complementario para RouterOS v7 (basado en configs_10122026.rsc)
# Objetivo: Cerrar bypass de RethinkDNS (DoH/ODoH/DNSCrypt/WireGuard) y otros
# resolvers/VPNs alternativos para clientes en la address-list DNS-1113.

# ==============================================================================
# 1. BLOQUEO POR SNI (tls-host) EN RAW (Antes de FastTrack)
# ==============================================================================
# Se ejecuta en RAW (prerouting) antes de FastTrack. Cubre conexiones DoH
# cuando el SNI es visible en claro (incluyendo ECH y dominio legacy de AdGuard).
/ip firewall raw
add action=drop chain=prerouting \
    comment="DNS-1113: Drop RethinkDNS DoH (SNI)" \
    dst-port=443 log=yes log-prefix="RETHINK-DROP " protocol=tcp \
    src-address-list=DNS-1113 tls-host=*rethinkdns*
add action=drop chain=prerouting \
    comment="DNS-1113: Drop Mullvad DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*mullvad.net
add action=drop chain=prerouting \
    comment="DNS-1113: Drop ControlD DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*controld.com
add action=drop chain=prerouting \
    comment="DNS-1113: Drop DNS.SB DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*dns.sb
add action=drop chain=prerouting \
    comment="DNS-1113: Drop NextDNS DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*nextdns.io
add action=drop chain=prerouting \
    comment="DNS-1113: Drop AdGuard DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*adguard-dns.com
add action=drop chain=prerouting \
    comment="DNS-1113: Drop AdGuard legacy DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*adguard.com
add action=drop chain=prerouting \
    comment="DNS-1113: Drop Cloudflare ECH (evita ocultar SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*cloudflare-ech*
add action=drop chain=prerouting \
    comment="DNS-1113: Drop Cloudflare DoH estandar (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*cloudflare-dns.com
add action=drop chain=prerouting \
    comment="DNS-1113: Drop Cloudflare 1.1.1.1 (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*one.one.one.one
add action=drop chain=prerouting \
    comment="DNS-1113: Drop Google DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*dns.google
add action=drop chain=prerouting \
    comment="DNS-1113: Drop Quad9 DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*quad9.net
add action=drop chain=prerouting \
    comment="DNS-1113: Drop OpenDNS DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*opendns.com
add action=drop chain=prerouting \
    comment="DNS-1113: Drop Wikimedia DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*wikimedia-dns.org
add action=drop chain=prerouting \
    comment="DNS-1113: Drop LibreDNS DoH (SNI)" \
    dst-port=443 protocol=tcp src-address-list=DNS-1113 tls-host=*libredns.gr

# Regla de diagnostico (deshabilitada por defecto).
# Activar temporalmente para ver en /log que dominios SNI abre un cliente DNS-1113:
add action=passthrough chain=prerouting \
    comment="DIAG SNI DNS-1113 (activar solo para pruebas)" disabled=yes \
    dst-port=443 log=yes log-prefix="SNI-DNS1113 " protocol=tcp \
    src-address-list=DNS-1113 tls-host=*

# ==============================================================================
# 2. AMPLIAR DOH-RESOLVERS (IPs dedicadas y dominios dinamicos)
# ==============================================================================
# Cubre casos sin SNI, con ECH, conexion directa por IP o fragmentacion TLS
/ip firewall address-list
add address=94.140.14.0/24 comment="AdGuard DNS Rango" list=DOH-RESOLVERS
add address=94.140.15.0/24 comment="AdGuard DNS Rango" list=DOH-RESOLVERS
add address=sky.rethinkdns.com comment="RethinkDNS Sky (Dinamico)" list=DOH-RESOLVERS
add address=max.rethinkdns.com comment="RethinkDNS Max (Dinamico)" list=DOH-RESOLVERS
add address=basic.rethinkdns.com comment="RethinkDNS Basic (Dinamico)" list=DOH-RESOLVERS
add address=zero.rethinkdns.com comment="RethinkDNS Zero (Dinamico)" list=DOH-RESOLVERS
add address=rdns.rethinkdns.com comment="RethinkDNS RDNS (Dinamico)" list=DOH-RESOLVERS
add address=rethinkdns.com comment="RethinkDNS Root (Dinamico)" list=DOH-RESOLVERS
add address=104.21.83.62 comment="RethinkDNS Cloudflare IP" list=DOH-RESOLVERS
add address=dns.nextdns.io comment="NextDNS Ultralow (Dinamico)" list=DOH-RESOLVERS
add address=dns1.nextdns.io comment="NextDNS DNS1 (Dinamico)" list=DOH-RESOLVERS
add address=dns2.nextdns.io comment="NextDNS DNS2 (Dinamico)" list=DOH-RESOLVERS
add address=trr.dns.nextdns.io comment="NextDNS TRR (Dinamico)" list=DOH-RESOLVERS
add address=steering.nextdns.io comment="NextDNS Steering (Dinamico)" list=DOH-RESOLVERS
add address=194.242.2.2 comment="Mullvad DNS" list=DOH-RESOLVERS
add address=194.242.2.3 comment="Mullvad DNS" list=DOH-RESOLVERS
add address=194.242.2.4 comment="Mullvad DNS" list=DOH-RESOLVERS
add address=194.242.2.5 comment="Mullvad DNS" list=DOH-RESOLVERS
add address=194.242.2.6 comment="Mullvad DNS" list=DOH-RESOLVERS
add address=194.242.2.9 comment="Mullvad DNS" list=DOH-RESOLVERS
add address=76.76.2.0/24 comment="ControlD DNS" list=DOH-RESOLVERS
add address=76.76.10.0/24 comment="ControlD DNS" list=DOH-RESOLVERS
add address=freedns.controld.com comment="ControlD FreeDNS (Dinamico)" list=DOH-RESOLVERS
add address=dns.controld.com comment="ControlD DNS (Dinamico)" list=DOH-RESOLVERS
add address=9.9.9.10 comment="Quad9 Alt" list=DOH-RESOLVERS
add address=9.9.9.11 comment="Quad9 Alt" list=DOH-RESOLVERS
add address=149.112.112.10 comment="Quad9 Alt" list=DOH-RESOLVERS
add address=149.112.112.11 comment="Quad9 Alt" list=DOH-RESOLVERS
add address=185.222.222.222 comment="DNS.SB" list=DOH-RESOLVERS
add address=45.11.45.11 comment="DNS.SB" list=DOH-RESOLVERS
add address=185.71.138.138 comment="Wikimedia DNS" list=DOH-RESOLVERS
add address=185.228.168.0/24 comment="CleanBrowsing DNS" list=DOH-RESOLVERS
add address=185.228.169.0/24 comment="CleanBrowsing DNS" list=DOH-RESOLVERS
add address=208.67.222.2 comment="OpenDNS Sandbox" list=DOH-RESOLVERS
add address=208.67.220.2 comment="OpenDNS Sandbox" list=DOH-RESOLVERS

# ==============================================================================
# 3. PUERTOS ADICIONALES DE VPN / WIREGUARD / DNSCRYPT / PROXY PARA DNS-1113
# ==============================================================================
# Se insertan dentro del bloque DNS-1113 (antes de NFAST bypass y fasttrack)
/ip firewall filter
add action=drop chain=forward \
    comment="DNS-1113: Bloquear WireGuard, OpenVPN y DNSCrypt UDP" \
    dst-port=1194,51820,51821,5443,8443 \
    place-before=[find where comment="Block identified VPNs for dnsfamily"] \
    protocol=udp src-address-list=DNS-1113
add action=drop chain=forward \
    comment="DNS-1113: Bloquear OpenVPN, DNSCrypt y Proxies SOCKS/HTTP TCP" \
    dst-port=1080,1194,3128,5443,8118,8888 \
    place-before=[find where comment="Block identified VPNs for dnsfamily"] \
    protocol=tcp src-address-list=DNS-1113

# Opcional (descomentar si notas evasion por puertos web alternativos 8080/8443 TCP):
# add action=drop chain=forward \
#     comment="DNS-1113: Bloquear puertos TCP alternativos 8080/8443" \
#     dst-port=8080,8443 \
#     place-before=[find where comment="Block identified VPNs for dnsfamily"] \
#     protocol=tcp src-address-list=DNS-1113

