@Component
export struct Trackpad {
  @Prop compact: boolean = false;
  onMove: (dx: number, dy: number) => void = () => {};
  onScroll: (dx: number, dy: number) => void = () => {};
  onTap: (button: string, count: number) => void = () => {};
  private lastX: number = 0;
  private lastY: number = 0;
  @State private areaWidth: number = 0;
  @State private areaHeight: number = 0;

  private aspect(): number { return this.compact ? 1.75 : 1.65; }

  private padWidth(): number {
    const width = this.areaWidth * (this.compact ? 0.72 : 0.96);
    const height = this.areaHeight * (this.compact ? 0.96 : 0.9);
    return Math.min(width, height * this.aspect());
  }

  private startPan(event: GestureEvent): void {
    this.lastX = event.offsetX;
    this.lastY = event.offsetY;
  }

  private pan(event: GestureEvent, scroll: boolean): void {
    const dx = event.offsetX - this.lastX;
    const dy = event.offsetY - this.lastY;
    this.startPan(event);
    if (scroll) { this.onScroll(dx, dy); } else { this.onMove(dx, dy); }
  }

  build() {
    Stack() {
      Row()
        .width(this.padWidth())
        .height(this.padWidth() / this.aspect())
        .border({ width: 1, color: '#425059' })
        .borderRadius(8)
        .backgroundColor('#222D34')
        .accessibilityText('触控板')
        .gesture(GestureGroup(GestureMode.Exclusive,
          PanGesture({ fingers: 2 }).onActionStart((event) => this.startPan(event))
            .onActionUpdate((event) => this.pan(event, true)),
          PanGesture({ fingers: 1 }).onActionStart((event) => this.startPan(event))
            .onActionUpdate((event) => this.pan(event, false)),
          TapGesture({ count: 1, fingers: 2 }).onAction(() => this.onTap('right', 1)),
          TapGesture({ count: 2, fingers: 1 }).onAction(() => this.onTap('left', 2)),
          TapGesture({ count: 1, fingers: 1 }).onAction(() => this.onTap('left', 1))
        ))
    }.width('100%').layoutWeight(this.compact ? 10 : 1)
      .onAreaChange((_previous, current) => {
        this.areaWidth = Number(current.width);
        this.areaHeight = Number(current.height);
      })
  }
}
