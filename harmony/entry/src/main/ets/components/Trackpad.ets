@Component
export struct Trackpad {
  onMove: (dx: number, dy: number) => void = () => {};
  onTap: (button: string) => void = () => {};
  private lastX: number = 0;
  private lastY: number = 0;

  build() {
    Stack() { Text('触控板').fontColor('#666A73') }
      .width('100%').layoutWeight(1).backgroundColor('#24272E').borderRadius(12)
      .gesture(PanGesture({ fingers: 1 }).onActionStart((event) => {
        this.lastX = event.offsetX; this.lastY = event.offsetY;
      }).onActionUpdate((event) => {
        this.onMove(event.offsetX - this.lastX, event.offsetY - this.lastY);
        this.lastX = event.offsetX; this.lastY = event.offsetY;
      }))
      .onClick(() => this.onTap('left'))
  }
}

