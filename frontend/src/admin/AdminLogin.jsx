import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Lock, Mail } from 'lucide-react';
import { api, auth } from '../api';
import { Logo } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';

export default function AdminLogin() {
  usePageTitle('Admin Login');
  const navigate = useNavigate();
  const [form, setForm] = useState({ email: '', password: '' });
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (auth.get()) navigate('/admin', { replace: true });
  }, [navigate]);

  const submit = async (e) => {
    e.preventDefault();
    setBusy(true);
    setError('');
    try {
      const res = await api('/admin/login', { method: 'POST', body: form });
      auth.set(res.token);
      navigate('/admin', { replace: true });
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="login-page">
      <div className="login-card">
        <Logo to="/admin/login" />
        <h1>Admin Panel</h1>
        <p className="muted">Sign in to manage properties, enquiries and settings.</p>
        <form onSubmit={submit}>
          <label className="input-icon">
            <Mail size={18} />
            <input type="email" required placeholder="Email address" autoComplete="username"
              value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} />
          </label>
          <label className="input-icon">
            <Lock size={18} />
            <input type="password" required placeholder="Password" autoComplete="current-password"
              value={form.password} onChange={(e) => setForm({ ...form, password: e.target.value })} />
          </label>
          {error && <div className="form-error">{error}</div>}
          <button className="btn btn-primary btn-block btn-lg" disabled={busy}>{busy ? 'Signing in…' : 'Sign in'}</button>
        </form>
      </div>
    </div>
  );
}
