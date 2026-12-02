import { Component, useEffect, useState } from 'react';
import { NavLink, Navigate, Outlet, useLocation, useNavigate } from 'react-router-dom';
import {
  Settings, LogOut, Menu, X, Sparkles, Users, MessagesSquare, LayoutDashboard,
  BadgeIndianRupee, Landmark, Clock, Image, Flame, Music, Sun, MessageSquare, Radio, CalendarCheck, HeartHandshake, Smartphone, Circle, Languages, Type,
  CreditCard, Wallet, Gift, RotateCcw, Banknote, CalendarClock, LayoutGrid, Gem, ShoppingBag, TicketPercent, Bell, LifeBuoy, Search,
  MessagesSquare as ChatsIcon, MessageCircle, ShieldCheck, Crown, BadgeCheck, HandHeart, LayoutTemplate, Lock, HelpCircle, Megaphone, FileText, BarChart3, BellRing, Flag, LineChart, Trophy,
} from 'lucide-react';
import { api, auth } from '../api';
import { Logo, Spinner } from '../components/Common';
import { loadResources } from './ResourcePage';
import { can, isSuper } from './access';

const ICONS = {
  landmark: Landmark, clock: Clock, image: Image, flame: Flame, music: Music, sun: Sun, users: Users,
  'message-square': MessageSquare, radio: Radio, 'calendar-check': CalendarCheck, 'heart-handshake': HeartHandshake, languages: Languages, type: Type,
  'credit-card': CreditCard, wallet: Wallet, 'badge-indian-rupee': BadgeIndianRupee, gift: Gift, 'rotate-ccw': RotateCcw, banknote: Banknote,
  'calendar-clock': CalendarClock, 'layout-grid': LayoutGrid, gem: Gem, 'shopping-bag': ShoppingBag, 'ticket-percent': TicketPercent,
  bell: Bell, 'life-buoy': LifeBuoy, 'message-circle': MessageCircle, 'messages-square': MessagesSquare, crown: Crown, 'badge-check': BadgeCheck, 'hand-heart': HandHeart, 'help-circle': HelpCircle,
};

/** Shows the error instead of a blank page when a page throws while rendering. */
class PageErrorBoundary extends Component {
  state = { error: null };
  static getDerivedStateFromError(error) { return { error }; }
  componentDidUpdate(prev) { if (prev.resetKey !== this.props.resetKey && this.state.error) this.setState({ error: null }); }
  render() {
    if (!this.state.error) return this.props.children;
    return (
      <div className="form-error">
        Something went wrong on this page: {this.state.error.message}
        <button className="btn btn-sm" onClick={() => this.setState({ error: null })}>Try again</button>
      </div>
    );
  }
}

/** Order of resource groups in the sidebar; groups not listed here follow afterwards. */
const GROUP_ORDER = ['Consultations', 'Wallet & Payments', 'Astrovani Store', 'Marketing & Support'];
const GROUP_TITLES = { 'Wallet & Payments': 'Payments & Finance', 'Astrovani Store': 'E-Commerce', 'Marketing & Support': 'Marketing & Support', Engagement: 'Engagement Content' };

