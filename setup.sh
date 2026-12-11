#!/usr/bin/env bash
# MixMaster - servidor local completo (Ubuntu 22.04: VM ou WSL2)
#
# Reproduz todas as etapas manuais: dependencias (inclusive 32 bits), download do
# servidor (commit fixado), MySQL 5.7 (checksum verificado), bancos, rede, cypher,
# conta de jogo e inicializacao. Pode ser executado mais de uma vez.
#
# Variaveis opcionais:
#   MIXMASTER_PASSWORD   usuario/senha do MySQL e da conta de jogo (so letras e numeros). Padrao: admin
#   MIXMASTER_HOME       onde instalar (padrao: $HOME)
#   MIXMASTER_FORCE=1    refaz a configuracao mesmo se ja estiver configurado
#   MIXMASTER_ALLOW_OTHER_OS=1   permite rodar fora do Ubuntu 22.04 (nao testado)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

UPSTREAM_REPO="mathmpr/mixmaster-server"
UPSTREAM_COMMIT="09e053507fd12635b1ae37dd9b10c1816ab8f0d0"

INSTALL_DIR="${MIXMASTER_HOME:-$HOME}"
PASSWORD="${MIXMASTER_PASSWORD:-admin}"

step() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[aviso]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[erro]\033[0m %s\n' "$*" >&2; exit 1; }

SUDO=""
[[ $EUID -ne 0 ]] && SUDO="sudo"

# --- 0. Verificacoes --------------------------------------------------------
step "Verificando o sistema"
# shellcheck disable=SC1091
. /etc/os-release
if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != "22.04" ]]; then
  [[ "${MIXMASTER_ALLOW_OTHER_OS:-0}" == "1" ]] \
    || die "Este script foi feito para Ubuntu 22.04 (encontrado: ${PRETTY_NAME:-desconhecido}). Use MIXMASTER_ALLOW_OTHER_OS=1 por sua conta e risco."
fi
[[ "$PASSWORD" =~ ^[A-Za-z0-9]+$ ]] \
  || die "MIXMASTER_PASSWORD deve conter apenas letras e numeros (a senha e repassada a comandos de shell pelo instalador original)."
if [[ "$PASSWORD" == "admin" ]]; then
  warn "Usando usuario/senha padrao 'admin'. Aceitavel so em rede local; defina MIXMASTER_PASSWORD para trocar."
fi
if [[ -n "$SUDO" ]]; then $SUDO -v || die "sudo necessario."; fi

# /dev/null quebrado (bug do configure_mysql.sh original, caso uma execucao anterior tenha falhado)
if [[ ! -c /dev/null ]]; then
  warn "/dev/null nao e um dispositivo de caracteres; recriando."
  $SUDO rm -f /dev/null
  $SUDO mknod -m 666 /dev/null c 1 3
fi

# --- 1. Dependencias --------------------------------------------------------
step "Instalando dependencias (inclui bibliotecas de 32 bits)"
export DEBIAN_FRONTEND=noninteractive
$SUDO dpkg --add-architecture i386
$SUDO apt-get update
$SUDO apt-get install -y \
  ca-certificates curl unzip zip gpgv net-tools iproute2 \
  python3 python3-pexpect python3-psutil \
  libaio1 libncurses5 \
  libc6:i386 libncurses5:i386 libstdc++6:i386 lib32z1 zlib1g:i386

# --- 2. Servidor (commit fixado do repositorio upstream) ---------------------
step "Baixando o servidor (${UPSTREAM_REPO} @ ${UPSTREAM_COMMIT:0:7})"
mkdir -p "$INSTALL_DIR"
if [[ -d "$INSTALL_DIR/server/python" ]]; then
  echo "Ja existe $INSTALL_DIR/server; mantendo."
else
  tmp="$(mktemp -d)"
  curl -fL --retry 3 --retry-delay 5 -o "$tmp/upstream.zip" \
    "https://codeload.github.com/${UPSTREAM_REPO}/zip/${UPSTREAM_COMMIT}"
  unzip -q "$tmp/upstream.zip" -d "$tmp"
  src="$tmp/mixmaster-server-${UPSTREAM_COMMIT}"
  [[ -d "$src/server" ]] || die "Estrutura inesperada no zip do upstream."
  cp -a "$src/server" "$INSTALL_DIR/server"
  cp -a "$src/manage.sh" "$INSTALL_DIR/manage.sh"
  rm -rf "$tmp"
