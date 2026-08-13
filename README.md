# Automação de Infraestrutura Windows com Active Directory, GPO e PowerShell

Projeto baseado em uma implementação prática de automação de rotinas de infraestrutura em um ambiente corporativo Windows integrado ao Microsoft Active Directory.

A arquitetura foi criada para substituir operações manuais em estações por processos centralizados, reproduzíveis, validados e rastreáveis.

## Componentes

- Microsoft Active Directory
- Group Policy (GPO)
- PowerShell
- Servidor de arquivos/SMB
- RMM / Advanced Monitoring Agent
- TeamViewer Full Client

## Arquitetura

```text
Active Directory
        |
        v
       GPO
        |
        v
 PowerShell / SYSTEM
        |
        +--> Verificação
        +--> Instalação/Configuração
        +--> Validação
        +--> Logs centralizados
```

## Scripts

### `scripts/Deploy-RMM.ps1`

Automatiza o deploy do Advanced Monitoring Agent.

Recursos:
- execução via GPO no contexto do computador;
- cópia local do instalador;
- validação SHA-256;
- prevenção de execução duplicada;
- instalação silenciosa com Inno Setup;
- captura de ExitCode;
- validação do serviço e `winagent.exe`;
- `SUCCESS.json` e `STARTED.flag`;
- logs centralizados por hostname.

No ambiente original, o pacote utilizado foi `AGENT_469339_V10_15_4_RW.EXE`. O hash real foi removido desta versão pública.

### `scripts/Create-SupportAccount.ps1`

Cria a conta local `support` e a adiciona aos Administradores locais.

Recursos:
- criação idempotente;
- atualização da senha quando a conta já existe;
- habilitação da conta;
- inclusão no grupo local de administradores;
- validação pós-configuração;
- log centralizado.

A senha não está no repositório. A implantação real usa um arquivo privado `support-secret.ps1` com ACL restritiva, conforme exemplo:

```powershell
$SupportPassword = "SENHA_REAL"
```

Esse arquivo deve ser ignorado pelo Git.

### `scripts/Install-TeamViewer.ps1`

Automatiza a instalação do TeamViewer Full Client via MSI.

Recursos:
- `msiexec` em modo silencioso;
- prevenção de reinstalação;
- captura do ExitCode;
- validação do serviço;
- coleta do `ClientID` do TeamViewer;
- registro de hostname + TeamViewer ID;
- logs centralizados;
- `SUCCESS.flag` / `FAILED.flag`.

Esta versão não utiliza Assignment ID e não configura a Senha pessoal do TeamViewer.

## Estrutura sugerida no servidor

```text
\\SERVIDOR\gpo\
|
+-- GPO - Deploy RMM Agent - PILOTO\
|   +-- Installer\
|   +-- Scripts\
|   +-- Logs\
|
+-- GPO - Local Support Account\
|   +-- Scripts\
|   +-- Logs\
|
+-- GPO - Deploy TeamViewer\
    +-- TeamViewer\
    |   +-- TeamViewer_Full.msi
    +-- Scripts\
    +-- Logs\
```

## Passo a passo para implantação via GPO

### 1. Criar as GPOs

No controlador de domínio, abra:

```text
gpmc.msc
```

Crie as políticas:

```text
GPO - Deploy RMM Agent - PILOTO
GPO - Local Support Account
GPO - Deploy TeamViewer
```

### 2. Criar o piloto

Comece com uma única estação, por exemplo `DESK010`.

Na aba **Security Filtering**, deixe apenas o computador piloto durante a homologação.

Vincule a GPO à OU que contém esse computador.

### 3. Configurar o Startup Script

Para cada GPO de instalação:

```text
Computer Configuration
  -> Policies
    -> Windows Settings
      -> Scripts (Startup/Shutdown)
        -> Startup
          -> PowerShell Scripts
```

Adicione o script correspondente.

### 4. Aguardar a rede no boot

Para scripts que dependem do compartilhamento SMB, habilite:

```text
Computer Configuration
  -> Policies
    -> Administrative Templates
      -> System
        -> Logon
          -> Always wait for the network at computer startup and logon
```

### 5. Atualizar a política

Na estação piloto:

```powershell
gpupdate /force
```

Confirme:

```powershell
gpresult /scope computer /r
```

### 6. Reiniciar para testar o Startup Script

```cmd
shutdown /r /t 0
```

### 7. Validar os resultados

#### RMM

```powershell
Get-Service "Advanced Monitoring Agent"
```

```powershell
Test-Path "C:\Program Files (x86)\Advanced Monitoring Agent\winagent.exe"
```

#### Conta support

```powershell
Get-LocalUser -Name support
```

```powershell
Get-LocalGroupMember -SID "S-1-5-32-544"
```

#### TeamViewer

```powershell
Get-Service *TeamViewer*
```

```powershell
Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\TeamViewer" -ErrorAction SilentlyContinue | Select-Object ClientID
```

### 8. Logs

Os resultados são organizados por hostname, por exemplo:

```text
\\SERVIDOR\gpo\GPO - Deploy TeamViewer\Logs\DESK010\
```

A ideia é diferenciar claramente:

- sucesso;
- já instalado;
- falha;
- não executado.

### 9. Expansão para produção

Depois do piloto:

1. validar diferentes tipos de estação;
2. revisar permissões do compartilhamento;
3. validar que os logs estão chegando;
4. restringir o compartilhamento do instalador para leitura dos computadores;
5. ampliar o Security Filtering gradualmente;
6. acompanhar as máquinas sem log ou com erro;
7. somente depois expandir para o restante do parque.

## Segurança e publicação no GitHub

Não publique:

- senhas;
- arquivos de credenciais;
- tokens;
- configurações privadas do TeamViewer;
- Assignment IDs considerados secretos pela organização;
- caminhos internos sensíveis;
- instaladores proprietários;
- logs de produção.

### `.gitignore` recomendado

```gitignore
# Credenciais
*-secret.ps1
*.cred
*.credential
*.clixml

# Logs
*.log
Logs/

# Configurações privadas
private/
secrets/
config.local.ps1

# Instaladores
*.exe
*.msi

# Estado local
*.flag
```

## Filosofia da implementação

O objetivo não foi apenas instalar aplicações remotamente. A arquitetura foi pensada para transformar operações manuais em processos:

- centralizados;
- reproduzíveis;
- idempotentes;
- validados;
- rastreáveis;
- escaláveis.

Fluxo geral:

```text
Active Directory
      |
      v
     GPO
      |
      v
PowerShell / SYSTEM
      |
      v
Execução / Configuração
      |
      v
Validação
      |
      v
Logs Centralizados
```

## Uso de IA

Ferramentas de IA foram usadas como apoio durante o desenvolvimento para acelerar elaboração, revisão, tratamento de erros, documentação e otimização dos scripts.

As decisões de arquitetura, definição do escopo, testes, validação no ambiente e responsabilidade pela implementação permaneceram sob controle técnico humano.
