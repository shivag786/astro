// Builds a ready-to-upload folder: deploy/public_html  (React build + PHP API)
// Usage (from /frontend):  npm run package
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { join, dirname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(root, 'deploy', 'public_html');
const dist = join(root, 'frontend', 'dist');

if (!existsSync(dist)) {
  console.error('frontend/dist not found - run "npm run build" first.');
  process.exit(1);
}

rmSync(join(root, 'deploy'), { recursive: true, force: true });
mkdirSync(out, { recursive: true });

cpSync(dist, out, { recursive: true });

// Copy API but skip uploaded files (keep the folders + .htaccess)
cpSync(join(root, 'api'), join(out, 'api'), {
  recursive: true,
  filter: (src) => {
    const rel = src.slice(join(root, 'api').length).split(sep).join('/');
    if (!rel.startsWith('/uploads/')) return true;
    if (statSync(src).isDirectory()) return true;
    // keep folder guards and the bundled demo images (sample_*), skip real user uploads
    return rel.endsWith('.htaccess') || rel.endsWith('.gitkeep') || /\/sample_[^/]+$/.test(rel);
  },
});

cpSync(join(root, 'database'), join(root, 'deploy', 'database'), { recursive: true });

// Never ship debug mode: it shows error details and login codes to anyone.
const cfgPath = join(out, 'api', 'config.php');
if (existsSync(cfgPath)) {
  const cfg = readFileSync(cfgPath, 'utf8');
  const safe = cfg.replace(/'debug'\s*=>\s*true/, "'debug' => false");
  if (safe !== cfg) {
    writeFileSync(cfgPath, safe);
    console.log('  (debug turned off in the packaged api/config.php)');
  }
}

const count = (dir) => readdirSync(dir, { withFileTypes: true })
  .reduce((n, d) => n + (d.isDirectory() ? count(join(dir, d.name)) : 1), 0);

console.log(`\n✔ Deploy package ready: ${out}  (${count(out)} files)`);
console.log('  1. Upload the CONTENTS of deploy/public_html to Hostinger public_html');
console.log('  2. Import in phpMyAdmin: schema.sql, astro_app.sql, dharmsetu.sql, astrovani.sql (+ *_sample.sql for demo data)');
console.log('  3. Edit public_html/api/config.php with your Hostinger DB details (debug is already off)\n');
