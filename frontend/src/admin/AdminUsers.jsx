import { useCallback, useEffect, useMemo, useState } from 'react';
import { useOutletContext } from 'react-router-dom';
import { Plus, Edit3, Trash2, ShieldCheck, UserCog } from 'lucide-react';
import { api } from '../api';
import { Modal, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

const EMPTY = { name: '', email: '', password: '', role: 'sub', permissions: [], is_active: true };

/** Groups modules for the permission picker, in the order the sidebar shows them. */
function groupModules(modules) {
  const order = ['General', 'User & Astrologer', 'Consultations', 'Wallet & Payments', 'Astrovani Store', 'Marketing & Support'];
  const groups = {};
  modules.forEach((m) => { (groups[m.group] = groups[m.group] || []).push(m); });
  const names = Object.keys(groups).sort((a, b) => {
    const ia = order.indexOf(a); const ib = order.indexOf(b);
    if (a === 'Settings & System') return 1;
    if (b === 'Settings & System') return -1;
    return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib);
  });
  return names.map((g) => [g, groups[g]]);
}

function AdminForm({ initial, modules, onSaved, onClose }) {
  const toast = useToast();
  const [form, setForm] = useState(() => (initial?.id ? { ...EMPTY, ...initial, password: '', permissions: initial.role === 'super' ? [] : initial.permissions } : EMPTY));
  const [busy, setBusy] = useState(false);
  const groups = useMemo(() => groupModules(modules), [modules]);
  const set = (k) => (e) => setForm({ ...form, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value });
  const has = (k) => form.permissions.includes(k);
  const toggle = (k) => setForm((f) => ({ ...f, permissions: has(k) ? f.permissions.filter((x) => x !== k) : [...f.permissions, k] }));
  const toggleGroup = (list, on) => setForm((f) => {
    const keys = list.map((m) => m.key);
    return { ...f, permissions: on ? [...new Set([...f.permissions, ...keys])] : f.permissions.filter((x) => !keys.includes(x)) };
  });

  const save = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      const saved = await api(initial?.id ? `/admin/admins/${initial.id}` : '/admin/admins', { method: 'POST', body: form });
      toast(initial?.id ? 'Admin updated' : 'Admin created – share the email and password with them');
      onSaved(saved);
    } catch (err) { toast(err.message, 'error'); } finally { setBusy(false); }
  };

  return (
    <form onSubmit={save}>
      <div className="form-grid">
        <label className="field"><span>Name *</span><input required value={form.name} onChange={set('name')} /></label>
        <label className="field"><span>Login email *</span><input required type="email" value={form.email} onChange={set('email')} /></label>
        <label className="field"><span>{initial?.id ? 'New password (leave blank to keep)' : 'Password * (min 8 characters)'}</span>
          <input type="password" autoComplete="new-password" minLength={8} required={!initial?.id} value={form.password} onChange={set('password')} /></label>
        <label className="field"><span>Role</span>
          <select value={form.role} onChange={set('role')}>
            <option value="sub">Sub admin – only the modules ticked below</option>
            <option value="super">Super admin – full access, can manage admins</option>
          </select>
        </label>
      </div>
      <label className="toggle-row"><div><strong>Active</strong><small>Turn off to block this admin from logging in</small></div>
        <input type="checkbox" className="switch-input" checked={form.is_active} onChange={set('is_active')} /></label>

      {form.role === 'sub' ? (
        <div className="perm-picker">
          <div className="perm-head">
            <h4>Module access</h4>
            <span className="muted">{form.permissions.length} selected</span>
            <button type="button" className="btn btn-outline btn-sm" onClick={() => setForm({ ...form, permissions: modules.map((m) => m.key) })}>Select all</button>
            <button type="button" className="btn btn-outline btn-sm" onClick={() => setForm({ ...form, permissions: [] })}>Clear</button>
          </div>
          {groups.map(([group, list]) => {
            const all = list.every((m) => has(m.key));
            return (
              <fieldset key={group} className="perm-group">
                <legend>
                  <label><input type="checkbox" checked={all} onChange={() => toggleGroup(list, !all)} /> {group}</label>
                </legend>
                {list.map((m) => (
                  <label key={m.key} className={`perm-item ${has(m.key) ? 'on' : ''}`}>
                    <input type="checkbox" checked={has(m.key)} onChange={() => toggle(m.key)} /> {m.label}
                  </label>
                ))}
              </fieldset>
            );
          })}
        </div>
      ) : (
        <p className="hint"><ShieldCheck size={15} /> Super admins can open every module, read all chats and create or remove other admins.</p>
      )}
      <div className="modal-actions">
        <button type="button" className="btn btn-outline" onClick={onClose}>Cancel</button>
        <button className="btn btn-primary" disabled={busy}>{busy ? 'Saving…' : initial?.id ? 'Save changes' : 'Create admin'}</button>
      </div>
    </form>
  );
}

