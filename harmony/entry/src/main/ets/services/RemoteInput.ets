export interface RemoteInputEvent {
  kind: string;
  code?: string;
  modifiers?: number;
  x?: number;
  y?: number;
  button?: string;
  count?: number;
  application?: string;
}

export interface RemoteInputBatch {
  display: number;
  frame: string;
  events: RemoteInputEvent[];
}

export class RemoteInputQueue {
  private sender?: (batch: RemoteInputBatch) => Promise<number>;
  private notice?: (status: number) => void;
  private events: RemoteInputEvent[] = [];
  private display: number = 0;
  private frame: string = '';
  private frameAt: number = 0;
  private busy: boolean = false;
  private timer: number = -1;

  connect(sender: (batch: RemoteInputBatch) => Promise<number>, notice: (status: number) => void): void {
    this.disconnect();
    this.sender = sender;
    this.notice = notice;
  }

  confirmFrame(display: number, frame: string): void {
    if (display !== this.display || frame !== this.frame) { this.discardPending(); }
    this.frame = frame;
    this.display = display;
    this.frameAt = Date.now();
  }

  discardPending(): void {
    this.events = [];
    if (this.timer !== -1) { clearTimeout(this.timer); this.timer = -1; }
  }

  disconnect(): void {
    this.confirmFrame(0, '');
    this.discardPending();
    this.sender = undefined;
    this.notice = undefined;
  }

  offer(event: RemoteInputEvent): void {
    if (!this.sender || !this.frame || Date.now() - this.frameAt > 1500) { return; }
    const tail = this.events[this.events.length - 1];
    if (tail && event.kind === tail.kind && (event.kind === 'move' || event.kind === 'scroll')) {
      tail.x = this.clamp((tail.x ?? 0) + (event.x ?? 0));
      tail.y = this.clamp((tail.y ?? 0) + (event.y ?? 0));
    } else if (this.events.length < 12) {
      if (event.kind === 'move' || event.kind === 'scroll') {
        event.x = this.clamp(event.x ?? 0);
        event.y = this.clamp(event.y ?? 0);
      }
      this.events.push(event);
    }
    if (!this.busy && (event.kind === 'key' || event.kind === 'click')) {
      if (this.timer !== -1) { clearTimeout(this.timer); this.timer = -1; }
      void this.flush();
    } else { this.schedule(); }
  }

  private clamp(delta: number): number { return Math.min(360, Math.max(-360, delta)); }

  private schedule(): void {
    if (this.busy || this.timer !== -1 || this.events.length === 0) { return; }
    const priority = this.events.some((event: RemoteInputEvent) => event.kind === 'key' || event.kind === 'click');
    this.timer = setTimeout(() => {
      this.timer = -1;
      void this.flush();
    }, priority ? 0 : 16);
  }

  private async flush(): Promise<void> {
    const sender = this.sender;
    if (!sender || !this.frame || Date.now() - this.frameAt > 1500) { this.discardPending(); return; }
    const batch: RemoteInputBatch = { display: this.display, frame: this.frame, events: this.events };
    this.events = [];
    this.busy = true;
    try {
      const status = await sender(batch);
      if (sender === this.sender && status !== 204 && status !== 409 && status !== 429) {
        this.discardPending();
        this.notice?.(status);
      }
    } catch {
      if (sender === this.sender) { this.discardPending(); }
    } finally {
      this.busy = false;
      this.schedule();
    }
  }
}
