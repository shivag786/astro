import { useCallback, useEffect, useMemo, useState } from 'react';
import { Link, useOutletContext } from 'react-router-dom';
import {
  Users, Sparkles, MessagesSquare, ShoppingCart, IndianRupee, Wallet, ArrowUpRight, ArrowDownRight, UserPlus, PackagePlus,
  CalendarCheck, TicketPercent, BellRing, BarChart3, Settings2, CheckCircle2, AlertTriangle, Download, Check, X,
} from 'lucide-react';
import { api } from '../api';
import { Img, Spinner, toList } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';

const inr = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 0 });
const num = (n) => Number(n || 0).toLocaleString('en-IN');
const isoDay = (d) => d.toISOString().slice(0, 10);
const shortDate = (s) => new Date(s.replace(' ', 'T')).toLocaleString('en-IN', { day: '2-digit', month: 'short', hour: '2-digit', minute: '2-digit' });

const CARDS = [
  { key: 'users', label: 'Total Users', icon: Users, tone: 'c1' },
  { key: 'astrologers', label: 'Total Astrologers', icon: Sparkles, tone: 'c2' },
  { key: 'consultations', label: 'Total Consultations', icon: MessagesSquare, tone: 'c3' },
  { key: 'orders', label: 'Total Orders', icon: ShoppingCart, tone: 'c4' },
  { key: 'revenue', label: 'Revenue (period)', icon: IndianRupee, tone: 'c5', money: true },
  { key: 'payouts', label: 'Total Payouts', icon: Wallet, tone: 'c6', money: true },
];

const SERIES = [
  { key: 'consultations', label: 'Consultations', color: '#3b5bdb' },
  { key: 'products', label: 'Products', color: '#f97316' },
  { key: 'wallet', label: 'Wallet recharges', color: '#8b5cf6' },
];

/** Smooth multi-series line chart with area fill and hover readout. */
function RevenueChart({ rows }) {
  const [hover, setHover] = useState(null);
  const W = 640;
  const H = 220;
  const P = { l: 46, r: 12, t: 12, b: 26 };
  const max = Math.max(1, ...rows.flatMap((r) => SERIES.map((s) => r[s.key])));
  const nice = Math.pow(10, Math.floor(Math.log10(max)));
  const top = Math.ceil(max / nice) * nice;
  const x = (i) => P.l + (rows.length <= 1 ? 0 : (i * (W - P.l - P.r)) / (rows.length - 1));
  const y = (v) => P.t + (H - P.t - P.b) * (1 - v / top);
  const path = (key) => rows.map((r, i) => `${i ? 'L' : 'M'}${x(i).toFixed(1)},${y(r[key]).toFixed(1)}`).join(' ');
  const ticks = [0, 0.25, 0.5, 0.75, 1].map((t) => t * top);
  const labelEvery = Math.max(1, Math.ceil(rows.length / 6));
  return (
    <div className="chart-wrap">
      <svg viewBox={`0 0 ${W} ${H}`} className="chart-svg" onMouseLeave={() => setHover(null)}
        onMouseMove={(e) => {
          const box = e.currentTarget.getBoundingClientRect();
          const px = ((e.clientX - box.left) / box.width) * W;
          const i = Math.round(((px - P.l) / (W - P.l - P.r)) * (rows.length - 1));
          setHover(Math.min(rows.length - 1, Math.max(0, i)));
        }}>
        {ticks.map((t) => (
          <g key={t}>
            <line x1={P.l} x2={W - P.r} y1={y(t)} y2={y(t)} className="grid" />
            <text x={P.l - 8} y={y(t) + 4} textAnchor="end" className="axis">{t >= 1000 ? `${Math.round(t / 1000)}K` : Math.round(t)}</text>
          </g>
        ))}
        {rows.map((r, i) => (i % labelEvery === 0 || i === rows.length - 1) && (
          <text key={r.date} x={x(i)} y={H - 6} textAnchor="middle" className="axis">{new Date(r.date).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}</text>
        ))}
        <path d={`${path('consultations')} L${x(rows.length - 1)},${y(0)} L${x(0)},${y(0)} Z`} fill="#3b5bdb" opacity=".08" />
        {SERIES.map((s) => <path key={s.key} d={path(s.key)} fill="none" stroke={s.color} strokeWidth="2.2" strokeLinejoin="round" />)}
        {hover !== null && (
          <g>
            <line x1={x(hover)} x2={x(hover)} y1={P.t} y2={H - P.b} className="hover-line" />
            {SERIES.map((s) => <circle key={s.key} cx={x(hover)} cy={y(rows[hover][s.key])} r="4" fill="#fff" stroke={s.color} strokeWidth="2" />)}
          </g>
        )}
      </svg>
      {hover !== null && (
        <div className="chart-tip" style={{ left: `${(x(hover) / W) * 100}%` }}>
          <strong>{new Date(rows[hover].date).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}</strong>
          {SERIES.map((s) => <span key={s.key}><i style={{ background: s.color }} />{s.label}: {inr(rows[hover][s.key])}</span>)}
        </div>
      )}
    </div>
  );
}

