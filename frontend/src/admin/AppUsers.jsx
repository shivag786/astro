import { useCallback, useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { Gift, Search, Trash2, Ban, CheckCircle2, Wallet, Download, SlidersHorizontal, Users, UserCheck, UserPlus, ShieldOff, Flag } from 'lucide-react';
import { api, apiBlob } from '../api';
import { Modal, Pagination, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate, timeAgo } from '../utils/format';
import { BlockDialog, WalletDialog } from './userDialogs';

const EMPTY = { q: '', status: '', city: '', language: '', joined_days: '', active_days: '', inactive_days: '', wallet: '', birth: '', consulted: '', reported: '', sort: '', page: 1 };
const inr = (n) => `₹${Number(n || 0).toLocaleString('en-IN')}`;

export default function AppUsers() {
  usePageTitle('App Users');
  const toast = useToast();
  const navigate = useNavigate();
  const [data, setData] = useState(null);
  const [f, setF] = useState(EMPTY);
  const [search, setSearch] = useState('');
  const [more, setMore] = useState(false);
  const [gift, setGift] = useState(null);
  const [packages, setPackages] = useState([]);
  const [walletUser, setWalletUser] = useState(null);
  const [blockUser, setBlockUser] = useState(null);

  const load = useCallback(() => {
    api('/admin/app-users', { params: f }).then(setData).catch((e) => toast(e.message, 'error'));
  }, [f, toast]);
  useEffect(() => { load(); }, [load]);
  useEffect(() => { api('/admin/packages').then((r) => setPackages(r.items)).catch(() => {}); }, []);

  const set = (k) => (e) => setF({ ...f, [k]: e.target.value, page: 1 });
  const activeFilters = Object.entries(f).filter(([k, v]) => v && !['q', 'page', 'sort', 'status'].includes(k)).length;

  const remove = async (u) => {
    if (!window.confirm(`Delete ${u.name} permanently with all chats?`)) return;
    try { await api(`/admin/app-users/${u.id}`, { method: 'DELETE' }); toast('User deleted'); load(); } catch (e) { toast(e.message, 'error'); }
  };

  const exportCsv = async () => {
    try {
      const qs = new URLSearchParams(Object.entries({ ...f, page: '', export: 'csv' }).filter(([, v]) => v)).toString();
      const blob = await apiBlob(`/admin/app-users?${qs}`);
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = `users-${new Date().toISOString().slice(0, 10)}.csv`;
      a.click();
      URL.revokeObjectURL(a.href);
    } catch (e) { toast(e.message, 'error'); }
  };

  const givePackage = async (pkgId) => {
    try {
      await api(`/admin/app-users/${gift.id}/package`, { method: 'POST', body: { package_id: pkgId } });
      toast(`Package given to ${gift.name}`);
      setGift(null);
      load();
    } catch (e) { toast(e.message, 'error'); }
  };

  const s = data?.stats;
  return (
    <div>
      <div className="admin-page-head">
        <div>
          <h1>App Users</h1>
          <p className="muted">{data ? `${data.total} users match` : 'Loading…'}</p>
        </div>
        <button className="btn btn-outline" onClick={exportCsv}><Download size={17} /> Export CSV</button>
      </div>

      {s && (
        <div className="user-stats">
          {[[Users, 'Total users', s.total, ''], [UserCheck, 'Active in 7 days', s.active_7d, 'active_days'], [UserPlus, 'New in 30 days', s.new_30d, 'joined_days'], [ShieldOff, 'Blocked', s.blocked, 'blocked']].map(([Icon, label, n, key]) => (
            <button key={label} className="user-stat" onClick={() => setF({ ...EMPTY, ...(key === 'active_days' ? { active_days: '7' } : key === 'joined_days' ? { joined_days: '30' } : key === 'blocked' ? { status: 'blocked' } : {}) })}>
              <Icon size={18} /><span>{label}</span><strong>{Number(n || 0).toLocaleString('en-IN')}</strong>
            </button>
          ))}
        </div>
      )}

      <div className="toolbar">
        <form className="toolbar-search" onSubmit={(e) => { e.preventDefault(); setF({ ...f, q: search, page: 1 }); }}>
          <Search size={17} />
          <input placeholder="Search name, phone, email, referral code…" value={search} onChange={(e) => setSearch(e.target.value)} />
        </form>
        <select value={f.status} onChange={set('status')}><option value="">All statuses</option><option value="active">Active</option><option value="blocked">Blocked</option></select>
        <select value={f.sort} onChange={set('sort')}>
          <option value="">Newest first</option><option value="active">Recently active</option><option value="spent">Highest spend</option>
          <option value="wallet">Wallet balance</option><option value="consultations">Most consultations</option><option value="name">Name A–Z</option>
        </select>
        <button className={`btn btn-outline ${more ? 'on' : ''}`} onClick={() => setMore(!more)}><SlidersHorizontal size={16} /> Filters{activeFilters ? ` (${activeFilters})` : ''}</button>
      </div>
      {more && (
        <div className="panel filter-panel">
          <label className="field"><span>City</span><input value={f.city} onChange={set('city')} placeholder="Any" /></label>
          <label className="field"><span>Language</span>
            <select value={f.language} onChange={set('language')}><option value="">Any</option><option value="en">English</option><option value="hi">Hindi</option><option value="gu">Gujarati</option><option value="mr">Marathi</option></select>
          </label>
          <label className="field"><span>Joined in last … days</span><input type="number" min="0" value={f.joined_days} onChange={set('joined_days')} /></label>
          <label className="field"><span>Active in last … days</span><input type="number" min="0" value={f.active_days} onChange={set('active_days')} /></label>
          <label className="field"><span>Inactive for … days</span><input type="number" min="0" value={f.inactive_days} onChange={set('inactive_days')} /></label>
          <label className="field"><span>Birth details</span><select value={f.birth} onChange={set('birth')}><option value="">Any</option><option value="added">Added</option><option value="missing">Missing</option></select></label>
          <label className="field"><span>Consulted</span><select value={f.consulted} onChange={set('consulted')}><option value="">Any</option><option value="yes">Yes</option><option value="no">Never</option></select></label>
          <label className="field"><span>Wallet</span><select value={f.wallet} onChange={set('wallet')}><option value="">Any</option><option value="positive">Has balance</option></select></label>
          <label className="field"><span>Reported</span><select value={f.reported} onChange={set('reported')}><option value="">Any</option><option value="yes">Reported by astrologers</option></select></label>
          <button className="btn btn-outline btn-sm" onClick={() => { setF(EMPTY); setSearch(''); }}>Clear all</button>
        </div>
      )}

      {!data ? <Spinner /> : data.items.length === 0 ? <div className="empty-state big"><h3>No users found</h3><p>Try other filters, or wait for users to register in the app.</p></div> : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead><tr><th>User</th><th>Astro profile</th><th className="center">Sessions</th><th className="center">Wallet</th><th className="center">Spent</th><th>Joined / active</th><th className="center">Status</th><th /></tr></thead>
            <tbody>
              {data.items.map((u) => (
                <tr key={u.id} className={`clickable ${u.status === 'blocked' ? 'row-muted' : ''}`} onClick={() => navigate(`/admin/app-users/${u.id}`)}>
                  <td>
                    <div className="table-prop" style={{ minWidth: 220 }}>
                      <div className="avatar">{(u.name || '?').charAt(0)}</div>
                      <div><strong>{u.name || 'No name yet'} {u.reports > 0 && <span className="flag-count" title="Reported by astrologers"><Flag size={12} /> {u.reports}</span>}</strong><small>{u.phone}{u.email ? ` · ${u.email}` : ''}</small><small>{u.city}</small></div>
                    </div>
                  </td>
                  <td>{u.sign ? <><strong className="sign">{u.sign}</strong><small>{formatDate(u.birth_date)} {u.birth_time || ''}</small></> : <small className="muted">No birth details</small>}{u.family_count > 0 && <small>{u.family_count} family profile{u.family_count > 1 ? 's' : ''}</small>}</td>
                  <td className="center" onClick={(e) => e.stopPropagation()}><Link to={`/admin/consultations?user_id=${u.id}`}>{u.consultations}</Link></td>
                  <td className="center nowrap">{inr(u.wallet_balance)}{u.bonus_balance > 0 && <small>+ {inr(u.bonus_balance)} bonus</small>}</td>
                  <td className="center nowrap">{inr(u.spent)}</td>
                  <td><small>{formatDate(u.created_at)}</small><small>{u.online ? 'Online now' : u.last_seen_at ? `Seen ${timeAgo(u.last_seen_at)}` : 'Never active'}</small></td>
                  <td className="center"><span className={`status ${u.status === 'active' ? 'status-available' : 'status-rented'}`} title={u.block_reason || ''}>{u.status}</span></td>
                  <td className="actions" onClick={(e) => e.stopPropagation()}>
                    <button className="icon-btn" title="Wallet" onClick={() => setWalletUser(u)}><Wallet size={17} /></button>
                    {packages.length > 0 && <button className="icon-btn" title="Give package" onClick={() => setGift(u)}><Gift size={17} /></button>}
                    {u.status === 'active'
                      ? <button className="icon-btn danger" title="Block" onClick={() => setBlockUser(u)}><Ban size={17} /></button>
                      : <button className="icon-btn" title="Unblock" onClick={() => setBlockUser(u)}><CheckCircle2 size={17} /></button>}
                    <button className="icon-btn danger" title="Delete" onClick={() => remove(u)}><Trash2 size={17} /></button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {data && <Pagination page={data.page} pages={data.pages} onChange={(n) => setF({ ...f, page: n })} />}

      {walletUser && <WalletDialog user={walletUser} onClose={() => setWalletUser(null)} onDone={() => { setWalletUser(null); load(); }} />}
      {blockUser && <BlockDialog who={blockUser} onClose={() => setBlockUser(null)} onDone={() => { setBlockUser(null); load(); }} />}
      <Modal open={Boolean(gift)} onClose={() => setGift(null)} title={`Give a package to ${gift?.name}`}>
        <div className="package-pick">
          {packages.filter((p) => p.is_active).map((p) => (
            <button key={p.id} className="package-option" onClick={() => givePackage(p.id)}>
              <strong>{p.name}</strong>
              <small>{p.chat_minutes} min chat · {p.call_minutes} min video · {p.validity_days} days</small>
            </button>
          ))}
        </div>
      </Modal>
    </div>
  );
}
