import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';

const responseCodes = new Map([['0', 204], ['2', 412], ['3', 400], ['4', 409], ['5', 422]]);

export function persistentInput(executable) {
  let worker;
  let pending;
  let closed = false;

  function finish(instance, status) {
    if (pending?.instance !== instance) return;
    const request = pending;
    pending = undefined;
    clearTimeout(request.timeout);
    request.resolve(status);
  }

  function stop(instance) {
    if (!instance) return;
    if (worker === instance) worker = undefined;
    finish(instance, 503);
    instance.kill();
  }

  function prepare() {
    if (closed || worker) return;
    const instance = spawn(executable, ['--input-worker'], { stdio: ['pipe', 'pipe', 'inherit'] });
    worker = instance;
    const output = createInterface({ input: instance.stdout });
    output.on('line', (line) => {
      if (worker !== instance) return;
      const status = responseCodes.get(line);
      if (status === undefined || !pending) stop(instance);
      else finish(instance, status);
    });
    instance.stdin.on('error', () => stop(instance));
    instance.once('error', () => stop(instance));
    instance.once('exit', () => stop(instance));
  }

  return {
    prepare,
    send(device, display, identity, events) {
      prepare();
      const instance = worker;
      if (closed || !instance || pending) return Promise.resolve(503);
      return new Promise((resolve) => {
        const timeout = setTimeout(() => stop(instance), 900).unref();
        pending = { instance, timeout, resolve };
        instance.stdin.write(`${JSON.stringify({ device, display, identity, events })}\n`);
      });
    },
    close() { closed = true; stop(worker); }
  };
}
