import { vibrator } from '@kit.SensorServiceKit';
import { keyCode, modifierBits } from '../model/KeyboardCodes';

interface Keycap {
  label: string;
  units: number;
  legend: string;
  title?: string;
  side?: string;
  extraTop?: string;
  extraBottom?: string;
}

function keys(labels: string[]): Keycap[] {
  return labels.map((label: string): Keycap => ({ label, units: 4, legend: '' }));
}

function key(label: string, units: number = 4, legend: string = '', title?: string, side?: string): Keycap {
  return { label, units, legend, title, side };
}

function bilingual(label: string, legend: string, extraTop: string, extraBottom: string = ''): Keycap {
  return { label, units: 4, legend, extraTop, extraBottom };
}

const TYPING_ROWS: Keycap[][] = [
  [key('\x60', 4, '~'), key('1', 4, '!'), key('2', 4, '@'), key('3', 4, '#'), bilingual('4', '$', '¥'),
    key('5', 4, '%'), bilingual('6', '^', '…'), key('7', 4, '&'), key('8', 4, '*'), key('9', 4, '('),
    key('0', 4, ')'), key('-', 4, '_'), key('=', 4, '+'), key('⌫', 6, '', undefined, 'right')],
  [key('⇥', 6, '', undefined, 'left'), ...keys(['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P']),
    bilingual('[', '{', '「', '【'), bilingual(']', '}', '」', '】'),
    { label: '\\', units: 4, legend: '|', extraBottom: '、' }],
  [key('⇪', 7, '', 'caps lock', 'left'), ...keys(['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L']),
    key(';', 4, ':'), key("'", 4, '"'), key('↩', 7, '', undefined, 'right')],
  [key('⇧', 9, '', undefined, 'left'), ...keys(['Z', 'X', 'C', 'V', 'B', 'N', 'M']),
    bilingual(',', '<', '《', '，'), bilingual('.', '>', '》', '。'), key('/', 4, '?'),
    key('⇧', 9, '', undefined, 'right')]
];

const FUNCTION_ROW: Keycap[] = [
  key('Esc', 6, '', undefined, 'left'),
  ...keys(['F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11', 'F12']),
  key('MissionControl')
];
const MODIFIER_ROW: Keycap[] = [
  key('fn', 4, '', undefined, 'mirrored'), key('⌃', 4, '', 'control', 'mirrored'),
  key('⌥', 4, '', 'option', 'mirrored'), key('⌘', 5, '', 'command', 'mirrored'),
  key('Space', 21), key('⌘', 5, '', 'command', 'left'), key('⌥', 4, '', 'option', 'left')
];
const MODIFIERS: string[] = ['fn', '⌃', '⌥', '⌘', '⇧'];
export const KEY_COLOR: string = '#191919';
export const LEGEND_COLOR: string = '#F0EFED';

function keySymbol(label: string): string {
  switch (label) {
    case '↩': return 'M14 3v3a2 2 0 0 1-2 2H3m3-3L3 8l3 3';
    case '⌫': return 'M6 2h8.5v8H6L2 6z M8 4l4 4m0-4L8 8';
    case '⇥': return 'M2 6h9m-3-3 3 3-3 3m5-7v8';
    case '⇧': return 'M3.5 6 8 1.5 12.5 6H10v4.5H6V6z';
    case '⌃': return 'M4 8l4-4 4 4';
    case '⌥': return 'M2.5 3h3l4.5 6h3.5M10 3h3.5';
    case '⌘':
      return 'M5.5 4v4h5V4z M5.5 4H4a1.5 1.5 0 1 1 1.5-1.5z M10.5 4V2.5A1.5 1.5 0 1 1 12 4z ' +
        'M5.5 8v1.5A1.5 1.5 0 1 1 4 8z M10.5 8H12a1.5 1.5 0 1 1-1.5 1.5z';
    case 'Globe': return 'M8 1a5 5 0 1 1 0 10 5 5 0 0 1 0-10z M8 1a2 5 0 1 1 0 10 2 5 0 0 1 0-10z M3.5 4h9M3.5 8h9';
    case '←': return 'M5.5 6l5-2.5v5z';
    case '→': return 'M10.5 6l-5-2.5v5z';
    case '↑': return 'M8 3.5l2.5 5h-5z';
    case '↓': return 'M8 8.5l2.5-5h-5z';
    case 'F1': return 'M8 4a2 2 0 1 1 0 4 2 2 0 0 1 0-4z M8 1v.7m0 8.6v.7M3 6h.7m8.6 0h.7 M4.5 2.5l.5.5m6 6 .5.5m0-7-.5.5m-6 6-.5.5';
    case 'F2': return 'M8 3.5a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5z M8 .7v1m0 8.6v1M2.7 6h1m8.6 0h1 M4.1 2.1l.8.8m6.2 6.2.8.8m0-7.8-.8.8m-6.2 6.2-.8.8';
    case 'F3':
    case 'MissionControl': return 'M2 1.5h5v3.8H2z M2 7h5v3H2z M9 1.5h5V10H9z';
    case 'F4': return 'M6.5 1.5a3.5 3.5 0 1 1 0 7 3.5 3.5 0 0 1 0-7z M9 7.5l3 3';
    case 'F5': return 'M8 1a1.5 1.5 0 0 1 1.5 1.5V5a1.5 1.5 0 0 1-3 0V2.5A1.5 1.5 0 0 1 8 1z M4.5 5a3.5 3.5 0 0 0 7 0M8 8.5v2m-1.5 0h3';
    case 'F6': return 'M7 1.5a4.6 4.6 0 1 0 5.5 6A4.3 4.3 0 0 1 7 1.5z';
    case 'F7': return 'M1.5 6l5-3v6z M7.5 6l5-3v6z';
    case 'F8': return 'M3 3v6l4.5-3z M10 3v6m3-6v6';
    case 'F9': return 'M3.5 3v6l5-3z M9.5 3v6l5-3z';
    case 'F10': return 'M4 4.5h2l3-2.5v8l-3-2.5H4z';
    case 'F11': return 'M2.5 4.5h2l3-2.5v8l-3-2.5h-2z M10 4a3 3 0 0 1 0 4';
    case 'F12': return 'M1.5 4.5h2l3-2.5v8l-3-2.5h-2z M9 4a3 3 0 0 1 0 4m2-6a6 6 0 0 1 0 8';
    default: return '';
  }
}

