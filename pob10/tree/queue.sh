#!/bin/bash
# run queued jobs keeping at most 8 of this session's luajit runs (counted by tree output dirs in the cmdline)
mine() { powershell -NoProfile -Command "(Get-CimInstance Win32_Process -Filter \"Name='luajit.exe'\" | Where-Object { \$_.CommandLine -like '*PoB10-work/tree/*' } | Measure-Object).Count" | tr -d '\r'; }
while read -r line; do
  [ -z "$line" ] && continue
  while [ "$(mine)" -ge 8 ]; do sleep 20; done
  echo "start $(date +%T) $line"
  eval "($line &)"
  sleep 5
done
