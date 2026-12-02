import { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { api, imgUrl } from '../api';

const SettingsContext = createContext(null);

const DEFAULTS = {
  site_name: 'Astrovani',
  brand_color: '#4f46e5',
  currency_symbol: '₹',
};

function applyBranding(s) {
  document.documentElement.style.setProperty('--brand', s.brand_color || DEFAULTS.brand_color);
  const icon = document.getElementById('favicon');
  if (icon) icon.href = s.favicon ? imgUrl(s.favicon) : s.logo ? imgUrl(s.logo) : '/astrovani-logo.png';
}

export function SettingsProvider({ children }) {
  const [settings, setSettings] = useState(DEFAULTS);
  const [loaded, setLoaded] = useState(false);

  const refresh = useCallback(async () => {
    try {
      const s = await api('/settings');
      const merged = { ...DEFAULTS, ...s };
      setSettings(merged);
      applyBranding(merged);
    } catch (e) {
      console.error('Could not load settings', e);
    } finally {
      setLoaded(true);
    }
  }, []);

  useEffect(() => { refresh(); }, [refresh]);

  const update = (s) => {
    const merged = { ...DEFAULTS, ...s };
    setSettings(merged);
    applyBranding(merged);
  };

  return (
    <SettingsContext.Provider value={{ settings, loaded, refresh, update }}>
      {children}
    </SettingsContext.Provider>
  );
}

export const useSettings = () => useContext(SettingsContext);

/** Sets the browser tab title as "Page | Site Name". */
export function usePageTitle(title) {
  const { settings } = useSettings();
  useEffect(() => {
    document.title = title ? `${title} | ${settings.site_name}` : `${settings.site_name}${settings.tagline ? ' - ' + settings.tagline : ''}`;
  }, [title, settings.site_name, settings.tagline]);
}
