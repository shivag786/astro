import { useCallback, useEffect, useState } from 'react';
import { Edit3, Plus, Save, Trash2, Gift, AlertTriangle, CheckCircle2 } from 'lucide-react';
import { api } from '../api';
import { Modal, Spinner } from '../components/Common';
import { useSettings, usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';

const EMPTY_PKG = { name: '', description: '', price: '', chat_minutes: '', call_minutes: '', validity_days: 30, is_active: true, sort_order: 0 };

export default function Plans() {
  usePageTitle('Plans & Pricing');
  const toast = useToast();
  const { settings } = useSettings();
  const [cfg, setCfg] = useState(null);
  const [pkgs, setPkgs] = useState(null);
  const [editing, setEditing] = useState(null);

  const load = useCallback(() => {
    api('/admin/app-settings').then(setCfg).catch((e) => toast(e.message, 'error'));
    api('/admin/packages').then((r) => setPkgs(r.items)).catch((e) => toast(e.message, 'error'));
  }, [toast]);
  useEffect(() => { load(); }, [load]);

  if (!cfg || !pkgs) return <Spinner />;
  const set = (k) => (e) => setCfg({ ...cfg, [k]: e.target.type === 'checkbox' ? (e.target.checked ? '1' : '0') : e.target.value });

  const saveSettings = async (e) => {
    e.preventDefault();
    try {
      const r = await api('/admin/app-settings', { method: 'POST', body: cfg });
      setCfg(r);
      toast('App settings saved');
    } catch (err) { toast(err.message, 'error'); }
  };

  const savePkg = async (e) => {
    e.preventDefault();
    try {
      await api(editing.id ? `/admin/packages/${editing.id}` : '/admin/packages', { method: 'POST', body: { ...editing, is_active: editing.is_active ? 1 : 0 } });
      toast('Package saved');
      setEditing(null);
      load();
    } catch (err) { toast(err.message, 'error'); }
  };

  const removePkg = async (p) => {
    if (!window.confirm(`Delete package "${p.name}"?`)) return;
    try { await api(`/admin/packages/${p.id}`, { method: 'DELETE' }); toast('Package deleted'); load(); } catch (err) { toast(err.message, 'error'); }
  };

  const free = cfg.consult_free_mode === '1';
  const cur = settings.currency_symbol;

  return (
    <div>
      <div className="admin-page-head">
        <div>
          <h1>Plans &amp; Pricing</h1>
          <p className="muted">Astrology app settings: free mode now, packages later.</p>
        </div>
      </div>

      <form className="panel form-panel" onSubmit={saveSettings}>
        <h3>App settings</h3>
        <div className={`mode-banner ${free ? 'free' : 'paid'}`}>
          {free ? <Gift size={22} /> : <AlertTriangle size={22} />}
          <div>
            <strong>{free ? 'FREE MODE is ON — chat and calls are free, NO money is taken from wallets' : 'PAID MODE — chat and calls are charged from the user’s wallet'}</strong>
            <small>{free
              ? 'Turn this off to start charging: each astrologer’s own per-minute rate (set in the Astrologer app or Astrologer Management) is deducted from the wallet when the chat / call ends.'
              : 'Order used: free trial minutes → package minutes → wallet at the astrologer’s per-minute rate. A chat ends by itself when the balance runs out; users see what was deducted.'}</small>
          </div>
          <input type="checkbox" className="switch-input" checked={free} onChange={set('consult_free_mode')} />
        </div>
        <div className="form-grid">
          <label className="field"><span>App name</span><input value={cfg.app_name} onChange={set('app_name')} /></label>
          <label className="field"><span>Support phone (shown in app)</span><input value={cfg.app_support_phone} onChange={set('app_support_phone')} placeholder={settings.contact_phone} /></label>
          <label className="field"><span>Free trial minutes per user (paid mode)</span><input type="number" min="0" value={cfg.free_trial_minutes} onChange={set('free_trial_minutes')} /></label>
          <label className="field"><span>Auto-end chat after idle (minutes)</span><input type="number" min="1" value={cfg.chat_idle_minutes} onChange={set('chat_idle_minutes')} /></label>
          <label className="field"><span>Max video call length (minutes)</span><input type="number" min="1" value={cfg.max_call_minutes} onChange={set('max_call_minutes')} /></label>
        </div>
        <div className={`mode-banner small ${cfg.agora_configured ? 'ok' : 'paid'}`}>
          {cfg.agora_configured ? <CheckCircle2 size={18} /> : <AlertTriangle size={18} />}
          <div>
            <strong>{cfg.agora_configured ? 'Video calling is configured (Agora)' : 'Video calling is not configured yet'}</strong>
            <small>{cfg.agora_configured
              ? (cfg.agora_token_enabled ? 'Secure token mode is enabled.' : 'Running in App-ID-only mode. Enable an App Certificate in Agora for production.')
              : 'Add your Agora App ID (and App Certificate) in api/config.php to enable video calls.'}</small>
          </div>
        </div>
        <button className="btn btn-primary"><Save size={17} /> Save settings</button>
      </form>

      <div className="admin-page-head" style={{ marginTop: 28 }}>
        <div>
          <h2 style={{ margin: 0 }}>Packages</h2>
          <p className="muted">{free ? 'Prepare your packages now — they become available to users when free mode is turned off.' : 'Active packages are shown to users in the app.'}</p>
        </div>
        <button className="btn btn-primary" onClick={() => setEditing({ ...EMPTY_PKG })}><Plus size={18} /> New package</button>
      </div>

      {pkgs.length === 0 ? <div className="empty-state">No packages yet.</div> : (
        <div className="package-grid">
          {pkgs.map((p) => (
            <div key={p.id} className={`package-card ${p.is_active ? '' : 'inactive'}`}>
              <div className="package-top">
                <h3>{p.name}</h3>
                {!p.is_active && <span className="status status-rented">inactive</span>}
              </div>
              <div className="package-price">{cur}{p.price}</div>
              <ul>
                <li>{p.chat_minutes} minutes chat</li>
                <li>{p.call_minutes} minutes video call</li>
                <li>Valid {p.validity_days} days</li>
              </ul>
              {p.description && <p className="muted">{p.description}</p>}
              <div className="package-foot">
                <small>{p.sold} given/sold</small>
                <div>
                  <button className="icon-btn" onClick={() => setEditing(p)}><Edit3 size={17} /></button>
                  <button className="icon-btn danger" onClick={() => removePkg(p)}><Trash2 size={17} /></button>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      <Modal open={Boolean(editing)} onClose={() => setEditing(null)} title={editing?.id ? 'Edit package' : 'New package'}>
        {editing && (
          <form className="enquiry-form" onSubmit={savePkg}>
            <label className="field"><span>Name *</span><input required value={editing.name} onChange={(e) => setEditing({ ...editing, name: e.target.value })} /></label>
            <div className="form-grid">
              <label className="field"><span>Price ({cur})</span><input type="number" min="0" step="any" value={editing.price} onChange={(e) => setEditing({ ...editing, price: e.target.value })} /></label>
              <label className="field"><span>Validity (days)</span><input type="number" min="1" value={editing.validity_days} onChange={(e) => setEditing({ ...editing, validity_days: e.target.value })} /></label>
              <label className="field"><span>Chat minutes</span><input type="number" min="0" value={editing.chat_minutes} onChange={(e) => setEditing({ ...editing, chat_minutes: e.target.value })} /></label>
              <label className="field"><span>Video minutes</span><input type="number" min="0" value={editing.call_minutes} onChange={(e) => setEditing({ ...editing, call_minutes: e.target.value })} /></label>
            </div>
            <label className="field"><span>Description</span><input value={editing.description || ''} onChange={(e) => setEditing({ ...editing, description: e.target.value })} /></label>
            <label className="toggle-row"><div><strong>Active</strong><small>Show in app (when paid mode is on)</small></div>
              <input type="checkbox" className="switch-input" checked={Boolean(editing.is_active)} onChange={(e) => setEditing({ ...editing, is_active: e.target.checked })} /></label>
            <button className="btn btn-primary btn-block">Save package</button>
          </form>
        )}
      </Modal>
    </div>
  );
}
