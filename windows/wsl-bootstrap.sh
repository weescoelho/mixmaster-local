#!/usr/bin/env bash
# Executado como root dentro de uma distro WSL recem-criada:
# cria o usuario, ativa systemd e define o usuario padrao.
# O sudo sem senha vale apenas para esta distro dedicada ao MixMaster.
set -euo pipefail

USER_NAME="${1:-mixmaster}"

id "$USER_NAME" >/dev/null 2>&1 || useradd -m -s /bin/bash "$USER_NAME"
echo "$USER_NAME ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/$USER_NAME"
chmod 440 "/etc/sudoers.d/$USER_NAME"

printf '[boot]\nsystemd=true\n\n[user]\ndefault=%s\n' "$USER_NAME" > /etc/wsl.conf
echo "Usuario '$USER_NAME' criado e systemd ativado."
