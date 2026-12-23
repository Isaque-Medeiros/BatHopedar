export interface ParsedApp {
  name: string;
  version: string;
  source: string;
}

export interface ParsedStartup {
  name: string;
  status: string;
  scope: string;
}

export interface ParsedReport {
  hostname: string;
  serial: string;
  version: string;
  build: string;
  verdict: string;
  verdictCode: string;
  apps: ParsedApp[];
  startup: ParsedStartup[];
}

export interface DiffResult {
  onlyCloudApps: ParsedApp[];
  onlyNormalApps: ParsedApp[];
  sharedApps: ParsedApp[];
  onlyCloudStartup: ParsedStartup[];
  onlyNormalStartup: ParsedStartup[];
  sharedStartup: ParsedStartup[];
}

function normalizeKey(value: string): string {
  return value.trim().toLowerCase().replace(/\s+/g, ' ');
}

export function parseBatReport(rawText: string): ParsedReport {
  const lines = rawText.replace(/\r\n/g, '\n').split('\n');
  let section = 0;

  const report: ParsedReport = {
    hostname: 'N/D',
    serial: 'N/D',
    version: 'N/D',
    build: 'N/D',
    verdict: 'N/D',
    verdictCode: 'N/D',
    apps: [],
    startup: [],
  };

  for (const rawLine of lines) {
    const line = rawLine.trim();

    if (/^1\.\s+IDENTIFICACAO/i.test(line)) {
      section = 1;
      continue;
    }
    if (/^2\.\s+ANALISE DE ORIGEM/i.test(line)) {
      section = 2;
      continue;
    }
    if (/^3\.\s+VERIFICACAO PELAS LISTAS/i.test(line)) {
      section = 3;
      continue;
    }
    if (/^4\.\s+APLICATIVOS DE INICIALIZACAO/i.test(line)) {
      section = 4;
      continue;
    }
    if (/^5\.\s+PROGRAMAS INSTALADOS/i.test(line)) {
      section = 5;
      continue;
    }
    if (/^FIM DO RELATORIO/i.test(line)) {
      section = 0;
      continue;
    }

    if (section === 0) {
      const verdictMatch = line.match(/^\|\s*VEREDITO\s*:\s*(.+)$/);
      if (verdictMatch) report.verdict = verdictMatch[1].trim();
      const codeMatch = line.match(/^\|\s*CODIGO\s*:\s*(.+)$/);
      if (codeMatch) report.verdictCode = codeMatch[1].trim();
    }

    if (section === 1) {
      const kv = line.match(/^([^:]+?)\s*:\s*(.+)$/);
      if (!kv) continue;
      const key = kv[1].trim().toLowerCase();
      const val = kv[2].trim();
      if (key === 'hostname') report.hostname = val;
      else if (key.startsWith('numero de serie')) report.serial = val;
      else if (key.startsWith('versao (displayversion)')) report.version = val;
      else if (key === 'build completa') report.build = val;
    }

    if (section === 4) {
      const st = line.match(/^\[(ATIVO|DESATIVADO|N\/D)\s*\]\s*([^|]+?)\s*\|\s*(.+)$/);
      if (st) {
        report.startup.push({
          status: st[1].trim(),
          scope: st[2].trim(),
          name: st[3].trim(),
        });
      }
    }

    if (section === 5) {
      const app = line.match(/^-\s*(.+?)\s*\|\s*v([^|]+?)\s*\|\s*(.+)$/);
      if (app) {
        report.apps.push({
          name: app[1].trim(),
          version: app[2].trim(),
          source: app[3].trim(),
        });
      }
    }
  }

  return report;
}

