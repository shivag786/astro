import { useCallback, useEffect, useState } from 'react';
import { Edit3, Plus, Search, Star, Trash2, Upload, MessageCircle, Video, Phone, ShieldCheck, FileText, Check, X, BadgeCheck, Ban, Flag } from 'lucide-react';
import { Link } from 'react-router-dom';
import { api, apiBlob, imgUrl } from '../api';
import { Img, Modal, Spinner, toList } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { BlockDialog } from './userDialogs';

const EMPTY = {
  name: '', designation: 'Pandit', temple_id: '', email: '', phone: '', password: '', gender: '', experience_years: '', languages: [], skills: [],
  short_bio: '', bio: '', chat_rate: '', audio_rate: '', call_rate: '', chat_enabled: true, audio_enabled: true, call_enabled: true,
  is_visible: true, is_verified: false, sort_order: 0, city: '', commission_percent: '',
};

const APPROVAL = { approved: ['Approved', 'status-available'], pending: ['Pending review', 'status-reserved'], rejected: ['Rejected', 'status-rented'] };

/** Verification documents uploaded from the Pandit app (private files, fetched with the admin token). */
function DocsReview({ astrologer, onDone }) {
  const toast = useToast();
  const [data, setData] = useState(null);
  const [urls, setUrls] = useState({});
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    let alive = true;
    const created = [];
    api(`/admin/astrologers/${astrologer.id}/docs`).then(async (d) => {
      if (!alive) return;
      setData(d);
      for (const doc of d.documents) {
        if (!doc.path || doc.key === 'profile_photo') continue;
        try {
          const blob = await apiBlob(`/admin/astrologers/${astrologer.id}/docs/${doc.key}`);
          const url = URL.createObjectURL(blob);
          created.push(url);
          if (alive) setUrls((u) => ({ ...u, [doc.key]: url }));
        } catch { /* missing file */ }
      }
    }).catch((e) => toast(e.message, 'error'));
    return () => { alive = false; created.forEach(URL.revokeObjectURL); };
  }, [astrologer.id, toast]);

  const decide = async (status) => {
    if (status === 'rejected' && !reason.trim()) { toast('Please write the reason for rejection', 'error'); return; }
    setBusy(true);
    try {
      await api(`/admin/astrologers/${astrologer.id}/approval`, { method: 'POST', body: { status, reason } });
      toast(status === 'approved' ? `${astrologer.name} approved and visible in the app` : `${astrologer.name} rejected`);
      onDone();
    } catch (e) { toast(e.message, 'error'); } finally { setBusy(false); }
  };

  if (!data) return <Spinner />;
  return (
    <div className="docs-review">
      <div className="docs-grid">
        {data.documents.map((d) => (
          <div key={d.key} className="doc-card">
            <div className="doc-thumb">
              {d.key === 'profile_photo' && d.path ? <Img src={d.path} alt="" />
                : urls[d.key] ? <a href={urls[d.key]} target="_blank" rel="noreferrer"><img src={urls[d.key]} alt="" /></a>
                : <FileText size={28} />}
            </div>
            <strong>{d.label}</strong>
            <span className={`status status-${d.status === 'verified' ? 'available' : d.status === 'missing' ? 'rented' : 'reserved'}`}>{d.status.replace('_', ' ')}</span>
          </div>
        ))}
      </div>
      <label className="field"><span>Reason (shown to the astrologer if rejected)</span><input value={reason} onChange={(e) => setReason(e.target.value)} placeholder="e.g. ID proof is not readable, please upload again" /></label>
      <div className="drawer-foot">
        <button type="button" className="btn btn-danger-ghost" disabled={busy} onClick={() => decide('rejected')}><X size={16} /> Reject</button>
        <button type="button" className="btn btn-primary" disabled={busy} onClick={() => decide('approved')}><Check size={16} /> Approve &amp; publish</button>
      </div>
    </div>
  );
}

