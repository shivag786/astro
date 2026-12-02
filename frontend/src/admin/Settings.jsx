import { useEffect, useState } from 'react';
import { useOutletContext } from 'react-router-dom';
import { Save, Upload, Trash2, Palette, Globe, Phone, UserCog } from 'lucide-react';
import { api, imgUrl } from '../api';
import { Spinner } from '../components/Common';
import { useSettings, usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { can } from './access';

const COLORS = ['#4f46e5', '#2563eb', '#0d9488', '#059669', '#d97706', '#dc2626', '#db2777', '#7c3aed', '#0f172a'];

function ImageField({ label, hint, name, current, file, onFile, onRemove, removed, shape = 'wide' }) {
  const preview = file ? URL.createObjectURL(file) : !removed && current ? imgUrl(current) : '';
  return (
    <div className="image-field">
      <span className="field-label">{label}</span>
      <div className={`image-preview ${shape}`}>
        {preview ? <img src={preview} alt={label} /> : <span className="muted">No image</span>}
      </div>
      <div className="image-field-actions">
        <label className="btn btn-outline btn-sm">
          <Upload size={15} /> Upload
          <input type="file" hidden accept="image/png,image/jpeg,image/webp,image/gif,image/x-icon"
            onChange={(e) => e.target.files[0] && onFile(name, e.target.files[0])} />
        </label>
        {preview && <button type="button" className="btn btn-danger-ghost btn-sm" onClick={() => onRemove(name)}><Trash2 size={15} /> Remove</button>}
      </div>
      {hint && <small className="hint">{hint}</small>}
    </div>
  );
}

export default function Settings() {
  usePageTitle('Settings');
  const toast = useToast();
  const { admin, setAdmin } = useOutletContext();
  const { update } = useSettings();
  const [form, setForm] = useState(null);
  const [files, setFiles] = useState({});
  const [removed, setRemoved] = useState({});
  const [busy, setBusy] = useState(false);
  const [account, setAccount] = useState({ name: admin.name, email: admin.email, current_password: '', new_password: '', confirm: '' });

  const branding = can(admin, 'branding');

  useEffect(() => {
    if (branding) api('/settings').then(setForm).catch((e) => toast(e.message, 'error'));
  }, [toast, branding]);

  if (branding && !form) return <Spinner />;

  const set = (k) => (e) => setForm((f) => ({ ...f, [k]: e.target.value }));
  const onFile = (k, file) => { setFiles((f) => ({ ...f, [k]: file })); setRemoved((r) => ({ ...r, [k]: false })); };
  const onRemove = (k) => { setFiles((f) => ({ ...f, [k]: null })); setRemoved((r) => ({ ...r, [k]: true })); };

  const save = async (e) => {
    e.preventDefault();
    setBusy(true);
    const fd = new FormData();
    Object.entries(form).forEach(([k, v]) => { if (!['logo', 'favicon', 'hero_image'].includes(k)) fd.append(k, v ?? ''); });
    Object.entries(files).forEach(([k, f]) => f && fd.append(k, f));
    Object.entries(removed).forEach(([k, r]) => r && fd.append(`remove_${k}`, '1'));
    try {
      const saved = await api('/admin/settings', { method: 'POST', body: fd });
      setForm(saved);
      setFiles({});
      setRemoved({});
      update(saved);
      toast('Settings saved — changes are live on the website');
    } catch (err) {
      toast(err.message, 'error');
    } finally {
      setBusy(false);
    }
  };

  const saveAccount = async (e) => {
    e.preventDefault();
    if (account.new_password && account.new_password !== account.confirm) return toast('New passwords do not match', 'error');
    try {
      const res = await api('/admin/account', { method: 'POST', body: account });
      setAdmin(res.admin);
      setAccount((a) => ({ ...a, current_password: '', new_password: '', confirm: '' }));
      toast('Account updated');
    } catch (err) { toast(err.message, 'error'); }
  };

  return (
    <div className="settings-page">
      {branding && (
      <form onSubmit={save}>
        <div className="admin-page-head">
          <div>
            <h1>Website Settings</h1>
            <p className="muted">Change your website name, logo, colours, contact details and homepage text.</p>
          </div>
          <button className="btn btn-primary" disabled={busy}><Save size={18} /> {busy ? 'Saving…' : 'Save changes'}</button>
        </div>

        <div className="settings-grid">
          <section className="panel form-panel">
            <h3><Globe size={18} /> Branding</h3>
            <label className="field">
              <span>Website name *</span>
              <input required value={form.site_name || ''} onChange={set('site_name')} />
            </label>
            <label className="field">
              <span>Tagline</span>
              <input value={form.tagline || ''} onChange={set('tagline')} />
            </label>
            <div className="form-grid">
              <ImageField label="Logo" name="logo" current={form.logo} file={files.logo} removed={removed.logo}
                onFile={onFile} onRemove={onRemove} hint="PNG with transparent background works best. Without a logo, an icon is shown." />
              <ImageField label="Favicon (browser tab icon)" name="favicon" current={form.favicon} file={files.favicon} removed={removed.favicon}
                onFile={onFile} onRemove={onRemove} shape="square" hint="Square image, e.g. 64×64. Falls back to the logo." />
            </div>
          </section>

          <section className="panel form-panel">
            <h3><Palette size={18} /> Theme colour</h3>
            <div className="color-row">
              {COLORS.map((c) => (
                <button type="button" key={c} className={`color-swatch ${form.brand_color === c ? 'active' : ''}`} style={{ background: c }}
                  onClick={() => setForm({ ...form, brand_color: c })} aria-label={c} />
              ))}
              <label className="color-custom">
                <input type="color" value={form.brand_color || '#4f46e5'} onChange={set('brand_color')} />
                <span>{form.brand_color}</span>
              </label>
            </div>
            <div className="brand-preview" style={{ '--brand': form.brand_color }}>
              <button type="button" className="btn btn-primary btn-sm">Primary button</button>
              <span className="badge badge-rent">For Rent</span>
              <a href="#preview" onClick={(e) => e.preventDefault()}>Link colour</a>
            </div>
            <label className="field">
              <span>Currency symbol</span>
              <input value={form.currency_symbol || ''} onChange={set('currency_symbol')} maxLength={5} style={{ maxWidth: 120 }} />
            </label>
          </section>

          <section className="panel form-panel">
            <h3><Phone size={18} /> Admin contact details</h3>
            <p className="hint">Shown in the header, footer, contact page and chatbot. Each property can have its own number too.</p>
            <div className="form-grid">
              <label className="field"><span>Phone number</span><input value={form.contact_phone || ''} onChange={set('contact_phone')} /></label>
              <label className="field"><span>WhatsApp (with country code, digits only)</span><input value={form.whatsapp || ''} onChange={set('whatsapp')} placeholder="919876543210" /></label>
              <label className="field"><span>Email</span><input type="email" value={form.contact_email || ''} onChange={set('contact_email')} /></label>
              <label className="field"><span>Office hours</span><input value={form.office_hours || ''} onChange={set('office_hours')} /></label>
            </div>
            <label className="field"><span>Office address</span><textarea rows={2} value={form.address || ''} onChange={set('address')} /></label>
          </section>

        </div>
        <div className="sticky-save">
          <button className="btn btn-primary btn-lg" disabled={busy}><Save size={18} /> {busy ? 'Saving…' : 'Save changes'}</button>
        </div>
      </form>
      )}

      <form className="panel form-panel account-panel" onSubmit={saveAccount}>
        <h3><UserCog size={18} /> Admin account &amp; password</h3>
        <div className="form-grid">
          <label className="field"><span>Name</span><input value={account.name} onChange={(e) => setAccount({ ...account, name: e.target.value })} /></label>
          <label className="field"><span>Login email</span><input type="email" value={account.email} onChange={(e) => setAccount({ ...account, email: e.target.value })} /></label>
          <label className="field"><span>New password (leave blank to keep)</span><input type="password" autoComplete="new-password" value={account.new_password} onChange={(e) => setAccount({ ...account, new_password: e.target.value })} /></label>
          <label className="field"><span>Confirm new password</span><input type="password" autoComplete="new-password" value={account.confirm} onChange={(e) => setAccount({ ...account, confirm: e.target.value })} /></label>
          <label className="field"><span>Current password *</span><input type="password" required autoComplete="current-password" value={account.current_password} onChange={(e) => setAccount({ ...account, current_password: e.target.value })} /></label>
        </div>
        <button className="btn btn-primary">Update account</button>
      </form>
    </div>
  );
}
