@Component
export struct Trackpad {
  @Prop compact: boolean = false;
  onMove: (dx: number, dy: number) => void = () => {};
  onTap: (button: string) => void = () => {};
  private lastX: number = 0;
  private lastY: number = 0;
  @State private areaWidth: number = 0;
  @State private areaHeight: number = 0;

  private padWidth(): number {
    return Math.min(this.areaWidth * (this.compact ? 0.65 : 0.96), this.areaHeight * 0.9 * 1.65);
  }

  build() {
    Stack() {
      Row()
        .width(this.padWidth())
        .height(this.padWidth() / 1.65)
        .border({ width: 1, color: '#425059' })
        .borderRadius(8)
        .backgroundColor('#222D34')
        .hitTestBehavior(HitTestMode.None)
    }
      .width('100%').layoutWeight(1).accessibilityText('触控板')
      .onAreaChange((_previous, current) => {
        this.areaWidth = Number(current.width);
        this.areaHeight = Number(current.height);
      })
      .gesture(PanGesture({ fingers: 1 }).onActionStart((event) => {
        this.lastX = event.offsetX; this.lastY = event.offsetY;
      }).onActionUpdate((event) => {
        this.onMove(event.offsetX - this.lastX, event.offsetY - this.lastY);
        this.lastX = event.offsetX; this.lastY = event.offsetY;
      }))
      .onClick(() => this.onTap('left'))
  }
}

