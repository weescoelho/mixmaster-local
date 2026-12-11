# MixMaster Local

Servidor MixMaster completo e reproduzivel: um comando num Ubuntu 22.04 (VM ou WSL2)
instala dependencias, MySQL 5.7, bancos, servidor (Login, GameManager e Zone) e cria a conta
de jogo. Inclui tambem o gerador do `.bat` do launcher para o Windows.

Baseado em [mathmpr/mixmaster-server](https://github.com/mathmpr/mixmaster-server).
Uma copia sem alteracoes (commit `09e0535`) esta em [`upstream/`](upstream/); as correcoes
descritas abaixo sao aplicadas na instalacao, sem mexer nessa copia.

## Uso rapido

### A) Ubuntu 22.04 (VM ou maquina Linux)

```bash
git clone <este-repositorio> mixmaster-local
cd mixmaster-local
./setup.sh                                   # conta/senha padrao: admin / admin
MIXMASTER_PASSWORD=MinhaSenha123 ./setup.sh  # ou escolha a sua (so letras e numeros)
```

No fim, o script mostra o IP e a linha pronta para o launcher.

### B) Windows com WSL2 (cria uma distro Ubuntu 22.04 dedicada)

```powershell
git clone <este-repositorio> mixmaster-local
cd mixmaster-local
.\windows\setup-wsl.ps1                      # ou: -Password MinhaSenha123
.\windows\make-launcher.ps1 -ClientDir 'C:\caminho\da\pasta\do\MixMaster.exe'
```

A distro `Ubuntu-22.04` e separada das suas outras distros. Para desfazer tudo:
`wsl --unregister Ubuntu-22.04`.

## Dia a dia

| Acao | Comando (dentro do Ubuntu) |
|---|---|
| Iniciar (MySQL + servidor) | `~/start.sh` |
| Parar o servidor | `~/stop.sh` (`--all` tambem para o MySQL) |
| Menu completo do upstream | `~/manage.sh` |

`start.sh` detecta se o IP mudou (normal no WSL2 a cada reinicio) e reconfigura o servidor
sozinho. Depois de mudar o IP, rode `windows\make-launcher.ps1` de novo.

No WSL, o servidor so continua rodando enquanto a distro estiver ativa; deixe um terminal
aberto (`wsl -d Ubuntu-22.04`) ou ajuste `vmIdleTimeout` no `.wslconfig`.

Apos reiniciar o WSL/PC: `wsl -d Ubuntu-22.04 --cd ~ -- ./start.sh`.

## Launcher / cliente

O cliente do jogo **nao** esta neste repositorio. Baixe o launcher/cliente aqui:

**<https://drive.google.com/file/d/1Nn5gq11tA4nyxKXPFtuz5JE0mLs3T8tl/view>**

Ele traz o `MixMaster.exe` na versao do servidor (**3.40000**). E um arquivo de terceiros:
verifique-o com um antivirus antes de abrir.

`make-launcher.ps1` cria `MixMaster-Local.bat` na pasta do cliente com a linha:

```
start MixMaster.exe 3.40000 <IP> 22005 0 <usuario> <senha> 1 AURORA_BR exit
```

O `.bat` precisa ficar na mesma pasta do `MixMaster.exe`.

### Texto corrompido no jogo (caracteres como `»Ö¸°`)

O cliente le textos em uma codificacao asiatica antiga (nao confirmada qual) e o Windows
em pt-BR usa a pagina 1252. Abra o `MixMaster.exe` com
[Locale Emulator](https://github.com/xupefei/Locale-Emulator) em Coreano e, se nao
resolver, Chines Simplificado. Isso so afeta esse programa.

## Contas e seguranca

- Usuario e senha do MySQL (`root` e um usuario com o mesmo nome da senha) **e** da conta de
  jogo sao a mesma string, imposta pelo instalador do upstream.
- O MySQL escuta em `0.0.0.0:3306` com acesso remoto. Use apenas em rede local/privada,
  **nunca exponha** as portas na internet, e troque `admin` por uma senha propria.
- A conta de jogo ganha `IsAdmin=1` na tabela `Member.Player`. Nao foi confirmado que isso
  da poderes de GM dentro do jogo.
- As contas de exemplo `rojeta` e `diego`, que vem no dump do upstream, sao removidas.
- O `init.py` do upstream grava um e-mail do autor na conta criada; edite
  `Member.Player.Email` se isso incomodar.

## O que este repositorio corrige no upstream

| Problema no upstream | Correcao |
|---|---|
| `init.py` usa `nmcli` (NetworkManager) e quebra no WSL/VMs minimas | `lib/patch_init.py` remove esse bloco e obtem o IP pela rota padrao |
| `configure_mysql.sh` executa `rm ... /dev/null` e **apaga o `/dev/null`**, quebrando o `apt` | o argumento `/dev/null` e removido do comando; `setup.sh`/`start.sh` recriam o dispositivo se preciso |
| `apt install` das bibliotecas de 32 bits roda sem `apt update` e falha em silencio | `setup.sh` faz `update` depois de `dpkg --add-architecture i386` e instala tudo com erros visiveis |
| MySQL baixado sem verificacao | `lib/download_mysql.sh` confere o SHA-256 |
| Senha digitada a mao | `MIXMASTER_PASSWORD`, sem prompt |
| Servidor podia mudar de versao a cada execucao | copia do upstream fixada em `upstream/` |

O `setup.sh` **nao** desativa o firewall nem habilita SSH (o upstream fazia).

## Estrutura

```
upstream/                copia sem alteracoes de mathmpr/mixmaster-server @ 09e0535
setup.sh                 instalacao completa (Ubuntu 22.04)
start.sh / stop.sh       copiados para o diretorio de instalacao
lib/patch_init.py        correcao do init.py
lib/download_mysql.sh    download verificado do MySQL 5.7.34
windows/setup-wsl.ps1    cria a distro WSL e roda o setup
windows/wsl-bootstrap.sh cria o usuario e ativa o systemd na distro
windows/make-launcher.ps1 gera o MixMaster-Local.bat
```

## Licenca e origem

O conteudo de `upstream/` pertence ao autor original
([mathmpr/mixmaster-server](https://github.com/mathmpr/mixmaster-server)), que **nao declara
licenca**; os binarios do servidor e do jogo tem outros autores. Por isso este repositorio
deve ficar **privado**; nao o torne publico sem a permissao dos autores. Os scripts de
`setup.sh`, `start.sh`, `stop.sh`, `lib/` e `windows/` sao desta configuracao.

## Requisitos

- Ubuntu 22.04 x86_64 com acesso a internet, `sudo` e ~3 GB livres.
- Para o caminho B: Windows 10/11 com WSL2.
- Os binarios do servidor sao de 32 bits e dependem das bibliotecas `:i386`.

## Status dos testes

Os mesmos passos foram executados manualmente, com sucesso, em Ubuntu 22.04 sobre WSL2
(Windows 11): servidor no ar e porta de login acessivel pelo Windows. O `setup.sh`
consolidado **ainda nao foi executado de ponta a ponta numa distro limpa**. O que foi
verificado: sintaxe de todos os scripts, `patch_init.py` e a correcao do `configure_mysql.sh`
aplicados sobre os arquivos originais do commit fixado (idempotentes), e o resultado igual ao
que funcionou na instalacao manual. Se algo falhar na primeira execucao, abra uma issue com a
saida do `setup.sh`.

O cliente do jogo e o texto corrompido (codificacao) nao foram validados pelo servidor.
