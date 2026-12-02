export enum InputGlyphKind { Layout, Combined, Keyboard, Trackpad, More, Close, Connection, Stop, Fullscreen }

function glyphPath(kind: InputGlyphKind): string {
  switch (kind) {
    case InputGlyphKind.Layout:
      return 'M9 16H3a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1h16a1 1 0 0 1 1 1v4 ' +
        'M7 8h6m-6 3h3 M17 21l-4-4-2-3a1.2 1.2 0 0 1 1.8-1.5l1.7 1.5V9a1.3 1.3 0 0 1 2.6 0v4' +
        'h2.1a2.8 2.8 0 0 1 2.8 2.8V21z';
    case InputGlyphKind.Combined:
      return 'M3 4h18v10H3z M6 8h1m3 0h1m3 0h1m3 0h1 M8 11h8 M8 17h8v4H8z';
    case InputGlyphKind.Keyboard:
      return 'M3 6h18v12H3z M6 10h1m3 0h1m3 0h1m3 0h1 M8 14h8';
    case InputGlyphKind.Trackpad:
      return 'M4 6h16a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1z M9 15h6';
    case InputGlyphKind.More:
      return 'M5 12h.5m6.25 0h.5m6.25 0h.5';
    case InputGlyphKind.Close:
      return 'M6 6l12 12M18 6L6 18';
    case InputGlyphKind.Connection:
      return 'M9.5 14.5l5-5 M7.5 16.5l-1 1a3.5 3.5 0 0 1-5-5l4-4a3.5 3.5 0 0 1 5 0 ' +
        'M16.5 7.5l1-1a3.5 3.5 0 0 1 5 5l-4 4a3.5 3.5 0 0 1-5 0';
    case InputGlyphKind.Stop:
      return 'M6 6h12v12H6z';
    case InputGlyphKind.Fullscreen:
      return 'M9 4H4v5 m11-5h5v5 M4 15v5h5m11-5v5h-5';
  }
}

@Component
export struct InputGlyph {
  @Prop kind: InputGlyphKind = InputGlyphKind.More;

  build() {
    Stack() {
      Path({ width: '24px', height: '24px', commands: glyphPath(this.kind) })
        .fill(Color.Transparent)
        .stroke('#F1EDF9')
        .strokeWidth(this.kind === InputGlyphKind.More ? '2.5px' : '1.7px')
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.getUIContext().vp2px(1), y: this.getUIContext().vp2px(1) })
    }.width(24).height(24).hitTestBehavior(HitTestMode.None)
  }
}
