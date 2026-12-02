import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { http } from '@kit.NetworkKit';
import { Endpoint } from '../model/Models';
import { DisplaySelection, SharedDisplays } from '../model/SharedDisplays';
import { RemoteInputQueue } from './RemoteInput';

export interface DiagnosticProfile {
  host: string;
  port: number;
  ca: string;
  pin: string;
  cert: string;
  key: string;
  expiresAt?: number;
}

export interface PreviewViewport {
  width: number;
  height: number;
}

export class LanDiagnostic {
  private readonly context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  async selectProfile(): Promise<DiagnosticProfile | undefined> {
    const selector = new picker.DocumentViewPicker(this.context);
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    const selected = await selector.select(options);
    if (selected.length === 0) { return undefined; }
    const profile = this.readProfile(selected[0]);
    this.writeFile(this.profilePath(), JSON.stringify(profile));
    return profile;
  }

  private profilePath(): string {
    return `${this.context.filesDir}/puradesk-probe.json`;
  }

  loadSavedProfile(): DiagnosticProfile | undefined {
    const path = this.profilePath();
    if (!fileIo.accessSync(path)) { return undefined; }
    return this.readProfile(path);
  }

  private readProfile(path: string): DiagnosticProfile {
    const profile = JSON.parse(fileIo.readTextSync(path, { length: 12001 })) as DiagnosticProfile;
    if (typeof profile?.host !== 'string' || !Number.isInteger(profile.port) ||
      typeof profile.ca !== 'string' || typeof profile.cert !== 'string' || typeof profile.key !== 'string' ||
      !profile.ca.startsWith('-----BEGIN CERTIFICATE-----') || profile.ca.length > 8000 ||
      !profile.cert.startsWith('-----BEGIN CERTIFICATE-----') ||
      !/^-----BEGIN (RSA )?PRIVATE KEY-----/.test(profile.key) ||
      typeof profile.pin !== 'string' || !/^[A-Za-z0-9+/]{43}=$/.test(profile.pin)) {
      throw new Error('Invalid diagnostic profile');
    }
    if (profile.expiresAt === undefined) {
      profile.expiresAt = Date.now() + 24 * 60 * 60 * 1000;
      if (path === this.profilePath()) { this.writeFile(path, JSON.stringify(profile)); }
    }
    if (!Number.isFinite(profile.expiresAt) || profile.expiresAt <= Date.now()) {
      throw new Error('profile-expired');
    }
    return profile;
  }

  async check(endpoint: Endpoint, profile: DiagnosticProfile): Promise<number> {
    const start = Date.now();
    await this.withCredentials(endpoint, profile, async (address, options) => {
      const result = await this.request(address + '/v1/probe', options);
      if (result.responseCode !== 200 || result.result !== 'puradesk-probe-v1') {
        throw new Error('Unexpected diagnostic response');
      }
    });
    return Date.now() - start;
  }

