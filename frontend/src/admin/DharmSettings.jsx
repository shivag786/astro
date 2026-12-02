import { useEffect, useState } from 'react';
import { Save, Upload, Trash2, Smartphone, IndianRupee, Percent, ShoppingBag, Gift, FileText, KeyRound, MessageCircle, Mail, AlertTriangle, Palette, HandHeart, Crown } from 'lucide-react';
import { api, imgUrl } from '../api';
import { Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';

const LOGIN_METHODS = [
  ['mobile', 'Mobile number + OTP', 'OTP sent by SMS or WhatsApp (choose below)'],
  ['email', 'Email + password', 'Sign up, email verification and forgot password'],
  ['google', 'Google', 'One-tap sign in with a Google account'],
];

/** A password-type box for a saved secret: left empty it keeps the stored value. */
function SecretField({ form, setForm, k, label, placeholder }) {
  const saved = form[`${k}_set`] && !form[`clear_${k}`];
  return (
    <label className="field">
      <span>{label} {saved && <small className="muted">· saved</small>}</span>
      <div className="inline-field">
        <input type="password" autoComplete="new-password" value={form[k] || ''} placeholder={saved ? 'Saved – leave blank to keep' : placeholder}
          onChange={(e) => setForm({ ...form, [k]: e.target.value, [`clear_${k}`]: '' })} />
        {saved && <button type="button" className="btn btn-danger-ghost btn-sm" onClick={() => setForm({ ...form, [k]: '', [`clear_${k}`]: '1' })}>Remove</button>}
      </div>
    </label>
  );
}

const THEME_PRESETS = [
  ['Saffron (default)', '#F97316', '#F2B544', '#0D1033'],
  ['Temple Maroon', '#B4232A', '#E0A526', '#2A0E12'],
  ['Royal Blue', '#2563EB', '#F2B544', '#0B1739'],
  ['Emerald', '#059669', '#E6B54A', '#062A22'],
  ['Mystic Purple', '#7C3AED', '#F2B544', '#170B33'],
  ['Rose Gold', '#DB2777', '#E9B872', '#2A0F1F'],
];
const BODY_FONTS = ['Poppins', 'Roboto', 'Open Sans', 'Lato', 'Montserrat', 'Nunito', 'Inter', 'Mukta', 'Hind', 'Noto Sans', 'Rubik', 'Work Sans'];
const HEADING_FONTS = ['Playfair Display', 'Cinzel', 'Merriweather', 'Lora', 'Marcellus', 'Cormorant Garamond', 'Philosopher', 'Yeseva One', 'Poppins', 'Montserrat'];
const SCALES = [['0.9', 'Small'], ['1', 'Normal'], ['1.1', 'Large'], ['1.2', 'Extra large']];

/** Loads Google Fonts into the admin page so the preview shows the chosen fonts. */
function useGoogleFonts(names) {
  const key = names.filter(Boolean).join('|');
  useEffect(() => {
    if (!key) return;
    const id = 'appearance-fonts';
    let link = document.getElementById(id);
    if (!link) { link = document.createElement('link'); link.id = id; link.rel = 'stylesheet'; document.head.appendChild(link); }
    link.href = `https://fonts.googleapis.com/css2?${key.split('|').map((n) => `family=${encodeURIComponent(n).replace(/%20/g, '+')}:wght@400;600;700`).join('&')}&display=swap`;
  }, [key]);
}

function FontPicker({ label, value, options, onChange }) {
  const custom = !options.includes(value);
  return (
    <label className="field"><span>{label}</span>
      <select value={custom ? '__custom' : value} onChange={(e) => onChange(e.target.value === '__custom' ? '' : e.target.value)}>
        {options.map((f) => <option key={f} value={f}>{f}</option>)}
        <option value="__custom">Other Google font…</option>
      </select>
      {custom && <input value={value} onChange={(e) => onChange(e.target.value)} placeholder="Exact name from fonts.google.com, e.g. Josefin Sans" style={{ marginTop: 8 }} />}
    </label>
  );
}

function ColorField({ label, value, onChange }) {
  return (
    <label className="field color-field"><span>{label}</span>
      <div className="inline-field">
        <input type="color" value={/^#[0-9a-f]{6}$/i.test(value) ? value : '#000000'} onChange={(e) => onChange(e.target.value.toUpperCase())} />
        <input value={value} onChange={(e) => onChange(e.target.value)} maxLength={7} placeholder="#F97316" />
      </div>
    </label>
  );
}

/** Admin → App Settings → App appearance: brand colours, fonts and text size for both apps. */
function AppearanceSettings({ form, setForm }) {
  const set = (k) => (v) => setForm({ ...form, [k]: v });
  const primary = form.app_primary_color;
  const accent = form.app_accent_color;
  const header = form.app_header_color;
  const scale = Number(form.app_font_scale) || 1;
  useGoogleFonts([form.app_font_body, form.app_font_heading]);
  return (
    <section className="panel form-panel span-all">
      <h3><Palette size={18} /> App appearance</h3>
      <p className="hint">Colours, fonts and text size of the user app and astrologer app. Apps pick changes up the next time they open. Fonts other than the built-in Poppins and Playfair Display download once on each phone, then work offline.</p>
      <div className="appearance-grid">
        <div>
          <span className="field-label">Colour presets</span>
          <div className="theme-presets">
            {THEME_PRESETS.map(([name, p, a, h]) => (
              <button type="button" key={name} className={primary === p && accent === a && header === h ? 'active' : ''}
                onClick={() => setForm({ ...form, app_primary_color: p, app_accent_color: a, app_header_color: h })}>
                <span className="swatches"><i style={{ background: h }} /><i style={{ background: p }} /><i style={{ background: a }} /></span>{name}
              </button>
            ))}
          </div>
          <div className="form-grid three">
            <ColorField label="Primary (buttons, links)" value={primary} onChange={set('app_primary_color')} />
            <ColorField label="Accent (gold highlights)" value={accent} onChange={set('app_accent_color')} />
            <ColorField label="Header (night sky)" value={header} onChange={set('app_header_color')} />
          </div>
          <div className="form-grid">
            <FontPicker label="Body font" value={form.app_font_body} options={BODY_FONTS} onChange={set('app_font_body')} />
            <FontPicker label="Heading font" value={form.app_font_heading} options={HEADING_FONTS} onChange={set('app_font_heading')} />
          </div>
          <label className="field"><span>Text size</span>
            <select value={String(scale)} onChange={(e) => set('app_font_scale')(e.target.value)}>
              {SCALES.map(([v, l]) => <option key={v} value={v}>{l}</option>)}
            </select>
          </label>
          <p className="hint">Hindi and Gujarati text always uses the built-in Indian-language fonts as a fallback. Pick a body font such as Mukta or Hind if most of your users read Hindi.</p>
        </div>
        <div className="phone-preview" style={{ fontFamily: `'${form.app_font_body}', sans-serif`, fontSize: 13 * scale }}>
          <div className="pp-head" style={{ background: `linear-gradient(180deg, ${header}, ${header}ee)` }}>
            <small style={{ color: accent }}>Namaste 🙏</small>
            <strong style={{ fontFamily: `'${form.app_font_heading}', serif`, fontSize: 20 * scale }}>Astrovani</strong>
          </div>
          <div className="pp-body">
            <div className="pp-card">
              <strong style={{ fontFamily: `'${form.app_font_heading}', serif`, fontSize: 16 * scale }}>Talk to Astrologers</strong>
              <p>Get instant guidance from verified experts.</p>
              <span className="pp-chip" style={{ background: `${accent}33`, color: '#6b4b00' }}>★ 4.9 · 12k sessions</span>
            </div>
            <button type="button" className="pp-btn" style={{ background: `linear-gradient(135deg, ${primary}, ${primary}cc)` }}>Chat Now</button>
            <button type="button" className="pp-btn outline" style={{ color: primary, borderColor: primary }}>Book Appointment</button>
          </div>
        </div>
      </div>
    </section>
  );
}

/** Admin → App Settings → Login methods: which ways to log in each app shows, plus OTP / email / Google keys. */
function LoginSettings({ form, setForm }) {
  const set = (k) => (e) => setForm({ ...form, [k]: e.target.value });
  const flip = (k) => setForm({ ...form, [k]: form[k] === '1' ? '0' : '1' });
  const on = (k) => form[k] === '1';
  const any = (m) => on(`login_user_${m}`) || on(`login_astro_${m}`);
  const channel = form.otp_channel || 'sms';
  const googleMissing = any('google') && !form.google_client_id;
  return (
    <section className="panel form-panel span-all">
      <h3><KeyRound size={18} /> Login methods</h3>
      <p className="hint">Turn each way of logging in on or off for each app. The apps show only the options that are on, and the server refuses the ones that are off.</p>
      <div className="table-wrap flat">
        <table className="admin-table compact login-methods">
          <thead><tr><th>Method</th><th className="center">User app</th><th className="center">Astrologer app</th></tr></thead>
          <tbody>
            {LOGIN_METHODS.map(([m, label, sub]) => (
              <tr key={m}>
                <td><strong>{label}</strong><small>{sub}</small></td>
                {['user', 'astro'].map((app) => (
                  <td key={app} className="center">
                    <button type="button" className={`switch ${on(`login_${app}_${m}`) ? 'on' : ''}`} onClick={() => flip(`login_${app}_${m}`)} aria-label={`${label} – ${app === 'user' ? 'User' : 'Astrologer'} app`} />
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {googleMissing && <p className="form-error"><AlertTriangle size={15} /> Google login stays hidden in the apps until you enter a Google client ID below.</p>}

      <div className="settings-grid nested">
        {any('mobile') && (
          <div>
            <h4><MessageCircle size={16} /> Mobile OTP delivery</h4>
            <label className="field"><span>Send the OTP by</span>
              <select value={channel} onChange={set('otp_channel')}>
                <option value="sms">SMS</option>
                <option value="whatsapp">WhatsApp</option>
                <option value="whatsapp_sms">WhatsApp, and SMS if WhatsApp fails</option>
              </select>
            </label>
            {channel !== 'sms' && (
              <>
                <p className="hint">Uses the official WhatsApp Cloud API from Meta (developers.facebook.com → WhatsApp). Meta charges per login code (roughly ₹0.10–0.15 each in India); there is no free official route. Create an <b>Authentication</b> template with a copy-code button and enter its name here.</p>
                <label className="field"><span>Phone number ID</span><input value={form.whatsapp_phone_number_id || ''} onChange={set('whatsapp_phone_number_id')} placeholder="1234567890" /></label>
                <SecretField form={form} setForm={setForm} k="whatsapp_token" label="Permanent access token" placeholder="EAAG…" />
                <label className="field"><span>Template name</span><input value={form.whatsapp_template || ''} onChange={set('whatsapp_template')} placeholder="otp_login" /></label>
                <label className="field"><span>Template language code</span><input value={form.whatsapp_template_lang || ''} onChange={set('whatsapp_template_lang')} placeholder="en" /></label>
              </>
            )}
            {channel !== 'whatsapp' && (
              <>
                <SecretField form={form} setForm={setForm} k="sms_api_url" label="SMS API URL" placeholder="https://sms-provider.com/send?key=…&to={phone}&otp={otp}" />
                <p className="hint">Your SMS provider's send link with <code>{'{phone}'}</code> and <code>{'{otp}'}</code> where the number and code go (MSG91, Fast2SMS, Textlocal…).</p>
              </>
            )}
            <p className="hint">Until a provider is set, the apps show the OTP on screen (test mode).</p>
          </div>
        )}

        {any('email') && (
          <div>
            <h4><Mail size={16} /> Email</h4>
            <label className="toggle-row"><div><strong>Require email verification</strong><small>New users confirm a 6-digit code sent to their email</small></div>
              <input type="checkbox" className="switch-input" checked={on('email_verify_required')} onChange={() => flip('email_verify_required')} /></label>
            <label className="field"><span>From email</span><input type="email" value={form.mail_from_email || ''} onChange={set('mail_from_email')} placeholder="no-reply@yourdomain.com" /></label>
            <label className="field"><span>From name</span><input value={form.mail_from_name || ''} onChange={set('mail_from_name')} placeholder="Astrovani" /></label>
            <p className="hint">Verification and password-reset codes are emailed. Leave SMTP host empty to use the server's built-in mail; for reliable delivery use your hosting email's SMTP (Hostinger: smtp.hostinger.com, port 465, SSL).</p>
            <label className="field"><span>SMTP host</span><input value={form.smtp_host || ''} onChange={set('smtp_host')} placeholder="smtp.hostinger.com" /></label>
            <div className="inline-field">
              <label className="field"><span>Port</span><input type="number" value={form.smtp_port || ''} onChange={set('smtp_port')} placeholder="465" /></label>
              <label className="field"><span>Security</span>
                <select value={form.smtp_secure || 'ssl'} onChange={set('smtp_secure')}>
                  <option value="ssl">SSL (port 465)</option><option value="tls">STARTTLS (port 587)</option><option value="none">None</option>
                </select>
              </label>
            </div>
            <label className="field"><span>SMTP username</span><input value={form.smtp_user || ''} onChange={set('smtp_user')} placeholder="no-reply@yourdomain.com" autoComplete="off" /></label>
            <SecretField form={form} setForm={setForm} k="smtp_pass" label="SMTP password" placeholder="Mailbox password" />
          </div>
        )}

        {any('google') && (
          <div>
            <h4><KeyRound size={16} /> Google</h4>
            <label className="field"><span>Google OAuth Web client ID</span><input value={form.google_client_id || ''} onChange={set('google_client_id')} placeholder="1234-abc.apps.googleusercontent.com" /></label>
            <p className="hint">Google Cloud Console → APIs &amp; Services → Credentials: create a <b>Web application</b> client ID (paste it here) and an <b>Android</b> client ID for each app with its package name and SHA-1 signing fingerprint. Free to use.</p>
          </div>
        )}
      </div>
    </section>
  );
}

export default function DharmSettings() {
  usePageTitle('App Settings');
  const toast = useToast();
  const [form, setForm] = useState(null);
  const [image, setImage] = useState(null);
  const [removeImage, setRemoveImage] = useState(false);
  const [busy, setBusy] = useState(false);

  useEffect(() => { api('/admin/dharm-settings').then(setForm).catch((e) => toast(e.message, 'error')); }, [toast]);
  if (!form) return <Spinner />;

  const set = (k) => (e) => setForm({ ...form, [k]: e.target.value });
  const preview = image ? URL.createObjectURL(image) : !removeImage && form.dharm_onboard_image ? imgUrl(form.dharm_onboard_image) : '';

  const save = async (e) => {
    e.preventDefault();
    setBusy(true);
    const fd = new FormData();
    Object.entries(form).forEach(([k, v]) => k !== 'dharm_onboard_image' && fd.append(k, v ?? ''));
    if (image) fd.append('dharm_onboard_image', image);
    if (removeImage) fd.append('remove_dharm_onboard_image', '1');
    try {
      setForm(await api('/admin/dharm-settings', { method: 'POST', body: fd }));
      setImage(null);
      setRemoveImage(false);
      toast('Saved — the apps pick this up on next launch');
    } catch (err) { toast(err.message, 'error'); } finally { setBusy(false); }
  };

  return (
    <form onSubmit={save}>
      <div className="admin-page-head">
        <div>
          <h1>Astrovani App Settings</h1>
          <p className="muted">Branding, payments, commission, store and policy pages for the user app and pandit app.</p>
        </div>
        <button className="btn btn-primary" disabled={busy}><Save size={18} /> {busy ? 'Saving…' : 'Save'}</button>
      </div>
      <div className="settings-grid">
        <LoginSettings form={form} setForm={setForm} />
        <AppearanceSettings form={form} setForm={setForm} />
        <section className="panel form-panel">
          <h3><Smartphone size={18} /> Splash &amp; onboarding</h3>
          <label className="field"><span>App name</span><input value={form.dharm_app_name} onChange={set('dharm_app_name')} /></label>
          <label className="field"><span>Tagline</span><input value={form.dharm_tagline} onChange={set('dharm_tagline')} /></label>
          <label className="field"><span>Splash quote</span><input value={form.dharm_splash_quote} onChange={set('dharm_splash_quote')} /></label>
          <label className="field"><span>Onboarding heading</span><input value={form.dharm_onboard_title} onChange={set('dharm_onboard_title')} /></label>
          <label className="field"><span>Onboarding text</span><textarea rows={3} value={form.dharm_onboard_text} onChange={set('dharm_onboard_text')} /></label>
          <div className="image-field">
            <span className="field-label">Onboarding image (deity / temple artwork)</span>
            <div className="image-preview wide" style={{ height: 160 }}>{preview ? <img src={preview} alt="" /> : <span className="muted">No image</span>}</div>
            <div className="image-field-actions">
              <label className="btn btn-outline btn-sm"><Upload size={14} /> Upload
                <input type="file" hidden accept="image/*" onChange={(e) => { setImage(e.target.files[0] || null); setRemoveImage(false); }} />
              </label>
              {preview && <button type="button" className="btn btn-danger-ghost btn-sm" onClick={() => { setImage(null); setRemoveImage(true); }}><Trash2 size={14} /> Remove</button>}
            </div>
          </div>
        </section>
        <section className="panel form-panel">
          <h3><IndianRupee size={18} /> Payments</h3>
          <label className="field"><span>Payment gateway (wallet recharge, store, donations, e-pooja &amp; premium)</span>
            <select value={form.payment_gateway || 'test'} onChange={set('payment_gateway')}>
              <option value="test">Test mode – payments succeed instantly (for trying the app)</option>
              <option value="upi">UPI – user pays to your UPI ID and enters the UTR; you verify in Payments</option>
              <option value="razorpay">Razorpay – cards, UPI, net banking (keys in api/config.php)</option>
            </select>
          </label>
          <p className="hint">With UPI, users pay with any UPI app (GPay, PhonePe, Paytm), then enter the UTR number. Verify it under Payments &amp; Finance → Payments (and Seva for donations / poojas).</p>
          <label className="field"><span>UPI ID</span><input value={form.upi_id} onChange={set('upi_id')} placeholder="yourname@okhdfcbank" /></label>
          <label className="field"><span>Payee name</span><input value={form.upi_name} onChange={set('upi_name')} /></label>
          <label className="field"><span>Quick donation amounts (comma separated)</span><input value={form.donation_amounts} onChange={set('donation_amounts')} placeholder="101,501,1001,5001" /></label>
          <label className="field"><span>Donation page note</span><textarea rows={3} value={form.donation_note} onChange={set('donation_note')} /></label>
          <label className="field"><span>Minimum wallet recharge (₹)</span><input type="number" min="1" value={form.min_recharge} onChange={set('min_recharge')} /></label>
        </section>
        <section className="panel form-panel">
          <h3><HandHeart size={18} /> Donations &amp; premium</h3>
          <label className="toggle-row"><div><strong>Show donor activity in the app</strong><small>Recent donations on the donation and temple pages. Donors who chose "anonymous" show as "A devotee".</small></div>
            <input type="checkbox" className="switch-input" checked={form.donor_feed_enabled !== '0'} onChange={(e) => setForm({ ...form, donor_feed_enabled: e.target.checked ? '1' : '0' })} /></label>
          <label className="toggle-row"><div><strong>Show donation amounts</strong><small>Off: only names and categories are shown. Donors can also hide their own amount.</small></div>
            <input type="checkbox" className="switch-input" checked={form.donor_feed_show_amounts !== '0'} onChange={(e) => setForm({ ...form, donor_feed_show_amounts: e.target.checked ? '1' : '0' })} /></label>
          <label className="field"><span>Note printed on donation receipts</span><textarea rows={2} value={form.donation_receipt_note} onChange={set('donation_receipt_note')} placeholder="e.g. Donations are eligible for 80G… / Trust registration no." /></label>
          <label className="toggle-row"><div><strong><Crown size={14} /> Premium membership</strong><small>Plans and members are under Premium in the menu.</small></div>
            <input type="checkbox" className="switch-input" checked={form.premium_enabled !== '0'} onChange={(e) => setForm({ ...form, premium_enabled: e.target.checked ? '1' : '0' })} /></label>
        </section>
        <section className="panel form-panel">
          <h3><Percent size={18} /> Astrologer commission &amp; payouts</h3>
          <label className="field"><span>Platform commission (% of each consultation)</span><input type="number" min="0" max="100" value={form.commission_percent} onChange={set('commission_percent')} /></label>
          <p className="hint">The astrologer earns the rest. You can set a different commission for one astrologer in Astrologer Management.</p>
          <label className="field"><span>Minimum withdrawal (₹)</span><input type="number" min="0" value={form.min_withdrawal} onChange={set('min_withdrawal')} /></label>
        </section>
        <section className="panel form-panel">
          <h3><ShoppingBag size={18} /> Store &amp; delivery</h3>
          <label className="field"><span>Shipping charge (₹)</span><input type="number" min="0" value={form.shipping_charge} onChange={set('shipping_charge')} /></label>
          <label className="field"><span>Free shipping on orders above (₹)</span><input type="number" min="0" value={form.free_shipping_above} onChange={set('free_shipping_above')} /></label>
          <label className="field"><span>Cash on delivery up to (₹)</span><input type="number" min="0" value={form.cod_max_amount} onChange={set('cod_max_amount')} /></label>
        </section>
        <section className="panel form-panel">
          <h3><Gift size={18} /> Bonuses</h3>
          <label className="field"><span>Welcome bonus for new users (₹, bonus balance)</span><input type="number" min="0" value={form.welcome_bonus} onChange={set('welcome_bonus')} /></label>
          <label className="field"><span>Referral bonus (₹)</span><input type="number" min="0" value={form.referral_bonus} onChange={set('referral_bonus')} /></label>
        </section>
        <section className="panel form-panel span-all">
          <h3><FileText size={18} /> Policy &amp; information pages</h3>
          <p className="hint">Shown in the apps under Profile → Policies &amp; Information and on the Terms step of sign-up. Plain text; blank lines start a new paragraph.</p>
          {[['page_terms', 'Terms & Conditions'], ['page_privacy', 'Privacy Policy'], ['page_refund', 'Refund & Cancellation Policy'], ['page_about', 'About Astrovani'], ['page_faq', 'FAQs']].map(([k, label]) => (
            <label key={k} className="field"><span>{label}</span><textarea rows={5} value={form[k] || ''} onChange={set(k)} /></label>
          ))}
        </section>
      </div>
    </form>
  );
}
