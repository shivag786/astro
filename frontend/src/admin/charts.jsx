import { useEffect, useMemo, useRef, useState } from 'react';

/** Validated categorical palette (fixed order, never cycled). Series past 8 must be folded into "Other". */
export const SERIES = ['#2a78d6', '#eb6834', '#1baf7a', '#eda100', '#e87ba4', '#008300', '#6250d6', '#e34948'];
/** Sequential blue ramp, light → dark (heatmaps); ordinal steps start at 250. */
export const BLUE = ['#cde2fb', '#b7d3f6', '#9ec5f4', '#86b6ef', '#6da7ec', '#5598e7', '#3987e5', '#2a78d6', '#256abf', '#1c5cab', '#184f95', '#104281', '#0d366b'];

export const fmtNum = (n) => Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 1 });
export const fmtInr = (n) => `₹${Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 0 })}`;
export const fmtPct = (n) => (n === null || n === undefined ? '—' : `${Number(n).toLocaleString('en-IN', { maximumFractionDigits: 1 })}%`);

/** Width of the plot container in px, so charts draw at real size (text stays 11px at any width). */
function useWidth(fallback = 720) {
  const ref = useRef(null);
  const [w, setW] = useState(fallback);
  useEffect(() => {
    if (!ref.current) return undefined;
    const ro = new ResizeObserver(([e]) => setW(Math.max(280, Math.round(e.contentRect.width))));
    ro.observe(ref.current);
    return () => ro.disconnect();
  }, []);
  return [ref, w];
}

/** Bucket label for the x axis / tooltip. */
export function bucketLabel(b, group, long = false) {
  const d = new Date(`${b}T00:00:00`);
  if (Number.isNaN(d.getTime())) return b;
  if (group === 'month') return d.toLocaleDateString('en-IN', { month: 'short', year: long ? 'numeric' : '2-digit' });
  if (group === 'week') return `${long ? 'Week of ' : ''}${d.toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}`;
  return d.toLocaleDateString('en-IN', { day: 'numeric', month: 'short', ...(long ? { weekday: 'short' } : {}) });
}

function niceMax(v) {
  if (v <= 0) return 1;
  const p = 10 ** Math.floor(Math.log10(v));
  const n = v / p;
  return (n <= 1 ? 1 : n <= 2 ? 2 : n <= 2.5 ? 2.5 : n <= 5 ? 5 : 10) * p;
}

const shortNum = (t) => (t >= 1e7 ? `${+(t / 1e7).toFixed(1)}Cr` : t >= 1e5 ? `${+(t / 1e5).toFixed(1)}L` : t >= 1000 ? `${+(t / 1000).toFixed(1)}K` : `${+t.toFixed(1)}`);

export function Legend({ series }) {
  if (series.length < 2) return null;
  return (
    <div className="viz-legend">
      {series.map((s, i) => <span key={s.key}><i style={{ background: s.color || SERIES[i] }} />{s.label}</span>)}
    </div>
  );
}

/** Multi-series line chart over buckets with a crosshair + tooltip. One y-axis only. */
export function LineChart({ data, series, group = 'day', format = fmtNum, height = 230, xKey = 'bucket' }) {
  const [hover, setHover] = useState(null);
  const ref = useRef(null);
  const [box, W] = useWidth();
  const H = height;
  const P = { l: 46, r: 14, t: 12, b: 28 };
  const colored = series.map((s, i) => ({ ...s, color: s.color || SERIES[i] }));
  const max = niceMax(Math.max(0, ...data.flatMap((r) => colored.map((s) => Number(r[s.key]) || 0))));
  const x = (i) => P.l + (data.length <= 1 ? (W - P.l - P.r) / 2 : (i * (W - P.l - P.r)) / (data.length - 1));
  const y = (v) => P.t + (H - P.t - P.b) * (1 - (Number(v) || 0) / max);
  const every = Math.max(1, Math.ceil(data.length / Math.max(2, Math.floor(W / 90))));
  const move = (e) => {
    const box = ref.current.getBoundingClientRect();
    const px = ((e.clientX - box.left) / box.width) * W;
    const i = data.length <= 1 ? 0 : Math.round(((px - P.l) / (W - P.l - P.r)) * (data.length - 1));
    setHover(Math.min(data.length - 1, Math.max(0, i)));
  };
  if (!data.length) return <p className="muted small-pad">No data for this period.</p>;
  return (
    <div className="viz">
      <Legend series={colored} />
      <div className="viz-plot" ref={box}>
        <svg ref={ref} width={W} height={H} viewBox={`0 0 ${W} ${H}`} onMouseMove={move} onMouseLeave={() => setHover(null)} role="img" aria-label={colored.map((s) => s.label).join(', ')}>
          {[0, 0.25, 0.5, 0.75, 1].map((t) => (
            <g key={t}>
              <line x1={P.l} x2={W - P.r} y1={y(t * max)} y2={y(t * max)} className="viz-grid" />
              <text x={P.l - 8} y={y(t * max) + 4} textAnchor="end" className="viz-axis">{shortNum(t * max)}</text>
            </g>
          ))}
          {data.map((r, i) => (i % every === 0 || i === data.length - 1) && (
            <text key={r[xKey]} x={x(i)} y={H - 8} textAnchor="middle" className="viz-axis">{bucketLabel(r[xKey], group)}</text>
          ))}
          {colored.map((s) => (
            <polyline key={s.key} fill="none" stroke={s.color} strokeWidth="2" strokeLinejoin="round" strokeLinecap="round"
              points={data.map((r, i) => `${x(i).toFixed(1)},${y(r[s.key]).toFixed(1)}`).join(' ')} />
          ))}
          {data.length === 1 && colored.map((s) => <circle key={s.key} cx={x(0)} cy={y(data[0][s.key])} r="4" fill={s.color} stroke="#fff" strokeWidth="2" />)}
          {hover !== null && (
            <g>
              <line x1={x(hover)} x2={x(hover)} y1={P.t} y2={H - P.b} className="viz-cross" />
              {colored.map((s) => <circle key={s.key} cx={x(hover)} cy={y(data[hover][s.key])} r="4.5" fill={s.color} stroke="#fff" strokeWidth="2" />)}
            </g>
          )}
        </svg>
        {hover !== null && (
          <div className="viz-tip" style={{ left: `${(x(hover) / W) * 100}%` }}>
            <strong>{bucketLabel(data[hover][xKey], group, true)}</strong>
            {colored.map((s) => <span key={s.key}><i style={{ background: s.color }} />{s.label}<b>{format(data[hover][s.key])}</b></span>)}
          </div>
        )}
      </div>
    </div>
  );
}

