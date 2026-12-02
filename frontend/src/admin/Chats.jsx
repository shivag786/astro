import { useCallback, useEffect, useRef, useState } from 'react';
import { Search, MessagesSquare, ArrowLeft, Phone, Video, MessageCircle } from 'lucide-react';
import { api } from '../api';
import { Img, Pagination, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

const TYPE_ICON = { chat: MessageCircle, audio: Phone, video: Video };
const mins = (s) => `${Math.floor(s / 60)}m ${s % 60}s`;

/** Full transcript of one conversation, newest at the bottom, with "load earlier messages". */
function Transcript({ id, onBack }) {
  const toast = useToast();
  const [chat, setChat] = useState(null);
  const [loadingMore, setLoadingMore] = useState(false);
  const bottom = useRef(null);

  useEffect(() => {
    setChat(null);
    api(`/admin/chats/${id}`).then((r) => { setChat(r); setTimeout(() => bottom.current?.scrollIntoView(), 0); }).catch((e) => toast(e.message, 'error'));
  }, [id, toast]);

  const loadEarlier = async () => {
    setLoadingMore(true);
    try {
      const r = await api(`/admin/chats/${id}`, { params: { before: chat.messages[0]?.id } });
      setChat((c) => ({ ...c, has_more: r.has_more, messages: [...r.messages, ...c.messages] }));
    } catch (e) { toast(e.message, 'error'); } finally { setLoadingMore(false); }
  };

  if (!chat) return <div className="chat-pane"><Spinner /></div>;
  return (
    <div className="chat-pane">
      <div className="chat-pane-head">
        <button className="icon-btn chat-back" onClick={onBack} aria-label="Back"><ArrowLeft size={18} /></button>
        <div>
          <h3>{chat.user_name} ↔ {chat.astrologer_name}</h3>
          <small className="muted">{chat.user_phone || ''}</small>
        </div>
      </div>
      {chat.sessions.length > 0 && (
        <div className="chat-sessions">
          {chat.sessions.map((s) => {
            const Icon = TYPE_ICON[s.type] || MessageCircle;
            return (
              <span key={s.id} className="chip" title={`${s.status} · ${formatDate(s.started_at || s.ended_at, true)}`}>
                <Icon size={13} /> {s.type} · {mins(s.duration_seconds)} · ₹{s.amount}
              </span>
            );
          })}
        </div>
      )}
      <div className="transcript chat-scroll">
        {chat.has_more && (
          <button className="btn btn-outline btn-sm load-earlier" onClick={loadEarlier} disabled={loadingMore}>{loadingMore ? 'Loading…' : 'Load earlier messages'}</button>
        )}
        {chat.messages.length === 0 && <p className="muted center">No messages yet.</p>}
        {chat.messages.map((m) => (
          <div key={m.id} className={`tmsg tmsg-${m.sender}`}>
            {m.sender !== 'system' && <small>{m.sender === 'user' ? chat.user_name : chat.astrologer_name} · {formatDate(m.created_at, true)}</small>}
            <p>{m.body}</p>
          </div>
        ))}
        <div ref={bottom} />
      </div>
    </div>
  );
}

/** Super admin inbox: every user ↔ astrologer conversation with its complete history. */
export default function Chats() {
  usePageTitle('All Chats');
  const toast = useToast();
  const [q, setQ] = useState('');
  const [search, setSearch] = useState('');
  const [astro, setAstro] = useState('');
  const [page, setPage] = useState(1);
  const [data, setData] = useState(null);
  const [open, setOpen] = useState(null);

  const load = useCallback(() => {
    api('/admin/chats', { params: { q: search, astrologer_id: astro, page } }).then(setData).catch((e) => toast(e.message, 'error'));
  }, [search, astro, page, toast]);
  useEffect(() => { load(); }, [load]);

  return (
    <div>
      <div className="admin-page-head">
        <div>
          <h1>All Chats</h1>
          <p className="muted">Read every conversation between users and astrologers, including the full message history.</p>
        </div>
      </div>
      <div className={`chats-layout ${open ? 'has-open' : ''}`}>
        <section className="panel chat-list">
          <form className="chat-filters" onSubmit={(e) => { e.preventDefault(); setPage(1); setSearch(q.trim()); }}>
            <div className="search-input"><Search size={16} /><input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search user, phone, email or astrologer" /></div>
            <select value={astro} onChange={(e) => { setPage(1); setAstro(e.target.value); }}>
              <option value="">All astrologers</option>
              {data?.astrologers.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
            </select>
          </form>
          {!data ? <Spinner /> : data.items.length === 0 ? (
            <div className="empty-state"><MessagesSquare size={30} /><p>No conversations found.</p></div>
          ) : (
            <ul className="chat-items">
              {data.items.map((c) => (
                <li key={c.id}>
                  <button className={open === c.id ? 'active' : ''} onClick={() => setOpen(c.id)}>
                    {c.astrologer.photo ? <Img src={c.astrologer.photo} alt="" className="round" /> : <div className="avatar">{c.astrologer.name.charAt(0)}</div>}
                    <div className="chat-item-body">
                      <div className="chat-item-top">
                        <strong>{c.user.name} ↔ {c.astrologer.name}</strong>
                        <small>{c.last_message_at ? formatDate(c.last_message_at, true) : ''}</small>
                      </div>
                      <small className="muted">{c.last_message.sender === 'astrologer' ? `${c.astrologer.name}: ` : c.last_message.sender === 'user' ? `${c.user.name}: ` : ''}{c.last_message.body}</small>
                      <small className="chat-count">{c.message_count} messages</small>
                    </div>
                  </button>
                </li>
              ))}
            </ul>
          )}
          {data && <Pagination page={data.page} pages={data.pages} onChange={setPage} />}
        </section>
        {open ? <Transcript id={open} onBack={() => setOpen(null)} /> : (
          <div className="chat-pane chat-empty"><MessagesSquare size={36} /><p className="muted">Select a conversation to read it.</p></div>
        )}
      </div>
    </div>
  );
}