export function compareReports(cloud: ParsedReport, normal: ParsedReport): DiffResult {
  const cloudAppKeys = new Set(cloud.apps.map((a) => normalizeKey(a.name)));
  const normalAppKeys = new Set(normal.apps.map((a) => normalizeKey(a.name)));

  const onlyCloudApps = cloud.apps.filter((a) => !normalAppKeys.has(normalizeKey(a.name)));
  const onlyNormalApps = normal.apps.filter((a) => !cloudAppKeys.has(normalizeKey(a.name)));
  const sharedApps = cloud.apps.filter((a) => normalAppKeys.has(normalizeKey(a.name)));

  const cloudStKeys = new Set(cloud.startup.map((s) => normalizeKey(s.name)));
  const normalStKeys = new Set(normal.startup.map((s) => normalizeKey(s.name)));

  const onlyCloudStartup = cloud.startup.filter((s) => !normalStKeys.has(normalizeKey(s.name)));
  const onlyNormalStartup = normal.startup.filter((s) => !cloudStKeys.has(normalizeKey(s.name)));
  const sharedStartup = cloud.startup.filter((s) => normalStKeys.has(normalizeKey(s.name)));

  return {
    onlyCloudApps,
    onlyNormalApps,
    sharedApps,
    onlyCloudStartup,
    onlyNormalStartup,
    sharedStartup,
  };
}

export const SAMPLE_CLOUD_REPORT = `========================================================================
   BATHOPEDAR - RESULTADO DA VERIFICACAO (REFRESH TOTVS)
========================================================================

+----------------------------------------------------------------------+
|  VEREDITO : MAQUINA CLOUD (Windows 11 25H2)
|  CODIGO   : CLOUD
+----------------------------------------------------------------------+
  A versao atual da imagem e 25H2, correspondente ao perfil de funcionarios Cloud.

========================================================================
  1. IDENTIFICACAO DA MAQUINA E SISTEMA
========================================================================
  Data da verificacao       : 23/12/2026 09:14:22
  Hostname                  : NB-CLOUD-0412
  Numero de serie (BIOS)    : ABC1234X
  Sistema operacional       : Windows 11 Pro
  Versao (DisplayVersion)   : 25H2
  Build completa            : 26200.4351

========================================================================
  4. APLICATIVOS DE INICIALIZACAO (3 itens)
========================================================================
  [ATIVO     ] HKLM Run      | OneDriveSetup
  [ATIVO     ] HKCU Run      | ExemploAgenteCloud
  [ATIVO     ] HKLM Run      | SecurityHealth

========================================================================
  5. PROGRAMAS INSTALADOS (5 itens)
========================================================================
  - Google Chrome  |  v132.0.6834.83  |  Win32-x64
  - Microsoft 365 Apps  |  v16.0.18227  |  Win32-x64
  - Windows 365 (Exemplo Cloud)  |  v2.0.145  |  AppX
  - VPN Cliente (Exemplo Cloud)  |  v7.4.1  |  Win32-x64
  - 7-Zip  |  v24.09  |  Win32-x64

========================================================================
  FIM DO RELATORIO - BatHopedar
========================================================================`;

export const SAMPLE_NORMAL_REPORT = `========================================================================
   BATHOPEDAR - RESULTADO DA VERIFICACAO (REFRESH TOTVS)
========================================================================

+----------------------------------------------------------------------+
|  VEREDITO : MAQUINA NORMAL (Windows 11 26H2 NATIVA)
|  CODIGO   : NORMAL
+----------------------------------------------------------------------+
  A maquina esta em 26H2 sem evidencias de atualizacao vinda de 25H2.

========================================================================
  1. IDENTIFICACAO DA MAQUINA E SISTEMA
========================================================================
  Data da verificacao       : 23/12/2026 09:18:05
  Hostname                  : NB-NORM-0891
  Numero de serie (BIOS)    : XYZ9876Z
  Sistema operacional       : Windows 11 Pro
  Versao (DisplayVersion)   : 26H2
  Build completa            : 26300.1120

========================================================================
  4. APLICATIVOS DE INICIALIZACAO (3 itens)
========================================================================
  [ATIVO     ] HKLM Run      | OneDriveSetup
  [ATIVO     ] HKLM Run      | ExemploAgenteLocal
  [ATIVO     ] HKLM Run      | SecurityHealth

========================================================================
  5. PROGRAMAS INSTALADOS (4 itens)
========================================================================
  - Google Chrome  |  v132.0.6834.83  |  Win32-x64
  - Microsoft 365 Apps  |  v16.0.18227  |  Win32-x64
  - Utilitario Local (Exemplo Normal)  |  v3.1.0  |  Win32-x64
  - 7-Zip  |  v24.09  |  Win32-x64

========================================================================
  FIM DO RELATORIO - BatHopedar
========================================================================`;
