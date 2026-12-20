#!/system/bin/sh
# cvte_housekeeping.sh - limpa SO o cache das apps (~30 min depois do boot e depois a cada ~24h).
# Nunca apaga dados, logins, fotos ou downloads. Servico de init: cvte_housekeeping.rc
n=0
while true; do
  if [ "$(getprop sys.boot_completed)" = "1" ]; then
    n=$((n + 1))
    if [ "$n" -ge 30 ]; then
      n=0
      /system/bin/pm trim-caches 1099511627776 >/dev/null 2>&1
      /system/bin/log -t Housekeeping "trim-caches: cache das apps limpo (dados/logins preservados)"
      /system/bin/sleep 86400
    fi
  fi
  /system/bin/sleep 60
done
