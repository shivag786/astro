import { Fragment, useCallback, useEffect, useState } from 'react';
import { NavLink, useParams } from 'react-router-dom';
import { ShieldCheck, ScrollText, CheckCircle2, AlertTriangle, LogOut, Trash2, Search } from 'lucide-react';
import { api } from '../api';
import { Pagination, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

function device(ua) {
  if (!ua) return '—';
  const os = /Windows/.test(ua) ? 'Windows' : /Android/.test(ua) ? 'Android' : /iPhone|iPad/.test(ua) ? 'iOS' : /Mac OS/.test(ua) ? 'Mac' : /Linux/.test(ua) ? 'Linux' : '';
  const br = /Edg\//.test(ua) ? 'Edge' : /Chrome\//.test(ua) ? 'Chrome' : /Firefox\//.test(ua) ? 'Firefox' : /Safari\//.test(ua) ? 'Safari' : '';
  return [br, os].filter(Boolean).join(' on ') || ua.slice(0, 40);
}

function SecurityTab() {
  const toast = useToast();
  const [d, setD] = useState(null);
  const [allow, setAllow] = useState('');
  const load = useCallback(() => api('/admin/security').then((r) => { setD(r); setAllow(r.settings.admin_ip_allowlist); }).catch((e) => toast(e.message, 'error')), [toast]);
  useEffect(() => { load(); }, [load]);
  if (!d) return <Spinner />;

  const post = async (path, body, msg) => {
    try { const r = await api(path, { method: 'POST', body }); setD(r); setAllow(r.settings.admin_ip_allowlist); if (msg) toast(msg); } catch (e) { toast(e.message, 'error'); }
  };
  const passed = d.checks.filter((c) => c.ok).length;

  return (
    <>
      <section className="panel">
        <div className="panel-head"><h3><ShieldCheck size={17} /> Security checks</h3><span className={passed === d.checks.length ? 'ok-text' : 'warn-text'}>{passed} of {d.checks.length} OK</span></div>
        <ul className="sec-checks">
          {d.checks.map((c) => (
            <li key={c.label} className={c.ok ? 'ok' : 'warn'}>
              {c.ok ? <CheckCircle2 size={18} /> : <AlertTriangle size={18} />}
              <div><strong>{c.label}</strong>{!c.ok && <small>{c.fix}</small>}</div>
            </li>
          ))}
        </ul>
      </section>

      <div className="settings-grid">
        <section className="panel form-panel">
          <h3>Login codes</h3>
          <label className="toggle-row">
            <div><strong>OTP test mode</strong><small>Shows the login / email code inside the app. Only for testing before SMS / WhatsApp OTP is set up — anyone could sign in as anyone while this is on.</small></div>
            <input type="checkbox" className="switch-input" checked={d.settings.otp_test_mode} onChange={(e) => post('/admin/security/settings', { otp_test_mode: e.target.checked ? '1' : '0' }, e.target.checked ? 'OTP test mode is ON' : 'OTP test mode is off')} />
          </label>
          {d.debug && <p className="form-error small">Debug mode is on in api/config.php — codes and error details are visible. Turn it off on the live server.</p>}
          <p className="hint">Also protected: max 5 OTPs per number per hour, 5 wrong tries per code, and logins lock for 15 minutes after repeated wrong passwords.</p>
        </section>
        <section className="panel form-panel">
          <h3>Admin panel access</h3>
          <label className="field">
            <span>Allowed IP addresses (optional)</span>
            <textarea rows={3} value={allow} onChange={(e) => setAllow(e.target.value)} placeholder="Leave empty to allow everywhere. e.g. 49.36.12.7, 103.21." />
          </label>
          <p className="hint">Your IP now: <b>{d.your_ip}</b>. A value ending in "." or "*" allows a whole range. Your own IP must be in the list.</p>
          <button className="btn btn-primary" onClick={() => post('/admin/security/settings', { admin_ip_allowlist: allow }, 'Saved')}>Save allowed IPs</button>
        </section>
      </div>

      <section className="panel">
        <div className="panel-head">
          <h3>Signed-in admin sessions</h3>
          <button className="btn btn-outline btn-sm" onClick={() => window.confirm('Sign out every other admin session (yours stays)?') && post('/admin/security/logout-others', null, 'Other sessions signed out')}><LogOut size={15} /> Sign out all others</button>
        </div>
        <div className="table-wrap flat">
          <table className="admin-table">
            <thead><tr><th>Admin</th><th>Device</th><th>IP</th><th>Last active</th><th>Signed in</th><th /></tr></thead>
            <tbody>
              {d.sessions.map((s) => (
                <tr key={s.id}>
                  <td><strong>{s.admin}</strong><small>{s.email}</small></td>
                  <td>{device(s.device)}</td>
                  <td>{s.ip || '—'}</td>
                  <td>{formatDate(s.last_used_at, true)}</td>
                  <td>{formatDate(s.created_at, true)}</td>
                  <td className="actions">{s.current ? <span className="status status-available">This session</span>
                    : <button className="btn btn-outline btn-sm" onClick={() => post(`/admin/security/sessions/${s.id}/revoke`, null, 'Session signed out')}><Trash2 size={14} /> Sign out</button>}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      <section className="panel">
        <div className="panel-head"><h3>Failed sign-ins (7 days)</h3></div>
        {d.failed_logins.length === 0 ? <p className="muted small-pad">No failed sign-ins. 👍</p> : (
          <ul className="kv an-kv">{d.failed_logins.map((f, i) => <li key={i}><span>{f.email || '—'} · {f.ip}</span><b>{f.action} · {formatDate(f.at, true)}</b></li>)}</ul>
        )}
      </section>
    </>
  );
}

function AuditTab() {
  const toast = useToast();
  const [f, setF] = useState({ admin_id: '', section: '', q: '', from: '', to: '', page: 1 });
  const [q, setQ] = useState('');
  const [d, setD] = useState(null);
  const [open, setOpen] = useState(null);
  useEffect(() => { api('/admin/audit', { params: f }).then(setD).catch((e) => toast(e.message, 'error')); }, [f, toast]);
  const set = (k) => (e) => setF({ ...f, [k]: e.target.value, page: 1 });
  return (
    <>
      <div className="toolbar">
        <form className="search-box" onSubmit={(e) => { e.preventDefault(); setF({ ...f, q, page: 1 }); }}>
          <Search size={16} /><input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search action, admin, IP, details…" />
        </form>
        <select value={f.admin_id} onChange={set('admin_id')}><option value="">All admins</option>{d?.admins.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}</select>
        <select value={f.section} onChange={set('section')}><option value="">All sections</option>{d?.sections.map((s) => <option key={s} value={s}>{s.replace(/[-_]/g, ' ')}</option>)}</select>
        <input type="date" value={f.from} onChange={set('from')} /><input type="date" value={f.to} onChange={set('to')} />
      </div>
      {!d ? <Spinner /> : d.items.length === 0 ? <div className="empty-state big"><ScrollText size={34} /><h3>Nothing recorded yet</h3><p>Every change made in the admin panel appears here.</p></div> : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead><tr><th>When</th><th>Admin</th><th>What</th><th>IP</th><th className="center">Result</th></tr></thead>
            <tbody>
              {d.items.map((r) => (
                <Fragment key={r.id}>
                  <tr className="clickable" onClick={() => setOpen(open === r.id ? null : r.id)}>
                    <td><small>{formatDate(r.at, true)}</small></td>
                    <td>{r.admin || '—'}</td>
                    <td><strong>{r.action}</strong><small className="muted">{r.method} {r.path}</small></td>
                    <td><small>{r.ip}</small></td>
                    <td className="center"><span className={`status status-${r.status < 400 ? 'available' : 'rented'}`}>{r.status < 400 ? 'Done' : r.status}</span></td>
                  </tr>
                  {open === r.id && (
                    <tr className="audit-details"><td colSpan={5}>
                      {r.details ? <dl>{Object.entries(r.details).map(([k, v]) => <div key={k}><dt>{k}</dt><dd>{String(v)}</dd></div>)}</dl> : <span className="muted">No details.</span>}
                      <small className="muted">{device(r.device)}</small>
                    </td></tr>
                  )}
                </Fragment>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {d && <Pagination page={d.page} pages={d.pages} onChange={(n) => setF({ ...f, page: n })} />}
    </>
  );
}

const TABS = [['security', 'Security', ShieldCheck, SecurityTab], ['audit', 'Audit log', ScrollText, AuditTab]];

/** Super admin: security checks, login protection, admin sessions, IP allowlist and the audit log of every admin change. */
export default function Security() {
  const { tab = 'security' } = useParams();
  const current = TABS.find(([k]) => k === tab) || TABS[0];
  usePageTitle(current[1]);
  const Body = current[3];
  return (
    <div className="notify-page analytics-page">
      <div className="admin-page-head">
        <div><h1><ShieldCheck size={22} /> Security &amp; Audit</h1><p className="muted">Login protection, admin sessions and a record of every change made in the admin panel.</p></div>
      </div>
      <div className="page-tabs">{TABS.map(([k, l, Icon]) => <NavLink key={k} to={`/admin/security/${k}`} className={k === current[0] ? 'active' : ''}><Icon size={16} /> {l}</NavLink>)}</div>
      <Body />
    </div>
  );
}