export default function AdminLayout() {
  const navigate = useNavigate();
  const location = useLocation();
  const [admin, setAdmin] = useState(null);
  const [menu, setMenu] = useState(false);
  const [resources, setResources] = useState([]);
  const [pending, setPending] = useState(0);
  const [openReports, setOpenReports] = useState(0);
  const [meError, setMeError] = useState('');
  const [meTry, setMeTry] = useState(0);
  const token = auth.get();

  useEffect(() => {
    if (token) loadResources(true).then(setResources).catch(() => {}); // fresh per login: sections depend on permissions
  }, [token]);

  useEffect(() => {
    if (!token) return;
    setMeError('');
    api('/admin/me').then(setAdmin).catch((e) => setMeError(e.message || 'Could not reach the server'));
  }, [token, meTry]);

  useEffect(() => {
    setMenu(false);
    if (token && can(admin, 'astrologers')) api('/admin/astrologers', { params: { approval: 'pending' } }).then((r) => setPending(r.items.length)).catch(() => {});
    if (token && can(admin, 'reports')) api('/admin/reports', { params: { status: 'open' } }).then((r) => setOpenReports(r.total)).catch(() => {});
  }, [location.pathname, token, admin]);

  if (!token) return <Navigate to="/admin/login" replace />;

  const groups = resources.reduce((acc, r) => {
    if (r.name === 'temple_schedule') return acc; // opened from a temple row
    (acc[r.group] = acc[r.group] || []).push(r);
    return acc;
  }, {});
  const groupNames = [...GROUP_ORDER.filter((g) => groups[g]), ...Object.keys(groups).filter((g) => !GROUP_ORDER.includes(g))];

  const logout = async () => {
    try { await api('/admin/logout', { method: 'POST' }); } catch { /* ignore */ }
    auth.clear();
    navigate('/admin/login', { replace: true });
  };

  return (
    <div className="admin">
      <aside className={`admin-sidebar ${menu ? 'open' : ''}`}>
        <div className="admin-brand"><Logo light to="/admin" /><small>Admin Panel</small></div>
        <nav>
          {can(admin, 'dashboard') && <NavLink end to="/admin"><LayoutDashboard size={19} /> Dashboard</NavLink>}
          {can(admin, 'analytics') && <NavLink to="/admin/analytics"><LineChart size={19} /> Analytics</NavLink>}
          {['users', 'astrologers', 'consultations', 'chats', 'reports'].some((m) => can(admin, m)) && <span className="nav-sub">User &amp; Astrologer</span>}
          {can(admin, 'users') && <NavLink to="/admin/app-users"><Users size={19} /> User Management</NavLink>}
          {can(admin, 'astrologers') && <NavLink to="/admin/astrologers"><Sparkles size={19} /> Astrologer Management {pending > 0 && <span className="nav-badge">{pending}</span>}</NavLink>}
          {can(admin, 'consultations') && <NavLink to="/admin/consultations"><MessagesSquare size={19} /> Chats &amp; Calls</NavLink>}
          {can(admin, 'chats') && <NavLink to="/admin/chats"><ChatsIcon size={19} /> All Chats</NavLink>}
          {can(admin, 'reports') && <NavLink to="/admin/reports"><Flag size={19} /> Reports {openReports > 0 && <span className="nav-badge">{openReports}</span>}</NavLink>}
          {groupNames.map((group) => (
            <div key={group} className="nav-group">
              <span className="nav-sub">{GROUP_TITLES[group] || group}</span>
              {groups[group].map((r) => {
                const Icon = ICONS[r.icon] || Circle;
                return <NavLink key={r.name} to={`/admin/r/${r.name}`}><Icon size={19} /> {r.label}</NavLink>;
              })}
            </div>
          ))}
          {can(admin, 'community') && (
            <div className="nav-group">
              <span className="nav-sub">Safety</span>
              <NavLink to="/admin/community"><ShieldCheck size={19} /> Community &amp; Safety</NavLink>
            </div>
          )}
          {can(admin, 'engagement') && (
            <div className="nav-group">
              <span className="nav-sub">Engagement</span>
              <NavLink to="/admin/engagement"><Trophy size={19} /> Rewards &amp; Feedback</NavLink>
            </div>
          )}
          {can(admin, 'notifications') && (
            <div className="nav-group">
              <span className="nav-sub">Notifications</span>
              <NavLink to="/admin/notifications/campaigns"><Megaphone size={19} /> Campaigns</NavLink>
              <NavLink to="/admin/notifications/templates"><FileText size={19} /> Message Templates</NavLink>
              <NavLink to="/admin/notifications/reports"><BarChart3 size={19} /> Delivery Reports</NavLink>
              <NavLink to="/admin/notifications/settings"><BellRing size={19} /> Notification Settings</NavLink>
            </div>
          )}
          <span className="nav-sub">Settings &amp; System</span>
          {can(admin, 'app_settings') && <NavLink to="/admin/dharm-settings"><Smartphone size={19} /> App Settings</NavLink>}
          {can(admin, 'cms') && <NavLink to="/admin/content"><LayoutTemplate size={19} /> App Content</NavLink>}
          {can(admin, 'plans') && <NavLink to="/admin/plans"><BadgeIndianRupee size={19} /> Plans &amp; Pricing</NavLink>}
          {isSuper(admin) && <NavLink to="/admin/admins"><ShieldCheck size={19} /> Admin Users &amp; Roles</NavLink>}
          {isSuper(admin) && <NavLink to="/admin/security"><Lock size={19} /> Security &amp; Audit</NavLink>}
          <NavLink to="/admin/settings"><Settings size={19} /> {can(admin, 'branding') ? 'Profile & Branding' : 'My Profile'}</NavLink>
        </nav>
        <div className="admin-sidebar-foot">
          <button onClick={logout}><LogOut size={18} /> Logout</button>
        </div>
      </aside>
      {menu && <div className="admin-backdrop" onClick={() => setMenu(false)} />}

      <div className="admin-main">
        <header className="admin-topbar">
          <button className="icon-btn admin-menu-btn" onClick={() => setMenu((m) => !m)} aria-label="Menu">{menu ? <X /> : <Menu />}</button>
          <div className="topbar-search"><Search size={16} /><span>Astrovani Admin</span></div>
          <div className="admin-user">
            <div className="avatar">{admin?.name?.charAt(0) || 'A'}</div>
            <div>
              <strong>{admin?.name || '…'}</strong>
              <small>{isSuper(admin) ? 'Super Admin' : 'Sub Admin'}</small>
            </div>
          </div>
        </header>
        <div className="admin-content">
          {admin ? (
            <PageErrorBoundary resetKey={location.pathname}><Outlet context={{ admin, setAdmin }} /></PageErrorBoundary>
          ) : meError ? (
            <div className="form-error">
              Could not load the admin panel: {meError}. Make sure the API server (Apache + MySQL) is running.
              <button className="btn btn-sm" onClick={() => setMeTry((n) => n + 1)}>Retry</button>
            </div>
          ) : <Spinner label="Loading…" />}
        </div>
      </div>
    </div>
  );
}
