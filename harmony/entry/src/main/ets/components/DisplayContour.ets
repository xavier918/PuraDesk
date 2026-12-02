interface ContourPoint {
  x: number;
  y: number;
}

@Component
export struct DisplayContour {
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private timer: number = -1;
  private startedAt: number = 0;
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;

  aboutToDisappear(): void {
    if (this.timer !== -1) { clearInterval(this.timer); }
  }

  private point(distance: number, width: number, height: number, radius: number): ContourPoint {
    const horizontal = width - radius * 2;
    const vertical = height - radius * 2;
    const corner = Math.PI * radius / 2;
    if (distance < horizontal) { return { x: radius + distance, y: 0 }; }
    distance -= horizontal;
    if (distance < corner) { return this.arc(width - radius, radius, radius, -Math.PI / 2 + distance / radius); }
    distance -= corner;
    if (distance < vertical) { return { x: width, y: radius + distance }; }
    distance -= vertical;
    if (distance < corner) { return this.arc(width - radius, height - radius, radius, distance / radius); }
    distance -= corner;
    if (distance < horizontal) { return { x: width - radius - distance, y: height }; }
    distance -= horizontal;
    if (distance < corner) { return this.arc(radius, height - radius, radius, Math.PI / 2 + distance / radius); }
    distance -= corner;
    if (distance < vertical) { return { x: 0, y: height - radius - distance }; }
    return this.arc(radius, radius, radius, Math.PI + (distance - vertical) / radius);
  }

  private arc(x: number, y: number, radius: number, angle: number): ContourPoint {
    return { x: x + radius * Math.cos(angle), y: y + radius * Math.sin(angle) };
  }

  private draw(): void {
    const context = this.context;
    const inset = 17;
    const width = this.canvasWidth - inset * 2;
    const height = this.canvasHeight - inset * 2;
    if (width <= 0 || height <= 0) { return; }
    const radius = Math.min(18, width / 2, height / 2);
    const perimeter = 2 * (width + height - radius * 4) + 2 * Math.PI * radius;
    const head = ((Date.now() - this.startedAt) % 950) / 950 * perimeter;
    context.clearRect(0, 0, this.canvasWidth, this.canvasHeight);
    context.lineCap = 'round';
    context.strokeStyle = '#516B78';
    context.lineWidth = 1;
    context.beginPath();
    const right = inset + width;
    const bottom = inset + height;
    context.moveTo(inset + radius, inset);
    context.arcTo(right, inset, right, bottom, radius);
    context.arcTo(right, bottom, inset, bottom, radius);
    context.arcTo(inset, bottom, inset, inset, radius);
    context.arcTo(inset, inset, right, inset, radius);
    context.closePath();
    context.stroke();

    const count = 54;
    const length = perimeter * 0.36;
    for (let i = 0; i < count; i++) {
      const start = (head + perimeter - length + i * length / count) % perimeter;
      const end = (start + length / count) % perimeter;
      const first = this.point(start, width, height, radius);
      const next = this.point(end, width, height, radius);
      const progress = (i + 1) / count;
      const tint = progress > 0.86 ? '#D7FFED' : progress > 0.52 ? '#59E8D0' : '#57A9F5';
      context.beginPath();
      context.moveTo(first.x + inset, first.y + inset);
      context.lineTo(next.x + inset, next.y + inset);
      context.strokeStyle = tint;
      context.globalAlpha = 0.2 * progress;
      context.lineWidth = 13;
      context.stroke();
      context.globalAlpha = progress * progress;
      context.lineWidth = 2;
      context.stroke();
    }
    context.globalAlpha = 1;
  }

  build() {
    Canvas(this.context).width('100%').height('100%')
      .hitTestBehavior(HitTestMode.None)
      .onAreaChange((_previous, current) => {
        this.canvasWidth = Number(current.width);
        this.canvasHeight = Number(current.height);
      })
      .onReady(() => {
        if (this.timer !== -1) { clearInterval(this.timer); }
        this.startedAt = Date.now();
        this.timer = setInterval(() => { this.draw(); }, 24);
      })
  }
}
