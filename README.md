# BatHopedar — Verificador de Máquinas (Cloud 25H2 vs Normal 26H2)

Portal web simples (pronto para deploy no **Vercel** via GitHub) para hospedar e distribuir o script `.bat` de conferência de máquinas Windows no procedimento de refresh da TOTVS.

## O que o `.bat` verifica

- **Identificação da máquina**: hostname, número de série (BIOS), fabricante/modelo, usuário, vínculo (Domínio / Entra ID / Workgroup) e se está executando como Administrador.
- **Versão do Windows (corrigida para Windows 11)**: lê `DisplayVersion`, build completa (`CurrentBuild.UBR`), `BuildLabEx` e data de instalação do SO.
- **Detecção de atualização 25H2 → 26H2 pelo Windows Update**:
  1. Chaves `Source OS` no registro (`HKLM\SYSTEM\Setup\Source OS*`).
  2. Pacotes **CBS Enablement Package (eKB)** comparando a data de instalação com a data base do Windows (sem falso positivo quando vem pré-integrado na ISO).
  3. **Histórico do Windows Update** via COM (`Microsoft.Update.Session`, funciona sem Admin).
  4. **Políticas de versão alvo** (Intune / GPO `TargetReleaseVersionInfo`).
  5. **Artefatos de upgrade** no disco (`C:\Windows.old`, `$WINDOWS.~BT`, `Panther\setupact.log`).
- **Aplicativos de inicialização (Startup)** com status real (`ATIVO` / `DESATIVADO` lendo `StartupApproved`) das chaves `Run`, `RunOnce`, `Run32` e pastas Startup.
- **Programas instalados** (Win32 x64, x86, usuário + pacotes AppX relevantes como Windows 365, Remote Desktop, Company Portal, Teams, Citrix, VPNs e ferramentas corporativas).
- **Exportação opcional** do relatório completo em `.txt` no Desktop para comparação.

## URLs simplificadas no Vercel

Depois de importar este repositório no Vercel, o `vercel.json` libera automaticamente:

- `/` — Portal web com download, comando `Win + R`, comparador de relatórios `.txt` e configurador de apps exclusivos.
- `/bat` — Download direto do `verificar-maquina.bat` (sem cache).
- `/download` — Atalho alternativo para o mesmo `.bat`.
- `/verificar` — Atalho alternativo para o mesmo `.bat`.
- `/verificar.bat` — Arquivo estático direto com `Content-Disposition: attachment`.
- `/extrair` — Download direto do coletor completo `extrair-apps.bat` (salva automaticamente um `.txt` no Desktop com Win32, AppX, Startup e serviços de terceiros).
- `/coletar` — Atalho alternativo para `extrair-apps.bat`.
- `/extrair-apps.bat` — Arquivo estático direto do coletor.

## Como executar rápido em qualquer computador (Win + R)

Pressione `Win + R` e cole (substituindo pelo domínio do seu deploy no Vercel):

Verificador principal:

```cmd
cmd /c curl -fsSL https://SEU-SITE.vercel.app/bat -o "%TEMP%\verificar.bat" && "%TEMP%\verificar.bat"
```

Coletor completo para mapear Cloud vs Normal:

```cmd
cmd /c curl -fsSL https://SEU-SITE.vercel.app/extrair -o "%TEMP%\extrair-apps.bat" && "%TEMP%\extrair-apps.bat"
```

## Como descobrir e configurar os apps exclusivos de Cloud vs Normal

1. Execute o `.bat` em **uma máquina Cloud conhecida** e salve o `.txt`.
2. Execute o `.bat` em **uma máquina Normal conhecida** e salve o `.txt`.
3. Abra a aba **Comparar logs** do site e carregue os dois arquivos `.txt` para ver exatamente quais programas e itens de inicialização diferem entre elas.
4. Use a aba **Configurar apps** para gerar o bloco pronto (ou baixar o `.bat` atualizado) e substitua a seção `# === CONFIG_APPS_START ===` em `public/verificar.bat` no GitHub — o Vercel publica a nova versão automaticamente.

## Como subir no Vercel

1. Envie estes arquivos para o repositório `Isaque-Medeiros/BatHopedar` no GitHub.
2. Acesse [vercel.com](https://vercel.com), clique em **Add New Project** e selecione `BatHopedar`.
3. O Vercel detectará **Vite** automaticamente (`npm run build`, saída `dist/`). Clique em **Deploy**.

> O arquivo `.gitattributes` garante que `*.bat` e `*.ps1` mantenham quebras de linha Windows (`CRLF`) no Git.