@Component
export struct VirtualKeyboard {
  onKey: (key: string, modifiers: number) => void = () => {};
  @State private armed: string = '';
  @State private locked: string = '';
  @State private capsLock: boolean = false;
  private lastModifierAt: number = 0;
  private lastModifier: string = '';
  private hapticsSupported: boolean = false;
  private lastHapticAt: number = 0;

  aboutToAppear(): void {
    try {
      this.hapticsSupported = vibrator.isSupportEffectSync(vibrator.HapticFeedback.EFFECT_SOFT);
    } catch {
      this.hapticsSupported = false;
    }
  }

  private keyFeedback(): void {
    const now = Date.now();
    if (!this.hapticsSupported || now - this.lastHapticAt < 32) { return; }
    this.lastHapticAt = now;
    try {
      void vibrator.startVibration({
        type: 'preset', effectId: vibrator.HapticFeedback.EFFECT_SOFT, intensity: 25
      }, { usage: 'touch' }).catch(() => {});
    } catch {
      // Keep the key responsive if the system rejects haptics.
    }
  }

  private emit(label: string): void {
    const modifiers = MODIFIERS.filter((keyLabel: string) =>
      this.armed.includes(keyLabel) || this.locked.includes(keyLabel)).join('');
    this.armed = '';
    this.lastModifier = '';
    const caps = this.capsLock && /^[A-Z]$/.test(label) ? 32 : 0;
    this.onKey(keyCode(label), modifierBits(modifiers) | caps);
  }

  private press(cap: Keycap): void {
    this.keyFeedback();
    const label = cap.label;
    if (label === 'MissionControl') {
      this.armed = '';
      this.lastModifier = '';
      this.onKey('ArrowUp', 2);
      return;
    }
    if (label === '⇪') {
      this.capsLock = !this.capsLock;
      return;
    }
    if (!MODIFIERS.includes(label)) {
      this.emit(label === '⇥' ? 'Tab' : (label === '↩' ? 'Enter' : label));
      return;
    }
    const now = Date.now();
    if (this.locked.includes(label)) {
      this.locked = this.locked.replace(label, '');
    } else if (this.armed.includes(label)) {
      this.armed = this.armed.replace(label, '');
      if (this.lastModifier === label && now - this.lastModifierAt <= 350) {
        this.locked += label;
      }
    } else {
      this.armed += label;
    }
    this.lastModifier = label;
    this.lastModifierAt = now;
  }

  private keyColor(label: string, base: string): string {
    if (this.locked.includes(label) || (label === '⇪' && this.capsLock)) { return '#585268'; }
    if (this.armed.includes(label)) { return '#413B50'; }
    return base;
  }

  @Builder
  vectorSymbol(label: string, solid: boolean = false) {
    Stack() {
      Path({ width: '16px', height: '12px', commands: keySymbol(label) })
        .fill(solid ? LEGEND_COLOR : Color.Transparent)
        .stroke(solid ? Color.Transparent : LEGEND_COLOR).strokeWidth('1px')
        .strokeLineJoin(LineJoinStyle.Round).strokeLineCap(LineCapStyle.Round)
        .scale({ x: this.getUIContext().vp2px(1), y: this.getUIContext().vp2px(1) })
    }.width(16).height(12).hitTestBehavior(HitTestMode.None)
  }

