import { Navigate, useOutletContext, useParams } from 'react-router-dom';
import { ShieldOff } from 'lucide-react';

/** Super admins can open everything; sub admins only the modules the super admin ticked. */
export const isSuper = (admin) => admin?.role === 'super';
export const can = (admin, module) => isSuper(admin) || (module !== 'admins' && (admin?.permissions || []).includes(module));

/** Fixed pages in sidebar order: [module, path]. Used to send a sub admin to the first page they may open. */
export const PAGES = [
  ['dashboard', '/admin'],
  ['analytics', '/admin/analytics'],
  ['users', '/admin/app-users'],
  ['astrologers', '/admin/astrologers'],
  ['consultations', '/admin/consultations'],
  ['chats', '/admin/chats'],
  ['reports', '/admin/reports'],
  ['notifications', '/admin/notifications'],
  ['engagement', '/admin/engagement'],
  ['community', '/admin/community'],
  ['cms', '/admin/content'],
  ['app_settings', '/admin/dharm-settings'],
  ['plans', '/admin/plans'],
];

export function firstAllowedPath(admin) {
  const page = PAGES.find(([m]) => can(admin, m));
  if (page) return page[1];
  const res = (admin?.permissions || []).find((p) => p.startsWith('res:'));
  return res ? `/admin/r/${res.slice(4)}` : '/admin/settings';
}

export function NoAccess() {
  return (
    <div className="empty-state big">
      <ShieldOff size={40} className="muted" />
      <h3>No access</h3>
      <p>You do not have permission to open this section. Ask the super admin to give you access.</p>
    </div>
  );
}

/** Wraps a route element: shows it only when the logged-in admin has access to [module]. */
export function Guard({ module, children }) {
  const { admin } = useOutletContext();
  return can(admin, module) ? children : <NoAccess />;
}

/** Content resource pages (/admin/r/:name). */
export function ResourceGuard({ children }) {
  const { admin } = useOutletContext();
  const { name } = useParams();
  return can(admin, `res:${name === 'temple_schedule' ? 'temples' : name}`) ? children : <NoAccess />;
}

/** /admin home: the dashboard, or the first page a sub admin may open. */
export function HomeGuard({ children }) {
  const { admin } = useOutletContext();
  return can(admin, 'dashboard') ? children : <Navigate to={firstAllowedPath(admin)} replace />;
}
