// Run with node docs/roadmap/serve.mjs. Only the review files are served.
import { createServer } from 'node:http';
import { readFileSync, writeFileSync, renameSync, existsSync } from 'node:fs';
import { createHash } from 'node:crypto';

const port = Number(process.env.ROADMAP_PORT || 41732);
const host = '127.0.0.1:' + port;
const file = path => new URL(path, import.meta.url);
const notes = file('feedback.local.json');
const temp = file('feedback.local.json.tmp');
const assets = new Map([
  ['/', ['index.html', 'text/html']],
  ['/style.css', ['style.css', 'text/css']],
  ['/ideas.js', ['ideas.js', 'text/javascript']],
  ['/review.js', ['review.js', 'text/javascript']],
  ['/art/refuge.png', ['../../art/refuge.png', 'image/png']],
  ['/art/lantern.svg', ['../../art/lantern.svg', 'image/svg+xml']]
]);
const version = text => '"' + createHash('sha256').update(text).digest('hex') + '"';

createServer(async (req, res) => {
  const finish = (status, data = '') => { res.statusCode = status; res.end(data); };
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Content-Security-Policy', "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'");
  if (req.headers.host !== host) return finish(403);
  try {
    if (req.method === 'GET' && assets.has(req.url)) {
      const [path, mime] = assets.get(req.url);
      res.setHeader('Content-Type', mime);
      return finish(200, readFileSync(file(path)));
    }
    if (req.url !== '/notes') return finish(404);
    let body = '';
    if (req.method === 'PUT') {
      if (req.headers.origin !== 'http://' + host || req.headers['content-type'] !== 'application/json') return finish(403);
      req.setEncoding('utf8');
      for await (const chunk of req) {
        body += chunk;
        if (body.length > 2_000_000) return finish(413);
      }
    }
    // Keep comparison and replacement together so two tabs cannot silently overwrite one another.
    const current = existsSync(notes) ? readFileSync(notes, 'utf8') : '{}';
    res.setHeader('Content-Type', 'application/json');
    if (req.method === 'GET') {
      res.setHeader('ETag', version(current));
      return finish(200, current);
    }
    if (req.method !== 'PUT') return finish(405);
    if (req.headers['if-match'] !== version(current)) return finish(412);
    let parsed;
    try { parsed = JSON.parse(body); } catch { return finish(400); }
    if (!parsed || parsed.constructor !== Object) return finish(400);
    const next = JSON.stringify(parsed, null, 2) + '\n';
    writeFileSync(temp, next, { mode: 0o600 });
    renameSync(temp, notes);
    res.setHeader('ETag', version(next));
    finish(204);
  } catch (error) {
    console.error(error.message);
    finish(500);
  }
}).listen(port, '127.0.0.1', () => console.log('Roadmap open at http://' + host));
