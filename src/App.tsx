import { useMemo, useState } from 'react';
import { Check, Copy, Download, ExternalLink, Terminal } from 'lucide-react';
import TerminalPreview from './components/TerminalPreview';
import ReportComparator from './components/ReportComparator';
import AppConfigurator from './components/AppConfigurator';

const CHECKS = [
  {
    index: '01.',
    title: 'Source OS no Registro',
    description:
      'Lê as subchaves HKLM\\SYSTEM\\Setup\\Source OS* criadas em upgrades de versão para confirmar se o sistema anterior era 25H2.',
  },
  {
    index: '02.',
    title: 'Pacotes CBS (Enablement Package)',
    description:
      'Verifica o estado e a data exata de instalação do eKB 26H2 comparando com a data base do SO para evitar falso positivo em ISOs limpas.',
  },
  {
    index: '03.',
    title: 'Histórico do Windows Update',
    description:
      'Consulta via COM (Microsoft.Update.Session, sem exigir Admin) se houve instalação concluída de atualização de recurso para 26H2.',
  },
  {
    index: '04.',
    title: 'Política TargetReleaseVersion',
    description:
      'Lê a política do Intune/GPO em WindowsUpdate para sinalizar máquinas fixadas em 25H2 mesmo após atualização.',
  },
  {
    index: '05.',
    title: 'Artefatos de upgrade no disco',
    description:
      'Checa a presença e as datas de C:\\Windows.old, $WINDOWS.~BT, $Windows.~WS e Panther\\setupact.log.',
  },
];

