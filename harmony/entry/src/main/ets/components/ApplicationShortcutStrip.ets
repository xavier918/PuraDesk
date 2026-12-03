import { ApplicationShortcuts, ShortcutHint, ShortcutIcon } from '../model/ApplicationShortcuts';
import { KEY_COLOR, LEGEND_COLOR } from './VirtualKeyboard';

function shortcutPath(icon: ShortcutIcon): string {
  switch (icon) {
    case ShortcutIcon.NewWindow:
      return 'M4 4h16a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1z M3 8h18 M9 14h6m-3-3v6';
    case ShortcutIcon.NewFolder:
      return 'M3 19V5a1 1 0 0 1 1-1h5l2 3h9a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1z M9 13h6m-3-3v6';
    case ShortcutIcon.GoToFolder:
      return 'M3 11V6a1 1 0 0 1 1-1h5l2 3h9a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1v-2 M2 14h12m-4-4 4 4-4 4';
    case ShortcutIcon.NewTab:
      return 'M3 8V5h7l2 3h9v12H3V8h9 M3 11h18 M13 15h5m-2.5-2.5v5';
    case ShortcutIcon.ClearScrollback:
      return 'M3 5h11M3 10h8M3 15h4 M10 17l7-8 4 3.5-7 8h-2z M14 13l4 3.5 M14 20.5h7';
    case ShortcutIcon.Interrupt:
      return 'M8 3h8l5 5v8l-5 5H8l-5-5V8z M9 9h6v6H9z';
    case ShortcutIcon.Search:
      return 'M10 4a6 6 0 1 1 0 12 6 6 0 0 1 0-12z M14.5 14.5l5.5 5.5';
    case ShortcutIcon.OpenFile:
      return 'M3 18V5h6l2 3h9v3 M3 19l4-8h15l-4 8z';
    case ShortcutIcon.Save:
      return 'M4 3h12l4 4v14H4z M8 3v6h8V3 M8 21v-7h8v7';
    case ShortcutIcon.CommandPalette:
      return 'M3 5h18v14H3z M7 10l3 2.5L7 15 M13 15h4';
    case ShortcutIcon.SplitColumns:
      return 'M3 4h18v16H3z M12 4v16';
    case ShortcutIcon.SplitRows:
      return 'M3 4h18v16H3z M3 12h18';
    case ShortcutIcon.MaximizePane:
      return 'M4 9V4h5m6 0h5v5 M4 15v5h5m6 0h5v-5 M9 9h6v6H9z';
    case ShortcutIcon.Terminal:
      return 'M3 4h18v16H3z M3 8h18 M7 11l3 2.5L7 16 M13 16h4';
    case ShortcutIcon.Settings:
      return 'M4 6h16M4 12h16M4 18h16 M8 4v4m8 2v4m-5 2v4';
    case ShortcutIcon.Reload:
      return 'M20 6v5h-5 M19.8 11a8 8 0 1 0-1.7 6.5';
    case ShortcutIcon.ReopenTab:
      return 'M4 9V5h6l3 3h7v11H8 M7 11l-4 4 4 4 M3 15h9';
    case ShortcutIcon.NewDocument:
      return 'M6 3h8l4 4v14H6z M14 3v5h4 M9 14h6m-3-3v6';
    case ShortcutIcon.Link:
      return 'M9 15l6-6 M8.5 17l-1 1a3.5 3.5 0 0 1-5-5l4-4a3.5 3.5 0 0 1 5 0 ' +
        'M15.5 7l1-1a3.5 3.5 0 0 1 5 5l-4 4a3.5 3.5 0 0 1-5 0';
    case ShortcutIcon.Build:
      return 'M3 20l8-8m-1-2 2-2-2-2 2-2 3 2 2-1 4 4-3 3-3-2-2 2z';
    case ShortcutIcon.Run:
      return 'M7 4l13 8-13 8z';
    case ShortcutIcon.Trim:
      return 'M5 6a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5z M5 13a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5z ' +
        'M7 10l13 8 M7 14l13-8';
    case ShortcutIcon.RotateLeft:
      return 'M3 10h6 M3 10V4 M3 10a8 8 0 1 1 7 10 M9 11h6v6H9z';
    case ShortcutIcon.Home:
      return 'M3 11l9-7 9 7 M5 10v10h14V10 M10 20v-6h4v6';
  }
}

@Component
export struct ApplicationShortcutGlyph {
  @Prop icon: ShortcutIcon;

  build() {
    Stack() {
      Path({ width: '24px', height: '24px', commands: shortcutPath(this.icon) })
        .fill(Color.Transparent).stroke(LEGEND_COLOR).strokeWidth('1.7px')
        .strokeLineCap(LineCapStyle.Round).strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.getUIContext().vp2px(1), y: this.getUIContext().vp2px(1) })
    }.width(24).height(24).hitTestBehavior(HitTestMode.None)
  }
}

@Component
export struct ApplicationShortcutStrip {
  @Prop application: ApplicationShortcuts;
  @Prop canSend: boolean = false;
  onShortcut: (applicationId: string, hint: ShortcutHint) => void = () => {};
  onHelp: (applicationId: string, keys: string) => void = () => {};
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
        Row({ space: 6 }) {
          ForEach(this.application.hints, (hint: ShortcutHint) => {
            Button({ type: ButtonType.Normal }) {
              if (hint.icon !== undefined) {
                ApplicationShortcutGlyph({ icon: hint.icon })
              } else {
                Text(hint.shortLabel ?? hint.caption).fontSize(9).fontColor(LEGEND_COLOR).maxLines(2)
                  .textAlign(TextAlign.Center).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .padding({ left: 3, right: 3 })
              }
            }.width(45).height(32).padding(0).borderRadius(7)
              .backgroundColor(KEY_COLOR).enabled(this.canSend)
              .accessibilityText(this.application.name + '：' + hint.caption + '，' + hint.keys)
              .onClick(() => this.onShortcut(this.application.applicationId, hint))
              .priorityGesture(LongPressGesture({ duration: 500 })
                .onAction(() => this.onHelp(this.application.applicationId, hint.keys)))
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
