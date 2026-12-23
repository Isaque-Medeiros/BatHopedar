import { FormEvent, useEffect, useRef, useState } from 'react';
import {
  onAuthStateChanged,
  signInWithPopup,
  signOut,
  User,
} from 'firebase/auth';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  limit,
  onSnapshot,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
} from 'firebase/firestore';
import { Check, Copy, LogIn, LogOut, Save, Trash2, UserPlus, Users } from 'lucide-react';
import {
  ADMIN_EMAIL,
  auth,
  db,
  googleProvider,
  handleFirestoreError,
  OperationType,
} from '../firebase';

interface AnalystMeta {
  id: 'isaque' | 'guilherme' | 'vinicius' | 'davi';
  name: 'Isaque' | 'Guilherme' | 'Vinicius' | 'Davi';
}

interface SlotData {
  rawRow: string;
  updatedAt: Date | null;
  exists: boolean;
}

interface AllowedEntry {
  id: string;
  email: string;
  name: string;
}

const ANALYSTS: AnalystMeta[] = [
  { id: 'isaque', name: 'Isaque' },
  { id: 'guilherme', name: 'Guilherme' },
  { id: 'vinicius', name: 'Vinicius' },
  { id: 'davi', name: 'Davi' },
];

// Constantes espelhadas de firebase-blueprint.json
const RAW_ROW_MAX = 4000;
const NAME_MAX = 60;
const EMAIL_MAX = 128;
const EMAIL_REGEX = /^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$/;

function formatTime(date: Date | null): string {
  if (!date) return '';
  return date.toLocaleString('pt-BR', {
    day: '2-digit',
    month: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  });
}

function countColumns(raw: string): number {
  if (!raw) return 0;
  return raw.split('\t').length;
}

