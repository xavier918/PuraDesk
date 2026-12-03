import { ApplicationShortcuts, ShortcutHint } from '../model/ApplicationShortcuts';

@Component
export struct ApplicationShortcutStrip {
  @Prop application: ApplicationShortcuts;
  @Prop canSend: boolean = false;
  onShortcut: (applicationId: string, hint: ShortcutHint) => void = () => {};
  @State private hasMore: boolean = false;
  private readonly scroller: Scroller = new Scroller();
  private contentWidth: number = 0;
  private viewportWidth: number = 0;

  private updateFade(): void {
    const remaining = this.contentWidth - this.viewportWidth - this.scroller.currentOffset().xOffset;
    this.hasMore = this.viewportWidth > 0 && remaining > 1;
  }

  build() {
    Stack({ alignContent: Alignment.End }) {
      Scroll(this.scroller) {
        Row({ space: 4 }) {
          Text(this.application.name).fontSize(11).fontColor('#D6CBEB').maxLines(1)
            .padding({ left: 3, right: 2 })
          ForEach(this.application.hints, (hint: ShortcutHint) => {
            Button({ type: ButtonType.Normal }) {
              Row({ space: 5 }) {
                Text(hint.caption).fontSize(11).fontColor('#F1EDF9').maxLines(1)
                Text(hint.keys).fontSize(10).fontColor('#D8CBF2').maxLines(1)
              }
            }.height(32).padding({ left: 7, right: 7 }).borderRadius(7)
              .backgroundColor('#3C354A').enabled(this.canSend)
              .accessibilityText(this.application.name + '：' + hint.caption + '，' + hint.keys)
              .onClick(() => this.onShortcut(this.application.applicationId, hint))
          }, (hint: ShortcutHint) => hint.keys)
        }.height('100%')
          .onAreaChange((_old, area) => {
            this.contentWidth = Number(area.width);
            this.updateFade();
          })
      }.width('100%').height('100%').align(Alignment.Start)
        .scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
        .onDidScroll(() => this.updateFade())
        .onAreaChange((_old, area) => {
          this.viewportWidth = Number(area.width);
          this.updateFade();
        })
      if (this.hasMore) {
        Row().width(18).height(32)
          .linearGradient({ direction: GradientDirection.Right,
            colors: [['#00333333', 0], ['#A6333333', 0.60], ['#FF333333', 1]] })
          .hitTestBehavior(HitTestMode.None)
      }
    }.width('100%').height(36).clip(true)
  }
}
