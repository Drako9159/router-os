:local botToken "8854615252:AAHVFRI8tGk43kfxpIBmh2lUxbhI8Cy8Xlc"
:local chatId "307490400"

:global lastDnsLogId
:global dnsLogRunning

:if ([:typeof $lastDnsLogId] = "nothing") do={ :set lastDnsLogId "" }
:if (([:typeof $dnsLogRunning] = "bool") && ($dnsLogRunning = true)) do={ :return }
:set dnsLogRunning true

:do {
    :if ([:len [/ip firewall address-list find list="LOG" disabled=no]] > 0) do={
        :local logs [/log find where message~"^query from "]
        :if ([:len $logs] > 0) do={
            # Determinar desde donde empezar a leer
            :local procesar false
            :if ([:len $lastDnsLogId] = 0) do={
                :set procesar true
            } else={
                # Si el ID guardado ya salio del buffer circular de memoria, procesar el buffer actual
                :if ([:len [/log find where .id=$lastDnsLogId]] = 0) do={
                    :set procesar true
                }
            }

            :local mensaje ""
            :local contador 0
            :local nuevoUltimoId $lastDnsLogId
            :local maxPorEnvio 25

            :foreach id in=$logs do={
                :if ($contador < $maxPorEnvio) do={
                    :if ($procesar = true) do={
                        :set nuevoUltimoId $id
                        :local msg [/log get $id message]
                        :local posQuery [:find $msg "query from "]

                        :if ([:typeof $posQuery] = "num") do={
                            :local inicioIp ($posQuery + 11)
                            :local posColon [:find $msg ":" $inicioIp]

                            :if ([:typeof $posColon] = "num") do={
                                :local finIp $posColon
                                # Soportar formato IP#puerto: en versiones de RouterOS que lo incluyan
                                :local posHashPort [:find $msg "#" $inicioIp]
                                :if (([:typeof $posHashPort] = "num") && ($posHashPort < $posColon)) do={
                                    :set finIp $posHashPort
                                }

                                :local ipCliente [:pick $msg $inicioIp $finIp]

                                :if ([:len [/ip firewall address-list find list="LOG" address=$ipCliente disabled=no]] > 0) do={
                                    :local inicioHash [:find $msg "#" $posColon]
                                    :if ([:typeof $inicioHash] = "num") do={
                                        :local posEspacio [:find $msg " " $inicioHash]
                                        :if ([:typeof $posEspacio] = "num") do={
                                            :local inicioDom ($posEspacio + 1)
                                            :local finDom [:find $msg " " $inicioDom]
                                            :if ([:typeof $finDom] != "num") do={ :set finDom [:len $msg] }
                                            :local dominio [:pick $msg $inicioDom $finDom]

                                            # Resolver nombre: comment -> host-name -> IP
                                            :local nombre $ipCliente
                                            :local leaseId [/ip dhcp-server lease find address=$ipCliente]
                                            :if ([:len $leaseId] > 0) do={
                                                :local c [/ip dhcp-server lease get ($leaseId->0) comment]
                                                :if ([:len $c] > 0) do={
                                                    :set nombre $c
                                                } else={
                                                    :local h [/ip dhcp-server lease get ($leaseId->0) host-name]
                                                    :if ([:len $h] > 0) do={ :set nombre $h }
                                                }
                                            }

                                            # URL-encode basico para caracteres especiales en el nombre
                                            :local nombreSafe ""
                                            :if ([:len $nombre] > 0) do={
                                                :for i from=0 to=([:len $nombre] - 1) do={
                                                    :local ch [:pick $nombre $i ($i + 1)]
                                                    :if ($ch = "%") do={ :set ch "%25" }
                                                    :if ($ch = " ") do={ :set ch "%20" }
                                                    :if ($ch = "&") do={ :set ch "%26" }
                                                    :if ($ch = "#") do={ :set ch "%23" }
                                                    :if ($ch = "+") do={ :set ch "%2B" }
                                                    :if ($ch = "\3F") do={ :set ch "%3F" }
                                                    :if ($ch = "=") do={ :set ch "%3D" }
                                                    :set nombreSafe ($nombreSafe . $ch)
                                                }
                                            }

                                            :local linea ("-%20[" . $nombreSafe . "]%20" . $dominio . "%0A")
                                            :if (([:typeof [:find $mensaje $linea]] = "nil") && (([:len $mensaje] + [:len $linea]) < 3500)) do={
                                                :set mensaje ($mensaje . $linea)
                                                :set contador ($contador + 1)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    } else={
                        # Cuando encontramos el ultimo ID ya enviado, activamos el procesamiento para los siguientes
                        :if ($id = $lastDnsLogId) do={
                            :set procesar true
                        }
                    }
                }
            }

            :if ($contador > 0) do={
                :local texto ("Actividad%20DNS%20(Etiqueta%20LOG)%0A%0A" . $mensaje)
                :do {
                    /tool fetch url=("https://api.telegram.org/bot" . $botToken . "/sendMessage") \
                        http-method=post \
                        http-header-field="Content-Type: application/x-www-form-urlencoded" \
                        http-data=("chat_id=" . $chatId . "&text=" . $texto) \
                        keep-result=no
                    :set lastDnsLogId $nuevoUltimoId
                } on-error={
                    :log warning "DNSLOG: error al enviar mensaje a Telegram, se reintentara en el siguiente ciclo"
                }
            } else={
                :if ($procesar = true) do={
                    :set lastDnsLogId $nuevoUltimoId
                }
            }
        }
    }
} on-error={
    :log warning "DNSLOG: error inesperado ejecutando el script"
}

:set dnsLogRunning false
