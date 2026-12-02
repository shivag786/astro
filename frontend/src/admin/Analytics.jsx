import { useCallback, useEffect, useState } from 'react';
import { NavLink, useParams, useSearchParams } from 'react-router-dom';
import { BarChart3, Users, Sparkles, MessagesSquare, IndianRupee, BellRing, Filter, Download, Radio, RefreshCw } from 'lucide-react';
import { api } from '../api';
import { Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';
import { BarChart, CohortGrid, Funnel, HBars, Kpi, LineChart, SERIES, downloadCsv, fmtInr, fmtNum, fmtPct, bucketLabel } from './charts';

const iso = (d) => d.toISOString().slice(0, 10);
const daysAgo = (n) => iso(new Date(Date.now() - n * 86400000));
const PRESETS = {
  7: () => [daysAgo(6), daysAgo(0)],
  30: () => [daysAgo(29), daysAgo(0)],
  90: () => [daysAgo(89), daysAgo(0)],
  365: () => [daysAgo(364), daysAgo(0)],
  month: () => { const d = new Date(); return [iso(new Date(d.getFullYear(), d.getMonth(), 1, 12)), daysAgo(0)]; },
  lastmonth: () => { const d = new Date(); return [iso(new Date(d.getFullYear(), d.getMonth() - 1, 1, 12)), iso(new Date(d.getFullYear(), d.getMonth(), 0, 12))]; },
};

/** Fetches an analytics endpoint for the current filters. */
function useReport(path, params, refreshMs = 0) {
  const toast = useToast();
  const [data, setData] = useState(null);
  const key = JSON.stringify(params);
  const load = useCallback(() => {
    api(path, { params: JSON.parse(key) }).then(setData).catch((e) => toast(e.message, 'error'));
  }, [path, key, toast]);
  useEffect(() => { setData(null); load(); }, [load]);
  useEffect(() => {
    if (!refreshMs) return undefined;
    const t = setInterval(load, refreshMs);
    return () => clearInterval(t);
  }, [load, refreshMs]);
  return [data, load];
}

const Section = ({ title, actions, children, note }) => (
  <section className="panel an-panel">
    <div className="panel-head"><h3>{title}</h3><div className="an-actions">{actions}</div></div>
    {note && <p className="muted small an-note">{note}</p>}
    {children}
  </section>
);
const CsvBtn = ({ onClick }) => <button className="btn btn-outline btn-sm" onClick={onClick} title="Download CSV"><Download size={14} /> CSV</button>;

/* ================= tabs ================= */

function Overview({ q }) {
  const [d, reload] = useReport('/admin/analytics/overview', q, 30000);
  if (!d) return <Spinner />;
  const k = d.kpis;
  const r = d.realtime;
  const g = d.params.group;
  return (
    <>
      <section className="panel realtime">
        <div className="rt-head"><span className="rt-dot" /> <b>Live now</b> <small className="muted">updates every 30 seconds · {formatDate(r.at, true)}</small>
          <button className="icon-btn" onClick={reload} title="Refresh"><RefreshCw size={15} /></button></div>
        <div className="rt-grid">
          {[['Users online', r.users_online], ['Astrologers online', r.astrologers_online], ['Calls in progress', r.calls_now], ['Chats in progress', r.chats_now],
            ['Live streams', r.live_now], ['Live viewers', r.live_viewers], ['Active today', r.active_today], ['Sign-ups today', r.signups_today]].map(([l, v]) => (
            <div key={l}><b>{fmtNum(v)}</b><small>{l}</small></div>
          ))}
        </div>
      </section>
      <div className="kpi-grid">
        <Kpi label="Total users" value={fmtNum(k.total_users)} hint={`${fmtNum(k.total_astrologers)} approved astrologers`} />
        <Kpi label="New registrations" value={fmtNum(k.new_users.value)} growth={k.new_users.growth} />
        <Kpi label="Active users" value={fmtNum(k.active_users.value)} growth={k.active_users.growth} />
        <Kpi label="DAU / WAU / MAU" value={`${fmtNum(k.dau)} / ${fmtNum(k.wau)} / ${fmtNum(k.mau)}`} hint={`Stickiness (DAU ÷ MAU) ${fmtPct(k.stickiness)}`} />
        <Kpi label="Retention day 1 / 7 / 30" value={`${fmtPct(k.retention.d1.rate)} / ${fmtPct(k.retention.d7.rate)} / ${fmtPct(k.retention.d30.rate)}`}
          hint="Share of new users who came back that day" />
      </div>
      <Section title="New registrations & active users" actions={<CsvBtn onClick={() => downloadCsv('users.csv', d.series, [['bucket', 'Period'], ['new_users', 'New users'], ['active_users', 'Active users']])} />}>
        <LineChart data={d.series} group={g} series={[{ key: 'active_users', label: 'Active users' }, { key: 'new_users', label: 'New registrations' }]} />
      </Section>
      <Section title="Daily, weekly & monthly active users" note="Each day: people active that day (DAU), in the 7 days up to it (WAU) and in the 30 days up to it (MAU)."
        actions={<CsvBtn onClick={() => downloadCsv('active-users.csv', d.rolling, [['bucket', 'Date'], ['dau', 'DAU'], ['wau', 'WAU'], ['mau', 'MAU']])} />}>
        <LineChart data={d.rolling} group="day" series={[{ key: 'mau', label: 'MAU' }, { key: 'wau', label: 'WAU' }, { key: 'dau', label: 'DAU' }]} />
      </Section>
    </>
  );
}

function Engagement({ q }) {
  const [d] = useReport('/admin/analytics/engagement', q);
  if (!d) return <Spinner />;
  const top = d.features.slice(0, 4);
  return (
    <>
      <div className="an-two">
        <Section title="Users per feature" note={`Out of ${fmtNum(d.active_users)} active users in this period.`}
          actions={<CsvBtn onClick={() => downloadCsv('feature-engagement.csv', d.features, [['label', 'Feature'], ['users', 'Users'], ['share', '% of active users'], ['hits', 'Opens'], ['guest_hits', 'Guest opens'], ['days_per_user', 'Days used per user']])} />}>
          <HBars items={d.features} valueKey="users" sub={(f) => `${fmtPct(f.share)} of active · ${fmtNum(f.hits)} opens`} />
        </Section>
        <Section title="Content & community">
          <ul className="kv an-kv">
            <li>Mantra / chalisa / aarti plays (all time)<b>{fmtNum(d.content.mantra_plays)}</b></li>
            <li>Bhajan plays (all time)<b>{fmtNum(d.content.bhajan_plays)}</b></li>
            <li>Community posts in period<b>{fmtNum(d.content.community_posts)}</b></li>
            <li>Community joins in period<b>{fmtNum(d.content.community_joins)}</b></li>
            <li>Kundlis / family profiles created<b>{fmtNum(d.content.kundlis)}</b></li>
          </ul>
          <h4 className="an-sub">Most played</h4>
          <HBars items={d.content.top_tracks.map((t) => ({ label: t.title, sub: t.category, plays: +t.plays }))} valueKey="plays" sub={(t) => t.sub} color={SERIES[1]} />
        </Section>
      </div>
      <Section title="Daily users of the top features" note="Top 4 features by users; all 12 are in the CSV."
        actions={<CsvBtn onClick={() => downloadCsv('feature-trend.csv', d.series, [['bucket', 'Period'], ...Object.entries(d.labels)])} />}>
        <LineChart data={d.series} group={q.group || (d.series.length > 45 ? 'week' : 'day')} series={top.map((f) => ({ key: f.key, label: f.label }))} />
      </Section>
    </>
  );
}

function Consultations({ q }) {
  const [d] = useReport('/admin/analytics/consultations', q);
  if (!d) return <Spinner />;
  const t = d.types;
  const label = { chat: 'Chat', audio: 'Audio call', video: 'Video call' };
  return (
    <>
      <div className="kpi-grid three">
        {['chat', 'audio', 'video'].map((k) => (
          <Kpi key={k} label={label[k]} value={`${fmtNum(t[k].completed)} done`}
            hint={`${fmtNum(t[k].minutes)} min · avg ${t[k].avg_minutes} min · ${fmtInr(t[k].revenue)} · ${fmtPct(t[k].missed_rate)} missed · ${fmtNum(t[k].users)} users`} />
        ))}
      </div>
      <Section title="Completed consultations" actions={<CsvBtn onClick={() => downloadCsv('consultations.csv', d.series, [['bucket', 'Period'], ['chat', 'Chat'], ['audio', 'Audio'], ['video', 'Video'], ['minutes', 'Minutes']])} />}>
        <BarChart data={d.series} group={q.group || (d.series.length > 45 ? 'week' : 'day')} series={[{ key: 'chat', label: 'Chat' }, { key: 'audio', label: 'Audio' }, { key: 'video', label: 'Video' }]} />
      </Section>
      <div className="an-two">
        <Section title="Busiest hours" note="Consultation requests by hour of day.">
          <BarChart data={d.hours.map((n, h) => ({ h, n }))} xKey="h" labelFn={(r) => `${r.h}:00`} series={[{ key: 'n', label: 'Requests' }]} height={200} />
        </Section>
        <Section title="Live streams">
          <ul className="kv an-kv">
            <li>Streams<b>{fmtNum(d.live.sessions)}</b></li>
            <li>Total peak viewers<b>{fmtNum(d.live.viewers)}</b></li>
            <li>Average peak viewers<b>{fmtNum(d.live.avg_viewers)}</b></li>
            <li>Minutes streamed<b>{fmtNum(d.live.minutes)}</b></li>
            <li>Comments<b>{fmtNum(d.live.comments)}</b></li>
            <li>Donations during live<b>{fmtNum(d.live.donations)} · {fmtInr(d.live.donated)}</b></li>
          </ul>
          {d.live.top.length > 0 && <><h4 className="an-sub">Most watched</h4><HBars items={d.live.top.map((s) => ({ label: s.title, host: s.host, viewers: +s.peak_viewers }))} valueKey="viewers" sub={(s) => s.host} color={SERIES[2]} /></>}
        </Section>
      </div>
      <Section title="Top astrologers" actions={<CsvBtn onClick={() => downloadCsv('top-astrologers.csv', d.top_astrologers)} />}>
        <div className="table-wrap flat">
          <table className="admin-table compact">
            <thead><tr><th>Astrologer</th><th className="center">Sessions</th><th className="center">Minutes</th><th className="center">Missed</th><th className="center">Revenue</th><th className="center">Their earning</th><th className="center">Rating</th></tr></thead>
            <tbody>{d.top_astrologers.length === 0 ? <tr><td colSpan="7" className="muted center">No consultations in this period.</td></tr> : d.top_astrologers.map((a) => (
              <tr key={a.id}><td>{a.name}</td><td className="center">{a.sessions}</td><td className="center">{fmtNum(a.minutes)}</td><td className="center">{a.missed}</td>
                <td className="center">{fmtInr(a.revenue)}</td><td className="center">{fmtInr(a.earning)}</td><td className="center">{a.rating || '—'}</td></tr>
            ))}</tbody>
          </table>
        </div>
      </Section>
      <Section title="Bookings" actions={<CsvBtn onClick={() => downloadCsv('bookings.csv', d.bookings.series, [['bucket', 'Period'], ['appointments', 'Appointments'], ['poojas', 'Pooja bookings']])} />}>
        <BarChart data={d.bookings.series} group={q.group || (d.bookings.series.length > 45 ? 'week' : 'day')} series={[{ key: 'appointments', label: 'Appointments' }, { key: 'poojas', label: 'Pooja bookings' }]} height={200} />
        <div className="an-chips">
          {d.bookings.appointments.map((s) => <span key={s.status} className="chip">Appointments {s.status}: <b>{s.n}</b> · {fmtInr(s.amount)}</span>)}
          {d.bookings.poojas.map((s) => <span key={s.payment_status} className="chip">Poojas {s.payment_status}: <b>{s.n}</b> · {fmtInr(s.amount)}</span>)}
        </div>
      </Section>
    </>
  );
}

function Revenue({ q }) {
  const [d] = useReport('/admin/analytics/revenue', q);
  if (!d) return <Spinner />;
  const t = d.totals;
  const g = q.group || (d.series.length > 45 ? 'week' : 'day');
  return (
    <>
      <div className="kpi-grid">
        <Kpi label="Money in (gross)" value={fmtInr(t.gross)} growth={t.gross_growth} hint={`Net after refunds ${fmtInr(t.net)}`} />
        <Kpi label="Wallet recharges" value={fmtInr(t.recharges)} hint={`${fmtNum(d.paying_users)} paying users`} />
        <Kpi label="Store" value={fmtInr(t.store)} />
        <Kpi label="Donations & poojas" value={fmtInr(t.donations + t.poojas)} hint={`Donations ${fmtInr(t.donations)} · poojas ${fmtInr(t.poojas)}`} />
        <Kpi label="Refunds" value={fmtInr(t.refunds)} />
      </div>
      <div className="kpi-grid">
        <Kpi label="Spent on consultations" value={fmtInr(t.consult_spend)} hint="From wallets" />
        <Kpi label="Platform commission" value={fmtInr(t.commission)} />
        <Kpi label="Astrologer earnings" value={fmtInr(t.astro_earnings)} hint={`Payouts made ${fmtInr(t.payouts)}`} />
        <Kpi label="Premium subscriptions" value={fmtInr(t.subscriptions)} hint={`${fmtNum(d.active_members)} active members`} />
        <Kpi label="Digital gifts" value={fmtInr(t.gifts)} hint="Paid from wallets in live and chat" />
        <Kpi label="Consultation packages" value={fmtInr(t.packages)} />
      </div>
      <p className="muted small an-note">Gross counts money that came in from outside the app (recharges, store, online donations / poojas / premium, packages); spending from the wallet is not counted twice.</p>
      <Section title="Money in by source" actions={<CsvBtn onClick={() => downloadCsv('revenue.csv', d.series, [['bucket', 'Period'], ['recharges', 'Wallet recharges'], ['store', 'Store'], ['donations', 'Donations'], ['poojas', 'Poojas'], ['refunds', 'Refunds']])} />}>
        <BarChart data={d.series} group={g} format={fmtInr}
          series={[{ key: 'recharges', label: 'Wallet recharges' }, { key: 'store', label: 'Store' }, { key: 'donations', label: 'Donations' }, { key: 'poojas', label: 'Poojas' }]} />
      </Section>
      <Section title="Refunds" note="Completed refunds, shown separately so they never stack on top of income.">
        <LineChart data={d.series} group={g} format={fmtInr} series={[{ key: 'refunds', label: 'Refunds', color: SERIES[7] }]} height={170} />
      </Section>
      <div className="an-two">
        <Section title="Payments by method" actions={<CsvBtn onClick={() => downloadCsv('payments-by-method.csv', d.payments_by_method)} />}>
          <HBars items={d.payments_by_method.map((m) => ({ label: (m.method || 'other').toUpperCase(), amount: +m.amount, n: m.n }))} valueKey="amount" format={fmtInr} sub={(m) => `${m.n} payments`} />
        </Section>
        <Section title="Payment, refund & package status" actions={<CsvBtn onClick={() => downloadCsv('payment-status.csv', [...d.payments_by_status.map((s) => ({ type: 'payment', ...s })), ...d.refunds_by_status.map((s) => ({ type: 'refund', ...s }))])} />}>
          <div className="table-wrap flat">
            <table className="admin-table compact">
              <thead><tr><th>Type</th><th>Status</th><th className="center">Count</th><th className="center">Amount</th></tr></thead>
              <tbody>
                {d.payments_by_status.map((s) => <tr key={`p${s.status}`}><td>Payment</td><td className="cap">{s.status}</td><td className="center">{s.n}</td><td className="center">{fmtInr(s.amount)}</td></tr>)}
                {d.refunds_by_status.map((s) => <tr key={`r${s.status}`}><td>Refund</td><td className="cap">{String(s.status).replace(/_/g, ' ')}</td><td className="center">{s.n}</td><td className="center">{fmtInr(s.amount)}</td></tr>)}
                {d.packages.map((p) => <tr key={`k${p.name}`}><td>Package</td><td>{p.name}</td><td className="center">{p.sold}</td><td className="center">{fmtInr(p.amount)}</td></tr>)}
                {(d.subscription_plans || []).map((p) => <tr key={`s${p.name}`}><td>Premium</td><td>{p.name}</td><td className="center">{p.sold}</td><td className="center">{fmtInr(p.amount)}</td></tr>)}
              </tbody>
            </table>
          </div>
        </Section>
      </div>
      {d.top_donation_purposes.length > 0 && (
        <Section title="Donations by purpose" actions={<CsvBtn onClick={() => downloadCsv('donations.csv', d.top_donation_purposes)} />}>
          <HBars items={d.top_donation_purposes.map((x) => ({ label: x.purpose, amount: +x.amount, n: x.n }))} valueKey="amount" format={fmtInr} sub={(x) => `${x.n} donations`} color={SERIES[2]} />
        </Section>
      )}
    </>
  );
}

function Notifications({ q }) {
  const [d] = useReport('/admin/analytics/notifications', q);
  if (!d) return <Spinner />;
  const names = { email: 'Email', push: 'Push', whatsapp: 'WhatsApp', inapp: 'In-app' };
  return (
    <>
      <div className="kpi-grid">
        {['email', 'push', 'whatsapp', 'inapp'].map((ch) => {
          const c = d.channels[ch] || {};
          return <Kpi key={ch} label={names[ch]} value={`${fmtNum(c.sent || 0)} sent`}
            hint={`Delivered ${fmtPct(c.delivery_rate)} · opened ${fmtPct(c.open_rate)} · clicked ${fmtPct(c.click_rate)} · ${fmtNum(c.failed || 0)} failed`} />;
        })}
      </div>
      <Section title="Sent, opened & clicked" note={Object.entries(d.tracking).map(([k, v]) => `${names[k]}: ${v}`).join(' · ')}
        actions={<CsvBtn onClick={() => downloadCsv('notifications.csv', d.series, [['bucket', 'Period'], ['sent', 'Sent'], ['opened', 'Opened'], ['clicked', 'Clicked']])} />}>
        <LineChart data={d.series} group={q.group || (d.series.length > 45 ? 'week' : 'day')} series={[{ key: 'sent', label: 'Sent' }, { key: 'opened', label: 'Opened' }, { key: 'clicked', label: 'Clicked' }]} />
      </Section>
      <Section title="Campaign attribution" note="Converted = people who received the campaign and paid within 3 days. Consulted = completed a consultation within 3 days."
        actions={<CsvBtn onClick={() => downloadCsv('campaign-attribution.csv', d.campaigns)} />}>
        <div className="table-wrap flat">
          <table className="admin-table compact">
            <thead><tr><th>Campaign</th><th className="center">Reached</th><th className="center">Opened</th><th className="center">Clicked</th><th className="center">Converted</th><th className="center">Consulted</th><th className="center">Revenue</th></tr></thead>
            <tbody>{d.campaigns.length === 0 ? <tr><td colSpan="7" className="muted center">No campaigns sent in this period.</td></tr> : d.campaigns.map((c) => (
              <tr key={c.id}><td><strong>{c.title}</strong><small>{c.channels} · {formatDate(c.sent_at, true)}</small></td>
                <td className="center">{fmtNum(c.reached)}</td><td className="center">{fmtNum(c.opened)}</td><td className="center">{fmtNum(c.clicked)}</td>
                <td className="center">{fmtNum(c.converted)} <small>{fmtPct(c.conversion_rate)}</small></td><td className="center">{fmtNum(c.consulted)}</td><td className="center">{fmtInr(c.revenue)}</td></tr>
            ))}</tbody>
          </table>
        </div>
      </Section>
      <Section title="Automatic messages" actions={<CsvBtn onClick={() => downloadCsv('automatic-messages.csv', d.events)} />}>
        <div className="table-wrap flat">
          <table className="admin-table compact">
            <thead><tr><th>Message</th><th className="center">Total</th><th className="center">Sent</th><th className="center">Opened</th><th className="center">Clicked</th></tr></thead>
            <tbody>{d.events.length === 0 ? <tr><td colSpan="5" className="muted center">Nothing sent in this period.</td></tr> : d.events.map((e) => (
              <tr key={e.event}><td>{e.event}</td><td className="center">{e.total}</td><td className="center">{e.sent}</td><td className="center">{e.opened}</td><td className="center">{e.clicked}</td></tr>
            ))}</tbody>
          </table>
        </div>
      </Section>
    </>
  );
}

function Funnels({ q }) {
  const [d] = useReport('/admin/analytics/funnels', q);
  if (!d) return <Spinner />;
  return (
    <>
      <p className="muted an-intro">Funnels follow the people who signed up in the selected period and show how many reached each step (at any time since).</p>
      {d.funnels.map((f) => (
        <Section key={f.key} title={f.label} actions={<CsvBtn onClick={() => downloadCsv(`funnel-${f.key}.csv`, f.steps, [['label', 'Step'], ['users', 'Users'], ['of_start', '% of start'], ['of_previous', '% of previous']])} />}>
          <Funnel steps={f.steps} />
        </Section>
      ))}
      <Section title="Weekly retention cohorts" note="Rows: people who joined that week. Columns: % of them active again in each following week."
        actions={<CsvBtn onClick={() => downloadCsv('cohorts.csv', d.cohorts.map((c) => ({ week: c.week, size: c.size, ...Object.fromEntries(c.retention.map((v, i) => [`week_${i + 1}`, v])) })))} />}>
        <CohortGrid cohorts={d.cohorts} />
      </Section>
    </>
  );
}

const TABS = [
  ['overview', 'Users', Users, Overview],
  ['engagement', 'Engagement', Sparkles, Engagement],
  ['consultations', 'Consultations', MessagesSquare, Consultations],
  ['revenue', 'Revenue', IndianRupee, Revenue],
  ['notifications', 'Notifications', BellRing, Notifications],
  ['funnels', 'Funnels & cohorts', Filter, Funnels],
];

export default function Analytics() {
  const { tab = 'overview' } = useParams();
  const [params, setParams] = useSearchParams();
  const current = TABS.find(([k]) => k === tab) || TABS[0];
  usePageTitle(`Analytics · ${current[1]}`);
  const preset = params.get('preset') || (params.get('from') ? 'custom' : '30');
  const [from, to] = preset !== 'custom' && PRESETS[preset] ? PRESETS[preset]() : [params.get('from') || daysAgo(29), params.get('to') || daysAgo(0)];
  const group = params.get('group') || '';
  const q = { from, to, ...(group ? { group } : {}) };
  const setP = (changes) => {
    const p = new URLSearchParams(params);
    Object.entries(changes).forEach(([k, v]) => (v ? p.set(k, v) : p.delete(k)));
    setParams(p, { replace: true });
  };
  const Body = current[3];
  return (
    <div className="analytics-page notify-page">
      <div className="admin-page-head">
        <div><h1><BarChart3 size={22} /> Analytics</h1><p className="muted">Users, engagement, consultations, revenue, notifications and funnels for any period.</p></div>
      </div>
      <div className="an-filters">
        <select value={preset} onChange={(e) => setP({ preset: e.target.value, ...(e.target.value === 'custom' ? { from, to } : { from: '', to: '' }) })}>
          <option value="7">Last 7 days</option><option value="30">Last 30 days</option><option value="90">Last 90 days</option><option value="365">Last 12 months</option>
          <option value="month">This month</option><option value="lastmonth">Last month</option><option value="custom">Custom dates</option>
        </select>
        {preset === 'custom' && (
          <span className="an-dates">
            <input type="date" value={from} max={to} onChange={(e) => setP({ from: e.target.value })} />
            <span>–</span>
            <input type="date" value={to} min={from} max={daysAgo(0)} onChange={(e) => setP({ to: e.target.value })} />
          </span>
        )}
        <select value={group} onChange={(e) => setP({ group: e.target.value })}>
          <option value="">Group: automatic</option><option value="day">By day</option><option value="week">By week</option><option value="month">By month</option>
        </select>
        <span className="muted small"><Radio size={13} /> {bucketLabel(from, 'day', true)} – {bucketLabel(to, 'day', true)}</span>
      </div>
      <div className="page-tabs">
        {TABS.map(([k, l, Icon]) => <NavLink key={k} to={`/admin/analytics/${k}?${params.toString()}`} className={k === current[0] ? 'active' : ''}><Icon size={16} /> {l}</NavLink>)}
      </div>
      <Body q={q} key={`${current[0]}-${from}-${to}-${group}`} />
    </div>
  );
}
