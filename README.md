# BATFASTDB4

Página simples (pronta para deploy no **Vercel** via GitHub) com três scripts `.bat` para conferência e configuração automatizada de máquinas Windows **Cloud (25H2)** e **Normal (26H2)**.

## Arquivos disponíveis

- **`verificar-maquina.bat`** (`/bat`, `/download`, `/verificar`, `/verificar.bat`) — Mostra direto na tela se a máquina é Cloud (25H2), Cloud atualizada para 26H2 pelo Windows Update ou Normal (26H2 nativa), conferindo os marcadores reais (`Yubico Authenticator`, `YubiKey Manager CLI`, `Oracle VirtualBox Guest Additions` e `VBoxTray`).
- **`extrair-apps.bat`** (`/extrair`, `/coletar`, `/extrair-apps.bat`) — Extrai programas Win32, apps Microsoft Store (AppX), itens de inicialização e serviços de terceiros, salvando automaticamente um `.txt` no Desktop.
- **`configurar-maquina.bat`** (`/config`, `/setup`, `/auto`, `/configurar-maquina.bat`) — **Tudo em um (Admin)**: detecta a planilha no `Ctrl+C` ou permite colar direto na abertura (além de `C`/`N`/`S`), trava divergências exigindo `CONFIRMAR`, instala silenciosamente **BeyondTrust** (lendo `procedimento.txt` localmente), **Office/Visio/Project 2013**, **CloudPrinter** e **Google Chrome padrão** (com retry automático e login único em `\\wds-infra`), e abre ao final o **Checklist** somente dos apps executados (com botões para abrir 1 a 1 no **Local do arquivo** ou em **Apps Instalados** e confirmação se concluir com itens pendentes).

## Execução rápida (Win + R)

Substitua `SEU-SITE.vercel.app` pelo link do seu deploy no Vercel:

```cmd
cmd /c curl -fsSL https://SEU-SITE.vercel.app/bat -o "%TEMP%\verificar-maquina.bat" && "%TEMP%\verificar-maquina.bat"
```

```cmd
cmd /c curl -fsSL https://SEU-SITE.vercel.app/extrair -o "%TEMP%\extrair-apps.bat" && "%TEMP%\extrair-apps.bat"
```

```cmd
cmd /c curl -fsSL https://SEU-SITE.vercel.app/config -o "%TEMP%\configurar-maquina.bat" && "%TEMP%\configurar-maquina.bat"
```

## Deploy no Vercel

1. Envie este repositório para o GitHub.
2. No Vercel, clique em **Add New Project** e importe `BatHopedar`.
3. O Vercel detecta **Vite** automaticamente (`npm run build`, saída `dist/`). Clique em **Deploy**.

> O arquivo `.gitattributes` mantém quebras de linha Windows (`CRLF`) em `*.bat` e `*.ps1`.