export default function AnalystBoard() {
  const [authReady, setAuthReady] = useState(false);
  const [user, setUser] = useState<User | null>(null);
  const [authorized, setAuthorized] = useState<boolean | null>(null);
  const [authError, setAuthError] = useState('');

  const [remoteSlots, setRemoteSlots] = useState<Record<string, SlotData>>({});
  const [drafts, setDrafts] = useState<Record<string, string>>({
    isaque: '',
    guilherme: '',
    vinicius: '',
    davi: '',
  });
  const [dirty, setDirty] = useState<Record<string, boolean>>({});
  const dirtyRef = useRef<Record<string, boolean>>({});
  const [savingId, setSavingId] = useState<string | null>(null);
  const [savedId, setSavedId] = useState<string | null>(null);
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [slotError, setSlotError] = useState('');

  const [showTeamPanel, setShowTeamPanel] = useState(false);
  const [allowedList, setAllowedList] = useState<AllowedEntry[]>([]);
  const [newEmail, setNewEmail] = useState('');
  const [newName, setNewName] = useState('');
  const [teamMsg, setTeamMsg] = useState('');

  const emailLower = user?.email?.trim().toLowerCase() ?? '';
  const isAdmin = Boolean(user && user.emailVerified && emailLower === ADMIN_EMAIL);

  useEffect(() => {
    const unsubscribe = onAuthStateChanged(auth, (currentUser) => {
      setUser(currentUser);
      setAuthReady(true);
      setAuthError('');
      if (!currentUser) {
        setAuthorized(null);
        setRemoteSlots({});
        setShowTeamPanel(false);
      }
    });
    return unsubscribe;
  }, []);

  useEffect(() => {
    if (!authReady || !user) return;
    if (!user.emailVerified || !emailLower) {
      setAuthorized(false);
      return;
    }
    if (emailLower === ADMIN_EMAIL) {
      setAuthorized(true);
      return;
    }
    let cancelled = false;
    (async () => {
      const path = `allowedUsers/${emailLower}`;
      try {
        const snap = await getDoc(doc(db, 'allowedUsers', emailLower));
        if (!cancelled) {
          setAuthorized(snap.exists());
        }
      } catch (err) {
        if (!cancelled) {
          setAuthorized(false);
          console.error('Access check failed:', err, path);
        }
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [authReady, user, emailLower]);

  useEffect(() => {
    if (!authReady || !user || !authorized) return;
    const path = 'analysts';
    const q = query(collection(db, path), limit(4));
    const unsubscribe = onSnapshot(
      q,
      (snapshot) => {
        const nextRemote: Record<string, SlotData> = {};
        snapshot.forEach((docSnap) => {
          const data = docSnap.data();
          const ts = data.updatedAt instanceof Timestamp ? data.updatedAt.toDate() : null;
          nextRemote[docSnap.id] = {
            rawRow: typeof data.rawRow === 'string' ? data.rawRow : '',
            updatedAt: ts,
            exists: true,
          };
        });
        setRemoteSlots(nextRemote);
        setDrafts((prev) => {
          const updated = { ...prev };
          for (const analyst of ANALYSTS) {
            if (!dirtyRef.current[analyst.id]) {
              updated[analyst.id] = nextRemote[analyst.id]?.rawRow ?? '';
            }
          }
          return updated;
        });
      },
      (error) => {
        handleFirestoreError(error, OperationType.LIST, path);
      }
    );
    return unsubscribe;
  }, [authReady, user, authorized]);

  const loadAllowedUsers = async () => {
    if (!isAdmin) return;
    const path = 'allowedUsers';
    try {
      const snap = await getDocs(query(collection(db, path), limit(25)));
      const items: AllowedEntry[] = [];
      snap.forEach((d) => {
        const data = d.data();
        items.push({
          id: d.id,
          email: typeof data.email === 'string' ? data.email : d.id,
          name: typeof data.name === 'string' ? data.name : '',
        });
      });
      items.sort((a, b) => a.name.localeCompare(b.name));
      setAllowedList(items);
    } catch (error) {
      handleFirestoreError(error, OperationType.LIST, path);
    }
  };

  useEffect(() => {
    if (showTeamPanel && isAdmin) {
      void loadAllowedUsers();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [showTeamPanel, isAdmin]);

  const handleLogin = async () => {
    setAuthError('');
    try {
      await signInWithPopup(auth, googleProvider);
    } catch (error) {
      const code =
        error && typeof error === 'object' && 'code' in error
          ? String((error as { code: unknown }).code)
          : '';
      if (code === 'auth/unauthorized-domain') {
        setAuthError(
          `Este domínio (${window.location.hostname}) precisa ser liberado no Firebase Console em Authentication → Settings → Authorized domains.`
        );
      } else if (code !== 'auth/popup-closed-by-user') {
        setAuthError('Não foi possível entrar com o Google. Tente novamente.');
      }
    }
  };

  const handleLogout = async () => {
    await signOut(auth);
  };

  const handleSaveSlot = async (analyst: AnalystMeta, overrideText?: string) => {
    if (!user || !authorized) return;
    setSlotError('');
    const rawValue = (overrideText !== undefined ? overrideText : (drafts[analyst.id] ?? ''))
      .replace(/\r\n/g, '\n')
      .replace(/[\r\n]+/g, '')
      .slice(0, RAW_ROW_MAX);

    const existing = remoteSlots[analyst.id];
    if (existing?.exists && existing.rawRow === rawValue) {
      dirtyRef.current[analyst.id] = false;
      setDirty((prev) => ({ ...prev, [analyst.id]: false }));
      return;
    }

    const path = `analysts/${analyst.id}`;
    setSavingId(analyst.id);
    try {
      await setDoc(doc(db, 'analysts', analyst.id), {
        analystName: analyst.name,
        rawRow: rawValue,
        updatedByUid: user.uid,
        updatedAt: serverTimestamp(),
      });
      dirtyRef.current[analyst.id] = false;
      setDrafts((prev) => ({ ...prev, [analyst.id]: rawValue }));
      setDirty((prev) => ({ ...prev, [analyst.id]: false }));
      setSavedId(analyst.id);
      setTimeout(() => {
        setSavedId((curr) => (curr === analyst.id ? null : curr));
      }, 2000);
    } catch (error) {
      setSlotError('Erro ao salvar a linha. Verifique sua conexão e permissão.');
      handleFirestoreError(error, existing?.exists ? OperationType.UPDATE : OperationType.CREATE, path);
    } finally {
      setSavingId(null);
    }
  };

  const handleCopySlot = async (analyst: AnalystMeta) => {
    const value = drafts[analyst.id] ?? '';
    if (!value) return;
    try {
      await navigator.clipboard.writeText(value);
      setCopiedId(analyst.id);
      setTimeout(() => {
        setCopiedId((curr) => (curr === analyst.id ? null : curr));
      }, 2000);
    } catch {
      setSlotError('Não foi possível copiar automaticamente. Selecione o texto e use Ctrl+C.');
    }
  };

  const handleAddMember = async (event: FormEvent) => {
    event.preventDefault();
    if (!isAdmin || !user) return;
    setTeamMsg('');

    const cleanEmail = newEmail.trim().toLowerCase().slice(0, EMAIL_MAX);
    const cleanName = newName.trim().slice(0, NAME_MAX);

    if (!EMAIL_REGEX.test(cleanEmail)) {
      setTeamMsg('Digite um e-mail Google válido.');
      return;
    }
    if (!cleanName) {
      setTeamMsg('Informe o nome do analista.');
      return;
    }

    const path = `allowedUsers/${cleanEmail}`;
    try {
      await setDoc(doc(db, 'allowedUsers', cleanEmail), {
        email: cleanEmail,
        name: cleanName,
        addedByUid: user.uid,
        createdAt: serverTimestamp(),
      });
      setNewEmail('');
      setNewName('');
      setTeamMsg(`Acesso liberado para ${cleanEmail}.`);
      await loadAllowedUsers();
    } catch (error) {
      setTeamMsg('Erro ao liberar acesso.');
      handleFirestoreError(error, OperationType.CREATE, path);
    }
  };

  const handleRemoveMember = async (entry: AllowedEntry) => {
    if (!isAdmin) return;
    const path = `allowedUsers/${entry.id}`;
    try {
      await deleteDoc(doc(db, 'allowedUsers', entry.id));
      await loadAllowedUsers();
    } catch (error) {
      handleFirestoreError(error, OperationType.DELETE, path);
    }
  };

  return (
    <section className="space-y-4 pt-2">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="text-xl font-bold tracking-tight text-slate-900">
            Área dos analistas
          </h2>
          <p className="text-sm text-slate-600">
            Cole a linha da planilha no seu computador (mantendo os <span className="font-mono text-slate-800">TABs</span> originais) e copie no outro para colar direto no <span className="font-mono text-slate-800">configurar-maquina.bat</span>.
          </p>
        </div>

        {user && (
          <div className="flex items-center gap-2 shrink-0">
            {isAdmin && (
              <button
                type="button"
                onClick={() => setShowTeamPanel((prev) => !prev)}
                className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-slate-700 bg-white border border-slate-300 rounded-lg hover:bg-slate-50 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                <Users className="w-3.5 h-3.5" />
                Liberar acessos
              </button>
            )}
            <button
              type="button"
              onClick={handleLogout}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-slate-700 bg-white border border-slate-300 rounded-lg hover:bg-slate-50 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              <LogOut className="w-3.5 h-3.5" />
              Sair
            </button>
          </div>
        )}
      </div>

      {!authReady ? (
        <div className="bg-white border border-slate-200 rounded-xl p-6 text-sm text-slate-500 text-center">
          Carregando sincronização...
        </div>
      ) : !user ? (
        <div className="bg-white border border-slate-200 rounded-xl p-6 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
          <div className="space-y-1">
            <div className="text-sm font-semibold text-slate-900">
              Entre com Google para acessar Isaque, Guilherme, Vinicius e Davi
            </div>
            <p className="text-xs text-slate-600">
              As linhas da planilha ficam protegidas e sincronizadas em tempo real entre os computadores da equipe.
            </p>
            {authError && <p className="text-xs text-red-700 pt-1">{authError}</p>}
          </div>
          <button
            type="button"
            onClick={handleLogin}
            className="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-semibold text-white bg-slate-900 rounded-lg hover:bg-slate-800 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            <LogIn className="w-4 h-4" />
            Entrar com Google
          </button>
        </div>
      ) : authorized === null ? (
        <div className="bg-white border border-slate-200 rounded-xl p-6 text-sm text-slate-500 text-center">
          Verificando acesso...
        </div>
      ) : !authorized ? (
        <div className="bg-amber-50 border border-amber-200 rounded-xl p-5 flex flex-wrap items-center justify-between gap-3 text-sm text-amber-900">
          <div>
            A conta <span className="font-mono font-medium">{user.email}</span> ainda não está liberada. Peça ao administrador ({ADMIN_EMAIL}) para adicionar seu e-mail em <strong>Liberar acessos</strong>.
          </div>
          <button
            type="button"
            onClick={handleLogout}
            className="px-3 py-1.5 text-xs font-medium bg-white border border-amber-300 rounded-lg hover:bg-amber-100 cursor-pointer whitespace-nowrap shrink-0"
          >
            Trocar conta
          </button>
        </div>
      ) : (
        <div className="space-y-4">
          {isAdmin && showTeamPanel && (
            <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-4">
              <div className="text-sm font-semibold text-slate-900">
                E-mails Google autorizados (além de {ADMIN_EMAIL})
              </div>
              <form onSubmit={handleAddMember} className="grid grid-cols-1 sm:grid-cols-12 gap-2.5">
                <input
                  type="text"
                  value={newName}
                  onChange={(e) => setNewName(e.target.value)}
                  maxLength={NAME_MAX}
                  placeholder="Nome (ex: Guilherme)"
                  className="sm:col-span-4 rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:outline-none focus:ring-2 focus:ring-sky-600/20 focus:border-sky-600"
                />
                <input
                  type="email"
                  value={newEmail}
                  onChange={(e) => setNewEmail(e.target.value)}
                  maxLength={EMAIL_MAX}
                  placeholder="email@gmail.com ou @totvs.com.br"
                  className="sm:col-span-5 rounded-lg border border-slate-300 px-3 py-2 text-xs text-slate-900 focus:outline-none focus:ring-2 focus:ring-sky-600/20 focus:border-sky-600"
                />
                <button
                  type="submit"
                  className="sm:col-span-3 inline-flex items-center justify-center gap-1.5 px-3 py-2 text-xs font-semibold text-white bg-sky-700 rounded-lg hover:bg-sky-800 transition-colors cursor-pointer whitespace-nowrap"
                >
                  <UserPlus className="w-3.5 h-3.5" />
                  Liberar
                </button>
              </form>
              {teamMsg && <p className="text-xs text-slate-600">{teamMsg}</p>}
              {allowedList.length === 0 ? (
                <p className="text-xs text-slate-500">
                  Nenhum outro e-mail liberado ainda.
                </p>
              ) : (
                <ul className="divide-y divide-slate-100 text-xs">
                  {allowedList.map((entry) => (
                    <li key={entry.id} className="py-2 flex items-center justify-between gap-3">
                      <div className="min-w-0 truncate">
                        <span className="font-semibold text-slate-900">{entry.name}</span>
                        <span className="text-slate-300 mx-1.5">·</span>
                        <span className="font-mono text-slate-600">{entry.email}</span>
                      </div>
                      <button
                        type="button"
                        onClick={() => handleRemoveMember(entry)}
                        className="text-red-600 hover:text-red-800 font-medium cursor-pointer whitespace-nowrap shrink-0"
                      >
                        Remover
                      </button>
                    </li>
                  ))}
                </ul>
              )}
            </div>
          )}

          {slotError && (
            <p className="text-xs text-red-700 bg-red-50 border border-red-200 rounded-lg px-3 py-2">
              {slotError}
            </p>
          )}

          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {ANALYSTS.map((analyst) => {
              const value = drafts[analyst.id] ?? '';
              const remote = remoteSlots[analyst.id];
              const colCount = countColumns(value);
              const isDirty = Boolean(dirty[analyst.id]);
              const isSaving = savingId === analyst.id;
              const isSaved = savedId === analyst.id;
              const isCopied = copiedId === analyst.id;

              return (
                <div
                  key={analyst.id}
                  className="bg-white border border-slate-200 rounded-xl p-4 space-y-3"
                >
                  <div className="flex items-baseline justify-between gap-2">
                    <h3 className="text-base font-bold text-slate-900">{analyst.name}</h3>
                    <span className="text-xs text-slate-500 tabular-nums whitespace-nowrap">
                      {isDirty
                        ? 'Não salvo'
                        : remote?.updatedAt
                        ? `Salvo ${formatTime(remote.updatedAt)}`
                        : 'Vazio'}
                    </span>
                  </div>

                  <textarea
                    rows={3}
                    wrap="off"
                    spellCheck={false}
                    maxLength={RAW_ROW_MAX}
                    value={value}
                    onChange={(e) => {
                      const next = e.target.value;
                      dirtyRef.current[analyst.id] = true;
                      setDrafts((prev) => ({ ...prev, [analyst.id]: next }));
                      setDirty((prev) => ({ ...prev, [analyst.id]: true }));
                    }}
                    placeholder={`Cole aqui a linha da planilha de ${analyst.name}...`}
                    className="w-full rounded-lg border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-mono text-slate-800 whitespace-pre overflow-x-auto placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-sky-600/20 focus:border-sky-600 resize-y"
                  />

                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="text-xs text-slate-500 tabular-nums">
                      {value ? `${colCount} colunas · TAB preservado` : 'Pronto para colar'}
                    </span>
                    <div className="flex items-center gap-1.5 shrink-0">
                      <button
                        type="button"
                        disabled={!value || isSaving}
                        onClick={() => handleSaveSlot(analyst, '')}
                        className="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-medium text-slate-600 hover:text-red-700 disabled:opacity-40 transition-colors cursor-pointer"
                        title="Limpar linha"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                        Limpar
                      </button>
                      <button
                        type="button"
                        disabled={isSaving || !isDirty}
                        onClick={() => handleSaveSlot(analyst)}
                        className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold text-white bg-sky-700 rounded-lg hover:bg-sky-800 disabled:opacity-50 transition-colors whitespace-nowrap cursor-pointer"
                      >
                        {isSaved ? (
                          <Check className="w-3.5 h-3.5" />
                        ) : (
                          <Save className="w-3.5 h-3.5" />
                        )}
                        {isSaving ? 'Salvando...' : isSaved ? 'Salvo' : 'Salvar'}
                      </button>
                      <button
                        type="button"
                        disabled={!value}
                        onClick={() => handleCopySlot(analyst)}
                        className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold text-slate-900 bg-slate-100 border border-slate-200 rounded-lg hover:bg-slate-200/80 disabled:opacity-50 transition-colors whitespace-nowrap cursor-pointer"
                      >
                        {isCopied ? (
                          <Check className="w-3.5 h-3.5 text-emerald-700" />
                        ) : (
                          <Copy className="w-3.5 h-3.5" />
                        )}
                        {isCopied ? 'Copiado' : 'Copiar linha'}
                      </button>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      )}
    </section>
  );
}
