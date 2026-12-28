import { useMemo, useState } from 'react';
import { Check, Copy, Download } from 'lucide-react';
import ErrorBoundary from './components/ErrorBoundary';
import AnalystBoard from './components/AnalystBoard';

interface ScriptItem {
  id: 'verificar' | 'extrair' | 'configurar';
  title: string;
  fileName: string;
  href: string;
  shortPath: string;
  description: string;
  buttonClass: string;
}

const SCRIPTS: ScriptItem[] = [
  {
    id: 'verificar',
    title: 'Verificar máquina (Cloud vs Normal)',
    fileName: 'verificar-maquina.bat',
    href: '/verificar.bat',
    shortPath: '/bat',
    description:
      'Mostra o resultado direto na tela (sem precisar rolar o log): versão 25H2/26H2, update via Windows Update e marcadores Cloud (Yubico, VirtualBox e VBoxTray).',
    buttonClass: 'bg-sky-700 hover:bg-sky-800 text-white',
  },
  {
    id: 'extrair',
    title: 'Extrair todos os programas',
    fileName: 'extrair-apps.bat',
    href: '/extrair-apps.bat',
    shortPath: '/extrair',
    description:
      'Coleta programas Win32, apps Microsoft Store (AppX), inicialização e serviços de terceiros e salva automaticamente um .txt no Desktop.',
    buttonClass: 'bg-slate-900 hover:bg-slate-800 text-white',
  },
  {
    id: 'configurar',
    title: 'Verificador completo (Planilha + Dashboard)',
    fileName: 'configurar-maquina.bat',
    href: '/configurar-maquina.bat',
    shortPath: '/config',
    description:
      'Painel visual sem rolar o log. Lê a planilha via Ctrl+C, compara Cloud/Normal e serial da BIOS; em divergência, exibe tudo e pede confirmação (CONFIRMAR). No final, abre um checklist humano flutuante que vai abrindo 1 por 1 Apps, Configurações, Update, Inicialização e Drivers para o Field validar.',
    buttonClass: 'bg-emerald-700 hover:bg-emerald-800 text-white',
  },
];

export default function App() {
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const origin = useMemo(() => {
    if (typeof window !== 'undefined' && window.location?.origin) {
      return window.location.origin;
    }
    return 'https://seu-site.vercel.app';
  }, []);

  const handleCopy = async (text: string, key: string) => {
    try {
      await navigator.clipboard.writeText(text);
      setCopiedKey(key);
      setTimeout(() => {
        setCopiedKey((current) => (current === key ? null : current));
      }, 2000);
    } catch {
      // Silencioso caso o navegador bloqueie clipboard
    }
  };

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900 flex flex-col items-center justify-center px-4 py-10">
      <div className="w-full max-w-6xl space-y-6">
        <header className="text-center space-y-2">
          <h1 className="text-3xl font-bold tracking-tight text-slate-900">
            BATFASTDB4
          </h1>
          <p className="text-sm sm:text-base text-slate-600 max-w-2xl mx-auto">
            Baixe ou execute diretamente via <span className="font-mono text-slate-800">Win + R</span> os scripts de conferência e configuração automatizada para máquinas Windows Cloud (25H2) e Normal (26H2).
          </p>
        </header>

        <main className="grid grid-cols-1 lg:grid-cols-3 gap-4 items-stretch">
          {SCRIPTS.map((script) => {
            const shortUrl = `${origin}${script.shortPath}`;
            const command = `cmd /c curl -fsSL ${shortUrl} -o "%TEMP%\\${script.fileName}" && "%TEMP%\\${script.fileName}"`;
            const urlCopied = copiedKey === `${script.id}-url`;
            const cmdCopied = copiedKey === `${script.id}-cmd`;

            return (
              <section
                key={script.id}
                className="bg-white border border-slate-200 rounded-xl p-6 flex flex-col justify-between gap-5"
              >
                <div className="space-y-2.5">
                  <div className="text-xs font-mono text-slate-500">
                    {script.fileName} · {script.shortPath}
                  </div>
                  <h2 className="text-lg font-bold text-slate-900">
                    {script.title}
                  </h2>
                  <p className="text-sm text-slate-600 leading-relaxed">
                    {script.description}
                  </p>
                </div>

                <div className="space-y-3">
                  <a
                    href={script.href}
                    download={script.fileName}
                    className={`w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-semibold rounded-lg transition-colors whitespace-nowrap ${script.buttonClass}`}
                  >
                    <Download className="w-4 h-4" />
                    Baixar {script.fileName}
                  </a>

                  <div className="flex items-center justify-between gap-2 px-3 py-2 bg-slate-50 border border-slate-200 rounded-lg">
                    <span className="text-xs font-mono text-slate-700 truncate">
                      {shortUrl}
                    </span>
                    <button
                      type="button"
                      onClick={() => handleCopy(shortUrl, `${script.id}-url`)}
                      className="inline-flex items-center gap-1.5 text-xs font-medium text-slate-700 hover:text-slate-900 whitespace-nowrap shrink-0 cursor-pointer"
                    >
                      {urlCopied ? (
                        <Check className="w-3.5 h-3.5 text-emerald-600" />
                      ) : (
                        <Copy className="w-3.5 h-3.5" />
                      )}
                      {urlCopied ? 'Copiado' : 'Copiar link'}
                    </button>
                  </div>

                  <div className="space-y-1.5">
                    <div className="flex items-center justify-between">
                      <span className="text-xs text-slate-500">
                        Ou cole no Executar (Win + R):
                      </span>
                      <button
                        type="button"
                        onClick={() => handleCopy(command, `${script.id}-cmd`)}
                        className="inline-flex items-center gap-1 text-xs font-medium text-sky-700 hover:text-sky-800 whitespace-nowrap shrink-0 cursor-pointer"
                      >
                        {cmdCopied ? (
                          <Check className="w-3 h-3 text-emerald-600" />
                        ) : (
                          <Copy className="w-3 h-3" />
                        )}
                        {cmdCopied ? 'Comando copiado' : 'Copiar comando'}
                      </button>
                    </div>
                    <div className="bg-slate-950 text-slate-100 rounded-lg px-3 py-2.5 font-mono text-[11px] leading-relaxed break-all select-all">
                      {command}
                    </div>
                  </div>
                </div>
              </section>
            );
          })}
        </main>

        <ErrorBoundary>
          <AnalystBoard />
        </ErrorBoundary>

        <footer className="text-center text-xs text-slate-500 leading-relaxed pt-2">
          Arquivos somente leitura (não alteram configurações do Windows). Se aparecer alerta do SmartScreen ao baixar, clique em <strong>Mais informações → Executar assim mesmo</strong>.
        </footer>
      </div>
    </div>
  );
}
