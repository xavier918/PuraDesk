import { ApplicationShortcuts, ShortcutHint } from '../model/ApplicationShortcuts';
import { ApplicationShortcutGlyph } from './ApplicationShortcutStrip';
import { InputGlyph, InputGlyphKind } from './InputGlyph';
import { KEY_COLOR, LEGEND_COLOR } from './VirtualKeyboard';

const ROW_HEIGHT: number = 40;
const ROW_SPACING: number = 5;

@Component
export struct ApplicationShortcutHelp {
  @Prop application: ApplicationShortcuts;
  @Prop highlightedKeys: string = '';
  onClose: () => void = () => {};

  private initialScrollOffset(): number {
    const index = this.application.hints.findIndex((hint: ShortcutHint) => hint.keys === this.highlightedKeys);
    return Math.max(0, index) * (ROW_HEIGHT + ROW_SPACING);
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 6 }) {
        Text(this.application.name + '快捷键').fontSize(16).fontColor(LEGEND_COLOR)
          .fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        Button({ type: ButtonType.Normal }) {
          InputGlyph({ kind: InputGlyphKind.Close })
        }.width(32).height(32).padding(0).borderRadius(7).backgroundColor(KEY_COLOR)
          .accessibilityText('关闭快捷键说明').onClick(() => this.onClose())
      }.width('100%')
      Scroll() {
        Column({ space: ROW_SPACING }) {
          ForEach(this.application.hints, (hint: ShortcutHint) => {
            Row({ space: 8 }) {
              Stack() {
                if (hint.icon !== undefined) {
                  ApplicationShortcutGlyph({ icon: hint.icon })
                } else {
                  Text(hint.shortLabel ?? hint.caption).fontSize(9).fontColor(LEGEND_COLOR)
                    .maxLines(2).textAlign(TextAlign.Center).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .padding({ left: 3, right: 3 })
                }
              }.width(45).height(32).borderRadius(7).backgroundColor(KEY_COLOR)
              Text(hint.caption).fontSize(13).fontColor(LEGEND_COLOR)
                .layoutWeight(1).maxLines(2)
              Text(hint.keys).fontSize(13).fontColor('#E4D9F4').maxLines(1)
                .padding({ left: 6, right: 6, top: 4, bottom: 4 }).borderRadius(5).backgroundColor('#242026')
            }.width('100%').height(ROW_HEIGHT).padding({ left: 4, right: 8 }).borderRadius(7)
              .backgroundColor(hint.keys === this.highlightedKeys ? '#423653' : '#303033')
          }, (hint: ShortcutHint) => hint.keys)
        }.width('100%')
      }.width('100%').layoutWeight(1).scrollBar(BarState.Auto).edgeEffect(EdgeEffect.None)
        .initialOffset({ yOffset: this.initialScrollOffset() })
    }.width('88%').height(61 + this.application.hints.length * (ROW_HEIGHT + ROW_SPACING))
      .constraintSize({ maxWidth: 360, maxHeight: '88%' })
      .padding(10).borderRadius(12).backgroundColor('#252527')
  }
}