function GrowthBars({ rows }) {
  const max = Math.max(1, ...rows.flatMap((r) => [r.users, r.astrologers]));
  return (
    <div className="bars">
      {rows.map((r) => (
        <div key={r.month} className="bar-col" title={`${r.month}: ${r.users} users, ${r.astrologers} astrologers`}>
          <div className="bar-pair">
            <span className="bar b1" style={{ height: `${(r.users / max) * 100}%` }} />
            <span className="bar b2" style={{ height: `${(r.astrologers / max) * 100}%` }} />
          </div>
          <small>{r.month}</small>
        </div>
      ))}
    </div>
  );
}

const DONUT = [
  { key: 'chat', label: 'Chat', color: '#3b5bdb' },
  { key: 'audio', label: 'Audio Call', color: '#f97316' },
  { key: 'video', label: 'Video Call', color: '#14b8a6' },
  { key: 'appointment', label: 'Appointments', color: '#8b5cf6' },
];

function Donut({ data }) {
  const total = DONUT.reduce((s, d) => s + (data[d.key] || 0), 0);
  const R = 52;
  const C = 2 * Math.PI * R;
  let offset = 0;
  return (
    <div className="donut">
      <svg viewBox="0 0 140 140">
        <circle cx="70" cy="70" r={R} fill="none" stroke="#eef1f6" strokeWidth="18" />
        {total > 0 && DONUT.map((d) => {
          const len = ((data[d.key] || 0) / total) * C;
          const el = <circle key={d.key} cx="70" cy="70" r={R} fill="none" stroke={d.color} strokeWidth="18"
            strokeDasharray={`${len} ${C - len}`} strokeDashoffset={-offset} transform="rotate(-90 70 70)" />;
          offset += len;
          return el;
        })}
        <text x="70" y="68" textAnchor="middle" className="donut-total">{num(total)}</text>
        <text x="70" y="86" textAnchor="middle" className="donut-sub">Total</text>
      </svg>
      <ul>
        {DONUT.map((d) => (
          <li key={d.key}><i style={{ background: d.color }} />{d.label}<b>{total ? Math.round(((data[d.key] || 0) / total) * 100) : 0}%</b></li>
        ))}
      </ul>
    </div>
  );
}

const STATUS_TONE = {
  completed: 'available', delivered: 'available', resolved: 'available', closed: 'available', placed: 'reserved', confirmed: 'reserved',
  processing: 'reserved', shipped: 'reserved', out_for_delivery: 'reserved', in_progress: 'reserved', open: 'new', active: 'reserved',
  cancelled: 'rented', missed: 'rented', rejected: 'rented', pending_payment: 'new', high: 'rented', medium: 'reserved', low: 'available',
};
const Status = ({ value }) => <span className={`status status-${STATUS_TONE[value] || 'new'}`}>{String(value).replace(/_/g, ' ')}</span>;

