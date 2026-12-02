import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { NavLink, useNavigate, useParams, useSearchParams } from 'react-router-dom';
import {
  Megaphone, FileText, BarChart3, Settings2, Plus, Send, CalendarClock, Copy, Trash2, Ban, Edit3, Mail, MessageCircle, Smartphone, Bell,
  RotateCcw, Play, CheckCircle2, AlertTriangle, Users, Sparkles,
} from 'lucide-react';
import { api } from '../api';
import { Modal, Pagination, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

const CHANNELS = [
  ['email', 'Email', Mail],
  ['whatsapp', 'WhatsApp', MessageCircle],
  ['push', 'Push', Smartphone],
  ['inapp', 'In-app bell', Bell],
];
const CH_LABEL = Object.fromEntries(CHANNELS.map(([k, l]) => [k, l]));
const CATEGORY = { promotions: 'Promotion', announcements: 'Announcement', occasions: 'Special occasion' };
const STATUS_TONE = { draft: 'new', scheduled: 'reserved', sending: 'reserved', sent: 'available', cancelled: 'rented', queued: 'reserved', failed: 'rented', skipped: 'new' };
const SAMPLE = { first_name: 'Priya', name: 'Priya Sharma', city: 'Jaipur', sign: 'Leo', wallet: '250', app_name: 'Astrovani', astrologer: 'Acharya Raghav', when: 'Sat, 25 Oct at 06:00 PM', amount: '501', code: 'APT1234', type: 'video', in: 'in about an hour' };
const render = (t, vars = SAMPLE) => String(t || '').replace(/\{\{\s*(\w+)\s*\}\}/g, (_, k) => vars[k] ?? `{{${k}}}`);
const Status = ({ value }) => <span className={`status status-${STATUS_TONE[value] || 'new'}`}>{value}</span>;

/* ================= Campaigns ================= */

const EMPTY_CAMPAIGN = {
  title: '', category: 'promotions', audience: 'users', filters: {}, channels: ['push', 'inapp'], subject: '', body: '', image_url: '',
  wa_template: '', wa_lang: 'en', wa_params: 'first_name', schedule_at: '', link_url: '',
};

function CampaignEditor({ initial, signs, onClose, onSaved }) {
  const toast = useToast();
  const [c, setC] = useState(() => ({ ...EMPTY_CAMPAIGN, ...initial, filters: { ...(initial?.filters || {}) }, image_url: initial?.image_url || '', schedule_at: initial?.schedule_at || '' }));
  const [reach, setReach] = useState(null);
  const [busy, setBusy] = useState('');
  const set = (k) => (e) => setC({ ...c, [k]: e.target.value });
  const setF = (k) => (e) => setC({ ...c, filters: { ...c.filters, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value } });
  const toggleCh = (k) => setC({ ...c, channels: c.channels.includes(k) ? c.channels.filter((x) => x !== k) : [...c.channels, k] });
  const users = c.audience === 'users';

  const filterKey = JSON.stringify([c.audience, c.filters]);
  useEffect(() => {
    const t = setTimeout(() => api('/admin/notify/audience', { method: 'POST', body: { audience: c.audience, filters: c.filters } }).then(setReach).catch(() => setReach(null)), 350);
    return () => clearTimeout(t);
  }, [filterKey]); // eslint-disable-line react-hooks/exhaustive-deps

  const save = async (action) => {
    if (action === 'send' && !window.confirm(`Send "${c.title || 'this campaign'}" now to ${reach?.total ?? 'all matching'} people?`)) return;
    setBusy(action);
    try {
      const saved = await api(initial?.id ? `/admin/notify/campaigns/${initial.id}` : '/admin/notify/campaigns', { method: 'POST', body: { ...c, action } });
      toast(action === 'send' ? `Sending to ${saved.targeted} people` : action === 'schedule' ? `Scheduled for ${formatDate(saved.schedule_at, true)}` : 'Draft saved');
      onSaved();
    } catch (e) { toast(e.message, 'error'); } finally { setBusy(''); }
  };

  return (
    <div className="campaign-editor">
      <div className="campaign-form">
        <div className="form-grid">
          <label className="field"><span>Campaign name *</span><input value={c.title} onChange={set('title')} placeholder="Diwali recharge offer" /></label>
          <label className="field"><span>Type</span>
            <select value={c.category} onChange={set('category')}>
              <option value="promotions">Promotion / offer (frequency limits apply)</option>
              <option value="occasions">Festival / special occasion</option>
              <option value="announcements">Announcement</option>
            </select>
          </label>
        </div>

        <h4><Users size={16} /> Who gets it</h4>
        <div className="seg">
          {['users', 'astrologers'].map((a) => <button type="button" key={a} className={c.audience === a ? 'on' : ''} onClick={() => setC({ ...c, audience: a, filters: {} })}>{a === 'users' ? 'App users' : 'Astrologers'}</button>)}
        </div>
        <div className="form-grid three">
          <label className="field"><span>City contains</span><input value={c.filters.city || ''} onChange={setF('city')} placeholder="Any city" /></label>
          <label className="field"><span>Language</span>
            <select value={c.filters.language || ''} onChange={setF('language')}>
              <option value="">Any</option><option value="en">English</option><option value="hi">Hindi</option><option value="gu">Gujarati</option><option value="mr">Marathi</option>
            </select>
          </label>
          {users && (
            <label className="field"><span>Zodiac sign</span>
              <select value={c.filters.sign || ''} onChange={setF('sign')}>
                <option value="">Any</option>
                {signs.map((s) => <option key={s.value} value={s.value}>{s.label}</option>)}
              </select>
            </label>
          )}
          {users && <label className="field"><span>Active in the last … days</span><input type="number" min="0" value={c.filters.active_days || ''} onChange={setF('active_days')} placeholder="Any" /></label>}
          {users && <label className="field"><span>Inactive for … days</span><input type="number" min="0" value={c.filters.inactive_days || ''} onChange={setF('inactive_days')} placeholder="Win back" /></label>}
          {users && <label className="field"><span>Joined in the last … days</span><input type="number" min="0" value={c.filters.joined_days || ''} onChange={setF('joined_days')} placeholder="Any" /></label>}
          {users && <label className="field"><span>Wallet at least (₹)</span><input type="number" min="0" value={c.filters.min_wallet ?? ''} onChange={setF('min_wallet')} placeholder="Any" /></label>}
        </div>
        {users && (
          <div className="check-row">
            <label><input type="checkbox" checked={!!c.filters.has_orders} onChange={setF('has_orders')} /> Has bought from the store</label>
            <label><input type="checkbox" checked={!!c.filters.never_consulted} onChange={setF('never_consulted')} /> Never consulted an astrologer</label>
          </div>
        )}
        <p className="reach">{reach ? <><b>{reach.total}</b> people match · email {reach.email} · WhatsApp {reach.whatsapp} · push {reach.push}</> : 'Counting…'}</p>

        <h4><Send size={16} /> Channels</h4>
        <div className="channel-picks">
          {CHANNELS.map(([k, l, Icon]) => (
            <label key={k} className={c.channels.includes(k) ? 'on' : ''}><input type="checkbox" checked={c.channels.includes(k)} onChange={() => toggleCh(k)} /><Icon size={16} /> {l}</label>
          ))}
        </div>

        <h4><FileText size={16} /> Message</h4>
        <label className="field"><span>Title / email subject</span><input value={c.subject || ''} onChange={set('subject')} placeholder="🪔 Diwali special for {{first_name}}" /></label>
        <label className="field"><span>Message *</span><textarea rows={5} value={c.body} onChange={set('body')} placeholder={'Namaste {{first_name}},\n\nGet 20% extra on every recharge this Diwali.'} /></label>
        <p className="hint">Personalise with <code>{'{{first_name}}'}</code> <code>{'{{name}}'}</code> <code>{'{{city}}'}</code> <code>{'{{sign}}'}</code> <code>{'{{wallet}}'}</code>. Email shows the full message; push shows the first lines.</p>
        <label className="field"><span>Image URL (optional, https) – email, push and WhatsApp header</span><input value={c.image_url} onChange={set('image_url')} placeholder="https://…/diwali-banner.jpg" /></label>
        <label className="field"><span>Button link in the email (optional) – clicks are tracked in Analytics</span><input value={c.link_url || ''} onChange={set('link_url')} placeholder="https://yourdomain.com/offer" /></label>
        {c.channels.includes('whatsapp') && (
          <div className="wa-box">
            <p className="hint">WhatsApp only delivers <b>approved Marketing templates</b> (Meta Business Manager → WhatsApp → Message templates) and only to people who opted in. Meta charges per message.</p>
            <div className="form-grid three">
              <label className="field"><span>Template name *</span><input value={c.wa_template || ''} onChange={set('wa_template')} placeholder="diwali_offer" /></label>
              <label className="field"><span>Language code</span><input value={c.wa_lang || ''} onChange={set('wa_lang')} placeholder="en" /></label>
              <label className="field"><span>Body variables, in order</span><input value={c.wa_params || ''} onChange={set('wa_params')} placeholder="first_name,city" /></label>
            </div>
          </div>
        )}
        <label className="field"><span>Send at (for scheduling)</span><input type="datetime-local" value={c.schedule_at || ''} onChange={set('schedule_at')} /></label>
      </div>

      <aside className="campaign-preview">
        <span className="field-label">Preview (sample person)</span>
        <div className="pv-push"><Smartphone size={14} /><div><b>{render(c.subject || c.title) || 'Title'}</b><p>{render(c.body).slice(0, 140) || 'Your message'}</p></div></div>
        <div className="pv-email">
          {c.image_url && <img src={c.image_url} alt="" />}
          <h5>{render(c.subject || c.title) || 'Subject'}</h5>
          {render(c.body).split(/\n\s*\n/).map((p, i) => <p key={i}>{p}</p>)}
          <small>Unsubscribe · You get this email because you have an account.</small>
        </div>
        <div className="campaign-actions">
          <button type="button" className="btn btn-outline" onClick={onClose}>Cancel</button>
          <button type="button" className="btn btn-outline" disabled={!!busy} onClick={() => save('draft')}>{busy === 'draft' ? 'Saving…' : 'Save draft'}</button>
          <button type="button" className="btn btn-outline" disabled={!!busy} onClick={() => save('schedule')}><CalendarClock size={16} /> {busy === 'schedule' ? 'Scheduling…' : 'Schedule'}</button>
          <button type="button" className="btn btn-primary" disabled={!!busy} onClick={() => save('send')}><Send size={16} /> {busy === 'send' ? 'Sending…' : 'Send now'}</button>
        </div>
      </aside>
    </div>
  );
}

function statLine(stats) {
  let sent = 0; let failed = 0; let skipped = 0; let queued = 0;
  Object.values(stats || {}).forEach((s) => { sent += s.sent || 0; failed += s.failed || 0; skipped += s.skipped || 0; queued += s.queued || 0; });
  return { sent, failed, skipped, queued };
}

function Campaigns() {
  const toast = useToast();
  const navigate = useNavigate();
  const [data, setData] = useState(null);
  const [editing, setEditing] = useState(null);
  const load = useCallback(() => { api('/admin/notify/campaigns').then(setData).catch((e) => toast(e.message, 'error')); }, [toast]);
  useEffect(() => { load(); }, [load]);

  const act = async (c, what) => {
    if (what === 'cancel' && !window.confirm(`Cancel "${c.title}"?`)) return;
    if (what === 'delete' && !window.confirm(`Delete "${c.title}"?`)) return;
    try {
      if (what === 'cancel') await api(`/admin/notify/campaigns/${c.id}/cancel`, { method: 'POST' });
      if (what === 'delete') await api(`/admin/notify/campaigns/${c.id}`, { method: 'DELETE' });
      load();
    } catch (e) { toast(e.message, 'error'); }
  };

  return (
    <>
      <div className="tab-head">
        <p className="muted">Send offers, announcements and festival wishes by email, WhatsApp, push and in-app — now or at a scheduled time. People's preferences, quiet hours and frequency limits are respected.</p>
        <button className="btn btn-primary" onClick={() => setEditing({})}><Plus size={18} /> New campaign</button>
      </div>
      {!data ? <Spinner /> : data.items.length === 0 ? (
        <div className="empty-state big"><Megaphone size={36} /><h3>No campaigns yet</h3><p>Create your first campaign, for example a festival greeting or a recharge offer.</p></div>
      ) : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead><tr><th>Campaign</th><th>Audience</th><th>Channels</th><th className="center">Status</th><th>Delivery</th><th>When</th><th /></tr></thead>
            <tbody>
              {data.items.map((c) => {
                const s = statLine(c.stats);
                return (
                  <tr key={c.id}>
                    <td><strong>{c.title}</strong><small>{CATEGORY[c.category]}</small></td>
                    <td><span className="cap">{c.audience}</span>{c.targeted > 0 && <small>{c.targeted} people</small>}</td>
                    <td>{c.channels.map((ch) => <span key={ch} className="chip mini">{CH_LABEL[ch]}</span>)}</td>
                    <td className="center"><Status value={c.status} /></td>
                    <td>{c.status === 'sent' || c.status === 'sending' ? (
                      <button className="link-btn" onClick={() => navigate(`/admin/notifications/reports?campaign_id=${c.id}`)}>
                        <b className="ok">{s.sent} sent</b>{s.queued > 0 && <> · {s.queued} queued</>}{s.failed > 0 && <> · <span className="warn">{s.failed} failed</span></>}{s.skipped > 0 && <> · {s.skipped} skipped</>}
                      </button>
                    ) : <span className="muted">—</span>}</td>
                    <td><small>{c.status === 'scheduled' ? `Sends ${formatDate(c.schedule_at, true)}` : c.sent_at ? formatDate(c.sent_at, true) : formatDate(c.created_at, true)}</small></td>
                    <td className="actions">
                      {['draft', 'scheduled'].includes(c.status) && <button className="icon-btn" title="Edit" onClick={() => setEditing(c)}><Edit3 size={17} /></button>}
                      <button className="icon-btn" title="Duplicate" onClick={() => setEditing({ ...c, id: undefined, title: `${c.title} (copy)`, status: 'draft' })}><Copy size={17} /></button>
                      {['draft', 'scheduled'].includes(c.status) && <button className="icon-btn" title="Cancel" onClick={() => act(c, 'cancel')}><Ban size={17} /></button>}
                      {['draft', 'cancelled'].includes(c.status) && <button className="icon-btn danger" title="Delete" onClick={() => act(c, 'delete')}><Trash2 size={17} /></button>}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
      <Modal open={!!editing} onClose={() => setEditing(null)} title={editing?.id ? `Edit: ${editing.title}` : 'New campaign'} wide>
        {editing && data && <CampaignEditor initial={editing} signs={data.signs} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); load(); }} />}
      </Modal>
    </>
  );
}

/* ================= Templates ================= */

function TemplateEditor({ event, channel, tpl, onSaved, ready }) {
  const toast = useToast();
  const [t, setT] = useState(tpl);
  const [testTo, setTestTo] = useState('');
  const [busy, setBusy] = useState(false);
  useEffect(() => setT(tpl), [tpl]);
  const set = (k) => (e) => setT({ ...t, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value });
  const vars = Object.fromEntries(event.placeholders.map((p) => [p, SAMPLE[p] ?? p.toUpperCase()]));

  const save = async (reset = false) => {
    setBusy(true);
    try {
      await api('/admin/notify/templates', { method: 'POST', body: reset ? { event_key: event.key, channel, reset: true } : { event_key: event.key, channel, ...t } });
      toast(reset ? 'Back to the built-in text' : 'Template saved');
      onSaved();
    } catch (e) { toast(e.message, 'error'); } finally { setBusy(false); }
  };
  const test = async () => {
    try { const r = await api('/admin/notify/test', { method: 'POST', body: { event_key: event.key, channel, to: testTo } }); toast(r.message); } catch (e) { toast(e.message, 'error'); }
  };

  return (
    <div className="tpl-editor">
      <label className="toggle-row"><div><strong>Send by {CH_LABEL[channel]}</strong><small>{t.customized ? 'Customised' : 'Built-in text'}{channel === 'whatsapp' ? ' · needs a template approved by Meta' : ''}</small></div>
        <input type="checkbox" className="switch-input" checked={!!t.is_active} onChange={set('is_active')} /></label>
      {!ready[channel] && t.is_active && <p className="form-error small"><AlertTriangle size={14} /> {channel === 'push' ? 'Firebase is not set up yet (Settings tab) – push messages will be skipped.' : channel === 'whatsapp' ? 'WhatsApp is not connected (App Settings → Login methods).' : 'No SMTP server set – the server\'s mail() is used, which often lands in spam.'}</p>}
      {channel === 'whatsapp' ? (
        <>
          <div className="form-grid three">
            <label className="field"><span>Approved template name</span><input value={t.wa_template || ''} onChange={set('wa_template')} /></label>
            <label className="field"><span>Language code</span><input value={t.wa_lang || ''} onChange={set('wa_lang')} placeholder="en" /></label>
            <label className="field"><span>Variables in order</span><input value={t.wa_params || ''} onChange={set('wa_params')} placeholder="first_name,when" /></label>
          </div>
          <label className="field"><span>What the approved template says (for your reference)</span><textarea rows={3} value={t.body || ''} onChange={set('body')} /></label>
        </>
      ) : (
        <>
          <label className="field"><span>{channel === 'email' ? 'Subject' : 'Title'}</span><input value={t.subject || ''} onChange={set('subject')} /></label>
          <label className="field"><span>Message</span><textarea rows={channel === 'email' ? 8 : 3} value={t.body || ''} onChange={set('body')} /></label>
        </>
      )}
      <div className="placeholders">Placeholders: {event.placeholders.map((p) => <code key={p}>{`{{${p}}}`}</code>)}</div>
      {channel !== 'whatsapp' && (
        <div className="tpl-preview"><span className="field-label">Preview</span><b>{render(t.subject, vars)}</b><p>{render(t.body, vars)}</p></div>
      )}
      <div className="tpl-actions">
        {(channel === 'email' || channel === 'whatsapp') && (
          <div className="inline-field test-send">
            <input value={testTo} onChange={(e) => setTestTo(e.target.value)} placeholder={channel === 'email' ? 'Test to (default: your email)' : 'WhatsApp number for a test'} />
            <button type="button" className="btn btn-outline btn-sm" onClick={test}>Send test</button>
          </div>
        )}
        {t.customized && <button type="button" className="btn btn-outline btn-sm" disabled={busy} onClick={() => save(true)}><RotateCcw size={14} /> Reset to default</button>}
        <button type="button" className="btn btn-primary btn-sm" disabled={busy} onClick={() => save(false)}>{busy ? 'Saving…' : 'Save template'}</button>
      </div>
    </div>
  );
}

function Templates() {
  const toast = useToast();
  const [data, setData] = useState(null);
  const [sel, setSel] = useState(null);
  const [ch, setCh] = useState('email');
  const load = useCallback(() => { api('/admin/notify/templates').then(setData).catch((e) => toast(e.message, 'error')); }, [toast]);
  useEffect(() => { load(); }, [load]);
  const event = data?.events.find((e) => e.key === sel) || data?.events[0];
  const channels = event ? Object.keys(event.channels) : [];
  const channel = channels.includes(ch) ? ch : channels[0];
  if (!data) return <Spinner />;
  const ready = { email: data.email_smtp, whatsapp: data.whatsapp_ready, push: data.push_ready, inapp: true };
  const groups = [['user', 'App users'], ['astrologer', 'Astrologers']];
  return (
    <div className="tpl-layout">
      <nav className="tpl-list">
        {groups.map(([aud, label]) => (
          <div key={aud}>
            <span className="nav-sub dark">{label}</span>
            {data.events.filter((e) => e.audience === aud).map((e) => (
              <button key={e.key} className={event.key === e.key ? 'active' : ''} onClick={() => setSel(e.key)}>
                <span>{e.label}</span>
                <small>{Object.entries(e.channels).filter(([, t]) => t.is_active).map(([c]) => CH_LABEL[c]).join(' · ') || 'Off'}</small>
              </button>
            ))}
          </div>
        ))}
      </nav>
      <section className="panel tpl-main">
        <h3>{event.label}</h3>
        <p className="muted small">{event.category_label} · sent to {event.audience === 'user' ? 'app users' : 'astrologers'} · people can turn this category off in their notification preferences{event.category === 'account' ? ' (except account & security)' : ''}.</p>
        <div className="seg">
          {channels.map((c) => <button type="button" key={c} className={c === channel ? 'on' : ''} onClick={() => setCh(c)}>{CH_LABEL[c]} {event.channels[c].is_active ? <CheckCircle2 size={13} className="ok" /> : null}</button>)}
        </div>
        <TemplateEditor key={`${event.key}-${channel}`} event={event} channel={channel} tpl={event.channels[channel]} ready={ready} onSaved={load} />
      </section>
    </div>
  );
}

/* ================= Delivery reports ================= */

function Reports() {
  const toast = useToast();
  const [params, setParams] = useSearchParams();
  const [data, setData] = useState(null);
  const [busy, setBusy] = useState(false);
  const q = Object.fromEntries(params.entries());
  const setQ = (k, v) => { const p = new URLSearchParams(params); if (v) p.set(k, v); else p.delete(k); if (k !== 'page') p.delete('page'); setParams(p); };
  const key = params.toString();
  const load = useCallback(() => {
    api('/admin/notify/reports', { params: { days: 7, ...Object.fromEntries(new URLSearchParams(key)) } }).then(setData).catch((e) => toast(e.message, 'error'));
  }, [key, toast]);
  useEffect(() => { load(); }, [load]);

  const run = async (path, msg) => {
    setBusy(true);
    try { const r = await api(path, { method: 'POST' }); toast(msg(r)); load(); } catch (e) { toast(e.message, 'error'); } finally { setBusy(false); }
  };
  const maxDay = useMemo(() => Math.max(1, ...(data?.daily || []).map((d) => +d.sent + +d.failed)), [data]);

  if (!data) return <Spinner />;
  return (
    <>
      <div className="tab-head">
        <div className="report-filters">
          <select value={q.days || '7'} onChange={(e) => setQ('days', e.target.value)}>
            <option value="1">Last 24 hours</option><option value="7">Last 7 days</option><option value="30">Last 30 days</option><option value="90">Last 90 days</option>
          </select>
          <select value={q.channel || ''} onChange={(e) => setQ('channel', e.target.value)}><option value="">All channels</option>{CHANNELS.map(([k, l]) => <option key={k} value={k}>{l}</option>)}</select>
          <select value={q.status || ''} onChange={(e) => setQ('status', e.target.value)}><option value="">Any status</option>{['sent', 'queued', 'failed', 'skipped'].map((s) => <option key={s} value={s}>{s}</option>)}</select>
          <select value={q.event || ''} onChange={(e) => setQ('event', e.target.value)}><option value="">All messages</option>{data.events.map((e) => <option key={e.value} value={e.value}>{e.label}</option>)}</select>
          <input placeholder="Search recipient or title" defaultValue={q.q || ''} onKeyDown={(e) => e.key === 'Enter' && setQ('q', e.target.value.trim())} />
          {q.campaign_id && <button className="chip" onClick={() => setQ('campaign_id', '')}>Campaign #{q.campaign_id} ✕</button>}
        </div>
        <div className="head-actions">
          <button className="btn btn-outline" disabled={busy} onClick={() => run('/admin/notify/retry', (r) => `${r.requeued} failed messages queued again`)}><RotateCcw size={16} /> Retry failed</button>
          <button className="btn btn-primary" disabled={busy} onClick={() => run('/admin/notify/run', (r) => `Sent ${r.sent} · campaigns ${r.campaigns} · reminders ${r.reminders}`)}><Play size={16} /> Process queue now</button>
        </div>
      </div>
      <div className="report-cards">
        {CHANNELS.map(([k, l, Icon]) => {
          const s = data.summary[k] || {};
          const total = (s.sent || 0) + (s.failed || 0);
          return (
            <div key={k} className="report-card">
              <span><Icon size={16} /> {l}</span>
              <strong>{s.sent || 0}<small> sent</small></strong>
              <em>{total ? Math.round(((s.sent || 0) / total) * 100) : 100}% delivered · {s.failed || 0} failed · {s.skipped || 0} skipped{s.queued ? ` · ${s.queued} queued` : ''}</em>
            </div>
          );
        })}
      </div>
      <div className="report-grid">
        <section className="panel">
          <div className="panel-head"><h3>Per day</h3><span className="muted small">{data.queued} waiting in the queue · cron last ran {data.cron_last_run ? formatDate(data.cron_last_run, true) : 'never'}</span></div>
          <div className="day-bars">
            {data.daily.length === 0 && <p className="muted">Nothing sent in this period.</p>}
            {data.daily.map((d) => (
              <div key={d.d} title={`${d.d}: ${d.sent} sent, ${d.failed} failed`}>
                <span className="bar-stack"><i className="ok" style={{ height: `${(d.sent / maxDay) * 100}%` }} /><i className="bad" style={{ height: `${(d.failed / maxDay) * 100}%` }} /></span>
                <small>{new Date(d.d).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}</small>
              </div>
            ))}
          </div>
        </section>
        <section className="panel">
          <div className="panel-head"><h3>Why messages were not delivered</h3></div>
          {data.errors.length === 0 ? <p className="muted">No problems 🎉</p> : (
            <ul className="error-list">{data.errors.map((e) => <li key={e.error}><span>{e.error}</span><b>{e.n}</b></li>)}</ul>
          )}
        </section>
      </div>
      <div className="table-wrap">
        <table className="admin-table compact">
          <thead><tr><th>Time</th><th>Message</th><th>Person</th><th>Channel</th><th>To</th><th className="center">Status</th><th>Details</th></tr></thead>
          <tbody>
            {data.items.length === 0 && <tr><td colSpan="7" className="muted center">No messages match.</td></tr>}
            {data.items.map((r) => (
              <tr key={r.id}>
                <td><small>{formatDate(r.created_at, true)}</small></td>
                <td><strong>{r.title || '—'}</strong><small>{r.event_label}{r.campaign_id ? ` #${r.campaign_id}` : ''}</small></td>
                <td>{r.person || '—'}<small className="cap">{r.owner_type} #{r.owner_id}</small></td>
                <td>{CH_LABEL[r.channel]}</td>
                <td><small>{r.recipient || '—'}</small></td>
                <td className="center"><Status value={r.status} /></td>
                <td><small className={r.status === 'failed' ? 'warn' : 'muted'}>{r.error || (r.sent_at ? `Sent ${formatDate(r.sent_at, true)}` : r.send_after ? `Waiting till ${formatDate(r.send_after, true)}` : '')}</small></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <Pagination page={data.page} pages={data.pages} onChange={(n) => setQ('page', String(n))} />
    </>
  );
}

/* ================= Settings ================= */

function NotifySettings() {
  const toast = useToast();
  const [f, setF] = useState(null);
  const [busy, setBusy] = useState(false);
  const urlRef = useRef(null);
  useEffect(() => { api('/admin/notify/settings').then(setF).catch((e) => toast(e.message, 'error')); }, [toast]);
  if (!f) return <Spinner />;
  const set = (k) => (e) => setF({ ...f, [k]: e.target.type === 'checkbox' ? (e.target.checked ? '1' : '0') : e.target.value });
  const save = async (e) => {
    e.preventDefault();
    setBusy(true);
    try { setF(await api('/admin/notify/settings', { method: 'POST', body: f })); toast('Notification settings saved'); } catch (err) { toast(err.message, 'error'); } finally { setBusy(false); }
  };
  const on = (k) => f[k] === '1';
  return (
    <form onSubmit={save} className="settings-grid">
      <section className="panel form-panel">
        <h3><Smartphone size={18} /> Push notifications (Firebase)</h3>
        <p className="hint">Firebase console → create a project → Project settings. Add an Android app for each app (package names of the user and astrologer apps), then copy the values below. Free to use.</p>
        <div className="form-grid">
          <label className="field"><span>Project ID</span><input value={f.fcm_project_id} onChange={set('fcm_project_id')} placeholder="astrovani-12345" /></label>
          <label className="field"><span>Sender ID (Cloud Messaging)</span><input value={f.fcm_sender_id} onChange={set('fcm_sender_id')} placeholder="123456789012" /></label>
        </div>
        <label className="field"><span>Web API key</span><input value={f.fcm_api_key} onChange={set('fcm_api_key')} placeholder="AIza…" /></label>
        <div className="form-grid">
          <label className="field"><span>App ID – user app</span><input value={f.fcm_app_id_user} onChange={set('fcm_app_id_user')} placeholder="1:1234:android:abcd" /></label>
          <label className="field"><span>App ID – astrologer app</span><input value={f.fcm_app_id_astrologer} onChange={set('fcm_app_id_astrologer')} placeholder="1:1234:android:efgh" /></label>
        </div>
        <label className="field"><span>Service account JSON (Project settings → Service accounts → Generate new private key) {f.fcm_service_account_set && <small className="muted">· saved ({f.fcm_service_email})</small>}</span>
          <textarea rows={4} value={f.fcm_service_account} onChange={set('fcm_service_account')} placeholder={f.fcm_service_account_set ? 'Saved – paste a new file to replace it' : '{ "type": "service_account", … }'} />
        </label>
      </section>
      <section className="panel form-panel">
        <h3><CalendarClock size={18} /> Automatic messages</h3>
        <label className="toggle-row"><div><strong>Reminder a day before appointments</strong></div><input type="checkbox" className="switch-input" checked={on('notify_reminder_24h')} onChange={set('notify_reminder_24h')} /></label>
        <label className="toggle-row"><div><strong>Reminder 1 hour before appointments</strong></div><input type="checkbox" className="switch-input" checked={on('notify_reminder_1h')} onChange={set('notify_reminder_1h')} /></label>
        <label className="toggle-row"><div><strong>Daily horoscope</strong><small>For users who added their birth date</small></div><input type="checkbox" className="switch-input" checked={on('notify_horoscope_on')} onChange={set('notify_horoscope_on')} /></label>
        <label className="toggle-row"><div><strong>Birthday wishes</strong></div><input type="checkbox" className="switch-input" checked={on('notify_birthday_on')} onChange={set('notify_birthday_on')} /></label>
        <label className="field"><span>Send daily horoscope & birthday wishes at</span><input type="time" value={f.notify_horoscope_time} onChange={set('notify_horoscope_time')} /></label>
        <h4>Quiet hours &amp; limits</h4>
        <div className="form-grid">
          <label className="field"><span>Quiet hours from</span><input type="time" value={f.notify_quiet_start} onChange={set('notify_quiet_start')} /></label>
          <label className="field"><span>until</span><input type="time" value={f.notify_quiet_end} onChange={set('notify_quiet_end')} /></label>
        </div>
        <p className="hint">Promotions, festival messages, horoscopes and live alerts by push / WhatsApp wait until quiet hours end. Chats, calls, bookings and payments always go immediately.</p>
        <label className="field"><span>Max promotions per person per week</span><input type="number" min="1" max="14" value={f.notify_promo_cap} onChange={set('notify_promo_cap')} /></label>
      </section>
      <section className="panel form-panel span-all">
        <h3><Settings2 size={18} /> Scheduler (cron)</h3>
        <p className="hint">Scheduled campaigns, reminders and the daily horoscope need a cron job every 5 minutes. On Hostinger: hPanel → Advanced → Cron Jobs → “Custom” → every 5 minutes, command:</p>
        <div className="inline-field"><input readOnly value={f.cron_cli} onFocus={(e) => e.target.select()} /></div>
        <p className="hint">Or let an online cron service open this secret URL every 5 minutes:</p>
        <div className="inline-field">
          <input readOnly ref={urlRef} value={f.cron_url} onFocus={(e) => e.target.select()} />
          <button type="button" className="btn btn-outline btn-sm" onClick={() => { navigator.clipboard?.writeText(f.cron_url); toast('Copied'); }}>Copy</button>
        </div>
        <p className="hint">WhatsApp read receipts (for open rates): Meta app → WhatsApp → Configuration → Webhook. Callback URL and verify token below; subscribe to <b>messages</b>.</p>
        <div className="inline-field"><input readOnly value={f.whatsapp_webhook_url} onFocus={(e) => e.target.select()} /><input readOnly value={f.whatsapp_webhook_token} onFocus={(e) => e.target.select()} /></div>
        <p className="muted small">{f.cron_last_run ? `Last run: ${formatDate(f.cron_last_run, true)}` : 'The scheduler has not run yet.'} · Email: {f.email_smtp ? 'SMTP connected' : 'server mail() (set SMTP in App Settings → Login methods)'} · WhatsApp: {f.whatsapp_ready ? 'connected' : 'not connected (App Settings → Login methods)'}</p>
      </section>
      <div className="span-all"><button className="btn btn-primary" disabled={busy}>{busy ? 'Saving…' : 'Save settings'}</button></div>
    </form>
  );
}

/* ================= page ================= */

const TABS = [
  ['campaigns', 'Campaigns', Megaphone, Campaigns],
  ['templates', 'Templates', FileText, Templates],
  ['reports', 'Delivery Reports', BarChart3, Reports],
  ['settings', 'Settings', Settings2, NotifySettings],
];

export default function Notifications() {
  const { tab = 'campaigns' } = useParams();
  const current = TABS.find(([k]) => k === tab) || TABS[0];
  usePageTitle(`Notifications · ${current[1]}`);
  const Body = current[3];
  return (
    <div className="notify-page">
      <div className="admin-page-head">
        <div>
          <h1><Sparkles size={22} /> Notifications</h1>
          <p className="muted">Email, WhatsApp, push and in-app messages: automatic events, campaigns and delivery reports.</p>
        </div>
      </div>
      <div className="page-tabs">
        {TABS.map(([k, l, Icon]) => <NavLink key={k} to={`/admin/notifications/${k}`} className={k === current[0] ? 'active' : ''}><Icon size={16} /> {l}</NavLink>)}
      </div>
      <Body />
    </div>
  );
}