export default function AdminUsers() {
  usePageTitle('Admin Users & Roles');
  const toast = useToast();
  const { admin: me } = useOutletContext();
  const [data, setData] = useState(null);
  const [editing, setEditing] = useState(null);

  const load = useCallback(() => { api('/admin/admins').then(setData).catch((e) => toast(e.message, 'error')); }, [toast]);
  useEffect(() => { load(); }, [load]);

  const remove = async (a) => {
    if (!window.confirm(`Delete admin ${a.name}? They will be logged out and cannot log in again.`)) return;
    try { await api(`/admin/admins/${a.id}`, { method: 'DELETE' }); toast('Admin deleted'); load(); } catch (e) { toast(e.message, 'error'); }
  };

  const labelOf = (key) => data?.modules.find((m) => m.key === key)?.label || key;

  return (
    <div>
      <div className="admin-page-head">
        <div>
          <h1>Admin Users &amp; Roles</h1>
          <p className="muted">Create sub admins and choose exactly which modules each one can open. Only super admins see this page.</p>
        </div>
        <button className="btn btn-primary" onClick={() => setEditing({})}><Plus size={18} /> Add Admin</button>
      </div>
      {!data ? <Spinner /> : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead><tr><th>Admin</th><th>Role</th><th>Access</th><th className="center">Status</th><th>Last login</th><th /></tr></thead>
            <tbody>
              {data.items.map((a) => (
                <tr key={a.id} className={!a.is_active ? 'row-muted' : ''}>
                  <td>
                    <div className="table-prop">
                      <div className="avatar">{a.name.charAt(0)}</div>
                      <div><strong>{a.name} {a.id === me.id && <small className="muted">(you)</small>}</strong><small>{a.email}</small></div>
                    </div>
                  </td>
                  <td><span className={`status ${a.role === 'super' ? 'status-available' : 'status-reserved'}`}>{a.role === 'super' ? 'Super admin' : 'Sub admin'}</span></td>
                  <td className="perm-summary">
                    {a.role === 'super' ? <span className="muted">Everything</span> : (
                      <>
                        {a.permissions.slice(0, 4).map((p) => <span key={p} className="chip">{labelOf(p)}</span>)}
                        {a.permissions.length > 4 && <span className="chip">+{a.permissions.length - 4} more</span>}
                      </>
                    )}
                  </td>
                  <td className="center"><span className={`status ${a.is_active ? 'status-available' : 'status-rented'}`}>{a.is_active ? 'Active' : 'Disabled'}</span></td>
                  <td><small>{a.last_login_at ? formatDate(a.last_login_at, true) : 'Never'}</small></td>
                  <td className="actions">
                    <button className="icon-btn" onClick={() => setEditing(a)} title="Edit"><Edit3 size={17} /></button>
                    {a.id !== me.id && <button className="icon-btn danger" onClick={() => remove(a)} title="Delete"><Trash2 size={17} /></button>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <Modal open={!!editing} onClose={() => setEditing(null)} title={editing?.id ? <><UserCog size={18} /> Edit {editing.name}</> : 'Add Admin'} wide>
        {editing && data && <AdminForm initial={editing} modules={data.modules} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); load(); }} />}
      </Modal>
    </div>
  );
}
