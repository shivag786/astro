import { useCallback, useEffect, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import { MessageCircle, Video, Users, Radio, CalendarClock, Sparkles, X } from 'lucide-react';
import { api } from '../api';
import { Pagination, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

const fmtDur = (s) => (s >= 60 ? `${Math.floor(s / 60)}m ${s % 60}s` : `${s}s`);
const STATUS_CLASS = { active: 'status-available', completed: 'status-closed', ringing: 'status-reserved', missed: 'status-new', rejected: 'status-new', cancelled: 'status-rented' };

export default function Consultations() {
  usePageTitle('Consultations');
  const toast = useToast();
  const [params, setParams] = useSearchParams();
  const [data, setData] = useState(null);
  const [chat, setChat] = useState(null);

  const filters = Object.fromEntries(['type', 'status', 'user_id', 'astrologer_id', 'page'].map((k) => [k, params.get(k) || '']));

  const load = useCallback(() => {
    api('/admin/consultations', { params: filters }).then(setData).catch((e) => toast(e.message, 'error'));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [params.toString(), toast]);
  useEffect(() => { load(); }, [load]);

  const setParam = (k, v) => {
    const next = new URLSearchParams(params);
    if (v) next.set(k, v); else next.delete(k);
    if (k !== 'page') next.delete('page');
    setParams(next);
  };

  const openChat = async (c) => {
    try {
      const r = await api(`/admin/conversations/${c.conversation_id}/messages`);
      setChat(r);
    } catch (e) { toast(e.message, 'error'); }
  };

  const s = data?.stats;

  return (
    <div>
      <div className="admin-page-head">
        <div>
          <h1>Consultations</h1>
          <p className="muted">Every chat session and video call from the astrology app.</p>
        </div>
      </div>

      {s && (
        <div className="stat-grid">
          <div className="stat-card"><span className="stat-icon c1"><Users /></span><div><small>App users</small><strong>{s.users}</strong><em>{s.astrologers} astrologers</em></div></div>
          <div className="stat-card"><span className="stat-icon c4"><Radio /></span><div><small>Astrologers online</small><strong>{s.online}</strong><em>{s.live_now} live sessions now</em></div></div>
          <div className="stat-card"><span className="stat-icon c2"><CalendarClock /></span><div><small>Sessions today</small><strong>{s.today}</strong><em>chats + calls</em></div></div>
          <div className="stat-card"><span className="stat-icon c3"><Sparkles /></span><div><small>Total consult time</small><strong>{Math.round(s.total_seconds / 60)}</strong><em>minutes</em></div></div>
        </div>
      )}

      <div className="tabs">
        {[['', 'All'], ['chat', 'Chats'], ['video', 'Video calls']].map(([k, l]) => (
          <button key={k || 'all'} className={filters.type === k ? 'active' : ''} onClick={() => setParam('type', k)}>{l}</button>
        ))}
      </div>
      <div className="toolbar">
        <select value={filters.status} onChange={(e) => setParam('status', e.target.value)}>
          <option value="">Any status</option>
          {Object.keys(STATUS_CLASS).map((k) => <option key={k} value={k}>{k}</option>)}
        </select>
        {(filters.user_id || filters.astrologer_id) && (
          <button className="filter-tag" onClick={() => { const n = new URLSearchParams(params); n.delete('user_id'); n.delete('astrologer_id'); n.delete('page'); setParams(n); }}>Clear person filter <X size={13} /></button>
        )}
      </div>

      {!data ? <Spinner /> : data.items.length === 0 ? <div className="empty-state big"><h3>No consultations yet</h3></div> : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead><tr><th>Type</th><th>User</th><th>Astrologer</th><th>Status</th><th>Duration</th><th>Billing</th><th>Date</th><th /></tr></thead>
            <tbody>
              {data.items.map((c) => (
                <tr key={c.id}>
                  <td className="nowrap">{c.type === 'chat' ? <><MessageCircle size={15} /> Chat</> : <><Video size={15} /> Video</>}</td>
                  <td><button className="link-btn" onClick={() => setParam('user_id', String(c.user.id))}>{c.user.name}</button><small>{c.user.phone}</small></td>
                  <td><button className="link-btn" onClick={() => setParam('astrologer_id', String(c.astrologer.id))}>{c.astrologer.name}</button></td>
                  <td><span className={`status ${STATUS_CLASS[c.status]}`}>{c.status}</span>{c.ended_by && <small>ended by {c.ended_by}</small>}</td>
                  <td>{fmtDur(c.duration_seconds)}</td>
                  <td><small>{c.billing_mode}{c.amount > 0 ? ` · ${c.amount}` : ''}</small></td>
                  <td><small>{formatDate(c.created_at, true)}</small></td>
                  <td className="actions">{c.conversation_id && <button className="btn btn-outline btn-sm" onClick={() => openChat(c)}>View chat</button>}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {data && <Pagination page={data.page} pages={data.pages} onChange={(n) => setParam('page', String(n))} />}

      {chat && (
        <div className="drawer-backdrop" onClick={() => setChat(null)}>
          <aside className="drawer" onClick={(e) => e.stopPropagation()}>
            <div className="drawer-head">
              <div><h2>{chat.user_name} ↔ {chat.astrologer_name}</h2><small className="muted">{chat.messages.length} messages</small></div>
              <button className="icon-btn" onClick={() => setChat(null)}><X /></button>
            </div>
            <div className="drawer-body transcript">
              {chat.messages.map((m) => (
                <div key={m.id} className={`tmsg tmsg-${m.sender}`}>
                  {m.sender !== 'system' && <small>{m.sender === 'user' ? chat.user_name : chat.astrologer_name} · {formatDate(m.created_at, true)}</small>}
                  <p>{m.body}</p>
                </div>
              ))}
            </div>
          </aside>
        </div>
      )}
    </div>
  );
}
