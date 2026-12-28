# BATFASTDB4

Página simples (pronta para deploy no **Vercel** via GitHub) com três scripts `.bat` para conferência e configuração automatizada de máquinas Windows **Cloud (25H2)** e **Normal (26H2)**.

## Arquivos disponíveis

- **`verificar-maquina.bat`** (`/bat`, `/download`, `/verificar`, `/verificar.bat`) — Mostra direto na tela se a máquina é Cloud (25H2), Cloud atualizada para 26H2 pelo Windows Update ou Normal (26H2 nativa), conferindo os marcadores reais (`Yubico Authenticator`, `YubiKey Manager CLI`, `Oracle VirtualBox Guest Additions` e `VBoxTray`).
- **`extrair-apps.bat`** (`/extrair`, `/coletar`, `/extrair-apps.bat`) — Extrai programas Win32, apps Microsoft Store (AppX), itens de inicialização e serviços de terceiros, salvando automaticamente um `.txt` no Desktop.
- **`configurar-maquina.bat`** (`/config`, `/setup`, `/auto`, `/configurar-maquina.bat`) — Verificador completo com painel visual sem rolagem. Lê a linha da planilha via `Ctrl+C` (ou escolha manual `C`/`N`), compara perfil Cloud/Normal e serial da BIOS; se houver divergência, avisa todos os detalhes e exige confirmação (`CONFIRMAR`) para continuar. No final, abre uma janela flutuante de **Checklist Humano (Field)** que vai abrindo 1 por 1 Apps Instalados, Programas e Recursos, Sistema, Windows Update, Inicialização, Impressoras, Apps Padrão, Conta Corporativa, Gerenciador de Dispositivos e Serviços, salvando o resultado no `.txt`.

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