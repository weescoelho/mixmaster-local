#!/usr/bin/env bash
# Inicia MySQL e o servidor MixMaster. Se o IP da maquina mudou (comum no WSL2),
# reconfigura o servidor para o novo IP antes de iniciar.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

SUDO=""
[[ $EUID -ne 0 ]] && SUDO="sudo"

if [[ ! -c /dev/null ]]; then
  $SUDO rm -f /dev/null
  $SUDO mknod -m 666 /dev/null c 1 3
fi

# 1. MySQL
if ! pgrep -x mysqld >/dev/null; then
  echo "Iniciando MySQL..."
  $SUDO nohup /usr/local/mysql/bin/mysqld --user=mysql >/dev/null 2>&1 &
  for _ in $(seq 1 60); do
    (echo > /dev/tcp/127.0.0.1/3306) 2>/dev/null && break
    sleep 1
  done
  (echo > /dev/tcp/127.0.0.1/3306) 2>/dev/null || { echo "MySQL nao subiu." >&2; exit 1; }
fi

# 2. IP atual x IP gravado na configuracao
cur_ip="$(ip -4 route get 1.1.1.1 | sed -nE 's/.* src ([0-9.]+).*/\1/p' | head -1)"
cfg_ip="$(sed -nE 's/^LOGIN_SERVER_IP=([^[:space:]]+).*/\1/p' server/lgs/lgs.cfg | head -1)"

if [[ -n "$cur_ip" && "$cur_ip" != "$cfg_ip" ]]; then
  echo "IP mudou ($cfg_ip -> $cur_ip). Reconfigurando e iniciando..."
  $SUDO ./manage.sh -k || true
  printf 'y\n' | $SUDO ./manage.sh -cc
else
  $SUDO ./manage.sh -s
fi

echo
echo "IP do servidor: ${cur_ip:-$cfg_ip}"
