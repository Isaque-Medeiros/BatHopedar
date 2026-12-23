# BatHopedar

Página simples (pronta para deploy no **Vercel** via GitHub) com dois scripts `.bat` para conferência de máquinas Windows **Cloud (25H2)** e **Normal (26H2)**.

## Arquivos disponíveis

- **`verificar-maquina.bat`** (`/bat`, `/download`, `/verificar`, `/verificar.bat`) — Verifica se a máquina é Cloud (25H2), Cloud atualizada para 26H2 pelo Windows Update ou Normal (26H2 nativa), listando programas instalados e itens de inicialização.
- **`extrair-apps.bat`** (`/extrair`, `/coletar`, `/extrair-apps.bat`) — Extrai programas Win32, apps Microsoft Store (AppX), itens de inicialização e serviços de terceiros, salvando automaticamente um `.txt` no Desktop.

## Execução rápida (Win + R)

Substitua `SEU-SITE.vercel.app` pelo link do seu deploy no Vercel:

```cmd
cmd /c curl -fsSL https://SEU-SITE.vercel.app/bat -o "%TEMP%\verificar-maquina.bat" && "%TEMP%\verificar-maquina.bat"
```

```cmd
cmd /c curl -fsSL https://SEU-SITE.vercel.app/extrair -o "%TEMP%\extrair-apps.bat" && "%TEMP%\extrair-apps.bat"
```

## Deploy no Vercel

1. Envie este repositório para o GitHub.
2. No Vercel, clique em **Add New Project** e importe `BatHopedar`.
3. O Vercel detecta **Vite** automaticamente (`npm run build`, saída `dist/`). Clique em **Deploy**.

> O arquivo `.gitattributes` mantém quebras de linha Windows (`CRLF`) em `*.bat` e `*.ps1`.