import { useEffect, useState } from 'react';
import { Link, NavLink, useParams } from 'react-router-dom';
import { LayoutTemplate, FileText, ArrowUp, ArrowDown, Eye, EyeOff, Image, HelpCircle, LayoutGrid, Gem, TicketPercent, Megaphone, Save } from 'lucide-react';
import { api } from '../api';
import { Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

const LINKS = [
  ['banners', 'Home Banners', Image, '/admin/r/banners'],
  ['faqs', 'FAQs', HelpCircle, '/admin/r/faqs'],
  ['categories', 'Consultation Categories', LayoutGrid, '/admin/r/consult_categories'],
  ['product_categories', 'Product Categories', Gem, '/admin/r/product_categories'],
  ['offers', 'Coupons & Offers', TicketPercent, '/admin/r/coupons'],
  ['announcements', 'Announcements & Popups', Megaphone, '/admin/r/announcements'],
];

function HomeLayout({ d, setD }) {
  const toast = useToast();
  const [list, setList] = useState(d.home_sections);
  const [busy, setBusy] = useState(false);
  const move = (i, dir) => {
    const next = [...list];
    const j = i + dir;
    if (j < 0 || j >= next.length) return;
    [next[i], next[j]] = [next[j], next[i]];
    setList(next);
  };
  const patch = (i, p) => setList(list.map((s, k) => (k === i ? { ...s, ...p } : s)));
  const save = async () => {
    setBusy(true);
    try { const r = await api('/admin/cms', { method: 'POST', body: { home_sections: list } }); setD(r); setList(r.home_sections); toast('Home layout saved – the app shows it the next time it opens'); }
    catch (e) { toast(e.message, 'error'); } finally { setBusy(false); }
  };
  return (
    <div className="cms-home">
      <section className="panel">
        <div className="panel-head"><h3><LayoutTemplate size={17} /> Home screen sections</h3><button className="btn btn-primary btn-sm" disabled={busy} onClick={save}><Save size={15} /> {busy ? 'Saving…' : 'Save layout'}</button></div>
        <p className="muted small-pad">Change the order, hide sections or rename their headings. The app picks this up when it is opened or comes back to the foreground — no app update needed.
          Hiding “Divine Services” also hides those services in the side menu and Profile; to hide single services (e.g. only Live or E-Pooja) use <Link to="/admin/content/features">Features &amp; menu</Link>.</p>
        <ul className="cms-sections">
          {list.map((s, i) => (
            <li key={s.key} className={s.visible ? '' : 'off'}>
              <div className="cms-order">
                <button className="icon-btn" disabled={i === 0} onClick={() => move(i, -1)} aria-label="Move up"><ArrowUp size={16} /></button>
                <button className="icon-btn" disabled={i === list.length - 1} onClick={() => move(i, 1)} aria-label="Move down"><ArrowDown size={16} /></button>
              </div>
              <div className="cms-body">
                <input value={s.title} onChange={(e) => patch(i, { title: e.target.value })} aria-label="Heading" />
                <small>{s.help}</small>
              </div>
              <button className={`btn btn-sm ${s.visible ? 'btn-outline' : 'btn-ghost'}`} onClick={() => patch(i, { visible: !s.visible })}>
                {s.visible ? <><Eye size={15} /> Shown</> : <><EyeOff size={15} /> Hidden</>}
              </button>
            </li>
          ))}
        </ul>
      </section>
      <aside className="cms-phone" aria-label="Preview">
        <div className="cms-phone-screen">
          <div className="cms-phone-head">Astrovani</div>
          {list.filter((s) => s.visible).map((s) => <div key={s.key} className="cms-phone-block"><b>{s.title}</b></div>)}
        </div>
      </aside>
    </div>
  );
}

function Pages({ d, setD }) {
  const toast = useToast();
  const [key, setKey] = useState(d.pages[0].key);
  const [text, setText] = useState(Object.fromEntries(d.pages.map((p) => [p.key, p.body])));
  const [busy, setBusy] = useState(false);
  const page = d.pages.find((p) => p.key === key);
  const save = async () => {
    setBusy(true);
    try { const r = await api('/admin/cms', { method: 'POST', body: { pages: { [key]: text[key] } } }); setD(r); toast(`${page.title} saved`); }
    catch (e) { toast(e.message, 'error'); } finally { setBusy(false); }
  };
  return (
    <section className="panel cms-pages">
      <nav className="cms-page-list">
        {d.pages.map((p) => (
          <button key={p.key} className={p.key === key ? 'on' : ''} onClick={() => setKey(p.key)}>
            <FileText size={15} /> <span>{p.title}</span>{!(text[p.key] || '').trim() && <em>empty</em>}
          </button>
        ))}
      </nav>
      <div className="cms-page-edit">
        <div className="panel-head"><h3>{page.title}</h3><small className="muted">{page.updated_at ? `Last updated ${formatDate(page.updated_at, true)}` : 'Not published yet'}</small></div>
        <textarea rows={18} value={text[key] || ''} onChange={(e) => setText({ ...text, [key]: e.target.value })}
          placeholder={key === 'faq' ? 'Optional extra text. Questions and answers are managed in FAQs.' : 'Write the page. Empty pages are not shown in the app.'} />
        <p className="hint">Plain text; a blank line starts a new paragraph. Shown in the app under Help & Support → Legal & policies{key === 'refund' || key === 'terms' || key === 'privacy' ? ' and on sign-up' : ''}.</p>
        <button className="btn btn-primary" disabled={busy} onClick={save}><Save size={16} /> {busy ? 'Saving…' : 'Publish'}</button>
      </div>
    </section>
  );
}

const PLACES = [['home', 'Home'], ['menu', 'Side menu'], ['profile', 'Profile']];

/** Where each feature is shown (Home / side menu / Profile) and full or short side menu. */
function FeaturesMenu({ d, setD }) {
  const toast = useToast();
  const [features, setFeatures] = useState(d.features);
  const [menu, setMenu] = useState({ style: d.menu.style, short: d.menu.short });
  const [busy, setBusy] = useState(false);
  const divineHidden = d.home_sections.some((s) => s.key === 'services_grid' && !s.visible);
  const toggle = (k, p) => setFeatures(features.map((f) => (f.key === k ? { ...f, shown: { ...f.shown, [p]: !f.shown[p] } } : f)));
  const setAll = (k, v) => setFeatures(features.map((f) => (f.key === k ? { ...f, shown: Object.fromEntries(f.places.map((p) => [p, v])) } : f)));
  const toggleShort = (k) => setMenu({ ...menu, short: menu.short.includes(k) ? menu.short.filter((x) => x !== k) : [...menu.short, k] });
  const save = async () => {
    setBusy(true);
    try {
      const r = await api('/admin/cms', { method: 'POST', body: { features: Object.fromEntries(features.map((f) => [f.key, f.shown])), menu } });
      setD(r); setFeatures(r.features); setMenu({ style: r.menu.style, short: r.menu.short });
      toast('Saved – the app shows it the next time it opens');
    } catch (e) { toast(e.message, 'error'); } finally { setBusy(false); }
  };
  return (
    <div className="cms-features">
      <section className="panel">
        <div className="panel-head"><h3><Eye size={17} /> Where features are shown</h3><button className="btn btn-primary btn-sm" disabled={busy} onClick={save}><Save size={15} /> {busy ? 'Saving…' : 'Save'}</button></div>
        <p className="muted small-pad">Untick a place to hide the feature there. Untick all to switch it off in the app.
          {divineHidden && <> <b>The Home section “Divine Services” is hidden, so Mandir, E-Pooja, Live, Donation, Mantra and Community are also hidden in the side menu and Profile.</b></>}</p>
        <div className="table-wrap flat">
          <table className="admin-table compact">
            <thead><tr><th>Feature</th>{PLACES.map(([p, l]) => <th key={p}>{l}</th>)}<th /></tr></thead>
            <tbody>
              {features.map((f) => {
                const anyOn = f.places.some((p) => f.shown[p]);
                return (
                  <tr key={f.key} className={anyOn ? '' : 'row-muted'}>
                    <td><b>{f.label}</b><br /><small className="muted">{f.help}</small></td>
                    {PLACES.map(([p]) => (
                      <td key={p}>{f.places.includes(p) ? <input type="checkbox" checked={!!f.shown[p]} onChange={() => toggle(f.key, p)} aria-label={`${f.label} – ${p}`} /> : <span className="muted">—</span>}</td>
                    ))}
                    <td><button className="btn btn-sm btn-ghost" onClick={() => setAll(f.key, !anyOn)}>{anyOn ? <><EyeOff size={14} /> Hide everywhere</> : <><Eye size={14} /> Show everywhere</>}</button></td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </section>
      <section className="panel">
        <div className="panel-head"><h3><LayoutGrid size={17} /> Side menu</h3><button className="btn btn-primary btn-sm" disabled={busy} onClick={save}><Save size={15} /> {busy ? 'Saving…' : 'Save'}</button></div>
        <div className="small-pad">
          <label className="radio-row"><input type="radio" checked={menu.style === 'full'} onChange={() => setMenu({ ...menu, style: 'full' })} /> <b>Full menu</b> <small className="muted">– every entry (features hidden above are still left out)</small></label><br />
          <label className="radio-row"><input type="radio" checked={menu.style === 'short'} onChange={() => setMenu({ ...menu, style: 'short' })} /> <b>Short &amp; simple menu</b> <small className="muted">– only the entries ticked below</small></label>
        </div>
        <ul className="cms-sections">
          {d.menu.items.map((m) => (
            <li key={m.key} className={menu.style === 'short' && !menu.short.includes(m.key) ? 'off' : ''}>
              <label style={{ display: 'flex', gap: 10, alignItems: 'center', flex: 1 }}>
                <input type="checkbox" checked={menu.short.includes(m.key)} onChange={() => toggleShort(m.key)} />
                <span>{m.label}</span>
              </label>
              <small className="muted">{menu.short.includes(m.key) ? 'In short menu' : 'Full menu only'}</small>
            </li>
          ))}
        </ul>
      </section>
    </div>
  );
}

const TABS = [['home', 'Home layout', LayoutTemplate, HomeLayout], ['features', 'Features & menu', Eye, FeaturesMenu], ['pages', 'Legal pages', FileText, Pages]];

/** Admin → App Content: home screen layout, legal pages and shortcuts to banners, FAQs and categories. */
export default function AppContent() {
  const { tab = 'home' } = useParams();
  const toast = useToast();
  const [d, setD] = useState(null);
  const current = TABS.find(([k]) => k === tab) || TABS[0];
  usePageTitle(`App Content · ${current[1]}`);
  useEffect(() => { api('/admin/cms').then(setD).catch((e) => toast(e.message, 'error')); }, [toast]);
  const Body = current[3];
  return (
    <div className="notify-page analytics-page">
      <div className="admin-page-head">
        <div><h1><LayoutTemplate size={22} /> App Content</h1><p className="muted">Change what the apps show — home sections, banners, categories, FAQs and legal pages — without an app update.</p></div>
      </div>
      {d && (
        <div className="cms-links">
          {LINKS.map(([k, label, Icon, to]) => (
            <Link key={k} to={to} className="cms-link"><Icon size={18} /><span>{label}</span><b>{d.counts[k] ?? ''}</b></Link>
          ))}
        </div>
      )}
      <div className="page-tabs">{TABS.map(([k, l, Icon]) => <NavLink key={k} to={`/admin/content/${k}`} className={k === current[0] ? 'active' : ''}><Icon size={16} /> {l}</NavLink>)}</div>
      {!d ? <Spinner /> : <Body d={d} setD={setD} />}
    </div>
  );
}