/** Stacked (or single) vertical bars per bucket, 2px gaps between segments, hover tooltip per column. */
export function BarChart({ data, series, group = 'day', format = fmtNum, height = 230, xKey = 'bucket', labelFn }) {
  const [hover, setHover] = useState(null);
  const [box, W] = useWidth();
  const H = height;
  const P = { l: 46, r: 10, t: 12, b: 28 };
  const colored = series.map((s, i) => ({ ...s, color: s.color || SERIES[i] }));
  const totals = data.map((r) => colored.reduce((t, s) => t + (Number(r[s.key]) || 0), 0));
  const max = niceMax(Math.max(0, ...totals));
  const band = (W - P.l - P.r) / Math.max(1, data.length);
  const bw = Math.max(3, Math.min(34, band * 0.62));
  const yv = (v) => ((H - P.t - P.b) * v) / max;
  const every = Math.max(1, Math.ceil(data.length / Math.max(2, Math.floor(W / 70))));
  const label = labelFn || ((r) => bucketLabel(r[xKey], group));
  if (!data.length) return <p className="muted small-pad">No data for this period.</p>;
  return (
    <div className="viz">
      <Legend series={colored} />
      <div className="viz-plot" ref={box}>
        <svg width={W} height={H} viewBox={`0 0 ${W} ${H}`} onMouseLeave={() => setHover(null)} role="img" aria-label={colored.map((s) => s.label).join(', ')}>
          {[0, 0.25, 0.5, 0.75, 1].map((t) => (
            <g key={t}>
              <line x1={P.l} x2={W - P.r} y1={H - P.b - yv(t * max)} y2={H - P.b - yv(t * max)} className="viz-grid" />
              <text x={P.l - 8} y={H - P.b - yv(t * max) + 4} textAnchor="end" className="viz-axis">{shortNum(t * max)}</text>
            </g>
          ))}
          {data.map((r, i) => {
            const cx = P.l + band * i + band / 2;
            let acc = 0;
            const segs = colored.map((s) => {
              const v = Number(r[s.key]) || 0;
              const h = yv(v);
              const top = H - P.b - acc - h;
              acc += h;
              return v > 0 ? { s, top, h } : null;
            }).filter(Boolean);
            return (
              <g key={r[xKey] ?? i} onMouseEnter={() => setHover(i)}>
                <rect x={cx - band / 2} y={P.t} width={band} height={H - P.t - P.b} fill="transparent" />
                {segs.map((g, j) => {
                  const last = j === segs.length - 1;
                  const h = Math.max(0, g.h - (last ? 0 : 2)); // 2px surface gap between stacked segments
                  return last && h > 4
                    ? <path key={g.s.key} d={`M${cx - bw / 2},${g.top + h} V${g.top + 4} Q${cx - bw / 2},${g.top} ${cx - bw / 2 + 4},${g.top} H${cx + bw / 2 - 4} Q${cx + bw / 2},${g.top} ${cx + bw / 2},${g.top + 4} V${g.top + h} Z`} fill={g.s.color} opacity={hover === null || hover === i ? 1 : 0.55} />
                    : <rect key={g.s.key} x={cx - bw / 2} y={g.top + (last ? 0 : 2)} width={bw} height={h} fill={g.s.color} opacity={hover === null || hover === i ? 1 : 0.55} />;
                })}
                {(i % every === 0 || i === data.length - 1) && <text x={cx} y={H - 8} textAnchor="middle" className="viz-axis">{label(r)}</text>}
              </g>
            );
          })}
        </svg>
        {hover !== null && (
          <div className="viz-tip" style={{ left: `${((P.l + band * hover + band / 2) / W) * 100}%` }}>
            <strong>{labelFn ? labelFn(data[hover]) : bucketLabel(data[hover][xKey], group, true)}</strong>
            {colored.map((s) => <span key={s.key}><i style={{ background: s.color }} />{s.label}<b>{format(data[hover][s.key])}</b></span>)}
            {colored.length > 1 && <span className="viz-tip-total">Total<b>{format(totals[hover])}</b></span>}
          </div>
        )}
      </div>
    </div>
  );
}