  async preview(endpoint: Endpoint, profile: DiagnosticProfile, active: () => boolean,
    viewport: () => PreviewViewport, resizing: (pending: boolean) => void,
    show: (frame: image.PixelMap, sourceMode: string) => void, applicationChanged: (id: string) => void,
    selection: DisplaySelection, input: RemoteInputQueue, inputNotice: (status: number) => void): Promise<void> {
    await this.withCredentials(endpoint, profile, async (address, options) => {
      const initial = await this.readDisplays(address, options);
      if (initial) {
        selection.update(initial);
        // Control requests have independent limits, options and pacing from JPEG polling.
        const control: http.HttpRequestOptions = {
          method: http.RequestMethod.POST,
          header: { 'Content-Type': 'application/json' },
          expectDataType: http.HttpDataType.STRING,
          caData: options.caData,
          certificatePinning: options.certificatePinning,
          clientCert: options.clientCert,
          usingProxy: false,
          usingCache: false,
          connectTimeout: 1000,
          readTimeout: 1000,
          maxLimit: 1024
        };
        input.connect(async (batch) => {
          control.extraData = JSON.stringify(batch);
          const response = await this.request(address + '/v1/input', control);
          return response.responseCode;
        }, inputNotice);
      }
      options.expectDataType = http.HttpDataType.ARRAY_BUFFER;
      options.maxLimit = 1024 * 1024;
      let requested = '';
      let frameTag = '';
      let dynamic = !initial || initial.adaptive === true;
      let confirmedViewport = '';
      let retries = 0;
      let refreshDisplaysAt = Date.now() + 2500;
      let selected = initial?.selected ?? 0;
      let attemptedDisplay = 0;
      try {
        while (active()) {
          const desired = selection.requested();
          if (initial && desired !== attemptedDisplay) {
            attemptedDisplay = desired;
            if (desired > 0 && desired !== selected) {
              applicationChanged('');
              options.method = http.RequestMethod.POST;
              const result = await this.request(`${address}/v1/displays/select?id=${desired}`, options);
              options.method = http.RequestMethod.GET;
              if (result.responseCode === 403) { throw new Error('sharing-revoked'); }
              if (result.responseCode === 204) {
                selected = desired;
                requested = '';
                confirmedViewport = '';
                resizing(true);
              }
              refreshDisplaysAt = 0;
            }
          }
          if (initial && Date.now() >= refreshDisplaysAt) {
            const catalog = await this.readDisplays(address, options);
            if (catalog) {
              if (selected !== catalog.selected || dynamic !== (catalog.adaptive === true)) {
                requested = '';
                confirmedViewport = '';
              }
              selected = catalog.selected;
              dynamic = catalog.adaptive === true;
              selection.update(catalog);
            }
            refreshDisplaysAt = Date.now() + 2500;
          }
          if (!active()) { break; }
          const size = viewport();
          const geometry = size.width + 'x' + size.height;
          if (dynamic && (!initial || selected > 0) && size.width >= 240 && size.height >= 240 && geometry !== requested) {
            resizing(true);
            // Wait for rotation/layout to settle before asking macOS for a new mode.
            await new Promise<void>((resolve) => { setTimeout(resolve, 260); });
            if (!active()) { break; }
            const settled = viewport();
            if (size.width !== settled.width || size.height !== settled.height) { continue; }
            options.method = http.RequestMethod.POST;
            options.readTimeout = 12000;
            const configured = await this.request(
              `${address}/v1/display/viewport?width=${size.width}&height=${size.height}`, options);
            options.method = http.RequestMethod.GET;
            options.readTimeout = 5000;
            if (!active()) { break; }
            if (configured.responseCode === 403) { throw new Error('sharing-revoked'); }
            if (!initial && configured.responseCode === 404) { dynamic = false; }
            if (!initial && configured.responseCode !== 204 && dynamic) { throw new Error('display-resize-failed'); }
            confirmedViewport = initial && configured.responseCode === 204 ? geometry : '';
            requested = geometry;
            retries = 0;
          }
          const pollingStarted = Date.now();
          if (frameTag) { options.header = { 'If-None-Match': frameTag }; }
          const response = await this.request(address + '/v1/video/frame.jpg', options);
          options.header = undefined;
          if (!active()) { break; }
          if (response.responseCode === 403) { throw new Error('sharing-revoked'); }
          if (initial && response.responseCode === 409) {
            input.confirmFrame(0, '');
            applicationChanged('');
            frameTag = '';
            selection.waiting('Mac 暂未共享屏幕');
            await new Promise<void>((resolve) => { setTimeout(resolve, 450); });
            continue;
          }
          if (response.responseCode === 503 && (initial || (dynamic && requested)) && retries < 14) {
            if (initial) { selection.waiting('正在获取共享屏幕…'); }
            input.confirmFrame(0, '');
            applicationChanged('');
            frameTag = '';
            retries += 1;
            await new Promise<void>((resolve) => { setTimeout(resolve, 350); });
            continue;
          }
          if (response.responseCode === 503 || response.responseCode === 404) {
            throw new Error('preview-unavailable');
          }
          if (response.responseCode !== 304 && (response.responseCode !== 200 || !(response.result instanceof ArrayBuffer))) {
            throw new Error('Invalid desktop response');
          }
          const headers = response.header as Record<string, string>;
          const current = Number(this.header(headers, 'x-puradesk-display-id'));
          const receivedViewport = this.header(headers, 'x-puradesk-viewport');
          const latest = viewport();
          if (initial && confirmedViewport && !receivedViewport) {
            requested = '';
            confirmedViewport = '';
            frameTag = '';
            continue;
          }
          if (initial && (selection.requested() !== attemptedDisplay ||
            (confirmedViewport && receivedViewport !== confirmedViewport))) {
            continue;
          }
          if (dynamic && requested && geometry !== latest.width + 'x' + latest.height) { continue; }
          if (initial && current > 0 && current !== selected) { refreshDisplaysAt = 0; }
          retries = 0;
          const token = this.header(headers, 'x-puradesk-control-frame');
          const application = this.header(headers, 'x-puradesk-foreground');
          const applicationId = /^[A-Za-z0-9.-]{1,160}$/.test(application) ? application : '';
          if (response.responseCode === 304) {
            input.confirmFrame(current, token);
            applicationChanged(applicationId);
          } else if (response.result instanceof ArrayBuffer) {
            const source = image.createImageSource(response.result);
            try {
              const frame = await source.createPixelMap();
              const settled = viewport();
              if (active() && (!initial || selection.requested() === attemptedDisplay) &&
                (!dynamic || !requested || geometry === settled.width + 'x' + settled.height)) {
                const mode = this.header(headers, 'x-puradesk-display-mode');
                frameTag = this.header(headers, 'etag');
                input.confirmFrame(current, token);
                applicationChanged(applicationId);
                show(frame, /^\d+x\d+$/.test(mode) ? mode : '');
              } else {
                await frame.release();
                continue;
              }
            } finally {
              await source.release();
            }
          }
          resizing(false);
          await new Promise<void>((resolve) => { setTimeout(resolve, Math.max(12, 48 - (Date.now() - pollingStarted))); });
        }
      } finally {
        input.disconnect();
        if (initial) {
          options.method = http.RequestMethod.POST;
          try { await this.request(address + '/v1/display/release', options); } catch { /* The host expires idle leases. */ }
        }
      }
    });
  }

