import { execFile, spawn } from 'node:child_process';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { promisify } from 'node:util';

const run = promisify(execFile);

export function viewportMode(width, height) {
  if (![width, height].every((n) => Number.isInteger(n) && n >= 240 && n <= 8192) ||
      width / height < 0.4 || width / height > 4) {
    return undefined;
  }
  const scale = 1280 / Math.max(width, height);
  return { width: Math.round(width * scale), height: Math.round(height * scale) };
}

export function startVirtualDisplayProvider(binary, workspace) {
  const env = { ...process.env, WHAT_SCREEN_STATE_DIRECTORY: join(workspace, 'virtual-display') };
  const daemon = spawn(binary, ['_daemon'], { env, stdio: ['ignore', 'ignore', 'inherit'] });
  let alive = true;
  daemon.once('error', (error) => { alive = false; console.error(error.message); });
  daemon.once('exit', () => { alive = false; });
  const invoke = async (...args) => {
    const { stdout } = await run(binary, args, { env, timeout: 8000, maxBuffer: 32768 });
    return JSON.parse(stdout);
  };
  const name = 'PuraDesk Preview';
  let initialized = false;
  return {
    async configure(mode) {
      if (!alive) throw new Error('Virtual display provider unavailable');
      const args = ['--width', String(mode.width), '--height', String(mode.height), '--json'];
      let display;
      if (initialized) {
        display = await invoke('set', name, ...args);
      } else {
        for (let attempt = 0; attempt < 10; attempt++) {
          if ((await invoke('status', '--json')).running) break;
          await delay(150);
        }
        display = await invoke('create', '--name', name, '--scale', '1', ...args);
        initialized = true;
      }
      if (!display.active || !Number.isInteger(display.displayID) || display.displayID < 1 ||
          display.width !== mode.width || display.height !== mode.height) {
        throw new Error('Mac did not activate the requested display mode');
      }
      return display.displayID;
    },
    async clear() {
      if (!alive || !initialized) return;
      await invoke('remove', name, '--json');
      initialized = false;
    },
    stop() { daemon.kill('SIGTERM'); }
  };
}