/** Ranked horizontal bars (one measure, one hue), value labels in text ink. */
export function HBars({ items, valueKey, labelKey = 'label', format = fmtNum, color = SERIES[0], sub }) {
  const max = Math.max(1, ...items.map((i) => Number(i[valueKey]) || 0));
  return (
    <ul className="hbars">
      {items.map((it) => (
        <li key={it.key || it[labelKey]} title={`${it[labelKey]}: ${format(it[valueKey])}`}>
          <span className="hb-label">{it[labelKey]}{sub && <small>{sub(it)}</small>}</span>
          <span className="hb-track"><i style={{ width: `${((Number(it[valueKey]) || 0) / max) * 100}%`, background: color }} /></span>
          <b>{format(it[valueKey])}</b>
        </li>
      ))}
    </ul>
  );
}

/** Funnel: ordinal blue steps (step 250 → darker), % of start and of previous step. */
export function Funnel({ steps }) {
  const ramp = ['#86b6ef', '#6da7ec', '#5598e7', '#3987e5', '#2a78d6', '#256abf', '#1c5cab'];
  const first = Math.max(1, steps[0]?.users || 0);
  return (
    <ol className="funnel">
      {steps.map((s, i) => (
        <li key={s.label}>
          <span className="fn-label">{i + 1}. {s.label}</span>
          <span className="fn-track"><i style={{ width: `${Math.max(1.5, (s.users / first) * 100)}%`, background: ramp[Math.min(i, ramp.length - 1)] }} /></span>
          <span className="fn-num"><b>{fmtNum(s.users)}</b><small>{fmtPct(s.of_start)} of start{i > 0 ? ` · ${fmtPct(s.of_previous)} from step ${i}` : ''}</small></span>
        </li>
      ))}
    </ol>
  );
}

/** Retention cohort grid: sequential blue by %, text switches to white on dark cells. */
export function CohortGrid({ cohorts }) {
  const cols = Math.max(0, ...cohorts.map((c) => c.retention.length));
  const cell = (v) => {
    const idx = Math.min(BLUE.length - 1, Math.round((v / 100) * (BLUE.length - 1)));
    return { background: BLUE[idx], color: idx >= 7 ? '#fff' : '#0b0b0b' };
  };
  return (
    <div className="table-wrap flat">
      <table className="admin-table compact cohort">
        <thead><tr><th>Joined (week of)</th><th className="center">People</th>{Array.from({ length: cols }, (_, i) => <th key={i} className="center">Week {i + 1}</th>)}</tr></thead>
        <tbody>
          {cohorts.map((c) => (
            <tr key={c.week}>
              <td>{bucketLabel(c.week, 'week')}</td>
              <td className="center">{c.size}</td>
              {Array.from({ length: cols }, (_, i) => {
                const v = c.retention[i];
                return v === undefined ? <td key={i} /> : <td key={i} className="center" style={c.size ? cell(v) : undefined} title={`${v}% came back in week ${i + 1}`}>{c.size ? `${v}%` : '—'}</td>;
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

/** KPI tile: label, hero number, change vs previous period. */
export function Kpi({ label, value, growth, hint }) {
  const up = growth !== null && growth !== undefined && growth >= 0;
  return (
    <div className="kpi">
      <span>{label}</span>
      <strong>{value}</strong>
      {growth !== undefined && (
        <em className={growth === null ? 'muted' : up ? 'ok' : 'warn'}>{growth === null ? 'new' : `${up ? '▲' : '▼'} ${Math.abs(growth)}%`} <small>vs previous period</small></em>
      )}
      {hint && <small className="muted">{hint}</small>}
    </div>
  );
}

/** Downloads rows as a CSV file (Excel-friendly). */
export function downloadCsv(filename, rows, columns) {
  const cols = columns || Object.keys(rows[0] || {}).map((k) => [k, k]);
  const esc = (v) => {
    const s = v === null || v === undefined ? '' : String(v);
    return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const csv = [cols.map(([, l]) => esc(l)).join(','), ...rows.map((r) => cols.map(([k]) => esc(typeof k === 'function' ? k(r) : r[k])).join(','))].join('\n');
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([`﻿${csv}`], { type: 'text/csv;charset=utf-8' }));
  a.download = filename;
  a.click();
  URL.revokeObjectURL(a.href);
}

export function useSeriesTotals(data, keys) {
  return useMemo(() => Object.fromEntries(keys.map((k) => [k, data.reduce((t, r) => t + (Number(r[k]) || 0), 0)])), [data, keys]);
}