  @Builder
  placedLegend(cap: Keycap) {
    Column() {
      if (cap.label === 'fn') {
        Row() {
          Blank()
          Text('fn').fontSize(8).fontColor(LEGEND_COLOR)
        }.width('100%')
        Blank()
        Row() { this.vectorSymbol('Globe') }.width('100%')
      } else if (cap.title) {
        Row() {
          if (cap.side === 'mirrored') { Blank() }
          if (cap.label === '⇪') {
            Circle().width(3).height(3).fill(this.capsLock ? '#93DEA3' : '#C8C7C3')
          } else {
            this.vectorSymbol(cap.label)
          }
        }.width('100%').height(12)
        Blank()
        Text(cap.title).fontSize(7).fontColor(LEGEND_COLOR).maxLines(1)
      } else {
        Blank()
        Row() {
          if (cap.side === 'right') { Blank() }
          if (cap.label === 'Esc') {
            Text('esc').fontSize(9).fontColor(LEGEND_COLOR)
          } else {
            this.vectorSymbol(cap.label)
          }
        }.width('100%')
      }
    }.width('100%').height('100%').padding({ left: 4, right: 4, top: 3, bottom: 3 })
      .alignItems(HorizontalAlign.Start)
  }

  @Builder
  centeredLegend(cap: Keycap) {
    if (cap.label === 'MissionControl') {
      this.vectorSymbol(cap.label)
    } else if (cap.label.startsWith('F') && cap.label.length > 1) {
      Column({ space: 1 }) {
        this.vectorSymbol(cap.label)
        Text(cap.label).fontSize(7).fontColor(LEGEND_COLOR)
      }
    } else if (cap.label === '←' || cap.label === '→') {
      this.vectorSymbol(cap.label, true)
    } else if (cap.legend.length > 0) {
      Row({ space: 3 }) {
        if (cap.extraTop || cap.extraBottom) {
          Column({ space: 1 }) {
            Text(cap.extraTop || ' ').fontSize(7).fontColor('#BDBCB8')
            Text(cap.extraBottom || ' ').fontSize(11).fontColor('#BDBCB8')
          }
        }
        Column() {
          Text(cap.legend).fontSize(8).fontColor(LEGEND_COLOR)
          Text(cap.label).fontSize(11).fontColor(LEGEND_COLOR)
        }
      }
    } else if (cap.label !== 'Space') {
      Stack({ alignContent: Alignment.Bottom }) {
        Text(cap.label).width('100%').height('100%').fontSize(11).fontColor(LEGEND_COLOR)
          .textAlign(TextAlign.Center)
        if (cap.label === 'F' || cap.label === 'J') {
          Row().width(5).height(1).borderRadius(1).backgroundColor('#767573').margin({ bottom: 3 })
        }
      }.width('100%').height('100%')
    }
  }

  @Builder
  keycap(cap: Keycap, fill: boolean = true) {
    Button({ type: ButtonType.Normal }) {
      if (cap.side) {
        this.placedLegend(cap)
      } else {
        this.centeredLegend(cap)
      }
    }
    .height(fill ? '100%' : '50%')
    .padding(0)
    .borderRadius(4)
    .backgroundColor(this.keyColor(cap.label, KEY_COLOR))
    .layoutWeight(cap.units)
    .accessibilityText(cap.label === 'MissionControl' ? '调度中心' : (cap.title ?? cap.label))
    .onClick(() => this.press(cap))
  }

  @Builder
  keyRow(row: Keycap[]) {
    Row({ space: 3 }) {
      ForEach(row, (cap: Keycap) => {
        this.keycap(cap)
      }, (_cap: Keycap, index: number) => index.toString())
    }.width('100%').height('100%')
  }

  @Builder
  verticalArrows() {
    Column({ space: 2 }) {
      ForEach(['↑', '↓'], (label: string) => {
        Button({ type: ButtonType.Normal }) {
          this.vectorSymbol(label, true)
        }.padding(0)
          .width('100%').layoutWeight(1).borderRadius(4).backgroundColor(KEY_COLOR)
          .accessibilityText(label === '↑' ? '向上' : '向下')
          .onClick(() => {
            this.keyFeedback();
            this.emit(label);
          })
      })
    }.height('100%').layoutWeight(4)
  }

  build() {
    Column({ space: 3 }) {
      Column() {
        this.keyRow(FUNCTION_ROW)
      }.width('100%').layoutWeight(4)
      ForEach(TYPING_ROWS, (row: Keycap[]) => {
        Column() {
          this.keyRow(row)
        }.width('100%').layoutWeight(4)
      }, (_row: Keycap[], index: number) => index.toString())
      Row({ space: 3 }) {
        ForEach(MODIFIER_ROW, (cap: Keycap) => {
          this.keycap(cap)
        }, (_cap: Keycap, index: number) => index.toString())
        this.keycap(key('←'), false)
        this.verticalArrows()
        this.keycap(key('→'), false)
      }.width('100%').layoutWeight(4).alignItems(VerticalAlign.Bottom)
    }.width('100%')
  }
}
