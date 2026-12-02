import { Navigate, Route, Routes } from 'react-router-dom';
import AdminLogin from './admin/AdminLogin';
import AdminLayout from './admin/AdminLayout';
import Dashboard from './admin/Dashboard';
import Settings from './admin/Settings';
import Astrologers from './admin/Astrologers';
import AppUsers from './admin/AppUsers';
import Consultations from './admin/Consultations';
import Plans from './admin/Plans';
import ResourcePage from './admin/ResourcePage';
import DharmSettings from './admin/DharmSettings';
import AdminUsers from './admin/AdminUsers';
import Chats from './admin/Chats';
import Notifications from './admin/Notifications';
import UserDetail from './admin/UserDetail';
import Reports from './admin/Reports';
import Analytics from './admin/Analytics';
import Engagement from './admin/Engagement';
import CommunitySafety from './admin/CommunitySafety';
import Security from './admin/Security';
import AppContent from './admin/AppContent';
import { Guard, HomeGuard, ResourceGuard } from './admin/access';

export default function App() {
  return (
    <Routes>
      <Route path="admin/login" element={<AdminLogin />} />
      <Route path="admin" element={<AdminLayout />}>
        <Route index element={<HomeGuard><Dashboard /></HomeGuard>} />
        <Route path="settings" element={<Settings />} />
        <Route path="astrologers" element={<Guard module="astrologers"><Astrologers /></Guard>} />
        <Route path="app-users" element={<Guard module="users"><AppUsers /></Guard>} />
        <Route path="app-users/:id" element={<Guard module="users"><UserDetail /></Guard>} />
        <Route path="reports" element={<Guard module="reports"><Reports /></Guard>} />
        <Route path="analytics" element={<Guard module="analytics"><Analytics /></Guard>} />
        <Route path="engagement" element={<Guard module="engagement"><Engagement /></Guard>} />
        <Route path="community" element={<Guard module="community"><CommunitySafety /></Guard>} />
        <Route path="content" element={<Guard module="cms"><AppContent /></Guard>} />
        <Route path="content/:tab" element={<Guard module="cms"><AppContent /></Guard>} />
        <Route path="security" element={<Guard module="admins"><Security /></Guard>} />
        <Route path="security/:tab" element={<Guard module="admins"><Security /></Guard>} />
        <Route path="engagement/:tab" element={<Guard module="engagement"><Engagement /></Guard>} />
        <Route path="analytics/:tab" element={<Guard module="analytics"><Analytics /></Guard>} />
        <Route path="consultations" element={<Guard module="consultations"><Consultations /></Guard>} />
        <Route path="chats" element={<Guard module="chats"><Chats /></Guard>} />
        <Route path="plans" element={<Guard module="plans"><Plans /></Guard>} />
        <Route path="r/:name" element={<ResourceGuard><ResourcePage /></ResourceGuard>} />
        <Route path="dharm-settings" element={<Guard module="app_settings"><DharmSettings /></Guard>} />
        <Route path="admins" element={<Guard module="admins"><AdminUsers /></Guard>} />
        <Route path="notifications" element={<Guard module="notifications"><Notifications /></Guard>} />
        <Route path="notifications/:tab" element={<Guard module="notifications"><Notifications /></Guard>} />
      </Route>
      <Route path="*" element={<Navigate to="/admin" replace />} />
    </Routes>
  );
}