export default function Dashboard() {
  usePageTitle('Dashboard');
  const toast = useToast();
  const { admin } = useOutletContext();
  const [range, setRange] = useState(() => {
    const to = new Date();
    const from = new Date(Date.now() - 29 * 86400000);
    return { from: isoDay(from), to: isoDay(to) };
  });
  const [d, setD] = useState(null);
  const [error, setError] = useState('');

  const load = useCallback(() => {
    api('/admin/dashboard', { params: range }).then((r) => { setD(r); setError(''); }).catch((e) => setError(e.message));
  }, [range]);
  useEffect(() => { load(); }, [load]);

  const preset = (days) => setRange({ from: isoDay(new Date(Date.now() - (days - 1) * 86400000)), to: isoDay(new Date()) });

  const decide = async (a, status) => {
    try {
      await api(`/admin/astrologers/${a.id}/approval`, { method: 'POST', body: { status, reason: status === 'rejected' ? 'Profile not approved' : '' } });
      toast(status === 'approved' ? `${a.name} approved` : `${a.name} rejected`);
      load();
    } catch (e) { toast(e.message, 'error'); }
  };

  const totalRevenue = useMemo(() => (d ? d.revenue_daily.reduce((s, r) => s + r.consultations + r.products + r.wallet, 0) : 0), [d]);

  const downloadReport = () => {
    if (!d) return;
    const lines = [['Date', 'Consultations', 'Products', 'Wallet recharges'], ...d.revenue_daily.map((r) => [r.date, r.consultations, r.products, r.wallet])];
    const blob = new Blob([lines.map((l) => l.join(',')).join('\n')], { type: 'text/csv' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `astrovani-report-${range.from}-to-${range.to}.csv`;
    a.click();
    URL.revokeObjectURL(a.href);
  };

  if (error && !d) return <div className="form-error">{error}</div>;
  if (!d) return <Spinner label="Loading dashboard…" />;

  const pendingTotal = d.pending.astrologers_count + d.pending.payments_count + d.pending.withdrawals_count + d.pending.refunds_count;

  return (
    <div className="dashboard av-dashboard">
      <div className="admin-page-head">
        <div className="welcome">
          <span className="welcome-icon">👋</span>
          <div>
            <h1>Welcome back, {admin.name.split(' ')[0]}!</h1>
            <p className="muted">Here's what's happening on Astrovani today.</p>
          </div>
        </div>
        <div className="head-actions">
          <div className="range-pick">
            <input type="date" value={range.from} max={range.to} onChange={(e) => setRange({ ...range, from: e.target.value })} />
            <span>–</span>
            <input type="date" value={range.to} min={range.from} max={isoDay(new Date())} onChange={(e) => setRange({ ...range, to: e.target.value })} />
          </div>
          <select onChange={(e) => preset(Number(e.target.value))} defaultValue="30">
            <option value="7">Last 7 days</option><option value="30">Last 30 days</option><option value="90">Last 90 days</option>
          </select>
          <button className="btn btn-primary" onClick={downloadReport}><Download size={17} /> Download Report</button>
        </div>
      </div>

      <div className="av-stats">
        {CARDS.map(({ key, label, icon: Icon, tone, money }) => {
          const c = d.cards[key];
          const up = c.growth >= 0;
          return (
            <div key={key} className="av-stat">
              <span className={`av-stat-icon ${tone}`}><Icon size={22} /></span>
              <div>
                <small>{label}</small>
                <strong>{money ? inr(c.total) : num(c.total)}</strong>
                <em className={up ? 'up' : 'down'}>{up ? <ArrowUpRight size={13} /> : <ArrowDownRight size={13} />}{Math.abs(c.growth)}% <span>vs previous period</span></em>
              </div>
            </div>
          );
        })}
      </div>

      <Attention />

      <div className="av-grid g4">
        <section className="panel span2">
          <div className="panel-head"><h3>Revenue Overview</h3><span className="muted">Total: <b>{inr(totalRevenue)}</b></span></div>
          <div className="legend">{SERIES.map((s) => <span key={s.key}><i style={{ background: s.color }} />{s.label}</span>)}</div>
          <RevenueChart rows={d.revenue_daily} />
        </section>
        <section className="panel">
          <div className="panel-head"><h3>User &amp; Astrologer Growth</h3></div>
          <div className="legend"><span><i className="b1" />Users</span><span><i className="b2" />Astrologers</span></div>
          <GrowthBars rows={d.growth_monthly} />
        </section>
        <section className="panel">
          <div className="panel-head"><h3>Consultation Types</h3></div>
          <Donut data={d.consultation_types} />
        </section>
      </div>

      <div className="av-grid g3">
        <section className="panel">
          <div className="panel-head"><h3>Recent Consultations</h3><Link to="/admin/consultations">View All</Link></div>
          <div className="table-wrap flat">
            <table className="admin-table compact">
              <thead><tr><th>User</th><th>Astrologer</th><th>Type</th><th>Amount</th><th>Status</th></tr></thead>
              <tbody>
                {d.recent_consultations.length === 0 && <tr><td colSpan="5" className="muted center">No consultations yet</td></tr>}
                {d.recent_consultations.map((c) => (
                  <tr key={c.id}><td>{c.user_name || '—'}</td><td>{c.astrologer_name}</td><td className="cap">{c.type}</td><td>{inr(c.amount)}</td><td><Status value={c.status} /></td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
        <section className="panel">
          <div className="panel-head"><h3>Recent Orders</h3><Link to="/admin/r/orders">View All</Link></div>
          <div className="table-wrap flat">
            <table className="admin-table compact">
              <thead><tr><th>Order</th><th>User</th><th>Product</th><th>Amount</th><th>Status</th></tr></thead>
              <tbody>
                {d.recent_orders.length === 0 && <tr><td colSpan="5" className="muted center">No orders yet</td></tr>}
                {d.recent_orders.map((o) => (
                  <tr key={o.id}><td><small>{o.code}</small></td><td>{o.user_name || '—'}</td><td>{o.product}</td><td>{inr(o.total)}</td><td><Status value={o.status} /></td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
        <section className="panel">
          <div className="panel-head"><h3>Pending Approvals {pendingTotal > 0 && <span className="nav-badge">{pendingTotal}</span>}</h3><Link to="/admin/astrologers">View All</Link></div>
          <div className="pending-chips">
            <Link to="/admin/r/payments" className="chip">Payments <b>{d.pending.payments_count}</b></Link>
            <Link to="/admin/r/withdrawals" className="chip">Payouts <b>{d.pending.withdrawals_count}</b></Link>
            <Link to="/admin/r/refunds" className="chip">Refunds <b>{d.pending.refunds_count}</b></Link>
            <Link to="/admin/r/products" className="chip">Low stock <b>{d.pending.low_stock}</b></Link>
          </div>
          {d.pending.astrologers.length === 0 ? <p className="muted small-pad">No astrologers waiting for approval.</p> : (
            <ul className="approval-list">
              {d.pending.astrologers.map((a) => (
                <li key={a.id}>
                  {a.photo ? <Img src={a.photo} alt="" className="round" /> : <div className="avatar">{a.name.charAt(0)}</div>}
                  <div><strong>{a.name}</strong><small>{toList(a.skills).slice(0, 2).join(', ') || a.designation}</small></div>
                  <button className="btn btn-sm btn-success" onClick={() => decide(a, 'approved')} title="Approve"><Check size={14} /></button>
                  <button className="btn btn-sm btn-danger-ghost" onClick={() => decide(a, 'rejected')} title="Reject"><X size={14} /></button>
                </li>
              ))}
            </ul>
          )}
        </section>
      </div>

      <div className="av-grid g3">
        <section className="panel">
          <div className="panel-head"><h3>Latest Support Tickets</h3><Link to="/admin/r/support_tickets">View All</Link></div>
          <div className="table-wrap flat">
            <table className="admin-table compact">
              <thead><tr><th>User</th><th>Subject</th><th>Priority</th><th>Status</th><th>Time</th></tr></thead>
              <tbody>
                {d.tickets.length === 0 && <tr><td colSpan="5" className="muted center">No tickets 🎉</td></tr>}
                {d.tickets.map((t) => (
                  <tr key={t.id}><td>{t.owner_name || '—'}</td><td>{t.subject}</td><td><Status value={t.priority} /></td><td><Status value={t.status} /></td><td><small>{shortDate(t.created_at)}</small></td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
        <section className="panel">
          <div className="panel-head"><h3>Quick Actions</h3></div>
          <div className="quick-actions">
            <Link to="/admin/app-users"><UserPlus size={20} /><span>Manage Users</span></Link>
            <Link to="/admin/astrologers"><Sparkles size={20} /><span>Add Astrologer</span></Link>
            <Link to="/admin/r/appointments"><CalendarCheck size={20} /><span>Bookings</span></Link>
            <Link to="/admin/r/products"><PackagePlus size={20} /><span>Add Product</span></Link>
            <Link to="/admin/r/coupons"><TicketPercent size={20} /><span>Create Coupon</span></Link>
            <Link to="/admin/r/notifications"><BellRing size={20} /><span>Send Notification</span></Link>
            <Link to="/admin/r/wallet_transactions"><BarChart3 size={20} /><span>Transactions</span></Link>
            <Link to="/admin/dharm-settings"><Settings2 size={20} /><span>App Settings</span></Link>
          </div>
        </section>
        <section className="panel">
          <div className="panel-head"><h3>Users by Location</h3></div>
          <ul className="city-list">
            {d.users_by_city.map((c) => <li key={c.city}><span>{c.city}</span><b>{num(c.total)}</b></li>)}
          </ul>
          <div className="panel-head small-gap"><h3>System Status</h3></div>
          <ul className="system-list">
            {d.system.map((s) => (
              <li key={s.name}>
                {s.ok ? <CheckCircle2 size={15} className="ok" /> : <AlertTriangle size={15} className="warn" />}
                <span>{s.name}</span><em className={s.ok ? 'ok' : 'warn'}>{s.ok ? (s.note ? `Operational · ${s.note}` : 'Operational') : 'Needs setup'}</em>
              </li>
            ))}
          </ul>
        </section>
      </div>
    </div>
  );
}

/** Work waiting for the team (only the sections this admin can open). */
function Attention() {
  const [items, setItems] = useState(null);
  useEffect(() => { api('/admin/dashboard/attention').then((r) => setItems(r.items)).catch(() => setItems([])); }, []);
  if (!items) return null;
  if (items.length === 0) return <div className="attention all-clear"><CheckCircle2 size={18} /> All caught up — nothing is waiting for you.</div>;
  return (
    <section className="attention">
      <h3><AlertTriangle size={17} /> Needs attention</h3>
      <div className="attention-list">
        {items.map((i) => <Link key={i.key} to={i.link} className="attention-item"><b>{i.count}</b><span>{i.label}</span></Link>)}
      </div>
    </section>
  );
}
