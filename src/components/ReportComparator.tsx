import { ChangeEvent, useMemo, useState } from 'react';
import { ArrowRight, Upload, X } from 'lucide-react';
import {
  compareReports,
  parseBatReport,
  SAMPLE_CLOUD_REPORT,
  SAMPLE_NORMAL_REPORT,
} from '../utils/reportParser';

interface ReportComparatorProps {
  onSendToConfigurator: (payload: {
    cloudApps: string[];
    normalApps: string[];
    cloudStartup: string[];
    normalStartup: string[];
  }) => void;
}

export default function ReportComparator({ onSendToConfigurator }: ReportComparatorProps) {
  const [cloudText, setCloudText] = useState('');
  const [normalText, setNormalText] = useState('');

  const handleFileUpload = (
    event: ChangeEvent<HTMLInputElement>,
    setter: (value: string) => void
  ) => {
    const file = event.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      setter(typeof reader.result === 'string' ? reader.result : '');
    };
    reader.readAsText(file, 'utf-8');
    event.target.value = '';
  };

  const cloudParsed = useMemo(() => (cloudText.trim() ? parseBatReport(cloudText) : null), [cloudText]);
  const normalParsed = useMemo(() => (normalText.trim() ? parseBatReport(normalText) : null), [normalText]);

  const diff = useMemo(() => {
    if (!cloudParsed || !normalParsed) return null;
    return compareReports(cloudParsed, normalParsed);
  }, [cloudParsed, normalParsed]);

  const loadSample = () => {
    setCloudText(SAMPLE_CLOUD_REPORT);
    setNormalText(SAMPLE_NORMAL_REPORT);
  };

  const clearAll = () => {
    setCloudText('');
    setNormalText('');
  };

  const handleApplyToConfigurator = () => {
    if (!diff) return;
    onSendToConfigurator({
      cloudApps: diff.onlyCloudApps.map((a) => a.name),
      normalApps: diff.onlyNormalApps.map((a) => a.name),
      cloudStartup: diff.onlyCloudStartup.map((s) => s.name),
      normalStartup: diff.onlyNormalStartup.map((s) => s.name),
    });
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div className="max-w-2xl">
          <h2 className="text-2xl font-bold tracking-tight text-slate-900">
            Comparar logs de uma máquina Cloud e uma Normal
          </h2>
          <p className="mt-1.5 text-sm text-slate-600 leading-relaxed">
            Salve o relatório <span className="font-mono text-slate-800">.txt</span> em uma máquina Cloud conhecida e em uma Normal conhecida. Envie os dois arquivos abaixo para descobrir exatamente quais programas e itens de inicialização diferem entre elas.
          </p>
        </div>
        <div className="flex items-center gap-2 shrink-0">
          <button
            type="button"
            onClick={loadSample}
            className="px-3.5 py-2 text-xs font-medium text-slate-700 bg-white border border-slate-300 rounded-lg hover:bg-slate-50 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Carregar exemplo
          </button>
          {(cloudText || normalText) && (
            <button
              type="button"
              onClick={clearAll}
              className="inline-flex items-center gap-1.5 px-3 py-2 text-xs font-medium text-slate-600 hover:text-slate-900 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              <X className="w-3.5 h-3.5" />
              Limpar
            </button>
          )}
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-3">
          <div className="flex items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-slate-900">Relatório Máquina Cloud (25H2)</h3>
              <p className="text-xs text-slate-500 mt-0.5">
                {cloudParsed
                  ? `${cloudParsed.hostname} · ${cloudParsed.apps.length} programas · ${cloudParsed.startup.length} startup`
                  : 'Nenhum arquivo carregado'}
              </p>
            </div>
            <label className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-sky-700 bg-sky-50 border border-sky-200 rounded-lg hover:bg-sky-100 transition-colors cursor-pointer whitespace-nowrap shrink-0">
              <Upload className="w-3.5 h-3.5" />
              Enviar .txt
              <input
                type="file"
                accept=".txt,text/plain"
                className="sr-only"
                onChange={(e) => handleFileUpload(e, setCloudText)}
              />
            </label>
          </div>
          <textarea
            value={cloudText}
            onChange={(e) => setCloudText(e.target.value)}
            placeholder="Ou cole aqui o texto do relatório gerado na máquina Cloud..."
            rows={7}
            className="w-full rounded-lg border border-slate-200 bg-slate-50 px-3 py-2.5 text-xs font-mono text-slate-800 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-sky-600/20 focus:border-sky-600 resize-y"
          />
        </div>

        <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-3">
          <div className="flex items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-semibold text-slate-900">Relatório Máquina Normal (26H2)</h3>
              <p className="text-xs text-slate-500 mt-0.5">
                {normalParsed
                  ? `${normalParsed.hostname} · ${normalParsed.apps.length} programas · ${normalParsed.startup.length} startup`
                  : 'Nenhum arquivo carregado'}
              </p>
            </div>
            <label className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-emerald-700 bg-emerald-50 border border-emerald-200 rounded-lg hover:bg-emerald-100 transition-colors cursor-pointer whitespace-nowrap shrink-0">
              <Upload className="w-3.5 h-3.5" />
              Enviar .txt
              <input
                type="file"
                accept=".txt,text/plain"
                className="sr-only"
                onChange={(e) => handleFileUpload(e, setNormalText)}
              />
            </label>
          </div>
          <textarea
            value={normalText}
            onChange={(e) => setNormalText(e.target.value)}
            placeholder="Ou cole aqui o texto do relatório gerado na máquina Normal..."
            rows={7}
            className="w-full rounded-lg border border-slate-200 bg-slate-50 px-3 py-2.5 text-xs font-mono text-slate-800 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-emerald-600/20 focus:border-emerald-600 resize-y"
          />
        </div>
      </div>

      {diff ? (
        <div className="bg-white border border-slate-200 rounded-xl p-5 md:p-6 space-y-6">
          <div className="flex flex-wrap items-center justify-between gap-4 pb-4 border-b border-slate-100">
            <div className="flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-slate-600 tabular-nums">
              <span>
                Exclusivos Cloud:{' '}
                <strong className="text-sky-700">
                  {diff.onlyCloudApps.length} apps · {diff.onlyCloudStartup.length} startup
                </strong>
              </span>
              <span aria-hidden="true" className="text-slate-300">
                /
              </span>
              <span>
                Exclusivos Normal:{' '}
                <strong className="text-emerald-700">
                  {diff.onlyNormalApps.length} apps · {diff.onlyNormalStartup.length} startup
                </strong>
              </span>
              <span aria-hidden="true" className="text-slate-300">
                /
              </span>
              <span>
                Em comum: <strong className="text-slate-800">{diff.sharedApps.length} apps</strong>
              </span>
            </div>
            <button
              type="button"
              onClick={handleApplyToConfigurator}
              className="inline-flex items-center gap-2 px-4 py-2 text-xs font-medium text-white bg-slate-900 rounded-lg hover:bg-slate-800 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              Enviar exclusivos para configurar .bat
              <ArrowRight className="w-3.5 h-3.5" />
            </button>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            <div>
              <h4 className="text-sm font-semibold text-sky-800 pb-2 border-b border-slate-100">
                Somente na Cloud ({diff.onlyCloudApps.length} programas · {diff.onlyCloudStartup.length} startup)
              </h4>
              <div className="mt-3 space-y-4">
                <div>
                  <p className="text-xs font-medium text-slate-500 mb-2">Programas instalados</p>
                  {diff.onlyCloudApps.length === 0 ? (
                    <p className="text-xs text-slate-400">Nenhuma diferença encontrada.</p>
                  ) : (
                    <ul className="divide-y divide-slate-100 text-sm">
                      {diff.onlyCloudApps.map((app) => (
                        <li
                          key={`${app.name}-${app.version}`}
                          className="py-1.5 flex items-baseline justify-between gap-3"
                        >
                          <span className="text-slate-900 font-medium">{app.name}</span>
                          <span className="text-xs font-mono text-slate-500 tabular-nums shrink-0">
                            v{app.version}
                          </span>
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
                <div>
                  <p className="text-xs font-medium text-slate-500 mb-2">Inicialização (Startup)</p>
                  {diff.onlyCloudStartup.length === 0 ? (
                    <p className="text-xs text-slate-400">Nenhuma diferença encontrada.</p>
                  ) : (
                    <ul className="divide-y divide-slate-100 text-sm">
                      {diff.onlyCloudStartup.map((item) => (
                        <li
                          key={`${item.scope}-${item.name}`}
                          className="py-1.5 flex items-baseline justify-between gap-3"
                        >
                          <span className="text-slate-900 font-medium">{item.name}</span>
                          <span className="text-xs font-mono text-slate-500 shrink-0">
                            {item.status} · {item.scope}
                          </span>
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
              </div>
            </div>

            <div>
              <h4 className="text-sm font-semibold text-emerald-800 pb-2 border-b border-slate-100">
                Somente na Normal ({diff.onlyNormalApps.length} programas · {diff.onlyNormalStartup.length} startup)
              </h4>
              <div className="mt-3 space-y-4">
                <div>
                  <p className="text-xs font-medium text-slate-500 mb-2">Programas instalados</p>
                  {diff.onlyNormalApps.length === 0 ? (
                    <p className="text-xs text-slate-400">Nenhuma diferença encontrada.</p>
                  ) : (
                    <ul className="divide-y divide-slate-100 text-sm">
                      {diff.onlyNormalApps.map((app) => (
                        <li
                          key={`${app.name}-${app.version}`}
                          className="py-1.5 flex items-baseline justify-between gap-3"
                        >
                          <span className="text-slate-900 font-medium">{app.name}</span>
                          <span className="text-xs font-mono text-slate-500 tabular-nums shrink-0">
                            v{app.version}
                          </span>
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
                <div>
                  <p className="text-xs font-medium text-slate-500 mb-2">Inicialização (Startup)</p>
                  {diff.onlyNormalStartup.length === 0 ? (
                    <p className="text-xs text-slate-400">Nenhuma diferença encontrada.</p>
                  ) : (
                    <ul className="divide-y divide-slate-100 text-sm">
                      {diff.onlyNormalStartup.map((item) => (
                        <li
                          key={`${item.scope}-${item.name}`}
                          className="py-1.5 flex items-baseline justify-between gap-3"
                        >
                          <span className="text-slate-900 font-medium">{item.name}</span>
                          <span className="text-xs font-mono text-slate-500 shrink-0">
                            {item.status} · {item.scope}
                          </span>
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
              </div>
            </div>
          </div>
        </div>
      ) : (
        <div className="bg-slate-100/70 border border-dashed border-slate-300 rounded-xl px-5 py-6 text-center text-sm text-slate-600">
          Os dados são processados 100% no seu navegador — nada é enviado para servidores externos. Envie dois arquivos <span className="font-mono text-slate-800">.txt</span> ou clique em <strong>Carregar exemplo</strong> para testar.
        </div>
      )}
    </div>
  );
}
