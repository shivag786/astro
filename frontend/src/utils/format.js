export const PURPOSES = {
  rent: { label: 'For Rent', short: 'Rent', verb: 'Rent' },
  sale: { label: 'For Sale', short: 'Buy', verb: 'Buy' },
  lease: { label: 'For Lease', short: 'Lease', verb: 'Lease' },
  pg: { label: 'PG / Co-living', short: 'PG', verb: 'PG' },
};

export const PROPERTY_TYPES = {
  apartment: 'Apartment / Flat',
  house: 'Independent House',
  villa: 'Villa / Bungalow',
  office: 'Office Space',
  shop: 'Shop / Showroom',
  plot: 'Plot / Land',
  warehouse: 'Warehouse / Godown',
  pg: 'PG / Hostel',
};

export const FURNISHING = {
  furnished: 'Fully Furnished',
  'semi-furnished': 'Semi Furnished',
  unfurnished: 'Unfurnished',
};

export const TENANTS = {
  any: 'Anyone',
  family: 'Family',
  bachelors: 'Bachelors',
  female: 'Women only',
  male: 'Men only',
  company: 'Company / Business',
};

export const STATUSES = {
  available: 'Available',
  reserved: 'Reserved',
  rented: 'Rented Out',
  sold: 'Sold',
};

export const FORM_TYPES = {
  property: 'Property Enquiries',
  contact: 'Contact Form',
  requirement: 'Requirements',
  chatbot: 'Chatbot Leads',
};

export const COMMON_AMENITIES = [
  'Lift', 'Power Backup', 'Covered Parking', '24x7 Security', 'CCTV', 'Gym', 'Swimming Pool',
  'Clubhouse', 'Children Play Area', 'Garden', 'Modular Kitchen', 'Air Conditioning', 'Wi-Fi Ready',
  'Gas Pipeline', 'Intercom', 'Rain Water Harvesting', 'Visitor Parking', 'Gated Community',
  'Meals Included', 'Housekeeping', 'Laundry', 'Pantry', 'Conference Room', 'Main Road Facing',
];

/** Indian-style compact price: 45,000 · 12.5 L · 3.25 Cr */
export function formatPrice(value, currency = '₹') {
  const n = Number(value) || 0;
  if (n >= 1e7) return `${currency}${trim(n / 1e7)} Cr`;
  if (n >= 1e5) return `${currency}${trim(n / 1e5)} L`;
  return `${currency}${n.toLocaleString('en-IN')}`;
}

function trim(n) {
  return n.toFixed(2).replace(/\.?0+$/, '');
}

export function priceSuffix(purpose) {
  return purpose === 'rent' || purpose === 'lease' || purpose === 'pg' ? '/month' : '';
}

export function formatDate(d, withTime = false) {
  if (!d) return '';
  const date = new Date(String(d).replace(' ', 'T'));
  if (isNaN(date)) return d;
  return date.toLocaleString('en-IN', {
    day: 'numeric', month: 'short', year: 'numeric',
    ...(withTime ? { hour: 'numeric', minute: '2-digit' } : {}),
  });
}

export function timeAgo(d) {
  const date = new Date(String(d).replace(' ', 'T'));
  const s = Math.floor((Date.now() - date) / 1000);
  if (s < 60) return 'just now';
  if (s < 3600) return `${Math.floor(s / 60)} min ago`;
  if (s < 86400) return `${Math.floor(s / 3600)} hr ago`;
  if (s < 604800) return `${Math.floor(s / 86400)} days ago`;
  return formatDate(d);
}

export function telLink(phone) {
  return 'tel:' + String(phone || '').replace(/[^\d+]/g, '');
}

export function waLink(phone, text = '') {
  const digits = String(phone || '').replace(/\D/g, '');
  return `https://wa.me/${digits}${text ? '?text=' + encodeURIComponent(text) : ''}`;
}

export function bhkLabel(p) {
  if (p.property_type === 'pg') return null;
  return p.bedrooms ? `${p.bedrooms} BHK` : null;
}
