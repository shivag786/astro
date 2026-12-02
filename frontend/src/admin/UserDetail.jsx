import { useCallback, useEffect, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import {
  ArrowLeft, Ban, CheckCircle2, Wallet, Send, Phone, Mail, MapPin, Cake, Clock, Sparkles, Users, Smartphone, MessageCircle, CalendarCheck,
  ShoppingBag, IndianRupee, LogIn, UserCog, Flag, LifeBuoy, Activity, Settings2,
} from 'lucide-react';
import { api } from '../api';
import { Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate, timeAgo } from '../utils/format';
import { BlockDialog, MessageDialog, WalletDialog } from './userDialogs';

const inr = (n) => `₹${Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 })}`;
const KIND_ICON = { account: UserCog, login: LogIn, consultation: MessageCircle, booking: CalendarCheck, order: ShoppingBag, payment: IndianRupee, support: LifeBuoy, astro: Sparkles, report: Flag };
const TONE = { completed: 'available', confirmed: 'reserved', delivered: 'available', paid: 'available', success: 'available', active: 'reserved', placed: 'reserved',
  cancelled: 'rented', rejected: 'rented', missed: 'rented', failed: 'rented', pending: 'new', unpaid: 'new', submitted: 'reserved', credit: 'available', debit: 'rented' };
const Status = ({ v }) => <span className={`status status-${TONE[v] || 'new'}`}>{String(v || '—').replace(/_/g, ' ')}</span>;

function Overview({ d }) {
  const u = d.user;
  const s = d.stats;
  return (
    <div className="ud-grid">
      <section className="panel ud-card">
        <h3><Sparkles size={17} /> Astrology profile</h3>
        {u.sign ? (
          <div className="sign-box"><strong>{u.sign.label}</strong><span>{u.sign.element} sign · ruled by {u.sign.planet}</span></div>
        ) : <p className="muted">No birth details yet.</p>}
        <ul className="kv">
          <li><Cake size={15} /> Date of birth <b>{u.birth_date ? formatDate(u.birth_date) : '—'}</b></li>
          <li><Clock size={15} /> Time of birth <b>{u.birth_time || '—'}</b></li>
          <li><MapPin size={15} /> Place of birth <b>{u.birth_place || '—'}</b></li>
          <li><UserCog size={15} /> Gender <b className="cap">{u.gender || '—'}</b></li>
        </ul>
      </section>
      <section className="panel ud-card">
        <h3><Activity size={17} /> Activity summary</h3>
        <div className="mini-stats">
          {[['Consultations', s.consultations], ['Minutes', s.minutes], ['Consult spend', inr(s.consult_spend)], ['Appointments', s.appointments],
            ['Orders', s.orders], ['Store spend', inr(s.order_spend)], ['Recharged', inr(s.recharged)], ['Donations', inr(s.donations)]].map(([l, v]) => (
            <div key={l}><b>{v}</b><small>{l}</small></div>
          ))}
        </div>
        {(s.reports_against > 0 || s.reports_filed > 0) && (
          <p className="small-pad warn-text"><Flag size={14} /> Reported by astrologers {s.reports_against}× · filed {s.reports_filed} report(s) · <Link to="/admin/reports">see reports</Link></p>
        )}
        {d.active_package && <p className="muted small">Package: {d.active_package.name} · {d.active_package.chat_minutes_left}m chat / {d.active_package.call_minutes_left}m call left</p>}
      </section>
      <section className="panel ud-card">
        <h3><Users size={17} /> Family profiles ({d.family.length})</h3>
        {d.family.length === 0 ? <p className="muted">No family profiles or saved kundlis.</p> : (
          <ul className="family-list">
            {d.family.map((k) => (
              <li key={k.id}>
                <div className="avatar">{k.name.charAt(0)}</div>
                <div><strong>{k.name}</strong><small>{k.relation_label} · {k.sun_sign}</small><small>{formatDate(k.birth_date)} {k.birth_time} · {k.place}</small></div>
                <small className="muted">Lagna {k.lagna} · Moon {k.moon_sign}</small>
              </li>
            ))}
          </ul>
        )}
      </section>
      <section className="panel ud-card">
        <h3><Smartphone size={17} /> Devices</h3>
        {d.devices.length === 0 ? <p className="muted">Not logged in on any device.</p> : (
          <ul className="kv">{d.devices.map((v, i) => <li key={i}><Smartphone size={15} /> {v.device}<b>{timeAgo(v.last_used_at)}{v.ip ? ` · ${v.ip}` : ''}</b></li>)}</ul>
        )}
        <p className="muted small">{d.push_devices} device(s) registered for push notifications.</p>
      </section>
    </div>
  );
}

function Timeline({ id }) {
  const toast = useToast();
  const [items, setItems] = useState(null);
  const [kind, setKind] = useState('');
  useEffect(() => { api(`/admin/app-users/${id}/timeline`, { params: { limit: 300 } }).then((r) => setItems(r.items)).catch((e) => toast(e.message, 'error')); }, [id, toast]);
  if (!items) return <Spinner />;
  const shown = kind ? items.filter((e) => e.kind === kind) : items;
  return (
    <section className="panel">
      <div className="panel-head">
        <h3>Activity timeline</h3>
        <select value={kind} onChange={(e) => setKind(e.target.value)} style={{ width: 'auto' }}>
          <option value="">Everything</option><option value="login">Logins</option><option value="account">Account</option><option value="consultation">Consultations</option>
          <option value="booking">Bookings</option><option value="order">Orders</option><option value="payment">Payments</option><option value="astro">Profiles & kundli</option>
          <option value="support">Support</option><option value="report">Reports</option>
        </select>
      </div>
      {shown.length === 0 ? <p className="muted small-pad">Nothing yet.</p> : (
        <ol className="timeline">
          {shown.map((e, i) => {
            const Icon = KIND_ICON[e.kind] || Activity;
            return (
              <li key={i} className={`tl-${e.kind}`}>
                <span className="tl-icon"><Icon size={15} /></span>
                <div><strong>{e.title}</strong>{e.detail && <small>{e.detail}</small>}</div>
                {e.amount && <b className="tl-amt">{inr(e.amount)}</b>}
                <time title={formatDate(e.at, true)}>{formatDate(e.at, true)}</time>
              </li>
            );
          })}
        </ol>
      )}
    </section>
  );
}

function Table({ title, rows, cols, empty }) {
  return (
    <section className="panel">
      <div className="panel-head"><h3>{title} <small className="muted">({rows.length})</small></h3></div>
      {rows.length === 0 ? <p className="muted small-pad">{empty}</p> : (
        <div className="table-wrap flat">
          <table className="admin-table compact">
            <thead><tr>{cols.map(([l]) => <th key={l}>{l}</th>)}</tr></thead>
            <tbody>{rows.map((r) => <tr key={r.id}>{cols.map(([l, fn]) => <td key={l}>{fn(r)}</td>)}</tr>)}</tbody>
          </table>
        </div>
      )}
    </section>
  );
}

function Bookings({ id }) {
  const [d, setD] = useState(null);
  useEffect(() => { api(`/admin/app-users/${id}/bookings`).then(setD).catch(() => {}); }, [id]);
  if (!d) return <Spinner />;
  return (
    <div className="stack">
      <Table title="Appointments" rows={d.appointments} empty="No appointments." cols={[
        ['When', (r) => formatDate(`${r.slot_date}T${r.slot_time}`, true)], ['Astrologer', (r) => r.astrologer], ['Type', (r) => <span className="cap">{r.type}</span>],
        ['Amount', (r) => inr(r.amount)], ['Status', (r) => <Status v={r.status} />], ['Booked', (r) => <small>{formatDate(r.created_at)}</small>]]} />
      <Table title="Chats & calls" rows={d.consultations} empty="No consultations." cols={[
        ['Date', (r) => formatDate(r.created_at, true)], ['Astrologer', (r) => r.astrologer], ['Type', (r) => <span className="cap">{r.type}</span>],
        ['Duration', (r) => `${Math.floor(r.duration_seconds / 60)}m ${r.duration_seconds % 60}s`], ['Amount', (r) => (r.billing_mode === 'free' ? 'Free' : inr(r.amount))],
        ['Status', (r) => <Status v={r.status} />]]} />
      <Table title="Pooja bookings" rows={d.poojas} empty="No pooja bookings." cols={[
        ['Pooja', (r) => r.pooja_name], ['For', (r) => r.devotee_name], ['Date', (r) => formatDate(r.booking_date)], ['Amount', (r) => inr(r.amount)],
        ['Payment', (r) => <Status v={r.payment_status} />], ['Status', (r) => <Status v={r.status} />]]} />
      <Table title="Store orders" rows={d.orders} empty="No orders." cols={[
        ['Order', (r) => r.code], ['Items', (r) => r.items_count], ['Total', (r) => inr(r.total)], ['Payment', (r) => <><span className="cap">{r.payment_method}</span> · <Status v={r.payment_status} /></>],
        ['Status', (r) => <Status v={r.status} />], ['Date', (r) => <small>{formatDate(r.created_at)}</small>]]} />
    </div>
  );
}

function WalletTab({ id, reloadKey }) {
  const [d, setD] = useState(null);
  useEffect(() => { api(`/admin/app-users/${id}/wallet`).then(setD).catch(() => {}); }, [id, reloadKey]);
  if (!d) return <Spinner />;
  return (
    <div className="stack">
      <div className="mini-stats wide"><div><b>{inr(d.balance)}</b><small>Wallet balance</small></div><div><b>{inr(d.bonus)}</b><small>Bonus balance</small></div></div>
      <Table title="Wallet transactions" rows={d.transactions} empty="No wallet transactions." cols={[
        ['Date', (r) => <small>{formatDate(r.created_at, true)}</small>], ['Transaction', (r) => <><strong>{r.title}</strong><small>{r.subtitle}</small></>],
        ['Type', (r) => <Status v={r.direction} />], ['Amount', (r) => <b className={r.direction === 'credit' ? 'ok' : 'warn'}>{r.direction === 'credit' ? '+' : '−'}{inr(Number(r.amount) + Number(r.bonus_amount))}</b>],
        ['Balance after', (r) => inr(r.balance_after)], ['Ref', (r) => <small>{r.txn_code}</small>]]} />
      <Table title="Payments" rows={d.payments} empty="No payments." cols={[
        ['Date', (r) => <small>{formatDate(r.created_at, true)}</small>], ['For', (r) => <span className="cap">{r.purpose}</span>], ['Amount', (r) => inr(r.amount)],
        ['Method', (r) => <span className="cap">{r.method || r.gateway}</span>], ['Ref / UTR', (r) => <small>{r.gateway_ref || r.utr || '—'}</small>], ['Status', (r) => <Status v={r.status} />]]} />
      <Table title="Refunds" rows={d.refunds} empty="No refunds." cols={[
        ['Date', (r) => <small>{formatDate(r.created_at)}</small>], ['Refund', (r) => r.title], ['Amount', (r) => inr(r.amount)], ['To', (r) => <span className="cap">{r.refund_to}</span>], ['Status', (r) => <Status v={r.status} />]]} />
      <Table title="Donations" rows={d.donations} empty="No donations." cols={[
        ['Date', (r) => <small>{formatDate(r.created_at)}</small>], ['Purpose', (r) => r.purpose], ['Amount', (r) => inr(r.amount)], ['Status', (r) => <Status v={r.payment_status} />]]} />
    </div>
  );
}

function Preferences({ d }) {
  const p = d.preferences;
  return (
    <section className="panel">
      <div className="panel-head"><h3>Notification preferences</h3><span className="muted small">Offers: {p.frequency_options.find((o) => o.key === p.promo_frequency)?.label}</span></div>
      <div className="table-wrap flat">
        <table className="admin-table compact">
          <thead><tr><th>Category</th><th className="center">Email</th><th className="center">WhatsApp</th><th className="center">Push</th><th className="center">In-app</th></tr></thead>
          <tbody>
            {p.categories.map((c) => {
              const on = Object.fromEntries(c.channels.map((x) => [x.key, x.on]));
              return (
                <tr key={c.key}>
                  <td><strong>{c.label}</strong>{c.locked && <small>Always on</small>}</td>
                  {['email', 'whatsapp', 'push', 'inapp'].map((ch) => <td key={ch} className="center">{ch in on ? (on[ch] ? <CheckCircle2 size={16} className="ok" /> : <Ban size={15} className="muted" />) : <span className="muted">—</span>}</td>)}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      <p className="muted small small-pad">App language: {d.user.language || 'not chosen'} · Email {d.user.email ? (d.user.email_verified ? 'verified' : 'not verified') : 'not added'} · Referral code {d.user.referral_code || '—'}</p>
    </section>
  );
}

const TABS = [['overview', 'Overview', UserCog], ['activity', 'Activity', Activity], ['bookings', 'Bookings', CalendarCheck], ['wallet', 'Wallet & transactions', Wallet], ['preferences', 'Preferences', Settings2]];

export default function UserDetail() {
  const { id } = useParams();
  const navigate = useNavigate();
  const toast = useToast();
  const [d, setD] = useState(null);
  const [tab, setTab] = useState('overview');
  const [dialog, setDialog] = useState('');
  const [walletKey, setWalletKey] = useState(0);
  usePageTitle(d ? d.user.name || 'User' : 'User');
  const load = useCallback(() => { api(`/admin/app-users/${id}`).then(setD).catch((e) => toast(e.message, 'error')); }, [id, toast]);
  useEffect(() => { load(); }, [load]);
  if (!d) return <Spinner />;
  const u = d.user;
  const blocked = u.status === 'blocked';
  return (
    <div className="user-detail">
      <button className="link-btn back" onClick={() => navigate('/admin/app-users')}><ArrowLeft size={16} /> All users</button>
      <div className="ud-head panel">
        <div className="avatar big">{(u.name || '?').charAt(0)}</div>
        <div className="ud-who">
          <h1>{u.name || 'No name yet'} <span className={`status ${blocked ? 'status-rented' : 'status-available'}`}>{u.status}</span></h1>
          <p>
            {u.phone && <span><Phone size={14} /> {u.phone}</span>}
            {u.email && <span><Mail size={14} /> {u.email}{u.email_verified ? ' ✓' : ''}</span>}
            {u.city && <span><MapPin size={14} /> {u.city}</span>}
            <span>User #{u.id} · joined {formatDate(u.created_at)} · {u.last_seen_at ? `active ${timeAgo(u.last_seen_at)}` : 'never active'}</span>
          </p>
          {blocked && <p className="warn-text">Blocked {u.blocked_at ? formatDate(u.blocked_at, true) : ''}{u.block_reason ? ` — ${u.block_reason}` : ''}</p>}
        </div>
        <div className="ud-actions">
          <button className="btn btn-outline" onClick={() => setDialog('message')}><Send size={16} /> Message</button>
          <button className="btn btn-outline" onClick={() => setDialog('wallet')}><Wallet size={16} /> {inr(u.wallet_balance)}</button>
          <button className={`btn ${blocked ? 'btn-primary' : 'btn-danger-ghost'}`} onClick={() => setDialog('block')}>{blocked ? <><CheckCircle2 size={16} /> Unblock</> : <><Ban size={16} /> Block</>}</button>
        </div>
      </div>
      <div className="page-tabs">
        {TABS.map(([k, l, Icon]) => <a key={k} href={`#${k}`} className={tab === k ? 'active' : ''} onClick={(e) => { e.preventDefault(); setTab(k); }}><Icon size={16} /> {l}</a>)}
      </div>
      {tab === 'overview' && <Overview d={d} />}
      {tab === 'activity' && <Timeline id={id} />}
      {tab === 'bookings' && <Bookings id={id} />}
      {tab === 'wallet' && <WalletTab id={id} reloadKey={walletKey} />}
      {tab === 'preferences' && <Preferences d={d} />}

      {dialog === 'wallet' && <WalletDialog user={u} onClose={() => setDialog('')} onDone={() => { setDialog(''); setWalletKey((k) => k + 1); load(); }} />}
      {dialog === 'block' && <BlockDialog who={u} onClose={() => setDialog('')} onDone={() => { setDialog(''); load(); }} />}
      {dialog === 'message' && <MessageDialog user={u} onClose={() => setDialog('')} onDone={() => setDialog('')} />}
    </div>
  );
}
