# ==============================================================================
# Configuracion completa en MikroTik RouterOS para DNSLOG -> Telegram
# ==============================================================================

# 1. Habilitar el servidor DNS del router para atender peticiones de la LAN
/ip dns
set allow-remote-requests=yes

# 2. Aumentar buffer en memoria y habilitar el registro de consultas DNS, por defecto está en 1000 líneas, se recomienda aumentar a 2000 para no perder registros
/system logging action
set memory memory-lines=2000

/system logging
add action=memory comment="Registrar consultas DNS para script Telegram" topics=dns,!packet

# 3. Redirigir consultas DNS (UDP y TCP 53) de clientes en address-list LOG al router
/ip firewall nat
add action=redirect chain=dstnat comment="Redirigir DNS UDP de clientes LOG al router" \
    dst-port=53 in-interface=bridge protocol=udp src-address-list=LOG to-ports=53
add action=redirect chain=dstnat comment="Redirigir DNS TCP de clientes LOG al router" \
    dst-port=53 in-interface=bridge protocol=tcp src-address-list=LOG to-ports=53

# 4. (Opcional) Bloquear DNS sobre TLS (DoT, puerto 853) para que moviles/navegadores
#    no evadan el registro DNS del router. Descomentar si se requiere:
# /ip firewall filter
# add action=drop chain=forward comment="Bloquear DoT para clientes LOG" \
#     dst-port=853 in-interface=bridge protocol=tcp src-address-list=LOG

# 5. (Ejemplo) Agregar dispositivos a la lista LOG si aun no estan cargados:
# /ip firewall address-list
# add address=192.168.88.50 comment="Dispositivo prueba" list=LOG

# 6. Crear el script en el router (luego pega el contenido de script.sh en WinBox/WebFig
#    o sube script.sh a Files y ejecuta: /system script set dnslog-telegram source=[/file get script.sh contents])
/system script
add name="dnslog-telegram" policy=read,write,policy,test source=""

# 7. Programar ejecucion automatica cada 20 segundos desde el arranque
/system scheduler
add comment="Enviar consultas DNS de lista LOG a Telegram" interval=00:00:20 \
    name="dnslog-telegram-sched" on-event="/system script run dnslog-telegram" \
    policy=read,write,policy,test start-time=startup
