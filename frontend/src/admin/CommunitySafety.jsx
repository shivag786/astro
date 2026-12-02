import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { ShieldCheck, MessageSquare, Gift, Radio, Ban, Flag, Users } from 'lucide-react';
import { api } from '../api';
import { Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { Kpi, fmtNum } from './charts';

/** Admin → Community & Safety: feed rules, anti-spam, live reactions and gifts, with moderation shortcuts. */
export default function CommunitySafety() {
  usePageTitle('Community & Safety');
  const toast = useToast();
  const [f, setF] = useState(null);
  const [busy, setBusy] = useState(false);
  useEffect(() => { api('/admin/community/settings').then(setF).catch((e) => toast(e.message, 'error')); }, [toast]);
  if (!f) return <Spinner />;

  const set = (k) => (e) => setF({ ...f, [k]: e.target.type === 'checkbox' ? (e.target.checked ? '1' : '0') : e.target.value });
  const sw = (k, label, hint) => (
    <label className="toggle-row"><div><strong>{label}</strong>{hint && <small>{hint}</small>}</div><input type="checkbox" className="switch-input" checked={f[k] === '1'} onChange={set(k)} /></label>
  );
  const num = (k, label) => <label className="field"><span>{label}</span><input type="number" min="0" value={f[k]} onChange={set(k)} /></label>;
  const save = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      const { stats, ...body } = f;
      setF(await api('/admin/community/settings', { method: 'POST', body }));
      toast('Community & safety settings saved');
    } catch (err) { toast(err.message, 'error'); } finally { setBusy(false); }
  };
  const s = f.stats || {};

  return (
    <div className="notify-page analytics-page">
      <div className="admin-page-head">
        <div>
          <h1><ShieldCheck size={22} /> Community &amp; Safety</h1>
          <p className="muted">Community feed rules, anti-spam protection, live reactions and digital gifts.</p>
        </div>
      </div>

      <div className="kpi-grid">
        <Kpi label="Posts today" value={fmtNum(s.posts_today)} hint={`${fmtNum(s.comments_today)} comments today`} />
        <Kpi label="Waiting for approval" value={fmtNum(s.pending_posts)} hint={`${fmtNum(s.hidden_posts)} posts hidden`} />
        <Kpi label="Open content reports" value={fmtNum(s.open_content_reports)} hint="Posts, comments and messages people reported" />
        <Kpi label="Gifts this month" value={`₹${fmtNum(s.gifts_month)}`} hint={`${fmtNum(s.gift_count_month)} gifts sent`} />
        <Kpi label="Blocks" value={fmtNum(s.blocks)} hint="People who blocked someone in the apps" />
      </div>

      <div className="mod-links">
        <Link className="btn btn-outline btn-sm" to="/admin/r/community_posts?f_status=pending"><MessageSquare size={15} /> Posts to approve</Link>
        <Link className="btn btn-outline btn-sm" to="/admin/r/community_posts"><MessageSquare size={15} /> All posts</Link>
        <Link className="btn btn-outline btn-sm" to="/admin/r/post_comments"><MessageSquare size={15} /> Comments</Link>
        <Link className="btn btn-outline btn-sm" to="/admin/r/live_comments"><Radio size={15} /> Live chat</Link>
        <Link className="btn btn-outline btn-sm" to="/admin/r/gifts"><Gift size={15} /> Gifts</Link>
        <Link className="btn btn-outline btn-sm" to="/admin/r/gift_sends"><Gift size={15} /> Gift history</Link>
        <Link className="btn btn-outline btn-sm" to="/admin/reports"><Flag size={15} /> Reports</Link>
      </div>

      <form onSubmit={save} className="settings-grid">
        <section className="panel form-panel">
          <h3><Users size={18} /> Community feed</h3>
          {sw('community_user_posts', 'Users can post', 'Members can write posts with a photo in communities they joined. Astrologers can always post in their own community.')}
          {sw('community_post_approval', 'Approve user posts first', 'New user posts wait in Community Posts (status "Waiting for approval") until you set them to Visible.')}
          <p className="hint">Everyone can like, comment on and share posts. Astrologers can delete comments and pin posts in the communities they run.</p>
        </section>

        <section className="panel form-panel">
          <h3><Ban size={18} /> Anti-spam</h3>
          {sw('spam_block_links', 'Block links', 'Website, WhatsApp and Telegram links in posts, comments, live chat and chats.')}
          {sw('spam_block_phone', 'Block phone numbers', 'Stops people moving consultations outside the app.')}
          <div className="form-grid">
            {num('spam_max_per_minute', 'Messages per minute (0 = no limit)')}
            {num('spam_auto_hide_reports', 'Hide a post / comment after this many reports (0 = never)')}
          </div>
          <label className="field">
            <span>Banned words (comma separated)</span>
            <textarea rows={3} value={f.spam_banned_words} onChange={set('spam_banned_words')} placeholder="e.g. scam, fraud, whatsapp me" />
          </label>
          <p className="hint">Chats allow 3× the per-minute limit; posts allow half of it. Repeating the same message is always blocked.</p>
        </section>

        <section className="panel form-panel">
          <h3><Radio size={18} /> Live streams</h3>
          <label className="field">
            <span>Reaction emojis (comma separated, up to 8)</span>
            <input value={f.live_reactions} onChange={set('live_reactions')} />
          </label>
          <p className="hint">Viewers tap these to send floating reactions. Hosts can delete messages, mute or block viewers and turn comments off from the Pandit app.</p>
        </section>

        <section className="panel form-panel">
          <h3><Gift size={18} /> Digital gifts</h3>
          {sw('gifts_enabled', 'Gifts on', 'Users send animated gifts to astrologers in live sessions and chats, paid from their wallet.')}
          <label className="field">
            <span>Commission on gifts (%)</span>
            <input type="number" min="0" max="100" step="0.5" value={f.gift_commission_percent} onChange={set('gift_commission_percent')} placeholder="Same as the astrologer's commission" />
          </label>
          <p className="hint">The astrologer earns the gift price minus this commission; it shows in their Earnings. Edit gifts, prices and animations in <Link to="/admin/r/gifts">Gifts</Link>.</p>
        </section>

        <div className="span-all"><button className="btn btn-primary" disabled={busy}>{busy ? 'Saving…' : 'Save settings'}</button></div>
      </form>
    </div>
  );
}
