import { useCallback, useEffect, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { Flag, Ban, CheckCircle2, X, MessagesSquare, EyeOff, Eye } from 'lucide-react';
import { api } from '../api';
import { Img, Modal, Pagination, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

const TONE = { open: 'rented', reviewing: 'reserved', resolved: 'available', dismissed: 'new' };
const CONTENT = { post: 'Community post', comment: 'Post comment', live_comment: 'Live chat message', message: 'Chat message' };

function Person({ p }) {
  const link = p.type === 'user' ? `/admin/app-users/${p.id}` : '/admin/astrologers';
  return (
    <div className="table-prop">
      {p.photo ? <Img src={p.photo} alt="" className="round" /> : <div className="avatar">{p.name.charAt(0)}</div>}
      <div>
        <Link to={link} onClick={(e) => e.stopPropagation()}><strong>{p.name}</strong></Link>
        <small className="cap">{p.type} #{p.id}{p.blocked ? ' · blocked' : ''}</small>
        {p.times_reported > 1 && <small className="warn-text">Reported {p.times_reported}×</small>}
      </div>
    </div>
  );
}

/** Admin → Reports: users who reported astrologers and astrologers who reported users. */
export default function Reports() {
  usePageTitle('Reports');
  const toast = useToast();
  const [params] = useSearchParams();
  const [f, setF] = useState({ status: params.get('target_type') ? '' : 'open', target_type: params.get('target_type') || '', page: 1 });
  const [data, setData] = useState(null);
  const [open, setOpen] = useState(null);
  const [note, setNote] = useState('');
  const [chat, setChat] = useState(null);
  const load = useCallback(() => { api('/admin/reports', { params: f }).then(setData).catch((e) => toast(e.message, 'error')); }, [f, toast]);
  useEffect(() => { load(); }, [load]);

  const act = async (status, action = 'none') => {
    if (action === 'block' && !window.confirm(`Block ${open.target.name}? They will be logged out on every device.`)) return;
    try {
      await api(`/admin/reports/${open.id}`, { method: 'POST', body: { status, action, admin_note: note } });
      toast(action === 'block' ? `${open.target.name} blocked` : action === 'unblock' ? `${open.target.name} unblocked`
        : action === 'hide_content' ? 'Content hidden from the app' : action === 'show_content' ? 'Content visible again' : `Report marked ${status}`);
      setOpen(null);
      load();
    } catch (e) { toast(e.message, 'error'); }
  };
  const viewChat = async (id) => {
    try { setChat(await api(`/admin/chats/${id}`)); } catch (e) { toast(e.message, 'error'); }
  };
  const c = data?.counts || {};
  return (
    <div>
      <div className="admin-page-head">
        <div><h1><Flag size={22} /> Reports</h1><p className="muted">Reports about people, community posts, comments, live chat and chat messages from the apps.</p></div>
      </div>
      <div className="toolbar">
        <div className="seg-tabs">
          {[['open', 'Open'], ['reviewing', 'Reviewing'], ['resolved', 'Resolved'], ['dismissed', 'Dismissed'], ['', 'All']].map(([k, l]) => (
            <button key={k} className={f.status === k ? 'on' : ''} onClick={() => setF({ ...f, status: k, page: 1 })}>{l}{k && c[k] ? ` (${c[k]})` : ''}</button>
          ))}
        </div>
        <select value={f.target_type} onChange={(e) => setF({ ...f, target_type: e.target.value, page: 1 })}>
          <option value="">Everyone reported</option><option value="astrologer">Reported astrologers</option><option value="user">Reported users</option>
        </select>
      </div>
      {!data ? <Spinner /> : data.items.length === 0 ? <div className="empty-state big"><Flag size={34} /><h3>No reports here</h3><p>Reports from the apps appear here for review.</p></div> : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead><tr><th>Reported</th><th>Reason</th><th>Reported by</th><th>When</th><th className="center">Status</th><th /></tr></thead>
            <tbody>
              {data.items.map((r) => (
                <tr key={r.id} className="clickable" onClick={() => { setOpen(r); setNote(r.admin_note || ''); }}>
                  <td><Person p={r.target} /></td>
                  <td>
                    <strong>{r.reason_label}</strong>
                    {r.content_type && <small className="cap">{CONTENT[r.content_type] || r.content_type}{r.content_hidden ? ' · hidden' : ''}</small>}
                    {(r.content_text || r.details) && <small className="clamp2">{r.content_text ? `“${r.content_text}”` : r.details}</small>}
                  </td>
                  <td><Person p={r.reporter} /></td>
                  <td><small>{formatDate(r.created_at, true)}</small></td>
                  <td className="center"><span className={`status status-${TONE[r.status]}`}>{r.status}</span>{r.action_taken && <small>{r.action_taken}</small>}</td>
                  <td className="actions"><button className="btn btn-outline btn-sm">Review</button></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {data && <Pagination page={data.page} pages={data.pages} onChange={(n) => setF({ ...f, page: n })} />}

      <Modal open={!!open} onClose={() => setOpen(null)} title={open ? `Report #${open.id} · ${open.reason_label}` : ''}>
        {open && (
          <div className="form-stack">
            <div className="report-people"><div><small className="muted">Reported</small><Person p={open.target} /></div><div><small className="muted">By</small><Person p={open.reporter} /></div></div>
            {open.content_type && (
              <div className="reported-content">
                <small className="muted">{CONTENT[open.content_type] || open.content_type}{open.content_hidden ? ' · hidden in the app' : ''}</small>
                <p>{open.content_text?.startsWith('[') ? open.content_text.replace(/^\[(image|video|gift)\].*/, '($1)') : open.content_text}</p>
              </div>
            )}
            <p className="report-details">{open.details || <span className="muted">No details given.</span>}</p>
            <p className="muted small">Received {formatDate(open.created_at, true)}{open.action_taken ? ` · ${open.action_taken}` : ''}</p>
            {open.conversation_id && <button className="btn btn-outline btn-sm" onClick={() => viewChat(open.conversation_id)}><MessagesSquare size={15} /> Read their chat</button>}
            <label className="field"><span>Admin note (internal)</span><textarea rows={2} value={note} onChange={(e) => setNote(e.target.value)} placeholder="What you found, who you spoke to…" /></label>
            <div className="report-actions">
              {open.content_type && open.content_type !== 'message' && open.content_hidden !== null && (open.content_hidden
                ? <button className="btn btn-outline" onClick={() => act(open.status, 'show_content')}><Eye size={16} /> Show again</button>
                : <button className="btn btn-danger" onClick={() => act('resolved', 'hide_content')}><EyeOff size={16} /> Hide content</button>)}
              {open.target.blocked
                ? <button className="btn btn-outline" onClick={() => act(open.status, 'unblock')}><CheckCircle2 size={16} /> Unblock {open.target.type}</button>
                : <button className="btn btn-danger" onClick={() => act('resolved', 'block')}><Ban size={16} /> Block {open.target.type}</button>}
              <button className="btn btn-outline" onClick={() => act('reviewing')}>Mark reviewing</button>
              <button className="btn btn-outline" onClick={() => act('resolved')}><CheckCircle2 size={16} /> Resolve</button>
              <button className="btn btn-outline" onClick={() => act('dismissed')}><X size={16} /> Dismiss</button>
            </div>
          </div>
        )}
      </Modal>
      <Modal open={!!chat} onClose={() => setChat(null)} title={chat ? `${chat.user_name} ↔ ${chat.astrologer_name}` : ''} wide>
        {chat && (
          <div className="transcript chat-scroll" style={{ maxHeight: '65vh' }}>
            {chat.has_more && <p className="muted center small">Showing the latest 100 messages – open All Chats for the full history.</p>}
            {chat.messages.map((m) => (
              <div key={m.id} className={`tmsg tmsg-${m.sender}`}>
                {m.sender !== 'system' && <small>{m.sender === 'user' ? chat.user_name : chat.astrologer_name} · {formatDate(m.created_at, true)}</small>}
                <p>{m.body}</p>
              </div>
            ))}
          </div>
        )}
      </Modal>
    </div>
  );
}
