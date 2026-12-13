# ==============================================================================
# DNSLOG -> Telegram (v2 optimizada: exclusion + cache cooldown + agrupada)
# ==============================================================================

:local botToken "8854615252:AAHVFRI8tGk43kfxpIBmh2lUxbhI8Cy8Xlc"
:local chatId "307490400"

# Ajustes de filtrado y control de volumen
:local maxPorEnvio 25
:local cooldown 00:15:00
:local maxCacheItems 300

# Subcadenas de dominios a ignorar (telemetria, NTP, red local, captive portals, etc.)
:local dominiosExcluidos {
    "time.android.com";
    "time.google.com";
    "time.windows.com";
    "pool.ntp.org";
    ".arpa";
    ".local";
    "connectivitycheck.gstatic.com";
    "clients3.google.com";
    "detectportal.firefox.com";
    "captive.apple.com";
    ".heytapmobi.com";
    "clients4.google.com";
    "fonts.gstatic.com";
    ".tradingview.com";
    ".heytapmobile.com";
    "doubleclick.net";
    ".ytimg.com";
    ".gvt2.com";
    ".appsflyersdk.com";
    ".gvt3.com";
    ".firetvcaptiveportal.com";
    "galler-pa.googleapis.com";
    ".googleusercontent.com";
    "opensubtitles-v3.strem.io";
    "play.googleapis.com";
    "play-fe.googleapis.com";
    "clientservices.googleapis.com";
    ".a2z.com";
    "update.googleapis.com";
    ".heytapdl.com";
    ".adjust.com";
    ".office.com";
    ".gvt1.com"
}

:global lastDnsLogId
:global dnsLogRunning
:global dnsLogCache

:if ([:typeof $lastDnsLogId] = "nothing") do={ :set lastDnsLogId "" }
:if ([:typeof $dnsLogCache] != "array") do={ :set dnsLogCache [:toarray ""] }
:if (([:typeof $dnsLogRunning] = "bool") && ($dnsLogRunning = true)) do={ :return }
:set dnsLogRunning true

:do {
    :local ahora [/system resource get uptime]

    # Purgar entradas expiradas del cache para mantener acotado el uso de RAM
    :local cacheLimpio [:toarray ""]
    :foreach k,v in=$dnsLogCache do={
        :if (([:typeof $v] = "time") && (($ahora - $v) < $cooldown)) do={
            :set ($cacheLimpio->$k) $v
        }
    }
    :set dnsLogCache $cacheLimpio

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

            :local grupos [:toarray ""]
            :local nombresPorIp [:toarray ""]
            :local pendingCache [:toarray ""]
            :local contador 0
            :local largoTotal 0
            :local lleno false
            :local nuevoUltimoId $lastDnsLogId

            :foreach id in=$logs do={
                :if (($contador < $maxPorEnvio) && ($lleno = false)) do={
                    :if ($procesar = true) do={
                        :local prevUltimoId $nuevoUltimoId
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

                                            # 1) Verificar si el dominio esta en la lista de exclusion
                                            :local ignorar false
                                            :foreach excl in=$dominiosExcluidos do={
                                                :if ($ignorar = false) do={
                                                    :if ([:typeof [:find $dominio $excl]] = "num") do={
                                                        :set ignorar true
                                                    }
                                                }
                                            }

                                            # 2) Verificar si el par (IP + dominio) esta en cache/cooldown
                                            :local cacheKey ("k_" . $ipCliente . "|" . $dominio)
                                            :if ($ignorar = false) do={
                                                :local tCache ($dnsLogCache->$cacheKey)
                                                :if (([:typeof $tCache] = "time") && (($ahora - $tCache) < $cooldown)) do={
                                                    :set ignorar true
                                                }
                                                :if ([:typeof ($pendingCache->$cacheKey)] = "time") do={
                                                    :set ignorar true
                                                }
                                            }

                                            :if ($ignorar = false) do={
                                                :local ipKey ("d_" . $ipCliente)
                                                :local itemLinea ("%E2%80%A2%20" . $dominio . "%0A")
                                                :local extraLen [:len $itemLinea]
                                                :local esNuevoGrupo ([:typeof ($grupos->$ipKey)] != "str")
                                                :local nombreSafe ""

                                                :if ($esNuevoGrupo) do={
                                                    # Resolver nombre una sola vez por dispositivo: comment -> host-name -> IP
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

                                                    :set extraLen ($extraLen + [:len ("[" . $nombreSafe . "]%0A")] + 3)
                                                }

                                                :if (($largoTotal + $extraLen) < 3500) do={
                                                    :if ($esNuevoGrupo) do={
                                                        :set ($nombresPorIp->$ipKey) $nombreSafe
                                                        :set ($grupos->$ipKey) $itemLinea
                                                    } else={
                                                        :set ($grupos->$ipKey) (($grupos->$ipKey) . $itemLinea)
                                                    }
                                                    :set largoTotal ($largoTotal + $extraLen)
                                                    :set ($pendingCache->$cacheKey) $ahora
                                                    :set contador ($contador + 1)
                                                } else={
                                                    # Si se alcanza el limite de bytes, detener sin saltar este registro
                                                    :set nuevoUltimoId $prevUltimoId
                                                    :set lleno true
                                                }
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
                :local mensaje ""
                :foreach ipKey,listaDom in=$grupos do={
                    :local nombreEnc ($nombresPorIp->$ipKey)
                    :if ([:len $mensaje] > 0) do={
                        :set mensaje ($mensaje . "%0A")
                    }
                    :set mensaje ($mensaje . "[" . $nombreEnc . "]%0A" . $listaDom)
                }

                :local texto ("Actividad%20DNS%20(Etiqueta%20LOG)%0A%0A" . $mensaje)
                :do {
                    /tool fetch url=("https://api.telegram.org/bot" . $botToken . "/sendMessage") \
                        http-method=post \
                        http-header-field="Content-Type: application/x-www-form-urlencoded" \
                        http-data=("chat_id=" . $chatId . "&text=" . $texto) \
                        keep-result=no
                    :set lastDnsLogId $nuevoUltimoId

                    # Confirmar entradas en el cache global solo si el envio fue exitoso
                    :foreach k,v in=$pendingCache do={
                        :if ([:len $dnsLogCache] < $maxCacheItems) do={
                            :set ($dnsLogCache->$k) $v
                        }
                    }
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
