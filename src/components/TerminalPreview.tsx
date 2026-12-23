import { useState } from 'react';

type ScenarioId = 'cloud' | 'upgraded' | 'normal';

interface ScenarioOutput {
  id: ScenarioId;
  tabLabel: string;
  accentClass: string;
  verdictTitle: string;
  verdictCode: string;
  verdictSummary: string;
  hostname: string;
  serial: string;
  displayVersion: string;
  build: string;
  installDate: string;
  signals: { label: string; value: string; flagged: boolean }[];
  startup: { status: string; scope: string; name: string }[];
  apps: { name: string; version: string; source: string }[];
}

const SCENARIOS: ScenarioOutput[] = [
  {
    id: 'cloud',
    tabLabel: 'Cloud (25H2)',
    accentClass: 'text-sky-300',
    verdictTitle: 'MAQUINA CLOUD (Windows 11 25H2)',
    verdictCode: 'CLOUD',
    verdictSummary: 'A versao atual da imagem e 25H2, correspondente ao perfil de funcionarios Cloud.',
    hostname: 'NB-CLOUD-0412',
    serial: 'BRJ4180K9X',
    displayVersion: '25H2',
    build: '26200.4351',
    installDate: '14/05/2026 10:22:18',
    signals: [
      { label: 'Source OS era 25H2', value: 'NAO', flagged: false },
      { label: 'eKB 26H2 pos-instalacao', value: 'NAO', flagged: false },
      { label: 'Windows Update -> 26H2', value: 'NAO', flagged: false },
      { label: 'Politica fixada em 25H2', value: 'SIM - TargetReleaseVersionInfo = 25H2', flagged: true },
      { label: 'Pasta C:\\Windows.old', value: 'NAO', flagged: false },
    ],
    startup: [
      { status: 'ATIVO', scope: 'HKLM Run', name: 'OneDriveSetup' },
      { status: 'ATIVO', scope: 'HKCU Run', name: 'Windows365Client' },
      { status: 'DESATIVADO', scope: 'HKCU Run', name: 'MicrosoftEdgeAutoLaunch' },
    ],
    apps: [
      { name: 'Windows 365', version: '2.0.145', source: 'AppX' },
      { name: 'Google Chrome', version: '132.0.6834', source: 'Win32-x64' },
      { name: 'Microsoft 365 Apps', version: '16.0.18227', source: 'Win32-x64' },
    ],
  },
  {
    id: 'upgraded',
    tabLabel: 'Cloud atualizada (25H2 -> 26H2)',
    accentClass: 'text-amber-300',
    verdictTitle: 'MAQUINA CLOUD (ERA 25H2 -> ATUALIZADA PARA 26H2)',
    verdictCode: 'CLOUD_ATUALIZADA',
    verdictSummary:
      'Foram encontrados indicios concretos de que esta maquina nasceu em 25H2 (Cloud) e foi atualizada para 26H2 pelo Windows Update.',
    hostname: 'NB-CLOUD-0388',
    serial: 'BRJ3901M2P',
    displayVersion: '26H2',
    build: '26300.1120',
    installDate: '08/03/2026 14:05:40',
    signals: [
      { label: 'Source OS era 25H2', value: 'SIM - Source OS indica 25H2 (08/03/2026)', flagged: true },
      { label: 'eKB 26H2 pos-instalacao', value: 'SIM - Enablement 26H2 instalado em 19/11/2026', flagged: true },
      { label: 'Windows Update -> 26H2', value: 'SIM - 19/11/2026 (Sucesso)', flagged: true },
      { label: 'Politica fixada em 25H2', value: 'NAO', flagged: false },
      { label: 'Pasta C:\\Windows.old', value: 'SIM - Pasta C:\\Windows.old presente', flagged: true },
    ],
    startup: [
      { status: 'ATIVO', scope: 'HKLM Run', name: 'OneDriveSetup' },
      { status: 'ATIVO', scope: 'HKCU Run', name: 'Windows365Client' },
      { status: 'ATIVO', scope: 'HKLM Run', name: 'SecurityHealth' },
    ],
    apps: [
      { name: 'Windows 365', version: '2.0.145', source: 'AppX' },
      { name: 'Google Chrome', version: '132.0.6834', source: 'Win32-x64' },
      { name: 'Microsoft 365 Apps', version: '16.0.18227', source: 'Win32-x64' },
    ],
  },
  {
    id: 'normal',
    tabLabel: 'Normal (26H2 nativa)',
    accentClass: 'text-emerald-300',
    verdictTitle: 'MAQUINA NORMAL (Windows 11 26H2 NATIVA)',
    verdictCode: 'NORMAL',
    verdictSummary:
      'A maquina esta em 26H2 sem evidencias de atualizacao vinda de 25H2. Corresponde ao perfil de funcionarios Normal.',
    hostname: 'NB-NORM-0891',
    serial: 'BRJ8824T5Q',
    displayVersion: '26H2',
    build: '26300.1120',
    installDate: '12/12/2026 08:41:09',
    signals: [
      { label: 'Source OS era 25H2', value: 'NAO', flagged: false },
      { label: 'eKB 26H2 pos-instalacao', value: 'NAO (pre-integrado na data da imagem ISO)', flagged: false },
      { label: 'Windows Update -> 26H2', value: 'NAO', flagged: false },
      { label: 'Politica fixada em 25H2', value: 'NAO', flagged: false },
      { label: 'Pasta C:\\Windows.old', value: 'NAO', flagged: false },
    ],
    startup: [
      { status: 'ATIVO', scope: 'HKLM Run', name: 'OneDriveSetup' },
      { status: 'ATIVO', scope: 'HKLM Run', name: 'SecurityHealth' },
    ],
    apps: [
      { name: 'Google Chrome', version: '132.0.6834', source: 'Win32-x64' },
      { name: 'Microsoft 365 Apps', version: '16.0.18227', source: 'Win32-x64' },
      { name: '7-Zip', version: '24.09', source: 'Win32-x64' },
    ],
  },
];

