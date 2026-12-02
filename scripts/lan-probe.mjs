#!/usr/bin/env node
import { execFileSync, spawn } from 'node:child_process';
import { createHash, createPrivateKey, X509Certificate } from 'node:crypto';
import { existsSync, lstatSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:https';
import { isIPv4 } from 'node:net';
import { networkInterfaces, tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { managedMirror } from './managed-mirror.mjs';
import { startVirtualDisplayProvider, viewportMode } from './virtual-display.mjs';

const managed = process.argv.includes('--managed');
const headless = process.argv.includes('--headless');
const preview = managed || process.argv.includes('--preview');
const displayOption = process.argv.slice(2).find((arg) => arg.startsWith('--display-id='));
const displayID = displayOption?.slice('--display-id='.length);
const providerOption = process.argv.slice(2).find((arg) => arg.startsWith('--what-screen='));
const providerPath = providerOption?.slice('--what-screen='.length);
const adaptiveOption = process.argv.slice(2).find((arg) => arg.startsWith('--adaptive-provider='));
const adaptiveProvider = adaptiveOption?.slice('--adaptive-provider='.length);
const workspaceOption = process.argv.slice(2).find((arg) => arg.startsWith('--workspace='));
const captureOption = process.argv.slice(2).find((arg) => arg.startsWith('--capture-executable='));
const positional = process.argv.slice(2).filter((arg) =>
  !['--preview', '--managed', '--headless'].includes(arg) && arg !== displayOption && arg !== providerOption &&
  arg !== workspaceOption && arg !== captureOption && arg !== adaptiveOption);
const [host, portText = '7443'] = positional;
const port = Number(portText);
const shared = host && (
  host.startsWith('10.') || host.startsWith('192.168.') ||
  /^172\.(1[6-9]|2[0-9]|3[01])\./.test(host)
);
const isLocal = Object.values(networkInterfaces()).flat().some((entry) => entry?.address === host);
if (!isIPv4(host ?? '') || !shared || !isLocal || !Number.isInteger(port) || port < 1024 || port > 65535 ||
    positional.length > 2 || (adaptiveOption && (!managed || !adaptiveProvider.startsWith('/'))) || ((headless || workspaceOption || captureOption) && !managed) || (managed && (providerOption || displayOption)) || (providerPath !== undefined && (!preview || displayID || !providerPath.startsWith('/'))) ||
    (displayID !== undefined && (!preview || !/^\d{1,10}$/.test(displayID) ||
      Number(displayID) < 1 || Number(displayID) > 0xffffffff))) {
  console.error('Usage: node scripts/lan-probe.mjs <private-IPv4> [port] [--managed [--adaptive-provider=/path] | --preview [--display-id=N | --what-screen=/path]]');
  process.exit(1);
}

process.umask(0o077);
const workspace = workspaceOption?.slice('--workspace='.length) ?? mkdtempSync(join(tmpdir(), 'puradesk-lan-probe-'));
const workspaceAttributes = lstatSync(workspace);
if (!workspaceAttributes.isDirectory() || workspaceAttributes.uid !== process.getuid() || (workspaceAttributes.mode & 0o077)) {
  throw new Error('The PuraDesk session directory must be private to the current user');
}
const openssl = (...args) => execFileSync('/usr/bin/openssl', args, { cwd: workspace, stdio: 'pipe' });
const read = (name) => readFileSync(join(workspace, name), 'utf8');
const write = (name, value) => writeFileSync(join(workspace, name), value, { mode: 0o600 });
function issue(name, purpose, subjectAltName = '') {
  openssl('req', '-new', '-newkey', 'rsa:2048', '-nodes',
    '-subj', `/CN=PuraDesk ${name}`, '-keyout', `${name}.key`, '-out', `${name}.csr`);
  write(`${name}.ext`, `basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=${purpose}\nauthorityKeyIdentifier=keyid\n${subjectAltName}`);
  openssl('x509', '-req', '-sha256', '-days', '1', '-in', `${name}.csr`, '-extfile', `${name}.ext`,
    '-CA', 'ca.pem', '-CAkey', 'ca.key', '-CAcreateserial', '-out', `${name}.pem`);
}

function reusableTrust() {
  if (!managed) return false;
  try {
    const authority = new X509Certificate(read('ca.pem'));
    const server = new X509Certificate(read('host.pem'));
    const now = Date.now();
    return authority.ca && server.checkIP(host) && server.verify(authority.publicKey) &&
      [authority, server].every((entry) => Date.parse(entry.validFrom) <= now && Date.parse(entry.validTo) > now) &&
      authority.checkPrivateKey(createPrivateKey(read('ca.key'))) &&
      server.checkPrivateKey(createPrivateKey(read('host.key')));
  } catch {
    return false;
  }
}

if (!reusableTrust()) {
  if (managed && (existsSync(join(workspace, 'host.pem')) || existsSync(join(workspace, 'ca.pem'))) &&
      existsSync(join(workspace, 'policy.json'))) {
    const oldPolicy = JSON.parse(read('policy.json'));
    write('policy.json.new', JSON.stringify({ ...oldPolicy, devices: [] }));
    renameSync(join(workspace, 'policy.json.new'), join(workspace, 'policy.json'));
  }
  openssl('req', '-new', '-newkey', 'rsa:2048', '-nodes',
    '-x509', '-sha256', '-days', '1', '-subj', '/CN=PuraDesk Diagnostic CA',
    '-addext', 'basicConstraints=critical,CA:TRUE', '-addext', 'keyUsage=critical,keyCertSign,cRLSign',
    '-addext', 'subjectKeyIdentifier=hash', '-keyout', 'ca.key', '-out', 'ca.pem');
  issue('host', 'serverAuth', `subjectAltName=IP:${host}\n`);
}
if (!managed) issue('phone', 'clientAuth');
const ca = read('ca.pem');
const cert = read('host.pem');
const client = managed ? undefined : new X509Certificate(read('phone.pem'));
const pin = createHash('sha256')
  .update(new X509Certificate(cert).publicKey.export({ format: 'der', type: 'spki' }))
  .digest('base64');
const expiresAt = Date.parse(new X509Certificate(cert).validTo);
if (client) {
  write('puradesk-probe.json', JSON.stringify({ host, port, ca, pin, cert: read('phone.pem'),
    key: read('phone.key'), expiresAt: Math.min(expiresAt, Date.parse(client.validTo)) }));
}

const expectedClient = client?.fingerprint256;
const runtime = workspaceOption ? mkdtempSync(join(tmpdir(), 'puradesk-frames-')) : workspace;
if (runtime !== workspace) process.once('exit', () => rmSync(runtime, { recursive: true, force: true }));
let framePath = join(workspace, 'desktop.jpg');
let viewportGeneration = 0;
let activeMode;
let resizing = false;
const provider = providerPath ? startVirtualDisplayProvider(providerPath, workspace) : undefined;
function foregroundApplication() {
  try {
    const value = readFileSync(`${framePath}.app-id`, 'utf8').trim();
    return /^[A-Za-z0-9.-]{1,160}$/.test(value) ? value : '';
  } catch {
    return '';
  }
}
const previewHost = captureOption?.slice('--capture-executable='.length) ?? (preview ? join(execFileSync('/usr/bin/swift', [
  'build', '--package-path', fileURLToPath(new URL('../macos/PuraDeskHost', import.meta.url)), '--show-bin-path'
], { encoding: 'utf8' }).trim(), 'puradesk-host') : undefined);
let capture;
let mirror;
function startCapture(id) {
  const args = ['--capture-jpeg', framePath];
  if (id !== undefined) args.push(String(id));
  const child = spawn(previewHost, args, { stdio: ['ignore', 'ignore', 'inherit'] });
  capture = child;
  child.once('error', (error) => {
    if (capture === child) capture = undefined;
    console.error(error.message);
  });
  child.once('exit', () => { if (capture === child) capture = undefined; });
}

async function configureViewport(request, response) {
  if (!provider) { response.writeHead(404).end(); return; }
  const url = new URL(request.url, 'http://localhost');
  const mode = viewportMode(Number(url.searchParams.get('width')), Number(url.searchParams.get('height')));
  if (!mode) { response.writeHead(400).end(); return; }
  if (resizing) { response.writeHead(409).end(); return; }
  if (capture && activeMode?.width === mode.width && activeMode.height === mode.height) {
    response.writeHead(204).end();
    return;
  }
  resizing = true;
  try {
    capture?.kill();
    capture = undefined;
    const id = await provider.configure(mode);
    framePath = join(workspace, `desktop-${++viewportGeneration}.jpg`);
    startCapture(id);
    activeMode = mode;
    console.log(`Mac virtual display: ${mode.width}x${mode.height} (display ${id})`);
    response.writeHead(204).end();
  } catch (error) {
    console.error(`PuraDesk display provider: ${error.message}`);
    response.writeHead(503).end();
  } finally {
    resizing = false;
  }
}

const server = createServer({
  key: read('host.key'), cert, ca, requestCert: true, rejectUnauthorized: true,
  minVersion: 'TLSv1.2', maxHeaderSize: 4096, headersTimeout: 5000, requestTimeout: 5000
}, (request, response) => {
  const peer = request.socket.getPeerCertificate();
  if (managed) {
    if (mirror) mirror.handle(request, response, peer);
    else response.writeHead(503).end();
    return;
  }
  if (!expectedClient || peer?.fingerprint256 !== expectedClient) {
    response.writeHead(404, { Connection: 'close' }).end();
    return;
  }
  if (request.method === 'POST' && request.url?.startsWith('/v1/display/viewport?')) {
    request.resume();
    void configureViewport(request, response);
    return;
  }
  if (request.method !== 'GET') { response.writeHead(404).end(); return; }
  if (request.url === '/v1/probe') {
    response.writeHead(200, { 'Content-Type': 'text/plain' }).end('puradesk-probe-v1');
    return;
  }
  if (request.url === '/v1/video/frame.jpg' && preview) {
    try {
      if (!capture) throw new Error('Capture unavailable');
      const frame = readFileSync(framePath);
      response.writeHead(200, {
        'Content-Type': 'image/jpeg', 'Cache-Control': 'no-store', 'Content-Length': frame.length,
        'x-puradesk-foreground': foregroundApplication(),
        'x-puradesk-display-mode': activeMode ? `${activeMode.width}x${activeMode.height}` : ''
      }).end(frame);
    } catch {
      response.writeHead(503, { 'Cache-Control': 'no-store' }).end();
    }
    return;
  }
  response.writeHead(404).end();
});
server.timeout = 5000;
server.maxConnections = 8;
server.listen(port, host, () => {
  console.log(`PuraDesk LAN diagnostic: https://${host}:${port}`);
  if (managed) {
    mirror = managedMirror({ workspace, runtime, executable: previewHost, host, port, ca, pin, expiresAt, headless, adaptiveProvider });
    mirror.onManagerExit(shutdown);
    console.log(`PuraDesk mirror state: ${workspace}`);
    return;
  }
  console.log(`Import on the phone: ${join(workspace, 'puradesk-probe.json')}`);
  console.log('This file grants diagnostic access for this run. Transfer it privately and remove the copy after testing.');
  if (previewHost) {
    if (!provider) startCapture(displayID);
    console.log('Desktop preview enabled for this paired client. Stop this process to turn off sharing.');
  }
});
let stopping = false;
async function shutdown() {
  if (stopping) return;
  stopping = true;
  capture?.kill();
  provider?.stop();
  server.closeAllConnections();
  server.close();
  await mirror?.close();
}
for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, shutdown);
