#!/usr/bin/env python3
"""Corrige o init.py do mixmaster-server para rodar sem NetworkManager (WSL, VMs minimas).

O original usa `nmcli` para fixar um IP estatico e para descobrir o IP da maquina.
Aqui o bloco de configuracao de rede e removido e o IP e obtido pela rota padrao.
Idempotente: se o arquivo ja estiver corrigido, nao faz nada.
"""
import sys

path = sys.argv[1]
src = open(path, encoding="utf-8").read()

if "nmcli" not in src:
    print("init.py ja corrigido")
    sys.exit(0)

START = "name = execute_command('nmcli connection show', True)"
END = "execute_command('sudo chmod -R 777 ./server')"
OLD_IP = "ip = execute_command('nmcli -f IP4.ADDRESS device show ' + deviceName, True).strip().split('  ')[-1].split('/')[0].strip()"
NEW_IP = """import re as _re
_m = _re.search(r'src (\\S+)', execute_command('ip -4 route get 1.1.1.1', True))
ip = _m.group(1) if _m else execute_command('hostname -I', True).split()[0]"""

for token in (START, END, OLD_IP):
    if token not in src:
        sys.exit("init.py diferente do esperado (trecho nao encontrado): " + token[:60])

src = src[: src.index(START)] + src[src.index(END):]
src = src.replace(OLD_IP, NEW_IP)

if "nmcli" in src or "deviceName" in src:
    sys.exit("correcao incompleta: ainda ha referencias a nmcli/deviceName")

open(path, "w", encoding="utf-8").write(src)
print("init.py corrigido")
