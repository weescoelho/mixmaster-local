#!/usr/bin/env bash
# Para o servidor MixMaster (o MySQL continua rodando; use --all para parar tambem).
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

SUDO=""
[[ $EUID -ne 0 ]] && SUDO="sudo"

$SUDO ./manage.sh -k

if [[ "${1:-}" == "--all" ]]; then
  echo "Parando MySQL..."
  $SUDO pkill -x mysqld || true
fi