export default function TerminalPreview() {
  const [activeId, setActiveId] = useState<ScenarioId>('upgraded');
  const scenario = SCENARIOS.find((item) => item.id === activeId) ?? SCENARIOS[1];

  return (
    <div className="bg-white border border-slate-200 rounded-xl overflow-hidden">
      <div className="flex flex-wrap items-center justify-between gap-4 px-5 py-3.5 border-b border-slate-200 bg-slate-50">
        <div className="text-sm font-medium text-slate-700">
          Exemplo de saída no console
        </div>
        <div
          role="tablist"
          aria-label="Cenários de saída do script"
          className="flex flex-wrap items-center gap-1 p-1 bg-slate-200/70 rounded-lg"
        >
          {SCENARIOS.map((item) => {
            const active = item.id === activeId;
            return (
              <button
                key={item.id}
                role="tab"
                type="button"
                aria-selected={active}
                onClick={() => setActiveId(item.id)}
                className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                  active
                    ? 'bg-white text-slate-900 shadow-xs'
                    : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                {item.tabLabel}
              </button>
            );
          })}
        </div>
      </div>

      <div className="bg-slate-950 text-slate-200 p-5 md:p-6 font-mono text-xs leading-relaxed overflow-x-auto tabular-nums">
        <pre className="m-0 whitespace-pre">
          <span className="text-cyan-400">
            {'========================================================================\n'}
            {'   BATHOPEDAR - RESULTADO DA VERIFICACAO (REFRESH TOTVS)\n'}
            {'========================================================================\n\n'}
          </span>
          <span className={scenario.accentClass}>
            {'+----------------------------------------------------------------------+\n'}
            {`|  VEREDITO : ${scenario.verdictTitle}\n`}
            {`|  CODIGO   : ${scenario.verdictCode}\n`}
            {'+----------------------------------------------------------------------+\n'}
            {`  ${scenario.verdictSummary}\n\n`}
          </span>
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          <span className="text-white">{'  1. IDENTIFICACAO DA MAQUINA E SISTEMA\n'}</span>
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          {`  Hostname                  : `}
          <span className="text-white">{scenario.hostname}</span>
          {'\n'}
          {`  Numero de serie (BIOS)    : `}
          <span className="text-white">{scenario.serial}</span>
          {'\n'}
          {`  Sistema operacional       : Windows 11 Pro\n`}
          {`  Versao (DisplayVersion)   : `}
          <span className={scenario.accentClass}>{scenario.displayVersion}</span>
          {'\n'}
          {`  Build completa            : ${scenario.build}\n`}
          {`  Data de instalacao SO     : ${scenario.installDate}\n\n`}
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          <span className="text-white">
            {'  2. ANALISE DE ORIGEM (25H2 ATUALIZADA PARA 26H2?)\n'}
          </span>
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          {scenario.signals.map((sig) => (
            <span key={sig.label}>
              {`  ${sig.label.padEnd(26)}: `}
              <span className={sig.flagged ? 'text-amber-300' : 'text-slate-400'}>
                {sig.value}
              </span>
              {'\n'}
            </span>
          ))}
          {'\n'}
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          <span className="text-white">
            {`  4. APLICATIVOS DE INICIALIZACAO (${scenario.startup.length} itens)\n`}
          </span>
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          {scenario.startup.map((st) => (
            <span key={`${st.scope}-${st.name}`}>
              {'  ['}
              <span
                className={st.status === 'ATIVO' ? 'text-emerald-400' : 'text-amber-300'}
              >
                {st.status.padEnd(10)}
              </span>
              {`] ${st.scope.padEnd(13)} | `}
              <span className="text-white">{st.name}</span>
              {'\n'}
            </span>
          ))}
          {'\n'}
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          <span className="text-white">
            {`  5. PROGRAMAS INSTALADOS (${scenario.apps.length} exibidos no exemplo)\n`}
          </span>
          <span className="text-slate-500">
            {'========================================================================\n'}
          </span>
          {scenario.apps.map((app) => (
            <span key={app.name} className="text-slate-300">
              {`  - ${app.name}  |  v${app.version}  |  ${app.source}\n`}
            </span>
          ))}
        </pre>
      </div>
    </div>
  );
}
