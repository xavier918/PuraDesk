import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { existsSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { startVirtualDisplayProvider, viewportMode } from './virtual-display.mjs';

export function adaptiveMirror(executable, providerPath, workspace) {
  const provider = startVirtualDisplayProvider(providerPath, workspace);
  let active;
  let pending;
  let restoring = Promise.resolve();
  let generation = 0;
  let closed = false;

  function discard(entry) {
    if (active === entry) {
      active = undefined;
      if (!pending) void restore(true);
    }
    rmSync(entry.file, { force: true });
    rmSync(`${entry.file}.app-id`, { force: true });
  }

  function restore(removeDisplay) {
    const entry = active;
    active = undefined;
    if (entry) entry.child.kill();
    restoring = restoring.then(async () => {
      if (entry) {
        const timeout = setTimeout(() => entry.child.kill('SIGKILL'), 2800).unref();
        await entry.exited;
        clearTimeout(timeout);
      }
      if (removeDisplay) await provider.clear();
    }).catch((error) => { console.error(`Could not restore adaptive mirror: ${error.message}`); });
    return restoring;
  }

  function release(owner) {
    if (pending && (owner === undefined || pending.owner === owner)) pending.cancelled = true;
    if (active && (owner === undefined || active.owner === owner)) return restore(true);
    return restoring;
  }

  async function configure(owner, screen, width, height) {
    const mode = viewportMode(width, height);
    if (!mode) return 400;
    if (closed || pending || (active && active.owner !== owner)) return 422;
    const viewport = `${width}x${height}`;
    if (active?.identity === screen.identity && active.viewport === viewport) {
      active.lastRequest = Date.now();
      return 204;
    }
    const operation = { owner, cancelled: false };
    try {
      // Finish restoring the previous display before requesting a new virtual mode.
      pending = operation;
      await restore(false);
      if (closed || operation.cancelled) return 422;
      const id = await provider.configure(mode);
      if (closed || operation.cancelled) {
        if (!closed) await provider.clear();
        return 422;
      }
      const file = join(workspace, `adaptive-${++generation}.jpg`);
      const child = spawn(executable, ['--capture-adaptive', file, String(screen.id), screen.identity, String(id)],
        { stdio: ['ignore', 'ignore', 'inherit'] });
      const entry = { owner, identity: screen.identity, file, child, viewport, mode, token: randomUUID(),
        lastRequest: Date.now(), exited: undefined };
      entry.exited = new Promise((resolve) => {
        child.once('exit', resolve);
        child.once('error', resolve);
      }).then(() => discard(entry));
      active = entry;
      for (let attempt = 0; attempt < 36 && active === entry && !operation.cancelled; attempt++) {
        if (existsSync(file)) return 204;
        await delay(100);
      }
      await restore(true);
    } catch (error) {
      console.error(`Adaptive mirror: ${error.message}`);
      await restore(true);
    } finally {
      pending = undefined;
    }
    return 422;
  }

  return {
    configure,
    release,
    frame(screen, owner) {
      if (screen?.identity !== active?.identity || !active) return undefined;
      if (owner === active.owner) active.lastRequest = Date.now();
      return active;
    },
    expire(policy) {
      if (active && (policy.adaptive === false || !policy.displays.includes(active.identity) ||
          !policy.devices.some((device) => device.id === active.owner && device.allowed) ||
          Date.now() - active.lastRequest > 6500)) void release();
    },
    async close() {
      closed = true;
      await release();
      provider.stop();
    }
  };
}
