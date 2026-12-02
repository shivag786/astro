import { useCallback, useEffect, useState } from 'react';
import { Link, NavLink, useParams } from 'react-router-dom';
import { Trophy, MessageSquareHeart, ClipboardList, Settings2, Flame, Coins, Users, Star } from 'lucide-react';
import { api } from '../api';
import { Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';
import { HBars, Kpi, SERIES, downloadCsv, fmtNum } from './charts';

function Overview() {
  const toast = useToast();
  const [d, setD] = useState(null);
  useEffect(() => { api('/admin/engage/overview').then(setD).catch((e) => toast(e.message, 'error')); }, [toast]);
  if (!d) return <Spinner />;
  return (
    <>
      <div className="kpi-grid">
        <Kpi label="Checked in today" value={fmtNum(d.checkins.today)} hint={`${fmtNum(d.checkins.last_7_days)} people in the last 7 days`} />
        <Kpi label="Streaks" value={`avg ${d.checkins.avg_streak} days`} hint={`Longest ever: ${d.checkins.best_streak} days`} />
        <Kpi label="Coins" value={fmtNum(d.coins.outstanding)} hint={`Issued ${fmtNum(d.coins.issued)} · redeemed ${fmtNum(d.coins.redeemed)}`} />
        <Kpi label="Referrals" value={`${fmtNum(d.referrals.rewarded)} rewarded`} hint={`${fmtNum(d.referrals.applied)} people used a friend's code`} />
        <Kpi label="App rating" value={d.feedback.avg_rating ? `${d.feedback.avg_rating} ★` : '—'} hint={`${fmtNum(d.feedback.count)} feedback · ${fmtNum(d.feedback.new)} new`} />
      </div>
      <div className="an-two">
        <section className="panel an-panel">
          <div className="panel-head"><h3><Trophy size={17} /> Badges earned</h3><button className="btn btn-outline btn-sm" onClick={() => downloadCsv('badges.csv', d.badges)}>CSV</button></div>
          <HBars items={d.badges} labelKey="name" valueKey="count" sub={(b) => b.how} />
        </section>
        <section className="panel an-panel">
          <div className="panel-head"><h3><Coins size={17} /> Coins by reason</h3></div>
          {d.coins.by_reason.length === 0 ? <p className="muted small-pad">No coins earned yet. Users earn them by checking in, consulting, ordering, reviewing and inviting friends.</p> : (
            <HBars items={d.coins.by_reason.map((r) => ({ label: r.reason, total: Math.abs(+r.total), n: r.n, neg: +r.total < 0 }))} valueKey="total" color={SERIES[3]}
              sub={(r) => `${r.n} times${r.neg ? ' · spent' : ''}`} />
          )}
        </section>
      </div>
      <div className="an-two">
        <section className="panel an-panel">
          <div className="panel-head"><h3><Flame size={17} /> Longest active streaks</h3></div>
          {d.top_streaks.length === 0 ? <p className="muted small-pad">No check-ins yet.</p> : (
            <ul className="kv an-kv">{d.top_streaks.map((s) => <li key={s.id}><Link to={`/admin/app-users/${s.id}`}>{s.name || `User #${s.id}`}</Link><b>{s.streak} days</b></li>)}</ul>
          )}
        </section>
        <section className="panel an-panel">
          <div className="panel-head"><h3><Users size={17} /> Top referrers</h3></div>
          {d.referrals.top.length === 0 ? <p className="muted small-pad">Nobody has used a referral code yet.</p> : (
            <ul className="kv an-kv">{d.referrals.top.map((r) => <li key={r.id}><Link to={`/admin/app-users/${r.id}`}>{r.name || `User #${r.id}`}</Link><b>{r.invited} invited · {r.rewarded} rewarded</b></li>)}</ul>
          )}
        </section>
      </div>
      <div className="an-two">
        <section className="panel an-panel">
          <div className="panel-head"><h3><Star size={17} /> Interests chosen</h3></div>
          <p className="muted small an-note">{fmtNum(d.personalize_off)} people turned personalised recommendations off · {fmtNum(d.vrat_followers)} follow vrat reminders.</p>
          <HBars items={d.interests} valueKey="users" color={SERIES[2]} />
        </section>
        <section className="panel an-panel">
          <div className="panel-head"><h3>Promo codes</h3><Link to="/admin/r/promo_codes" className="btn btn-outline btn-sm">Manage</Link></div>
          <div className="table-wrap flat">
            <table className="admin-table compact">
              <thead><tr><th>Code</th><th>Reward</th><th className="center">Used</th><th>Ends</th></tr></thead>
              <tbody>{d.promos.length === 0 ? <tr><td colSpan="4" className="muted center">No promo codes yet.</td></tr> : d.promos.map((p) => (
                <tr key={p.code} className={+p.is_active ? '' : 'row-muted'}><td><strong>{p.code}</strong><small>{p.title}</small></td>
                  <td>{p.reward === 'coins' ? `${+p.amount} coins` : `₹${+p.amount} bonus`}</td><td className="center">{p.used_count}{p.max_uses ? ` / ${p.max_uses}` : ''}</td><td><small>{p.ends_on || '—'}</small></td></tr>
              ))}</tbody>
            </table>
          </div>
        </section>
      </div>
    </>
  );
}

function Feedback() {
  const toast = useToast();
  const [status, setStatus] = useState('');
  const [items, setItems] = useState(null);
  const load = useCallback(() => { api('/admin/engage/feedback', { params: { status } }).then((r) => setItems(r.items)).catch((e) => toast(e.message, 'error')); }, [status, toast]);
  useEffect(() => { load(); }, [load]);
  const mark = async (f, s) => { try { await api(`/admin/engage/feedback/${f.id}`, { method: 'POST', body: { status: s } }); load(); } catch (e) { toast(e.message, 'error'); } };
  return (
    <section className="panel an-panel">
      <div className="panel-head">
        <h3>App feedback</h3>
        <div className="an-actions">
          <select value={status} onChange={(e) => setStatus(e.target.value)} style={{ width: 'auto' }}><option value="">All</option><option value="new">New</option><option value="read">Read</option><option value="done">Done</option></select>
          {items && <button className="btn btn-outline btn-sm" onClick={() => downloadCsv('feedback.csv', items)}>CSV</button>}
        </div>
      </div>
      {!items ? <Spinner /> : items.length === 0 ? <p className="muted small-pad">No feedback yet. Users send it from Profile → Send Feedback.</p> : (
        <div className="table-wrap flat">
          <table className="admin-table compact">
            <thead><tr><th>When</th><th>From</th><th className="center">Rating</th><th>Message</th><th className="center">Status</th><th /></tr></thead>
            <tbody>{items.map((f) => (
              <tr key={f.id} className={f.status === 'done' ? 'row-muted' : ''}>
                <td><small>{formatDate(f.created_at, true)}</small></td>
                <td>{f.owner_type === 'user' ? <Link to={`/admin/app-users/${f.owner_id}`}>{f.person}</Link> : f.person}<small className="cap">{f.owner_type}{f.context ? ` · ${f.context}` : ''}</small></td>
                <td className="center">{f.rating ? `${f.rating} ★` : '—'}</td>
                <td className="fb-msg">{f.message || <span className="muted">—</span>}</td>
                <td className="center"><span className={`status status-${f.status === 'new' ? 'reserved' : f.status === 'done' ? 'available' : 'new'}`}>{f.status}</span></td>
                <td className="actions">{f.status !== 'done' && <button className="btn btn-outline btn-sm" onClick={() => mark(f, f.status === 'new' ? 'read' : 'done')}>{f.status === 'new' ? 'Mark read' : 'Done'}</button>}</td>
              </tr>
            ))}</tbody>
          </table>
        </div>
      )}
    </section>
  );
}

function Surveys() {
  const toast = useToast();
  const [items, setItems] = useState(null);
  useEffect(() => { api('/admin/engage/surveys').then((r) => setItems(r.items)).catch((e) => toast(e.message, 'error')); }, [toast]);
  if (!items) return <Spinner />;
  return (
    <>
      <div className="tab-head"><p className="muted">Create and edit surveys under Engagement Content → Surveys. Results appear here as people answer.</p><Link to="/admin/r/surveys" className="btn btn-primary">Manage surveys</Link></div>
      {items.length === 0 && <div className="empty-state big"><ClipboardList size={34} /><h3>No surveys yet</h3></div>}
      {items.map((s) => (
        <section key={s.id} className="panel an-panel">
          <div className="panel-head">
            <h3>{s.title} <small className="muted">· {s.responses} responses · {s.audience}{s.reward_coins ? ` · ${s.reward_coins} coins` : ''}{s.is_active ? '' : ' · inactive'}</small></h3>
            <button className="btn btn-outline btn-sm" onClick={() => downloadCsv(`survey-${s.id}.csv`, s.questions.flatMap((q) => (q.tally || (q.answers || []).map((a) => ({ option: a, count: 1 }))).map((t) => ({ question: q.question, answer: t.option, count: t.count }))))}>CSV</button>
          </div>
          <div className="survey-results">
            {s.questions.map((q) => (
              <div key={q.index} className="sq">
                <h4>{q.index + 1}. {q.question} <small className="muted">({q.answered} answered{q.average ? ` · average ${q.average} ★` : ''})</small></h4>
                {q.tally ? <HBars items={q.tally.map((t) => ({ label: t.option, count: t.count }))} valueKey="count" />
                  : <ul className="sq-text">{(q.answers || []).length === 0 ? <li className="muted">No answers yet.</li> : q.answers.map((a, i) => <li key={i}>“{a}”</li>)}</ul>}
              </div>
            ))}
          </div>
        </section>
      ))}
    </>
  );
}

/** Adds ~40 standard festivals of a year (calculated from the Panchang) to the Festival Calendar. */
function FestivalGenerator() {
  const toast = useToast();
  const [year, setYear] = useState(new Date().getFullYear() + 1);
  const [busy, setBusy] = useState(false);
  const [added, setAdded] = useState(null);
  const run = async () => {
    setBusy(true);
    try {
      const r = await api('/admin/engage/festivals/generate', { method: 'POST', body: { year } });
      setAdded(r);
      toast(r.added ? `${r.added} festivals added for ${r.year}` : `All standard festivals for ${r.year} are already in the calendar`);
    } catch (e) { toast(e.message, 'error'); } finally { setBusy(false); }
  };
  return (
    <div className="fest-gen">
      <h4>Festival calendar</h4>
      <p className="hint">Add the standard festivals of a year — Makar Sankranti, Maha Shivratri, Holi, Navratri, Ram Navami, Raksha Bandhan, Janmashtami, Ganesh Chaturthi, Dussehra, Karwa Chauth, Diwali, Chhath and more — calculated from the Panchang for this location, with greetings. Festivals already in the calendar are skipped; you can edit any date afterwards.</p>
      <div className="inline-field" style={{ maxWidth: 360 }}>
        <input type="number" min="2000" max="2100" value={year} onChange={(e) => setYear(Number(e.target.value))} />
        <button type="button" className="btn btn-outline" disabled={busy} onClick={run}>{busy ? 'Calculating…' : 'Add festivals'}</button>
      </div>
      {added?.festivals?.length > 0 && (
        <ul className="fest-list">{added.festivals.map((f) => <li key={f.name}><b>{formatDate(f.date)}</b> {f.name}</li>)}</ul>
      )}
      <p className="muted small">See and edit them in <Link to="/admin/r/festivals">Engagement Content → Festival Calendar</Link>.</p>
    </div>
  );
}

function Settings() {
  const toast = useToast();
  const [f, setF] = useState(null);
  const [busy, setBusy] = useState(false);
  useEffect(() => { api('/admin/engage/settings').then(setF).catch((e) => toast(e.message, 'error')); }, [toast]);
  if (!f) return <Spinner />;
  const set = (k) => (e) => setF({ ...f, [k]: e.target.type === 'checkbox' ? (e.target.checked ? '1' : '0') : e.target.value });
  const num = (k, label) => <label className="field"><span>{label}</span><input type="number" min="0" value={f[k]} onChange={set(k)} /></label>;
  const sw = (k, label, hint) => <label className="toggle-row"><div><strong>{label}</strong>{hint && <small>{hint}</small>}</div><input type="checkbox" className="switch-input" checked={f[k] === '1'} onChange={set(k)} /></label>;
  const save = async (e) => {
    e.preventDefault();
    setBusy(true);
    try { setF(await api('/admin/engage/settings', { method: 'POST', body: f })); toast('Engagement settings saved'); } catch (err) { toast(err.message, 'error'); } finally { setBusy(false); }
  };
  return (
    <form onSubmit={save} className="settings-grid">
      <section className="panel form-panel">
        <h3><Coins size={18} /> Coins</h3>
        <div className="form-grid">
          {num('coin_checkin', 'Daily check-in')}{num('coin_streak7', '7-day streak bonus')}{num('coin_streak30', '30-day streak bonus')}
          {num('coin_consult', 'Per completed consultation')}{num('coin_order', 'Per store order')}{num('coin_review', 'Per review')}{num('coin_badge', 'Per badge')}
        </div>
        <div className="form-grid">{num('coins_per_rupee', 'Coins for ₹1 when redeeming')}{num('coin_min_redeem', 'Minimum coins to redeem')}</div>
        <p className="hint">Redeemed coins become bonus wallet balance (used for consultations, not refundable).</p>
      </section>
      <section className="panel form-panel">
        <h3><Users size={18} /> Referral programme</h3>
        <div className="form-grid">
          {num('referral_bonus', 'Inviter gets (₹ bonus)')}{num('referral_coins', 'Inviter also gets (coins)')}{num('referee_bonus', 'New friend gets (₹ bonus)')}{num('referral_window_days', 'New accounts can enter a code within (days)')}
        </div>
        <p className="hint">Rewards are paid when the invited friend makes their first successful wallet recharge, so fake sign-ups earn nothing.</p>
      </section>
      <section className="panel form-panel">
        <h3><Flame size={18} /> Daily messages</h3>
        {sw('festival_greetings', 'Festival greetings', 'Sent on festivals that have a greeting in the Festival Calendar')}
        {sw('vrat_reminders', 'Vrat reminders', 'The day before, to people who follow that vrat')}
        {sw('anniversary_on', 'Anniversary wishes', 'For users who added their anniversary date')}
        {sw('inspiration_push', 'Daily inspiration push', 'Quote of the day + mantra, sent with the daily horoscope')}
        {sw('streak_reminder', 'Streak reminder in the evening', 'To people who will lose a 2+ day streak')}
        <label className="field"><span>Streak reminder time</span><input type="time" value={f.streak_reminder_time} onChange={set('streak_reminder_time')} /></label>
        <p className="hint">Daily messages go out at the daily horoscope time (Notifications → Settings) and need the scheduler (cron).</p>
      </section>
      <section className="panel form-panel">
        <h3>Re-engagement for inactive users</h3>
        {sw('reengage_on', 'Send automatically')}
        <div className="form-grid">{num('reengage_days', 'When inactive for (days)')}{num('reengage_every_days', 'At most once every (days)')}</div>
        <label className="field"><span>Title</span><input value={f.reengage_title} onChange={set('reengage_title')} /></label>
        <label className="field"><span>Message</span><textarea rows={2} value={f.reengage_body} onChange={set('reengage_body')} /></label>
        <p className="hint">Counts as a promotion: people who unsubscribed from offers do not get it, and quiet hours apply. Edit channels in Message Templates → Re-engagement.</p>
      </section>
      <section className="panel form-panel span-all">
        <h3>Panchang location</h3>
        <div className="form-grid four">
          <label className="field"><span>City</span><input value={f.panchang_city} onChange={set('panchang_city')} /></label>
          <label className="field"><span>Latitude</span><input value={f.panchang_lat} onChange={set('panchang_lat')} /></label>
          <label className="field"><span>Longitude</span><input value={f.panchang_lon} onChange={set('panchang_lon')} /></label>
          <label className="field"><span>Time zone (hours)</span><input value={f.panchang_tz} onChange={set('panchang_tz')} /></label>
        </div>
        <p className="hint">Sunrise-based tithi, nakshatra, yoga, Rahu kaal and the automatic vrats (Ekadashi, Purnima, Amavasya, Pradosh, Chaturthi, Shivratri) use this place. Ujjain is the traditional reference.</p>
        <FestivalGenerator />
      </section>
      <div className="span-all"><button className="btn btn-primary" disabled={busy}>{busy ? 'Saving…' : 'Save settings'}</button></div>
    </form>
  );
}

const TABS = [['overview', 'Rewards & retention', Trophy, Overview], ['feedback', 'Feedback', MessageSquareHeart, Feedback], ['surveys', 'Survey results', ClipboardList, Surveys], ['settings', 'Settings', Settings2, Settings]];

export default function Engagement() {
  const { tab = 'overview' } = useParams();
  const current = TABS.find(([k]) => k === tab) || TABS[0];
  usePageTitle(`Engagement · ${current[1]}`);
  const Body = current[3];
  return (
    <div className="notify-page analytics-page">
      <div className="admin-page-head">
        <div><h1><Trophy size={22} /> Engagement</h1><p className="muted">Check-ins, streaks, coins, badges, referrals, feedback, surveys and automatic retention messages.</p></div>
      </div>
      <div className="page-tabs">{TABS.map(([k, l, Icon]) => <NavLink key={k} to={`/admin/engagement/${k}`} className={k === current[0] ? 'active' : ''}><Icon size={16} /> {l}</NavLink>)}</div>
      <Body />
    </div>
  );
}