function AstrologerForm({ initial, options, onSaved, onCancel }) {
  const toast = useToast();
  const isEdit = Boolean(initial?.id);
  const [form, setForm] = useState(() => (initial ? { ...EMPTY, ...initial, password: '' } : EMPTY));
  const [photo, setPhoto] = useState(null);
  const [removePhoto, setRemovePhoto] = useState(false);
  const [cover, setCover] = useState(null);
  const [busy, setBusy] = useState(false);

  const set = (k) => (e) => setForm((f) => ({ ...f, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value }));
  const toggleIn = (k, v) => setForm((f) => ({ ...f, [k]: f[k].includes(v) ? f[k].filter((x) => x !== v) : [...f[k], v] }));
  const preview = photo ? URL.createObjectURL(photo) : !removePhoto && form.photo ? imgUrl(form.photo) : '';

  const submit = async (e) => {
    e.preventDefault();
    setBusy(true);
    const fd = new FormData();
    Object.keys(EMPTY).forEach((k) => {
      const v = form[k];
      if (Array.isArray(v)) fd.append(k, JSON.stringify(v));
      else if (typeof v === 'boolean') fd.append(k, v ? '1' : '0');
      else fd.append(k, v ?? '');
    });
    if (photo) fd.append('photo', photo);
    if (cover) fd.append('cover_image', cover);
    if (removePhoto) fd.append('remove_photo', '1');
    try {
      await api(isEdit ? `/admin/astrologers/${initial.id}` : '/admin/astrologers', { method: 'POST', body: fd });
      toast(isEdit ? 'Astrologer updated' : 'Astrologer added — they can now log in to the app');
      onSaved();
    } catch (err) {
      toast(err.message, 'error');
    } finally {
      setBusy(false);
    }
  };

  return (
    <form className="astro-form" onSubmit={submit}>
      <div className="astro-form-top">
        <div className="astro-photo">
          {preview ? <img src={preview} alt="" /> : <span>{(form.name || '?').charAt(0)}</span>}
          <label className="btn btn-outline btn-sm">
            <Upload size={14} /> Photo
            <input type="file" hidden accept="image/jpeg,image/png,image/webp" onChange={(e) => { setPhoto(e.target.files[0] || null); setRemovePhoto(false); }} />
          </label>
          {preview && <button type="button" className="link-btn" onClick={() => { setPhoto(null); setRemovePhoto(true); }}>Remove</button>}
        </div>
        <div className="form-grid grow">
          <label className="field"><span>Full name *</span><input required value={form.name} onChange={set('name')} /></label>
          <label className="field"><span>Designation</span><input value={form.designation || ''} onChange={set('designation')} placeholder="Pandit / Astrologer / Acharya" /></label>
          <label className="field">
            <span>Temple</span>
            <select value={form.temple_id || ''} onChange={set('temple_id')}>
              <option value="">— None —</option>
              {(options.temples || []).map((t) => <option key={t.value} value={t.value}>{t.label}</option>)}
            </select>
          </label>
          <label className="field">
            <span>Profile cover photo</span>
            <input type="file" accept="image/jpeg,image/png,image/webp" onChange={(e) => setCover(e.target.files[0] || null)} />
          </label>
          <label className="field">
            <span>Gender</span>
            <select value={form.gender || ''} onChange={set('gender')}>
              <option value="">Not specified</option><option>Male</option><option>Female</option><option>Other</option>
            </select>
          </label>
          <label className="field"><span>Experience (years)</span><input type="number" min="0" value={form.experience_years} onChange={set('experience_years')} /></label>
          <label className="field"><span>Phone (for OTP login)</span><input value={form.phone || ''} onChange={set('phone')} /></label>
          <label className="field"><span>City</span><input value={form.city || ''} onChange={set('city')} /></label>
        </div>
      </div>

      <div className="panel-sub">
        <h4>App login</h4>
        <div className="form-grid">
          <label className="field"><span>Login email *</span><input type="email" required value={form.email} onChange={set('email')} autoComplete="off" /></label>
          <label className="field">
            <span>{isEdit ? 'New password (leave blank to keep)' : 'Password *'}</span>
            <input type="text" required={!isEdit} minLength={6} value={form.password} onChange={set('password')} autoComplete="new-password" placeholder="min 6 characters" />
          </label>
        </div>
        <small className="hint">Share these login details with the astrologer. They log in from the app by choosing “I'm an Astrologer”.</small>
      </div>

      <div className="field">
        <span className="field-label">Expertise</span>
        <div className="amenity-picker">
          {[...new Set([...options.skills, ...form.skills])].map((s) => (
            <button type="button" key={s} className={form.skills.includes(s) ? 'chip active' : 'chip'} onClick={() => toggleIn('skills', s)}>{s}</button>
          ))}
        </div>
      </div>
      <div className="field">
        <span className="field-label">Languages</span>
        <div className="amenity-picker">
          {[...new Set([...options.languages, ...form.languages])].map((s) => (
            <button type="button" key={s} className={form.languages.includes(s) ? 'chip active' : 'chip'} onClick={() => toggleIn('languages', s)}>{s}</button>
          ))}
        </div>
      </div>

      <label className="field"><span>Short intro (shown on list)</span><input maxLength={255} value={form.short_bio || ''} onChange={set('short_bio')} placeholder="e.g. Vedic astrologer specialising in career & marriage" /></label>
      <label className="field"><span>About / full bio</span><textarea rows={4} value={form.bio || ''} onChange={set('bio')} /></label>

      <div className="form-grid three">
        <label className="field"><span>Chat ₹ / min</span><input type="number" min="0" step="any" value={form.chat_rate} onChange={set('chat_rate')} /></label>
        <label className="field"><span>Audio call ₹ / min</span><input type="number" min="0" step="any" value={form.audio_rate} onChange={set('audio_rate')} /></label>
        <label className="field"><span>Video call ₹ / min</span><input type="number" min="0" step="any" value={form.call_rate} onChange={set('call_rate')} /></label>
        <label className="field"><span>Platform commission % (blank = default)</span><input type="number" min="0" max="100" step="any" value={form.commission_percent ?? ''} onChange={set('commission_percent')} /></label>
        <label className="field"><span>Display order</span><input type="number" value={form.sort_order} onChange={set('sort_order')} /></label>
      </div>

      <div className="toggle-grid">
        <label className="toggle-row"><div><strong>Visible in app</strong><small>Hide without deleting</small></div><input type="checkbox" className="switch-input" checked={form.is_visible} onChange={set('is_visible')} /></label>
        <label className="toggle-row"><div><strong>Blue tick (verified)</strong><small>Shows a verified badge in the user app</small></div><input type="checkbox" className="switch-input" checked={!!form.is_verified} onChange={set('is_verified')} /></label>
        <label className="toggle-row"><div><strong>Chat enabled</strong><small>Users can chat</small></div><input type="checkbox" className="switch-input" checked={form.chat_enabled} onChange={set('chat_enabled')} /></label>
        <label className="toggle-row"><div><strong>Audio call enabled</strong><small>Users can audio call</small></div><input type="checkbox" className="switch-input" checked={form.audio_enabled} onChange={set('audio_enabled')} /></label>
        <label className="toggle-row"><div><strong>Video call enabled</strong><small>Users can video call</small></div><input type="checkbox" className="switch-input" checked={form.call_enabled} onChange={set('call_enabled')} /></label>
      </div>

      <div className="drawer-foot">
        <button type="button" className="btn btn-outline" onClick={onCancel}>Cancel</button>
        <button className="btn btn-primary" disabled={busy}>{busy ? 'Saving…' : isEdit ? 'Save changes' : 'Add astrologer'}</button>
      </div>
    </form>
  );
}