  private header(headers: Record<string, string>, name: string): string {
    const key = Object.keys(headers).find((candidate) => candidate.toLowerCase() === name);
    return key ? headers[key] : '';
  }

  private async readDisplays(address: string, options: http.HttpRequestOptions): Promise<SharedDisplays | undefined> {
    const format = options.expectDataType;
    options.expectDataType = http.HttpDataType.STRING;
    try {
      const response = await this.request(address + '/v1/displays', options);
      if (response.responseCode === 404) { return undefined; }
      if (response.responseCode === 403) { throw new Error('sharing-revoked'); }
      if (response.responseCode !== 200 || typeof response.result !== 'string') {
        throw new Error('Invalid display catalog');
      }
      const catalog = JSON.parse(response.result) as SharedDisplays;
      if (!Array.isArray(catalog.displays) || !Number.isInteger(catalog.selected)) {
        throw new Error('Invalid display catalog');
      }
      return catalog;
    } finally {
      options.expectDataType = format;
    }
  }

  private async withCredentials(endpoint: Endpoint, profile: DiagnosticProfile,
    operation: (address: string, options: http.HttpRequestOptions) => Promise<void>): Promise<void> {
    if (!/^(?:[a-zA-Z0-9-]+\.)*[a-zA-Z0-9-]+$/.test(endpoint.host) ||
      !Number.isInteger(endpoint.port) || endpoint.port < 1 || endpoint.port > 65535) {
      throw new Error('Invalid endpoint');
    }
    const directory = this.context.tempDir;
    const suffix = Date.now().toString() + '-' + Math.random().toString().slice(2);
    const keyPath = `${directory}/puradesk-${suffix}.key`;
    const certPath = `${directory}/puradesk-${suffix}.pem`;
    try {
      this.writeFile(keyPath, profile.key);
      this.writeFile(certPath, profile.cert);
      await operation(`https://${endpoint.host}:${endpoint.port}`, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        caData: profile.ca,
        certificatePinning: { publicKeyHash: profile.pin, hashAlgorithm: 'SHA-256' },
        clientCert: { certPath, keyPath },
        usingProxy: false,
        usingCache: false,
        connectTimeout: 5000,
        readTimeout: 5000,
        maxLimit: 1024
      });
    } finally {
      this.removePem(keyPath);
      this.removePem(certPath);
    }
  }

  private async request(url: string, options: http.HttpRequestOptions): Promise<http.HttpResponse> {
    const request = http.createHttp();
    try {
      return await request.request(url, options);
    } finally {
      request.destroy();
    }
  }

  private writeFile(path: string, value: string): void {
    const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    try {
      fileIo.writeSync(file.fd, value);
    } finally {
      fileIo.closeSync(file);
    }
  }

  private removePem(path: string): void {
    try { fileIo.unlinkSync(path); } catch { /* File may not have been created. */ }
  }
}

export function diagnosticFailure(error: BusinessError): string {
  switch (error.code) {
    case 2300006:
    case 2300007:
    case 2300028:
      return `主机不可达（${error.code}）`;
    case 2300035:
    case 2300058:
    case 2300060:
    case 2300090:
      return `TLS 认证失败（${error.code}）`;
    default:
      return error.code ? `连接检查失败（${error.code}）` : '连接检查失败，请核对诊断文件和地址';
  }
}