export default function App() {
  const [copiedCmd, setCopiedCmd] = useState(false);
  const [copiedUrl, setCopiedUrl] = useState(false);
  const [copiedExtractCmd, setCopiedExtractCmd] = useState(false);
  const [copiedExtractUrl, setCopiedExtractUrl] = useState(false);

  const [cloudAppsText, setCloudAppsText] = useState('');
  const [normalAppsText, setNormalAppsText] = useState('');
  const [cloudStartupText, setCloudStartupText] = useState('');
  const [normalStartupText, setNormalStartupText] = useState('');

  const origin = useMemo(() => {
    if (typeof window !== 'undefined' && window.location?.origin) {
      return window.location.origin;
    }
    return 'https://seu-site.vercel.app';
  }, []);

  const shortDownloadUrl = `${origin}/bat`;
  const quickRunCommand = `cmd /c curl -fsSL ${shortDownloadUrl} -o "%TEMP%\\verificar.bat" && "%TEMP%\\verificar.bat"`;
  const shortExtractUrl = `${origin}/extrair`;
  const quickExtractCommand = `cmd /c curl -fsSL ${shortExtractUrl} -o "%TEMP%\\extrair-apps.bat" && "%TEMP%\\extrair-apps.bat"`;

  const copyText = async (text: string, setFlag: (value: boolean) => void) => {
    try {
      await navigator.clipboard.writeText(text);
      setFlag(true);
      setTimeout(() => setFlag(false), 2000);
    } catch {
      // Fallback silencioso caso o navegador bloqueie clipboard em contexto restrito
    }
  };

  const handleSendToConfigurator = (payload: {
    cloudApps: string[];
    normalApps: string[];
    cloudStartup: string[];
    normalStartup: string[];
  }) => {
    setCloudAppsText(payload.cloudApps.join('\n'));
    setNormalAppsText(payload.normalApps.join('\n'));
    setCloudStartupText(payload.cloudStartup.join('\n'));
    setNormalStartupText(payload.normalStartup.join('\n'));
    const target = document.getElementById('configurar');
    if (target) {
      target.scrollIntoView({ behavior: 'smooth' });
    }
  };

  return (
    <div className="min-h-screen bg-slate-50 text-slate-900">
      <header className="sticky top-0 z-20 bg-white/95 backdrop-blur-xs border-b border-slate-200">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 h-16 flex items-center justify-between gap-8">
          <a
            href="#inicio"
            className="text-lg font-bold tracking-tight text-slate-900 whitespace-nowrap shrink-0"
          >
            BatHopedar
          </a>

          <nav className="hidden md:flex items-center gap-6 text-sm font-medium text-slate-600">
            <a
              href="#inicio"
              className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0"
            >
              Download
            </a>
            <a
              href="#como-funciona"
              className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0"
            >
              Como usar
            </a>
            <a
              href="#comparar"
              className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0"
            >
              Comparar logs
            </a>
            <a
              href="#configurar"
              className="hover:text-slate-900 transition-colors whitespace-nowrap shrink-0"
            >
              Configurar apps
            </a>
          </nav>

          <a
            href="/verificar.bat"
            download="verificar-maquina.bat"
            className="inline-flex items-center gap-2 px-4 py-2 text-xs font-semibold text-white bg-sky-700 rounded-lg hover:bg-sky-800 transition-colors whitespace-nowrap shrink-0"
          >
            <Download className="w-3.5 h-3.5" />
            Baixar .bat
          </a>
        </div>
      </header>

      <main className="max-w-6xl mx-auto px-4 sm:px-6 py-10 md:py-14 space-y-16">
        <section id="inicio" className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-stretch">
          <div className="lg:col-span-7 flex flex-col justify-center space-y-6">
            <div className="text-xs font-medium text-slate-500">
              Refresh TOTVS · Windows 11 Pro · Cloud 25H2 vs Normal 26H2
            </div>

            <h1 className="text-3xl sm:text-4xl lg:text-5xl font-bold tracking-tight text-slate-900 leading-[1.1] [text-wrap:balance]">
              Confira antes de entregar se a máquina é Cloud ou Normal
            </h1>

            <p className="text-base text-slate-600 leading-relaxed max-w-xl">
              Baixe e execute o script <span className="font-mono text-slate-800">.bat</span> diretamente no computador. Ele identifica a versão do Windows, detecta se uma máquina 25H2 (Cloud) foi atualizada para 26H2 pelo Windows Update e lista todos os programas e itens de inicialização.
            </p>

            <div className="flex flex-wrap items-center gap-3 pt-1">
              <a
                href="/verificar.bat"
                download="verificar-maquina.bat"
                className="inline-flex items-center gap-2 px-5 py-3 text-sm font-semibold text-white bg-sky-700 rounded-lg hover:bg-sky-800 transition-colors whitespace-nowrap shrink-0"
              >
                <Download className="w-4 h-4" />
                Baixar verificar-maquina.bat
              </a>
              <button
                type="button"
                onClick={() => copyText(shortDownloadUrl, setCopiedUrl)}
                className="inline-flex items-center gap-2 px-4 py-3 text-sm font-medium text-slate-700 bg-white border border-slate-300 rounded-lg hover:bg-slate-50 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                {copiedUrl ? (
                  <Check className="w-4 h-4 text-emerald-600" />
                ) : (
                  <Copy className="w-4 h-4" />
                )}
                {copiedUrl ? 'Link /bat copiado' : 'Copiar link curto (/bat)'}
              </button>
            </div>
          </div>

          <div className="lg:col-span-5 bg-white border border-slate-200 rounded-xl p-6 flex flex-col justify-between gap-6">
            <div className="space-y-3">
              <div className="flex items-center gap-2 text-sm font-semibold text-slate-900">
                <Terminal className="w-4 h-4 text-sky-700" />
                Execução rápida via Win + R
              </div>
              <p className="text-xs text-slate-600 leading-relaxed">
                No computador a conferir, pressione <kbd className="px-1.5 py-0.5 text-xs font-mono bg-slate-100 border border-slate-200 rounded">Win + R</kbd>, cole o comando abaixo e aperte Enter. Ele baixa a versão mais recente e abre o relatório na hora.
              </p>
              <div className="bg-slate-950 text-slate-100 rounded-lg p-3.5 font-mono text-xs leading-relaxed break-all select-all">
                {quickRunCommand}
              </div>
              <button
                type="button"
                onClick={() => copyText(quickRunCommand, setCopiedCmd)}
                className="w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 text-xs font-semibold text-slate-900 bg-slate-100 border border-slate-200 rounded-lg hover:bg-slate-200/80 transition-colors whitespace-nowrap cursor-pointer"
              >
                {copiedCmd ? (
                  <Check className="w-3.5 h-3.5 text-emerald-700" />
                ) : (
                  <Copy className="w-3.5 h-3.5" />
                )}
                {copiedCmd ? 'Comando copiado' : 'Copiar comando Win + R'}
              </button>
            </div>

            <div className="pt-4 border-t border-slate-100 space-y-2 text-xs text-slate-600">
              <div className="font-medium text-slate-800">Atalhos diretos após deploy no Vercel</div>
              <div className="flex flex-wrap items-center gap-x-3 gap-y-1 font-mono text-slate-700">
                <a href="/bat" className="inline-flex items-center gap-1 hover:text-sky-700">
                  /bat <ExternalLink className="w-3 h-3" />
                </a>
                <span aria-hidden="true" className="text-slate-300">
                  ·
                </span>
                <a href="/download" className="inline-flex items-center gap-1 hover:text-sky-700">
                  /download <ExternalLink className="w-3 h-3" />
                </a>
                <span aria-hidden="true" className="text-slate-300">
                  ·
                </span>
                <a href="/verificar" className="inline-flex items-center gap-1 hover:text-sky-700">
                  /verificar <ExternalLink className="w-3 h-3" />
                </a>
              </div>
              <p className="text-slate-500 pt-1">
                Somente leitura · Não altera configurações · Compatível com Windows 11 (PowerShell 5.1)
              </p>
            </div>
          </div>
        </section>

        <section className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-2">
            <div className="text-xs font-semibold text-sky-700">Perfil Cloud · 25H2</div>
            <h2 className="text-base font-bold text-slate-900">Windows 11 Pro 25H2</h2>
            <p className="text-sm text-slate-600 leading-relaxed">
              Identificada diretamente pela imagem 25H2 e reforçada caso haja política de versão alvo ou aplicativos exclusivos Cloud.
            </p>
          </div>

          <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-2">
            <div className="text-xs font-semibold text-amber-700">Perfil Cloud · 25H2 → 26H2</div>
            <h2 className="text-base font-bold text-slate-900">Atualizada pelo Windows Update</h2>
            <p className="text-sm text-slate-600 leading-relaxed">
              Mesmo já exibindo 26H2, o script aponta a origem 25H2 via Source OS, data do pacote Enablement (eKB) e histórico do Windows Update.
            </p>
          </div>

          <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-2">
            <div className="text-xs font-semibold text-emerald-700">Perfil Normal · 26H2 nativa</div>
            <h2 className="text-base font-bold text-slate-900">Windows 11 Pro 26H2</h2>
            <p className="text-sm text-slate-600 leading-relaxed">
              Imagem 26H2 sem vestígios de atualização vinda de 25H2. Exibe o inventário completo para validação visual final antes da entrega.
            </p>
          </div>
        </section>

        <section
          id="coletor"
          className="bg-white border border-slate-200 rounded-xl p-6 md:p-7 grid grid-cols-1 lg:grid-cols-12 gap-6 items-center"
        >
          <div className="lg:col-span-7 space-y-3">
            <div className="text-xs font-medium text-slate-500">
              Script auxiliar de mapeamento · Atalho /extrair
            </div>
            <h2 className="text-xl sm:text-2xl font-bold tracking-tight text-slate-900">
              Extrair todos os programas de Cloud e Normal
            </h2>
            <p className="text-sm text-slate-600 leading-relaxed max-w-2xl">
              Rode o <span className="font-mono text-slate-800">extrair-apps.bat</span> em uma máquina Cloud conhecida e em uma Normal conhecida. Ele salva automaticamente um arquivo <span className="font-mono text-slate-800">.txt</span> no Desktop com programas Win32, pacotes AppX, itens de inicialização (Startup) e serviços de terceiros — pronto para comparar e configurar no verificador principal.
            </p>
            <div className="flex flex-wrap items-center gap-3 pt-1">
              <a
                href="/extrair-apps.bat"
                download="extrair-apps.bat"
                className="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-semibold text-white bg-slate-900 rounded-lg hover:bg-slate-800 transition-colors whitespace-nowrap shrink-0"
              >
                <Download className="w-4 h-4" />
                Baixar extrair-apps.bat
              </a>
              <button
                type="button"
                onClick={() => copyText(shortExtractUrl, setCopiedExtractUrl)}
                className="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-slate-700 bg-white border border-slate-300 rounded-lg hover:bg-slate-50 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                {copiedExtractUrl ? (
                  <Check className="w-4 h-4 text-emerald-600" />
                ) : (
                  <Copy className="w-4 h-4" />
                )}
                {copiedExtractUrl ? 'Link /extrair copiado' : 'Copiar link (/extrair)'}
              </button>
            </div>
          </div>

          <div className="lg:col-span-5 space-y-3">
            <div className="text-xs font-semibold text-slate-800">
              Comando Win + R do coletor
            </div>
            <div className="bg-slate-950 text-slate-100 rounded-lg p-3.5 font-mono text-xs leading-relaxed break-all select-all">
              {quickExtractCommand}
            </div>
            <div className="flex items-center gap-3">
              <button
                type="button"
                onClick={() => copyText(quickExtractCommand, setCopiedExtractCmd)}
                className="flex-1 inline-flex items-center justify-center gap-2 px-4 py-2 text-xs font-semibold text-slate-900 bg-slate-100 border border-slate-200 rounded-lg hover:bg-slate-200/80 transition-colors whitespace-nowrap cursor-pointer"
              >
                {copiedExtractCmd ? (
                  <Check className="w-3.5 h-3.5 text-emerald-700" />
                ) : (
                  <Copy className="w-3.5 h-3.5" />
                )}
                {copiedExtractCmd ? 'Comando copiado' : 'Copiar comando /extrair'}
              </button>
              <a
                href="/coletar"
                className="text-xs font-mono text-slate-600 hover:text-sky-700 whitespace-nowrap shrink-0 inline-flex items-center gap-1"
              >
                /coletar <ExternalLink className="w-3 h-3" />
              </a>
            </div>
          </div>
        </section>

        <section className="space-y-4">
          <div>
            <h2 className="text-2xl font-bold tracking-tight text-slate-900">
              Como o resultado aparece na tela
            </h2>
            <p className="mt-1 text-sm text-slate-600">
              Alterne entre os três cenários abaixo para visualizar o veredito, as evidências de atualização, inicialização e programas.
            </p>
          </div>
          <TerminalPreview />
        </section>

        <section id="como-funciona" className="grid grid-cols-1 lg:grid-cols-12 gap-8 pt-2">
          <div className="lg:col-span-5 space-y-4">
            <h2 className="text-2xl font-bold tracking-tight text-slate-900">
              Como usar no dia a dia
            </h2>
            <ol className="space-y-4 text-sm text-slate-600 leading-relaxed">
              <li className="pb-4 border-b border-slate-200">
                <div className="font-semibold text-slate-900">01. Abra o link curto ou execute via Win + R</div>
                <p className="mt-1">
                  Acesse <span className="font-mono text-slate-800">/bat</span> no navegador ou cole o comando rápido no Executar. Funciona mesmo sem privilégio de Administrador.
                </p>
              </li>
              <li className="pb-4 border-b border-slate-200">
                <div className="font-semibold text-slate-900">02. Confira o veredito e as evidências</div>
                <p className="mt-1">
                  Se o Windows estiver em 26H2, olhe a seção 2 (Análise de Origem): ela deixa claro se veio de uma imagem 25H2 atualizada pelo Windows Update.
                </p>
              </li>
              <li>
                <div className="font-semibold text-slate-900">03. Salve o .txt se precisar comparar máquinas</div>
                <p className="mt-1">
                  Ao final o script pergunta <span className="font-mono text-slate-800">[S/N]</span> para salvar o relatório no Desktop. Use dois arquivos no comparador abaixo para mapear as diferenças de apps.
                </p>
              </li>
            </ol>

            <div className="bg-slate-100 border border-slate-200 rounded-xl p-4 text-xs text-slate-600 leading-relaxed">
              <strong className="text-slate-900">Aviso sobre SmartScreen:</strong> ao baixar um arquivo <span className="font-mono">.bat</span> pelo navegador, o Windows pode exibir alerta de arquivo não reconhecido. Clique em <em>Mais informações → Executar assim mesmo</em> ou use o comando <span className="font-mono">Win + R</span>.
            </div>
          </div>

          <div className="lg:col-span-7 bg-white border border-slate-200 rounded-xl p-6 space-y-5">
            <div>
              <h3 className="text-lg font-bold text-slate-900">
                Os 5 sinais para detectar 25H2 → 26H2
              </h3>
              <p className="mt-1 text-sm text-slate-600">
                Uma ISO limpa de 26H2 pode trazer o Enablement Package pré-integrado, por isso o script cruza múltiplos indicadores em vez de depender de uma única chave.
              </p>
            </div>
            <div className="divide-y divide-slate-100">
              {CHECKS.map((item) => (
                <div key={item.index} className="py-3.5 first:pt-0 last:pb-0 flex gap-3.5">
                  <span className="font-mono text-xs font-semibold text-sky-700 pt-0.5 tabular-nums shrink-0">
                    {item.index}
                  </span>
                  <div>
                    <div className="text-sm font-semibold text-slate-900">{item.title}</div>
                    <p className="mt-0.5 text-xs text-slate-600 leading-relaxed">
                      {item.description}
                    </p>
                  </div>
                </div>
              ))}
            </div>
          </div>
        </section>

        <section id="comparar" className="pt-2">
          <ReportComparator onSendToConfigurator={handleSendToConfigurator} />
        </section>

        <section id="configurar" className="pt-2">
          <AppConfigurator
            cloudAppsText={cloudAppsText}
            normalAppsText={normalAppsText}
            cloudStartupText={cloudStartupText}
            normalStartupText={normalStartupText}
            onChangeCloudApps={setCloudAppsText}
            onChangeNormalApps={setNormalAppsText}
            onChangeCloudStartup={setCloudStartupText}
            onChangeNormalStartup={setNormalStartupText}
          />
        </section>
      </main>

      <footer className="border-t border-slate-200 bg-white mt-12">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 py-6 flex flex-wrap items-center justify-between gap-4 text-xs text-slate-500">
          <span>BatHopedar · Ferramenta de conferência para refresh de estações Windows</span>
          <div className="flex items-center gap-4">
            <a href="/verificar.bat" download="verificar-maquina.bat" className="hover:text-slate-900">
              Baixar verificar-maquina.bat
            </a>
            <span aria-hidden="true" className="text-slate-300">
              ·
            </span>
            <a href="#inicio" className="hover:text-slate-900">
              Voltar ao topo
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
