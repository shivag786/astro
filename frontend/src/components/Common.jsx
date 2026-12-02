import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { ImageOff, X } from 'lucide-react';
import { imgUrl } from '../api';
import { useSettings } from '../context/SettingsContext';

/** Built-in Astrovani logo (frontend/public), used when no logo is uploaded or the uploaded file is missing. */
const DEFAULT_LOGO = '/astrovani-logo.png';

export function Logo({ light = false, to = '/' }) {
  const { settings } = useSettings();
  const [failed, setFailed] = useState(false);
  useEffect(() => setFailed(false), [settings.logo]);
  const src = settings.logo && !failed ? imgUrl(settings.logo) : DEFAULT_LOGO;
  return (
    <Link to={to} className={`logo ${light ? 'logo-light' : ''}`} aria-label={settings.site_name}>
      <img src={src} alt={settings.site_name} className="logo-img" onError={() => setFailed(true)} />
      <span className="logo-text">{settings.site_name}</span>
    </Link>
  );
}

/** Image with a graceful placeholder when the file is missing. */
export function Img({ src, alt = '', className = '', ...rest }) {
  const [failed, setFailed] = useState(false);
  useEffect(() => setFailed(false), [src]);
  if (!src || failed) {
    return (
      <div className={`img-fallback ${className}`} aria-label={alt}>
        <ImageOff size={28} />
      </div>
    );
  }
  return <img src={imgUrl(src)} alt={alt} className={className} loading="lazy" onError={() => setFailed(true)} {...rest} />;
}

export function Modal({ open, onClose, title, children, wide = false }) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e) => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', onKey);
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = '';
    };
  }, [open, onClose]);

  if (!open) return null;
  return (
    <div className="modal-backdrop" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className={`modal ${wide ? 'modal-wide' : ''}`} role="dialog" aria-modal="true" aria-label={title}>
        <div className="modal-head">
          <h3>{title}</h3>
          <button className="icon-btn" onClick={onClose} aria-label="Close"><X size={20} /></button>
        </div>
        <div className="modal-body">{children}</div>
      </div>
    </div>
  );
}

/** Coerces an API list field (array, comma-separated string, or object) into an array of values. */
export const toList = (v) => (Array.isArray(v) ? v
  : typeof v === 'string' ? v.split(',').map((x) => x.trim()).filter(Boolean)
  : v && typeof v === 'object' ? Object.values(v) : []);

export function Spinner({ label }) {
  return (
    <div className="spinner-wrap">
      <span className="spinner" />
      {label && <span>{label}</span>}
    </div>
  );
}

export function Pagination({ page, pages, onChange }) {
  if (!pages || pages <= 1) return null;
  const nums = [];
  for (let i = Math.max(1, page - 2); i <= Math.min(pages, page + 2); i++) nums.push(i);
  return (
    <nav className="pagination">
      <button disabled={page <= 1} onClick={() => onChange(page - 1)}>Prev</button>
      {nums[0] > 1 && <span>…</span>}
      {nums.map((n) => (
        <button key={n} className={n === page ? 'active' : ''} onClick={() => onChange(n)}>{n}</button>
      ))}
      {nums[nums.length - 1] < pages && <span>…</span>}
      <button disabled={page >= pages} onClick={() => onChange(page + 1)}>Next</button>
    </nav>
  );
}
