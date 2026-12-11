#!/bin/bash
# Substitui o download_mysql.sh do upstream: baixa o MySQL 5.7.34 e verifica o SHA-256.
# Chamado pelo init.py com o diretorio de instalacao como diretorio atual.
set -euo pipefail

FILE="mysql-5.7.34-linux-glibc2.12-x86_64.tar.gz"
URL="https://dev.mysql.com/get/Downloads/MySQL-5.7/${FILE}"
SHA256="eacadcfd9a36a91c90b4540b0ae6da393637fa68d53b0eb1625bbb246f1a22fc"

check() { echo "${SHA256}  ${FILE}" | sha256sum -c --quiet - 2>/dev/null; }

if [[ -f "$FILE" ]] && check; then
  echo "MySQL ja baixado e verificado. / MySQL already downloaded and verified."
  exit 0
fi

echo "Baixando o MySQL (~635 MB)... / Downloading MySQL (~635 MB)..."
curl -fL --retry 3 --retry-delay 5 -o "$FILE" "$URL"

if ! check; then
  rm -f "$FILE"
  echo "SHA-256 do MySQL nao confere. / MySQL SHA-256 mismatch." >&2
  exit 1
fi
