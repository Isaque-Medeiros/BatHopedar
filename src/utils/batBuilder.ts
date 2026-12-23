export interface AppListsConfig {
  cloudApps: string[];
  normalApps: string[];
  cloudStartup: string[];
  normalStartup: string[];
}

export function parseMultilineList(text: string): string[] {
  return text
    .split(/\r?\n/)
    .map((item) => item.trim())
    .filter((item) => item.length > 0);
}

function escapePsString(value: string): string {
  return value
    .replace(/[\r\n\t]+/g, ' ')
    .replace(/`/g, '``')
    .replace(/"/g, '`"')
    .replace(/\$/g, '`$')
    .trim();
}

function formatPsArray(name: string, items: string[], exampleComment: string): string {
  if (items.length === 0) {
    return `${name} = @(\n    # ${exampleComment}\n)`;
  }
  const lines = items.map((item) => `    "${escapePsString(item)}"`).join(',\n');
  return `${name} = @(\n${lines}\n)`;
}

export function buildConfigBlock(config: AppListsConfig): string {
  return [
    '# === CONFIG_APPS_START ===',
    '# Edite as listas abaixo (ou gere no site BatHopedar) com trechos do nome dos',
    '# programas ou itens de inicializacao exclusivos de cada perfil.',
    formatPsArray('$AppsExclusivosCloud', config.cloudApps, 'Ex.: "Windows 365", "Citrix Workspace"'),
    formatPsArray('$AppsExclusivosNormal', config.normalApps, 'Ex.: "Nome do Programa Normal"'),
    formatPsArray('$StartupExclusivoCloud', config.cloudStartup, 'Ex.: "Nome do Startup Cloud"'),
    formatPsArray('$StartupExclusivoNormal', config.normalStartup, 'Ex.: "Nome do Startup Normal"'),
    '# === CONFIG_APPS_END ===',
  ].join('\r\n');
}

export async function generateCustomBatContent(config: AppListsConfig): Promise<string> {
  const response = await fetch('/verificar.bat', { cache: 'no-store' });
  if (!response.ok) {
    throw new Error('Não foi possível carregar o template verificar.bat.');
  }

  const raw = await response.text();
  const startMarker = '# === CONFIG_APPS_START ===';
  const endMarker = '# === CONFIG_APPS_END ===';

  const startIdx = raw.indexOf(startMarker);
  const endIdx = raw.indexOf(endMarker);

  if (startIdx < 0 || endIdx < 0 || endIdx < startIdx) {
    throw new Error('Marcadores de configuração não encontrados no script base.');
  }

  const replacement = buildConfigBlock(config);
  const merged = raw.slice(0, startIdx) + replacement + raw.slice(endIdx + endMarker.length);

  // Garante quebras de linha Windows (CRLF) para compatibilidade total com cmd.exe
  return merged.replace(/\r?\n/g, '\r\n');
}

export function triggerBatDownload(content: string, filename = 'verificar-maquina.bat'): void {
  const blob = new Blob([content], { type: 'application/octet-stream' });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = filename;
  document.body.appendChild(anchor);
  anchor.click();
  document.body.removeChild(anchor);
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
