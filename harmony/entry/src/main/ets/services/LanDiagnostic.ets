import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { http } from '@kit.NetworkKit';
import { Endpoint } from '../model/Models';

export interface DiagnosticProfile {
  host: string;
  port: number;
  ca: string;
  pin: string;
  cert: string;
  key: string;
  expiresAt?: number;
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
    show: (frame: image.PixelMap) => void): Promise<void> {
    await this.withCredentials(endpoint, profile, async (address, options) => {
      options.expectDataType = http.HttpDataType.ARRAY_BUFFER;
      options.maxLimit = 1024 * 1024;
      while (active()) {
        const response = await this.request(address + '/v1/video/frame.jpg', options);
        if (!active()) { break; }
        if (response.responseCode === 503 || response.responseCode === 404) {
          throw new Error('preview-unavailable');
        }
        if (response.responseCode !== 200 || !(response.result instanceof ArrayBuffer)) {
          throw new Error('Invalid desktop response');
        }
        const source = image.createImageSource(response.result);
        try {
          const frame = await source.createPixelMap();
          if (active()) {
            show(frame);
          } else {
            await frame.release();
          }
        } finally {
          await source.release();
        }
        await new Promise<void>((resolve) => { setTimeout(resolve, 400); });
      }
    });
  }

  private async withCredentials(endpoint: Endpoint, profile: DiagnosticProfile,
    operation: (address: string, options: http.HttpRequestOptions) => Promise<void>): Promise<void> {
    if (!/^(?:[a-zA-Z0-9-]+\.)*[a-zA-Z0-9-]+$/.test(endpoint.host) ||
      !Number.isInteger(endpoint.port) || endpoint.port < 1 || endpoint.port > 65535) {
      throw new Error('Invalid endpoint');
    }
    const directory = this.context.tempDir;
    const keyPath = `${directory}/puradesk-probe.key`;
    const certPath = `${directory}/puradesk-probe.pem`;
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
