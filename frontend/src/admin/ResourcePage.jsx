import { useCallback, useEffect, useMemo, useState } from 'react';
import { Link, useParams, useSearchParams } from 'react-router-dom';
import { Edit3, Plus, Search, Trash2, Upload, X, Music, ListTree } from 'lucide-react';
import { api, imgUrl } from '../api';
import { Img, Modal, Pagination, Spinner } from '../components/Common';
import { usePageTitle } from '../context/SettingsContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/format';

let schemaPromise = null;
/** Loads the admin content schema once (cached). */
export function loadResources(force = false) {
  if (!schemaPromise || force) schemaPromise = api('/admin/resources').then((r) => r.items).catch((e) => { schemaPromise = null; throw e; });
  return schemaPromise;
}

const optLabel = (field, value) => field.options?.find((o) => String(o.value) === String(value))?.label ?? value;

function CellValue({ field, value, labels }) {
  if (value === null || value === undefined || value === '') return <span className="muted">—</span>;
  switch (field.type) {
    case 'image': return <Img src={value} alt="" className="res-thumb" />;
    case 'audio': return <Music size={16} />;
    case 'bool': return value ? 'Yes' : 'No';
    case 'select': return <span className={`status status-${value}`}>{optLabel(field, value)}</span>;
    case 'ref': return labels?.[field.name]?.[value] ?? `#${value}`;
    case 'date': return formatDate(value);
    default: {
      const s = String(value);
      if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}/.test(s)) return formatDate(s, true);
      return s.length > 70 ? s.slice(0, 70) + '…' : s;
    }
  }
}

function FileField({ field, value, file, onFile, url, onUrl, removed, onRemove }) {
  const isImage = field.type === 'image';
  const preview = file ? URL.createObjectURL(file) : !removed && value ? imgUrl(value) : '';
  return (
    <div className="field">
      <span className="field-label">{field.label}{field.required ? ' *' : ''}</span>
      <div className="file-field">
        {isImage ? (
          <div className="image-preview wide">{preview ? <img src={preview} alt="" /> : <span className="muted">No image</span>}</div>
        ) : (
          preview ? <audio controls src={preview} className="audio-preview" /> : <span className="muted">No audio yet</span>
        )}
        <div className="image-field-actions">
          <label className="btn btn-outline btn-sm">
            <Upload size={14} /> Upload
            <input type="file" hidden accept={isImage ? 'image/jpeg,image/png,image/webp,image/gif' : 'audio/*,.mp3,.m4a,.aac,.ogg,.wav'}
              onChange={(e) => e.target.files[0] && onFile(e.target.files[0])} />
          </label>
          {preview && <button type="button" className="btn btn-danger-ghost btn-sm" onClick={onRemove}>Remove</button>}
        </div>
        <input placeholder="…or paste an https:// link" value={url} onChange={(e) => onUrl(e.target.value)} />
      </div>
    </div>
  );
}

