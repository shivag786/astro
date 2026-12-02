export const API_BASE = (import.meta.env.VITE_API_URL || '/api').replace(/\/$/, '');

const TOKEN_KEY = 'admin_token';

export const auth = {
  get: () => {
    try { return localStorage.getItem(TOKEN_KEY); } catch { return null; }
  },
  set: (t) => {
    try { localStorage.setItem(TOKEN_KEY, t); } catch { /* ignore */ }
  },
  clear: () => {
    try { localStorage.removeItem(TOKEN_KEY); } catch { /* ignore */ }
  },
};

/** Builds a full URL for an image stored by the API (or passes through absolute URLs). */
export function imgUrl(path) {
  if (!path) return '';
  if (/^(https?:)?\/\//.test(path) || path.startsWith('data:') || path.startsWith('blob:')) return path;
  return `${API_BASE}/${path.replace(/^\//, '')}`;
}

export async function api(path, { method = 'GET', body, params } = {}) {
  let url = API_BASE + path;
  if (params) {
    const qs = new URLSearchParams(
      Object.entries(params).filter(([, v]) => v !== undefined && v !== null && v !== '')
    ).toString();
    if (qs) url += '?' + qs;
  }

  const headers = {};
  const token = auth.get();
  if (token && path.startsWith('/admin')) headers['X-Auth-Token'] = token;

  let payload;
  if (body instanceof FormData) payload = body;
  else if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(body);
  }

  const res = await fetch(url, { method, headers, body: payload });
  let data = null;
  try { data = await res.json(); } catch { /* non JSON */ }

  if (!res.ok) {
    if (res.status === 401 && path.startsWith('/admin') && path !== '/admin/login') {
      auth.clear();
      if (!location.pathname.endsWith('/admin/login')) location.assign('/admin/login');
    }
    const err = new Error((data && data.error) || `Request failed (${res.status})`);
    err.status = res.status;
    throw err;
  }
  return data;
}

/** Downloads a private admin file (e.g. verification documents) as a Blob. */
export async function apiBlob(path) {
  const res = await fetch(API_BASE + path, { headers: { 'X-Auth-Token': auth.get() || '' } });
  if (!res.ok) throw new Error(`Request failed (${res.status})`);
  return res.blob();
}
