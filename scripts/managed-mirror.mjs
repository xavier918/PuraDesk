import { execFile, spawn } from 'node:child_process';
import { createHash, randomUUID, X509Certificate } from 'node:crypto';
import { mkdirSync, readFileSync, rmSync, statSync, writeFileSync, renameSync } from 'node:fs';
import { join } from 'node:path';
import { promisify } from 'node:util';
import { adaptiveMirror } from './adaptive-mirror.mjs';
import { persistentInput } from './input-worker.mjs';

const run = promisify(execFile);
const deviceID = /^[\da-f]{8}-(?:[\da-f]{4}-){3}[\da-f]{12}$/i;
const publicKeyPin = (key) => createHash('sha256').update(key.export({ format: 'der', type: 'spki' })).digest('base64');

export function managedMirror({ workspace, runtime, executable, host, port, ca, pin, expiresAt, headless, adaptiveProvider }) {
  const settings = join(workspace, 'policy.json');
  const adaptive = adaptiveProvider ? adaptiveMirror(executable, adaptiveProvider, runtime) : undefined;
  const grants = new Map();
  const authority = new X509Certificate(ca);
  const selections = new Map();
  const captures = new Map();
  const seenFrames = new Map();
  const input = persistentInput(executable);
  const lastInput = new Map();
  let inputBusy = false;
  let generation = 0;
  let catalog = [];
  let refreshAt = 0;
  let refresh;
  let closed = false;
  let provisioning = false;
  const manager = headless ? undefined : spawn(executable, ['--manage-mirror', workspace, `${host}:${port}`, ...(adaptive ? ['adaptive'] : [])],
    { stdio: 'inherit' });

  function policy() {
    try {
      const data = JSON.parse(readFileSync(settings, 'utf8'));
      if (Array.isArray(data.devices) && Array.isArray(data.displays)) return data;
    } catch { /* No policy means no grants or capture sources. */ }
    return { devices: [], displays: [] };
  }

  for (const device of policy().devices.slice(0, 12)) {
    if (!device.allowed || !deviceID.test(device.id)) continue;
    try {
      const path = join(workspace, device.id, 'puradesk-probe.json');
      const saved = JSON.parse(readFileSync(path, 'utf8'));
      const client = new X509Certificate(saved.cert);
      const expires = Math.min(expiresAt, saved.expiresAt, Date.parse(client.validTo));
      if (saved.ca === ca && saved.pin === pin && saved.host === host && saved.port === port &&
          expires > Date.now() && client.subject === `CN=${device.id}` && client.verify(authority.publicKey)) {
        grants.set(device.id, { key: publicKeyPin(client.publicKey), expires });
      }
    } catch { /* An incomplete profile is provisioned below if its device remains authorized. */ }
  }

  async function provision() {
    if (closed || provisioning) return;
    provisioning = true;
    try {
      for (const device of policy().devices.slice(0, 12)) {
        if (closed) return;
        if (!device.allowed || !deviceID.test(device.id) || grants.has(device.id)) continue;
        const directory = join(workspace, device.id);
        const openssl = (...args) => run('/usr/bin/openssl', args, { cwd: directory, timeout: 5000 });
        const profile = join(directory, 'puradesk-probe.json');
        try {
          mkdirSync(directory, { recursive: true, mode: 0o700 });
          writeFileSync(join(directory, 'client.ext'), 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=clientAuth\nauthorityKeyIdentifier=keyid\n');
          await openssl('req', '-new', '-newkey', 'rsa:2048', '-nodes', '-subj', `/CN=${device.id}`,
            '-keyout', 'client.key', '-out', 'client.csr');
          await openssl('x509', '-req', '-sha256', '-days', '1', '-in', 'client.csr', '-extfile', 'client.ext',
            '-CA', join(workspace, 'ca.pem'), '-CAkey', join(workspace, 'ca.key'), '-CAcreateserial', '-out', 'client.pem');
          const cert = readFileSync(join(directory, 'client.pem'), 'utf8');
          if (closed || !policy().devices.some((entry) => entry.id === device.id && entry.allowed)) continue;
          const client = new X509Certificate(cert);
          const expires = Math.min(expiresAt, Date.parse(client.validTo));
          writeFileSync(`${profile}.new`, JSON.stringify({ host, port, ca, pin, cert,
            key: readFileSync(join(directory, 'client.key'), 'utf8'), expiresAt: expires
          }), { mode: 0o600 });
          renameSync(`${profile}.new`, profile);
          grants.set(device.id, { key: publicKeyPin(client.publicKey), expires });
        } catch (error) {
          console.error(`Could not issue a mirror profile: ${error.code ?? 'openssl failure'}`);
        }
      }
    } finally {
      provisioning = false;
    }
  }

  async function displays() {
    if (Date.now() < refreshAt) return catalog;
    refresh ??= run(executable, ['--physical-displays-json'], { timeout: 2500, maxBuffer: 32768 })
      .then(({ stdout }) => { catalog = JSON.parse(stdout); })
      .catch(() => { catalog = []; })
      .finally(() => { refreshAt = Date.now() + 1000; refresh = undefined; });
    await refresh;
    return catalog;
  }

  function stopCapture(id) {
    const capture = captures.get(id);
    if (!capture) return;
    captures.delete(id);
    capture.child.kill();
  }

  function captureFor({ id, identity }) {
    const current = captures.get(identity);
    if (current?.id === id) {
      current.lastRequest = Date.now();
      return current;
    }
    stopCapture(identity);
    const file = join(runtime, `mirror-${++generation}.jpg`);
    const child = spawn(executable, ['--capture-jpeg', file, String(id), identity], { stdio: ['ignore', 'ignore', 'inherit'] });
    const capture = { child, file, id, token: randomUUID(), lastRequest: Date.now() };
    const cleanup = () => {
      if (captures.get(identity) === capture) captures.delete(identity);
      rmSync(file, { force: true });
      rmSync(`${file}.app-id`, { force: true });
    };
    child.once('error', cleanup);
    child.once('exit', cleanup);
    captures.set(identity, capture);
    return capture;
  }

  const timer = setInterval(() => {
    void provision();
    const settings = policy();
    adaptive?.expire(settings);
    for (const [device, frame] of seenFrames) {
      if (Date.now() - frame.at > 3500 || !settings.devices.some((entry) => entry.id === device && entry.allowed && entry.control === true)) {
        seenFrames.delete(device);
        lastInput.delete(device);
      }
    }
    const allowed = settings.displays;
    for (const [id, capture] of captures) {
      if (!allowed.includes(id) || Date.now() - capture.lastRequest > 6000) stopCapture(id);
    }
  }, 400).unref();

  function authorization(cert, settings) {
    if (!cert?.raw) return undefined;
    const key = publicKeyPin(new X509Certificate(cert.raw).publicKey);
    const now = Date.now();
    return settings.devices.find(({ id, allowed }) => {
      const grant = grants.get(id);
      return allowed && grant?.key === key && now < grant.expires;
    });
  }

  async function control(request, response, cert, device, selected) {
    if (device.control !== true) { response.writeHead(403).end(); return; }
    const size = Number(request.headers['content-length']);
    if (!Number.isInteger(size) || size < 1 || size > 4096) { response.writeHead(400).end(); return; }
    request.setTimeout(1200);
    let payload;
    try {
      const chunks = [];
      for await (const chunk of request) chunks.push(chunk);
      payload = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    } catch { response.writeHead(400).end(); return; }
    if (!payload || !Array.isArray(payload.events) || payload.events.length < 1 || payload.events.length > 12 ||
        typeof payload.frame !== 'string' || payload.frame.length !== 36) {
      response.writeHead(400).end(); return;
    }
    const latest = policy();
    if (closed || authorization(cert, latest)?.control !== true) { response.writeHead(403).end(); return; }
    const current = selected && (latest.adaptive !== false && adaptive?.frame(selected) || captures.get(selected.identity));
    const seen = seenFrames.get(device.id);
    if (!selected || !latest.displays.includes(selected.identity) || payload.display !== selected.id ||
        payload.frame !== current?.token || payload.frame !== seen?.token || Date.now() - seen.at > 3500) {
      response.writeHead(409).end(); return;
    }
    const now = Date.now();
    const motionOnly = payload.events.every((event) => event?.kind === 'move' || event?.kind === 'scroll');
    if (inputBusy || (motionOnly && now - (lastInput.get(device.id) ?? 0) < 12)) { response.writeHead(429).end(); return; }
    lastInput.set(device.id, now);
    inputBusy = true;
    try {
      const status = await input.send(device.id, selected.id, selected.identity, payload.events);
      response.writeHead(status).end();
    } finally { inputBusy = false; }
  }

  async function handle(request, response, cert) {
    const url = new URL(request.url, 'http://localhost');
    if (closed || !authorization(cert, policy())) { response.writeHead(403).end(); return; }
    const available = url.pathname === '/v1/probe' ? [] : await displays();
    const settings = policy();
    const device = authorization(cert, settings);
    if (closed || !device) { response.writeHead(403).end(); return; }
    const allowed = available.filter((screen) => settings.displays.includes(screen.identity));
    const selected = allowed.find((screen) => screen.identity === selections.get(device.id)) ??
      allowed.find((screen) => screen.identity === settings.preferred) ?? allowed[0];
    if (request.method === 'GET' && url.pathname === '/v1/probe') {
      response.writeHead(200, { 'Content-Type': 'text/plain' }).end('puradesk-probe-v1');
    } else if (request.method === 'GET' && url.pathname === '/v1/displays') {
      response.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
      response.end(JSON.stringify({ displays: allowed.map(({ identity, ...display }) => display), selected: selected?.id ?? 0, adaptive: Boolean(adaptive && settings.adaptive !== false), control: device.control === true }));
    } else if (request.method === 'POST' && url.pathname === '/v1/displays/select') {
      request.resume();
      const target = allowed.find((screen) => String(screen.id) === url.searchParams.get('id'));
      if (!target) { response.writeHead(404).end(); return; }
      if (target.identity !== selected?.identity) {
        seenFrames.delete(device.id);
        await adaptive?.release(device.id);
      }
      selections.set(device.id, target.identity);
      response.writeHead(204).end();
    } else if (request.method === 'POST' && url.pathname === '/v1/display/viewport') {
      request.resume();
      response.setTimeout(14000);
      if (!adaptive || settings.adaptive === false) { response.writeHead(404).end(); return; }
      if (!selected) { response.writeHead(422).end(); return; }
      const width = Number(url.searchParams.get('width'));
      const height = Number(url.searchParams.get('height'));
      seenFrames.delete(device.id);
      const code = await adaptive.configure(device.id, selected, width, height);
      const latest = policy();
      if (!authorization(cert, latest) || latest.adaptive === false || !latest.displays.includes(selected.identity)) {
        await adaptive.release(device.id);
        response.writeHead(403).end();
        return;
      }
      response.writeHead(code).end();
    } else if (request.method === 'POST' && url.pathname === '/v1/input') {
      await control(request, response, cert, device, selected);
    } else if (request.method === 'POST' && url.pathname === '/v1/display/release') {
      request.resume();
      seenFrames.delete(device.id);
      await adaptive?.release(device.id);
      response.writeHead(204).end();
    } else if (request.method === 'GET' && url.pathname === '/v1/video/frame.jpg') {
      if (!selected) { response.writeHead(409).end(); return; }
      const managed = settings.adaptive === false ? undefined : adaptive?.frame(selected, device.id);
      const capture = managed ?? captureFor(selected);
      try {
        const metadata = statSync(capture.file, { bigint: true });
        const etag = `"${capture.token}:${metadata.ino}:${metadata.mtimeNs}"`;
        let app = '';
        try { app = readFileSync(`${capture.file}.app-id`, 'utf8').trim(); } catch { /* Frame may precede app context. */ }
        const unchanged = etag === request.headers['if-none-match'];
        const frame = unchanged ? undefined : readFileSync(capture.file);
        if (device.control === true) {
          seenFrames.set(device.id, { token: capture.token, at: Date.now() });
          input.prepare();
        }
        const headers = {
          'Cache-Control': 'no-store', ETag: etag,
          'x-puradesk-foreground': /^[A-Za-z0-9.-]{1,160}$/.test(app) ? app : '',
          'x-puradesk-display-id': String(selected.id),
          'x-puradesk-display-mode': managed ? `${managed.mode.width}x${managed.mode.height}` : `${selected.width}x${selected.height}`,
          'x-puradesk-viewport': managed?.viewport ?? '',
          'x-puradesk-control-frame': device.control === true ? capture.token : ''
        };
        if (frame) {
          response.writeHead(200, { ...headers, 'Content-Type': 'image/jpeg', 'Content-Length': frame.length }).end(frame);
        } else {
          response.writeHead(304, headers).end();
        }
      } catch {
        response.writeHead(503).end();
      }
    } else {
      response.writeHead(404).end();
    }
  }

  return {
    handle(request, response, cert) {
      void handle(request, response, cert).catch(() => {
        if (!response.headersSent) response.writeHead(503);
        response.end();
      });
    },
    onManagerExit(callback) {
      manager?.once('error', callback);
      manager?.once('exit', callback);
    },
    async close() {
      if (closed) return;
      closed = true;
      clearInterval(timer);
      input.close();
      for (const id of captures.keys()) stopCapture(id);
      manager?.kill();
      await adaptive?.close();
    }
  };
}
