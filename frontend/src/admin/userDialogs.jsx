import { useState } from 'react';
import { api } from '../api';
import { Modal } from '../components/Common';
import { useToast } from '../context/ToastContext';

const inr = (n) => `₹${Number(n || 0).toLocaleString('en-IN')}`;

/** Credit or debit a user's wallet (shown in their transaction history). */
export function WalletDialog({ user, onClose, onDone }) {
  const toast = useToast();
  const [f, setF] = useState({ direction: 'credit', amount: '', bonus: false, note: '' });
  const save = async (e) => {
    e.preventDefault();
    try {
      await api(`/admin/app-users/${user.id}/wallet`, { method: 'POST', body: f });
      toast(`Wallet of ${user.name || user.phone} updated`);
      onDone();
    } catch (err) { toast(err.message, 'error'); }
  };
  return (
    <Modal open onClose={onClose} title={`Wallet · ${user.name || user.phone || ''}`}>
      <form onSubmit={save} className="form-stack">
        <p className="muted">Current balance: {inr(user.wallet_balance)} + {inr(user.bonus_balance)} bonus</p>
        <div className="form-grid">
          <label className="field"><span>Action</span>
            <select value={f.direction} onChange={(e) => setF({ ...f, direction: e.target.value })}>
              <option value="credit">Add money (credit)</option><option value="debit">Deduct money (debit)</option>
            </select>
          </label>
          <label className="field"><span>Amount (₹)</span><input type="number" min="1" step="any" required value={f.amount} onChange={(e) => setF({ ...f, amount: e.target.value })} /></label>
        </div>
        {f.direction === 'credit' && (
          <label className="toggle-row"><div><strong>Add as bonus balance</strong><small>Bonus is used first for consultations and cannot be refunded</small></div>
            <input type="checkbox" className="switch-input" checked={f.bonus} onChange={(e) => setF({ ...f, bonus: e.target.checked })} /></label>
        )}
        <label className="field"><span>Note (shown in the user's transaction history)</span><input value={f.note} onChange={(e) => setF({ ...f, note: e.target.value })} placeholder="e.g. Compensation for call drop" /></label>
        <div className="drawer-foot"><button type="button" className="btn btn-outline" onClick={onClose}>Cancel</button><button className="btn btn-primary">Save</button></div>
      </form>
    </Modal>
  );
}

/** Block (with a reason) or unblock a user or astrologer. */
export function BlockDialog({ who, type = 'user', onClose, onDone }) {
  const toast = useToast();
  const blocked = type === 'user' ? who.status === 'blocked' : who.is_blocked;
  const [reason, setReason] = useState('');
  const save = async (e) => {
    e.preventDefault();
    try {
      await api(`/admin/${type === 'user' ? 'app-users' : 'astrologers'}/${who.id}/block`, { method: 'POST', body: { blocked: !blocked, reason } });
      toast(blocked ? `${who.name} unblocked` : `${who.name} blocked and logged out`);
      onDone();
    } catch (err) { toast(err.message, 'error'); }
  };
  return (
    <Modal open onClose={onClose} title={`${blocked ? 'Unblock' : 'Block'} ${who.name}`}>
      <form onSubmit={save} className="form-stack">
        {blocked ? (
          <p>{who.name} was blocked{who.block_reason ? <> for: <b>{who.block_reason}</b></> : ''}. Unblocking lets them log in again{type === 'astrologer' ? ' and shows their profile in the app' : ''}.</p>
        ) : (
          <>
            <p className="muted">They are logged out on every device and cannot log in{type === 'astrologer' ? ', and their profile is hidden from users' : ''}. The reason is kept in their activity history.</p>
            <label className="field"><span>Reason *</span>
              <input required value={reason} onChange={(e) => setReason(e.target.value)} list="block-reasons" placeholder="e.g. Abusive language in chats" />
              <datalist id="block-reasons">
                <option value="Abusive or rude behaviour" /><option value="Fraud or payment abuse" /><option value="Fake account" /><option value="Spam" /><option value="Repeated reports" />
              </datalist>
            </label>
          </>
        )}
        <div className="drawer-foot"><button type="button" className="btn btn-outline" onClick={onClose}>Cancel</button>
          <button className={`btn ${blocked ? 'btn-primary' : 'btn-danger'}`}>{blocked ? 'Unblock' : 'Block account'}</button></div>
      </form>
    </Modal>
  );
}

/** Direct message from the team to one user (email / push / in-app). */
export function MessageDialog({ user, onClose, onDone }) {
  const toast = useToast();
  const [f, setF] = useState({ title: '', body: '', channels: ['inapp', 'push'] });
  const toggle = (c) => setF({ ...f, channels: f.channels.includes(c) ? f.channels.filter((x) => x !== c) : [...f.channels, c] });
  const send = async (e) => {
    e.preventDefault();
    try {
      await api(`/admin/app-users/${user.id}/message`, { method: 'POST', body: f });
      toast('Message sent');
      onDone();
    } catch (err) { toast(err.message, 'error'); }
  };
  return (
    <Modal open onClose={onClose} title={`Message ${user.name || user.phone}`}>
      <form onSubmit={send} className="form-stack">
        <label className="field"><span>Title</span><input required value={f.title} onChange={(e) => setF({ ...f, title: e.target.value })} /></label>
        <label className="field"><span>Message</span><textarea required rows={4} value={f.body} onChange={(e) => setF({ ...f, body: e.target.value })} /></label>
        <div className="check-row">
          {[['inapp', 'In-app bell'], ['push', 'Push'], ['email', 'Email']].map(([k, l]) => (
            <label key={k}><input type="checkbox" checked={f.channels.includes(k)} onChange={() => toggle(k)} /> {l}</label>
          ))}
        </div>
        <div className="drawer-foot"><button type="button" className="btn btn-outline" onClick={onClose}>Cancel</button><button className="btn btn-primary">Send</button></div>
      </form>
    </Modal>
  );
}
