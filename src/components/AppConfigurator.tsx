import { useMemo, useState } from 'react';
import { Check, Copy, Download } from 'lucide-react';
import {
  buildConfigBlock,
  generateCustomBatContent,
  parseMultilineList,
  triggerBatDownload,
} from '../utils/batBuilder';

interface AppConfiguratorProps {
  cloudAppsText: string;
  normalAppsText: string;
  cloudStartupText: string;
  normalStartupText: string;
  onChangeCloudApps: (value: string) => void;
  onChangeNormalApps: (value: string) => void;
  onChangeCloudStartup: (value: string) => void;
  onChangeNormalStartup: (value: string) => void;
}

export default function AppConfigurator({
  cloudAppsText,
  normalAppsText,
  cloudStartupText,
  normalStartupText,
  onChangeCloudApps,
  onChangeNormalApps,
  onChangeCloudStartup,
  onChangeNormalStartup,
}: AppConfiguratorProps) {
  const [copied, setCopied] = useState(false);
  const [downloading, setDownloading] = useState(false);
  const [errorMsg, setErrorMsg] = useState('');

  const config = useMemo(
    () => ({
      cloudApps: parseMultilineList(cloudAppsText),
      normalApps: parseMultilineList(normalAppsText),
      cloudStartup: parseMultilineList(cloudStartupText),
      normalStartup: parseMultilineList(normalStartupText),
    }),
    [cloudAppsText, normalAppsText, cloudStartupText, normalStartupText]
  );

  const previewBlock = useMemo(() => buildConfigBlock(config), [config]);

  const handleCopyBlock = async () => {
    try {
      await navigator.clipboard.writeText(previewBlock);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      setErrorMsg('Não foi possível copiar automaticamente. Selecione o código manualmente.');
    }
  };

  const handleDownloadCustom = async () => {
    setErrorMsg('');
    setDownloading(true);
    try {
      const content = await generateCustomBatContent(config);
      triggerBatDownload(content, 'verificar-maquina.bat');
    } catch (err) {
      setErrorMsg(
        err instanceof Error ? err.message : 'Erro ao gerar o arquivo .bat personalizado.'
      );
    } finally {
      setDownloading(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="max-w-2xl">
        <h2 className="text-2xl font-bold tracking-tight text-slate-900">
          Configurar apps exclusivos no .bat
        </h2>
        <p className="mt-1.5 text-sm text-slate-600 leading-relaxed">
          Quando souber quais programas e itens de inicialização diferenciam Cloud e Normal, preencha um nome (ou parte do nome) por linha. Você pode baixar o <span className="font-mono text-slate-800">.bat</span> pronto ou copiar o bloco para colar em <span className="font-mono text-slate-800">public/verificar.bat</span> no GitHub (o Vercel atualiza o link automático).
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-2">
          <label htmlFor="cfg-cloud-apps" className="block text-sm font-semibold text-slate-900">
            Programas exclusivos Cloud
          </label>
          <p className="text-xs text-slate-500">Um por linha. Ex.: Windows 365</p>
          <textarea
            id="cfg-cloud-apps"
            rows={4}
            value={cloudAppsText}
            onChange={(e) => onChangeCloudApps(e.target.value)}
            placeholder={'Windows 365\nCitrix Workspace'}
            className="w-full rounded-lg border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-mono text-slate-800 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-sky-600/20 focus:border-sky-600 resize-y"
          />
        </div>

        <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-2">
          <label htmlFor="cfg-normal-apps" className="block text-sm font-semibold text-slate-900">
            Programas exclusivos Normal
          </label>
          <p className="text-xs text-slate-500">Um por linha.</p>
          <textarea
            id="cfg-normal-apps"
            rows={4}
            value={normalAppsText}
            onChange={(e) => onChangeNormalApps(e.target.value)}
            placeholder="Nome do programa exclusivo Normal"
            className="w-full rounded-lg border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-mono text-slate-800 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-emerald-600/20 focus:border-emerald-600 resize-y"
          />
        </div>

        <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-2">
          <label htmlFor="cfg-cloud-startup" className="block text-sm font-semibold text-slate-900">
            Inicialização (Startup) exclusiva Cloud
          </label>
          <p className="text-xs text-slate-500">Um por linha.</p>
          <textarea
            id="cfg-cloud-startup"
            rows={3}
            value={cloudStartupText}
            onChange={(e) => onChangeCloudStartup(e.target.value)}
            placeholder="Windows365Client"
            className="w-full rounded-lg border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-mono text-slate-800 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-sky-600/20 focus:border-sky-600 resize-y"
          />
        </div>

        <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-2">
          <label htmlFor="cfg-normal-startup" className="block text-sm font-semibold text-slate-900">
            Inicialização (Startup) exclusiva Normal
          </label>
          <p className="text-xs text-slate-500">Um por linha.</p>
          <textarea
            id="cfg-normal-startup"
            rows={3}
            value={normalStartupText}
            onChange={(e) => onChangeNormalStartup(e.target.value)}
            placeholder="Nome do item de startup Normal"
            className="w-full rounded-lg border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-mono text-slate-800 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-emerald-600/20 focus:border-emerald-600 resize-y"
          />
        </div>
      </div>

      <div className="bg-slate-950 border border-slate-800 rounded-xl overflow-hidden">
        <div className="flex flex-wrap items-center justify-between gap-3 px-4 py-3 border-b border-slate-800 bg-slate-900/70">
          <span className="text-xs font-mono text-slate-300">
            Trecho para public/verificar.bat
          </span>
          <div className="flex items-center gap-2 shrink-0">
            <button
              type="button"
              onClick={handleCopyBlock}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-slate-200 bg-slate-800 border border-slate-700 rounded-lg hover:bg-slate-700 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              {copied ? <Check className="w-3.5 h-3.5 text-emerald-400" /> : <Copy className="w-3.5 h-3.5" />}
              {copied ? 'Copiado' : 'Copiar bloco'}
            </button>
            <button
              type="button"
              disabled={downloading}
              onClick={handleDownloadCustom}
              className="inline-flex items-center gap-1.5 px-3.5 py-1.5 text-xs font-medium text-white bg-sky-600 rounded-lg hover:bg-sky-500 disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              <Download className="w-3.5 h-3.5" />
              {downloading ? 'Gerando...' : 'Baixar .bat personalizada'}
            </button>
          </div>
        </div>
        <pre className="m-0 p-4 text-xs font-mono text-slate-200 overflow-x-auto leading-relaxed">
          {previewBlock}
        </pre>
      </div>

      {errorMsg && (
        <p className="text-sm text-red-700 bg-red-50 border border-red-200 rounded-lg px-4 py-2.5">
          {errorMsg}
        </p>
      )}
    </div>
  );
}