fi

# --- 3. Correcoes sobre o upstream -----------------------------------------
step "Aplicando correcoes (rede/NetworkManager, /dev/null, download do MySQL verificado)"
PY_DIR="$INSTALL_DIR/server/python"
[[ -f "$PY_DIR/init.py.orig" ]] || cp "$PY_DIR/init.py" "$PY_DIR/init.py.orig"
python3 "$SCRIPT_DIR/lib/patch_init.py" "$PY_DIR/init.py"
install -m 755 "$SCRIPT_DIR/lib/download_mysql.sh" "$PY_DIR/extras/download_mysql.sh"
sed -i -E 's#rm /usr/local/bin/(mysql|mysqldump|mysql_secure_installation) /dev/null#rm -f /usr/local/bin/\1#' \
  "$PY_DIR/extras/configure_mysql.sh"
if grep -qE 'rm .*usr/local/bin.* /dev/null' "$PY_DIR/extras/configure_mysql.sh"; then
  die "Correcao do configure_mysql.sh nao foi aplicada."
fi
chmod +x "$INSTALL_DIR/manage.sh"
$SUDO chmod -R 777 "$INSTALL_DIR/server"
install -m 755 "$SCRIPT_DIR/start.sh" "$INSTALL_DIR/start.sh"
install -m 755 "$SCRIPT_DIR/stop.sh"  "$INSTALL_DIR/stop.sh"

# --- 4. MySQL, bancos, cypher e inicializacao --------------------------------
cd "$INSTALL_DIR"
if [[ -f configured && "${MIXMASTER_FORCE:-0}" != "1" ]]; then
  step "Servidor ja configurado (use MIXMASTER_FORCE=1 para refazer); apenas iniciando"
  ./start.sh
else
  step "Instalando MySQL 5.7, importando bancos e iniciando o servidor (varios minutos)"
  # init.py pede a senha uma unica vez (quando o MySQL ainda nao existe) e, se
  # ./configured existir, pergunta se deve reconfigurar (y).
  if [[ -f configured ]]; then
    printf 'y\n' | $SUDO ./manage.sh -cc
  else
    printf '%s\n' "$PASSWORD" | $SUDO ./manage.sh -cc
  fi
fi

# A senha efetiva e a gravada pelo instalador (pode diferir se MySQL ja existia)
[[ -f root ]] && PASSWORD="$(tr -d '\r\n' < root)"

# --- 5. Conta de jogo: administradora, sem contas de exemplo ----------------
step "Ajustando contas do jogo"
export MYSQL_PWD="$PASSWORD"
mysql -u"$PASSWORD" Member -e "
  UPDATE Player SET IsAdmin='1' WHERE PlayerID='${PASSWORD}';
  DELETE FROM Player WHERE PlayerID IN ('rojeta','diego');
" 2>/dev/null || warn "Nao foi possivel ajustar as contas (MySQL fora do ar?)."
unset MYSQL_PWD

# --- 6. Verificacao e resumo -----------------------------------------------
step "Verificando"
running="$($SUDO python3 server/python/running.py || true)"
[[ -n "$running" ]] || die "O servidor nao esta rodando. Veja os logs em $INSTALL_DIR/server/*/log/"

ip="$(ip -4 route get 1.1.1.1 | sed -nE 's/.* src ([0-9.]+).*/\1/p' | head -1)"
version="$(sed -nE 's/^MYVERSION=([^[:space:]]+).*/\1/p' server/lgs/lgs.cfg | head -1)"
version="${version:-3.40000}"

cat <<EOF

========================================================================
 Servidor MixMaster pronto.

 IP do servidor ........ ${ip}
 Conta de jogo ......... ${PASSWORD} / ${PASSWORD}   (administradora)
 MySQL ................. usuario ${PASSWORD} (e root), senha ${PASSWORD}, porta 3306

 Linha do launcher (.bat, na pasta do MixMaster.exe):
   start MixMaster.exe ${version} ${ip} 22005 0 ${PASSWORD} ${PASSWORD} 1 AURORA_BR exit

 Gerenciar:   ${INSTALL_DIR}/start.sh   |   ${INSTALL_DIR}/stop.sh
========================================================================
EOF