function ResourceForm({ def, row, presets, onSaved, onCancel }) {
  const toast = useToast();
  const isEdit = Boolean(row?.id);
  const [values, setValues] = useState(() => {
    const v = {};
    def.fields.forEach((f) => {
      v[f.name] = row ? row[f.name] : (presets[f.name] ?? f.default ?? (f.type === 'bool' ? false : ''));
    });
    return v;
  });
  const [files, setFiles] = useState({});
  const [urls, setUrls] = useState({});
  const [removed, setRemoved] = useState({});
  const [busy, setBusy] = useState(false);

  const set = (k, v) => setValues((s) => ({ ...s, [k]: v }));

  const submit = async (e) => {
    e.preventDefault();
    setBusy(true);
    const fd = new FormData();
    def.fields.forEach((f) => {
      if (f.type === 'readonly' || f.readonly) return;
      if (f.type === 'image' || f.type === 'audio') {
        if (files[f.name]) fd.append(f.name, files[f.name]);
        else if (urls[f.name]) fd.append(`${f.name}_url`, urls[f.name]);
        else if (removed[f.name]) fd.append(`remove_${f.name}`, '1');
        return;
      }
      const v = values[f.name];
      fd.append(f.name, f.type === 'bool' ? (v ? '1' : '0') : (v ?? ''));
    });
    try {
      await api(isEdit ? `/admin/res/${def.name}/${row.id}` : `/admin/res/${def.name}`, { method: 'POST', body: fd });
      toast(`${def.singular} saved`);
      onSaved();
    } catch (err) {
      toast(err.message, 'error');
    } finally {
      setBusy(false);
    }
  };

  return (
    <form className="res-form" onSubmit={submit}>
      <div className="res-grid">
        {def.fields.map((f) => {
          const v = values[f.name];
          const wide = ['textarea', 'image', 'audio'].includes(f.type) || f.help;
          if (f.type === 'readonly' || f.readonly) {
            if (!isEdit) return null;
            return (
              <div key={f.name} className={`field ${wide ? 'span-2' : ''}`}>
                <span className="field-label">{f.label}</span>
                <div className="readonly-value">{f.type === 'ref' ? optLabel(f, v) : (v === null || v === '' ? '—' : String(v))}</div>
              </div>
            );
          }
          if (f.type === 'image' || f.type === 'audio') {
            return (
              <div key={f.name} className="span-2">
                <FileField field={f} value={row?.[f.name]} file={files[f.name]} url={urls[f.name] || ''} removed={removed[f.name]}
                  onFile={(file) => { setFiles((s) => ({ ...s, [f.name]: file })); setRemoved((s) => ({ ...s, [f.name]: false })); }}
                  onUrl={(u) => setUrls((s) => ({ ...s, [f.name]: u }))}
                  onRemove={() => { setFiles((s) => ({ ...s, [f.name]: null })); setRemoved((s) => ({ ...s, [f.name]: true })); }} />
              </div>
            );
          }
          if (f.type === 'bool') {
            return (
              <label key={f.name} className="toggle-row res-toggle">
                <div><strong>{f.label}</strong></div>
                <input type="checkbox" className="switch-input" checked={Boolean(v)} onChange={(e) => set(f.name, e.target.checked)} />
              </label>
            );
          }
          let input;
          if (f.type === 'textarea') input = <textarea rows={4} value={v ?? ''} required={f.required} onChange={(e) => set(f.name, e.target.value)} />;
          else if (f.type === 'select' || f.type === 'ref') {
            input = (
              <select value={v ?? ''} required={f.required} onChange={(e) => set(f.name, e.target.value)}>
                {!f.required || f.type === 'ref' ? <option value="">{f.type === 'ref' ? '— None —' : 'Select'}</option> : null}
                {f.options.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
              </select>
            );
          } else {
            input = <input type={f.type === 'number' ? 'number' : f.type === 'date' ? 'date' : 'text'} step="any" value={v ?? ''}
              required={f.required} placeholder={f.placeholder || ''} onChange={(e) => set(f.name, e.target.value)} />;
          }
          return (
            <label key={f.name} className={`field ${wide ? 'span-2' : ''}`}>
              <span>{f.label}{f.required ? ' *' : ''}</span>
              {input}
              {f.help && <small className="hint">{f.help}</small>}
            </label>
          );
        })}
      </div>
      <div className="drawer-foot">
        <button type="button" className="btn btn-outline" onClick={onCancel}>Cancel</button>
        <button className="btn btn-primary" disabled={busy}>{busy ? 'Saving…' : 'Save'}</button>
      </div>
    </form>
  );
}

export default function ResourcePage() {
  const { name } = useParams();
  const toast = useToast();
  const [params, setParams] = useSearchParams();
  const [defs, setDefs] = useState(null);
  const [data, setData] = useState(null);
  const [search, setSearch] = useState('');
  const [editing, setEditing] = useState(null);

  const def = useMemo(() => defs?.find((d) => d.name === name), [defs, name]);
  usePageTitle(def?.label || 'Content');

  useEffect(() => { loadResources().then(setDefs).catch((e) => toast(e.message, 'error')); }, [toast]);
  useEffect(() => { setSearch(''); setData(null); }, [name]);

  const query = params.toString();
  const load = useCallback(() => {
    if (!def) return;
    api(`/admin/res/${name}?${query}`).then(setData).catch((e) => toast(e.message, 'error'));
  }, [def, name, query, toast]);
  useEffect(() => { load(); }, [load]);

  if (!defs) return <Spinner />;
  if (!def) return <div className="empty-state big"><h3>Section not found</h3></div>;

  const fieldMap = Object.fromEntries(def.fields.map((f) => [f.name, f]));
  const setParam = (k, v) => {
    const next = new URLSearchParams(params);
    if (v) next.set(k, v); else next.delete(k);
    if (k !== 'page') next.delete('page');
    setParams(next);
  };
  const presets = Object.fromEntries([...params.entries()].filter(([k]) => k.startsWith('f_')).map(([k, v]) => [k.slice(2), v]));

  const toggle = async (row, field) => {
    const value = !row[field];
    setData((d) => ({ ...d, items: d.items.map((x) => (x.id === row.id ? { ...x, [field]: value } : x)) }));
    try { await api(`/admin/res/${name}/${row.id}/toggle`, { method: 'POST', body: { field, value } }); }
    catch (e) { toast(e.message, 'error'); load(); }
  };

  const remove = async (row) => {
    if (!window.confirm(`Delete this ${def.singular.toLowerCase()}?`)) return;
    try { await api(`/admin/res/${name}/${row.id}`, { method: 'DELETE' }); toast('Deleted'); load(); }
    catch (e) { toast(e.message, 'error'); }
  };

  const filterFields = def.filters.map((n) => fieldMap[n]).filter(Boolean);
  const activePresets = Object.entries(presets).filter(([k]) => !def.filters.includes(k));

  return (
    <div>
      <div className="admin-page-head">
        <div>
          <h1>{def.label}</h1>
          <p className="muted">{def.help || (data ? `${data.total} ${data.total === 1 ? 'item' : 'items'}` : 'Loading…')}</p>
        </div>
        {def.can_create && <button className="btn btn-primary" onClick={() => setEditing({})}><Plus size={18} /> Add {def.singular}</button>}
      </div>

      <div className="toolbar">
        <form className="toolbar-search" onSubmit={(e) => { e.preventDefault(); setParam('q', search.trim()); }}>
          <Search size={17} />
          <input placeholder={`Search ${def.label.toLowerCase()}…`} value={search} onChange={(e) => setSearch(e.target.value)} />
        </form>
        {filterFields.map((f) => (
          <select key={f.name} value={params.get(`f_${f.name}`) || ''} onChange={(e) => setParam(`f_${f.name}`, e.target.value)}>
            <option value="">All {f.label.toLowerCase()}</option>
            {f.options.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
          </select>
        ))}
        {activePresets.map(([k, v]) => (
          <button key={k} className="filter-tag" onClick={() => setParam(`f_${k}`, '')}>
            {fieldMap[k]?.label}: {fieldMap[k] ? optLabel(fieldMap[k], v) : v} <X size={13} />
          </button>
        ))}
      </div>

      {!data ? <Spinner /> : data.items.length === 0 ? (
        <div className="empty-state big">
          <h3>Nothing here yet</h3>
          {def.can_create && <button className="btn btn-primary" onClick={() => setEditing({})}><Plus size={18} /> Add {def.singular}</button>}
        </div>
      ) : (
        <div className="table-wrap">
          <table className="admin-table">
            <thead>
              <tr>
                {def.list.map((c) => <th key={c} className={def.toggles.includes(c) ? 'center' : ''}>{fieldMap[c]?.label || c}</th>)}
                <th />
              </tr>
            </thead>
            <tbody>
              {data.items.map((row) => (
                <tr key={row.id}>
                  {def.list.map((c) => (
                    <td key={c} className={def.toggles.includes(c) ? 'center' : ''}>
                      {def.toggles.includes(c)
                        ? <button className={`switch ${row[c] ? 'on' : ''}`} onClick={() => toggle(row, c)} aria-label={c} />
                        : <CellValue field={fieldMap[c] || { type: 'text', name: c }} value={row[c]} labels={data.labels} />}
                    </td>
                  ))}
                  <td className="actions">
                    {def.children.map((ch) => (
                      <Link key={ch.resource} className="btn btn-outline btn-sm" to={`/admin/r/${ch.resource}?f_${name.replace(/s$/, '')}_id=${row.id}`}>
                        <ListTree size={14} /> {ch.label}
                      </Link>
                    ))}
                    <button className="icon-btn" onClick={() => setEditing(row)} title="Edit"><Edit3 size={17} /></button>
                    <button className="icon-btn danger" onClick={() => remove(row)} title="Delete"><Trash2 size={17} /></button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {data && <Pagination page={data.page} pages={data.pages} onChange={(n) => setParam('page', String(n))} />}

      <Modal open={editing !== null} onClose={() => setEditing(null)} title={editing?.id ? `Edit ${def.singular}` : `Add ${def.singular}`} wide>
        {editing !== null && (
          <ResourceForm def={def} row={editing.id ? editing : null} presets={presets}
            onSaved={() => { setEditing(null); load(); }} onCancel={() => setEditing(null)} />
        )}
      </Modal>
    </div>
  );
}