export default function Astrologers() {
  usePageTitle('Astrologers');
  const toast = useToast();
  const [data, setData] = useState(null);
  const [q, setQ] = useState('');
  const [approval, setApproval] = useState('');
  const [editing, setEditing] = useState(null); // null | {} (new) | astrologer
  const [reviewing, setReviewing] = useState(null);

  const load = useCallback(() => {
    api('/admin/astrologers', { params: { q, approval } }).then(setData).catch((e) => toast(e.message, 'error'));
  }, [q, approval, toast]);
  useEffect(() => { load(); }, [load]);

  const [blocking, setBlocking] = useState(null);

  const toggle = async (a, field) => {
    const value = !a[field];
    setData((d) => ({ ...d, items: d.items.map((x) => (x.id === a.id ? { ...x, [field]: value } : x)) }));
    try {
      await api(`/admin/astrologers/${a.id}/toggle`, { method: 'POST', body: { field, value } });
      if (field === 'is_visible') toast(value ? `${a.name} is now visible in the app` : `${a.name} is hidden from the app`);
      if (field === 'is_verified') toast(value ? `Blue tick turned on for ${a.name}` : `Blue tick removed for ${a.name}`);
    } catch (e) { toast(e.message, 'error'); load(); }
  };

  const remove = async (a) => {
    if (!window.confirm(`Delete ${a.name}? Their chats and call history will also be deleted. To keep history, hide them instead.`)) return;
    try {
      await api(`/admin/astrologers/${a.id}`, { method: 'DELETE' });
      toast('Astrologer deleted');
      load();
    } catch (e) { toast(e.message, 'error'); }
  };

  return (
    <div>
      <div className="admin-page-head">
        <div>
          <h1>Astrologer Management</h1>
          <p className="muted">Astrologers join from the Astrovani Pandit app (or you add them here). Review their documents and approve them to publish their profile.</p>
        </div>
        <button className="btn btn-primary" onClick={() => setEditing({})}><Plus size={18} /> Add Astrologer</button>
      </div>

      <div className="toolbar">
        <form className="toolbar-search" onSubmit={(e) => { e.preventDefault(); load(); }}>
          <Search size={17} />
          <input placeholder="Search name, email, phone…" value={q} onChange={(e) => setQ(e.target.value)} />
        </form>
        <select value={approval} onChange={(e) => setApproval(e.target.value)}>
          <option value="">All astrologers</option>
          <option value="pending">Pending approval</option>
          <option value="approved">Approved</option>
          <option value="rejected">Rejected</option>
        </select>
      </div>

      {!data ? <Spinner /> : data.items.length === 0 ? (
        <div className="empty-state big">
          <h3>No astrologers yet</h3>
          <p>Add your first astrologer and share their login details.</p>
          <button className="btn btn-primary" onClick={() => setEditing({})}><Plus size={18} /> Add Astrologer</button>
        </div>
      ) : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead>
              <tr>
                <th>Astrologer</th><th>Login</th><th className="center">Approval</th><th className="center">Status</th><th className="center">Rating</th>
                <th className="center">Visible</th><th className="center">Blue tick</th><th className="center">Chat</th><th className="center">Audio</th><th className="center">Video</th><th />
              </tr>
            </thead>
            <tbody>
              {data.items.map((a) => (
                <tr key={a.id} className={!a.is_visible || a.is_blocked ? 'row-muted' : ''}>
                  <td>
                    <div className="table-prop">
                      {a.photo ? <Img src={a.photo} alt="" className="round" /> : <div className="avatar">{a.name.charAt(0)}</div>}
                      <div>
                        <strong>{a.name} {a.is_blocked && <span className="status status-rented" title={a.block_reason || ''}>Blocked</span>} {a.reports > 0 && <Link to={`/admin/reports?target_type=astrologer`} className="flag-count" title="Reports from users"><Flag size={12} /> {a.reports}</Link>}</strong>
                        <small>{a.experience_years} yrs · {toList(a.skills).slice(0, 3).join(', ') || '—'}</small>
                        <small>{toList(a.languages).join(', ')}</small>
                      </div>
                    </div>
                  </td>
                  <td><span>{a.email}</span><small>{a.phone}</small></td>
                  <td className="center">
                    <button className={`status ${(APPROVAL[a.approval_status] || APPROVAL.approved)[1]} link-status`} onClick={() => setReviewing(a)} title="Review documents">
                      {(APPROVAL[a.approval_status] || APPROVAL.approved)[0]}
                    </button>
                  </td>
                  <td className="center">
                    <span className={`status ${a.busy ? 'status-reserved' : a.online ? 'status-available' : 'status-rented'}`}>
                      {a.busy ? 'On call' : a.online ? 'Online' : 'Offline'}
                    </span>
                  </td>
                  <td className="center nowrap"><Star size={13} className="star-inline" /> {a.rating || '–'} <small>{a.rating_count} reviews · {a.total_consultations} sessions</small></td>
                  <td className="center"><button className={`switch ${a.is_visible ? 'on' : ''}`} onClick={() => toggle(a, 'is_visible')} aria-label="Visible" /></td>
                  <td className="center"><button className={`icon-toggle verified-toggle ${a.is_verified ? 'on' : ''}`} onClick={() => toggle(a, 'is_verified')} title={a.is_verified ? 'Blue tick on' : 'Blue tick off'}><BadgeCheck size={17} /></button></td>
                  <td className="center"><button className={`icon-toggle ${a.chat_enabled ? 'on' : ''}`} onClick={() => toggle(a, 'chat_enabled')} title="Chat enabled"><MessageCircle size={17} /></button></td>
                  <td className="center"><button className={`icon-toggle ${a.audio_enabled ? 'on' : ''}`} onClick={() => toggle(a, 'audio_enabled')} title="Audio enabled"><Phone size={17} /></button></td>
                  <td className="center"><button className={`icon-toggle ${a.call_enabled ? 'on' : ''}`} onClick={() => toggle(a, 'call_enabled')} title="Video enabled"><Video size={17} /></button></td>
                  <td className="actions">
                    <button className="icon-btn" onClick={() => setReviewing(a)} title="Verification documents"><ShieldCheck size={17} /></button>
                    <button className="icon-btn" onClick={() => setEditing(a)} title="Edit"><Edit3 size={17} /></button>
                    <button className={`icon-btn ${a.is_blocked ? '' : 'danger'}`} onClick={() => setBlocking(a)} title={a.is_blocked ? 'Unblock' : 'Block'}><Ban size={17} /></button>
                    <button className="icon-btn danger" onClick={() => remove(a)} title="Delete"><Trash2 size={17} /></button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      <Modal open={reviewing !== null} onClose={() => setReviewing(null)} title={`Verification · ${reviewing?.name || ''}`} wide>
        {reviewing && <DocsReview astrologer={reviewing} onDone={() => { setReviewing(null); load(); }} />}
      </Modal>

      <Modal open={editing !== null} onClose={() => setEditing(null)} title={editing?.id ? `Edit ${editing.name}` : 'Add Astrologer'} wide>
        {editing !== null && data && (
          <AstrologerForm initial={editing.id ? editing : null} options={data}
            onSaved={() => { setEditing(null); load(); }} onCancel={() => setEditing(null)} />
        )}
      </Modal>
      {blocking && <BlockDialog who={blocking} type="astrologer" onClose={() => setBlocking(null)} onDone={() => { setBlocking(null); load(); }} />}
    </div>
  );
}
