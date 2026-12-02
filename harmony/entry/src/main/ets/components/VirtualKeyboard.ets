import { keyCode, modifierBits } from '../model/KeyboardCodes';

interface Keycap {
  label: string;
  units: number;
  legend: string;
  title?: string;
}

function keys(labels: string[]): Keycap[] {
  return labels.map((label: string): Keycap => ({ label, units: 4, legend: '' }));
}

function key(label: string, units: number = 4, legend: string = '', title?: string): Keycap {
  return { label, units, legend, title };
}

const TYPING_ROWS: Keycap[][] = [
  [key('\x60', 4, '~'), key('1', 4, '!'), key('2', 4, '@'), key('3', 4, '#'), key('4', 4, '$'),
    key('5', 4, '%'), key('6', 4, '^'), key('7', 4, '&'), key('8', 4, '*'), key('9', 4, '('),
    key('0', 4, ')'), key('-', 4, '_'), key('=', 4, '+'), key('⌫', 7, '', 'delete')],
  [key('⇥', 6, '', 'tab'), ...keys(['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P']),
    key('[', 4, '{'), key(']', 4, '}'), key('\\', 5, '|')],
  [key('⇪', 7, '', 'caps lock'), ...keys(['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L']),
    key(';', 4, ':'), key("'", 4, '"'), key('↩', 8, '', 'return')],
  [key('⇧', 9, '', 'shift'), ...keys(['Z', 'X', 'C', 'V', 'B', 'N', 'M']),
    key(',', 4, '<'), key('.', 4, '>'), key('/', 4, '?'), key('⇧', 10, '', 'shift')]
];

const FUNCTION_ROW: Keycap[] = keys(['Esc', 'F1', 'F2', 'F3', 'F4', 'F5', 'F6',
  'F7', 'F8', 'F9', 'F10', 'F11', 'F12']);
const MODIFIER_ROW: Keycap[] = [
  key('fn'), key('⌃', 4, '', 'control'), key('⌥', 4, '', 'option'), key('⌘', 5, '', 'command'),
  key('Space', 21), key('⌘', 5, '', 'command'), key('⌥', 4, '', 'option')
];
const MODIFIERS: string[] = ['fn', '⌃', '⌥', '⌘', '⇧'];

function keySymbol(label: string): string {
  switch (label) {
    case '↩': return 'M13.5 2v4a2 2 0 0 1-2 2H2.5m3-3-3 3 3 3';
    case '⌫': return 'M6 2h8.5v8H6L2 6z M8 4l4 4m0-4L8 8';
    case '⇥': return 'M2 6h9m-3-3 3 3-3 3m5-7v8';
    case '⇪': return 'M3.5 6 8 1.5 12.5 6h-2.8v2.7H6.3V6z M6.3 11h3.4';
    case '⇧': return 'M3.5 6 8 1.5 12.5 6h-2.8v4.2H6.3V6z';
    case '⌃': return 'M4 8l4-4 4 4';
    case '⌥': return 'M2.5 3h3l4.5 6h3.5M10 3h3.5';
    case '⌘':
      return 'M5.5 8V3a1.5 1.5 0 1 0-1.5 1.5h8a1.5 1.5 0 1 0-1.5-1.5v6a1.5 1.5 0 1 0 1.5-1.5H4a1.5 1.5 0 1 0 1.5 1.5z';
    case '←': return 'M12 6H4m3-3-3 3 3 3';
    case '→': return 'M4 6h8m-3-3 3 3-3 3';
    case '↑': return 'M8 10V2.5m-3 3 3-3 3 3';
    case '↓': return 'M8 2v7.5m-3-3 3 3 3-3';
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

  private emit(label: string): void {
    const modifiers = MODIFIERS.filter((keyLabel: string) =>
      this.armed.includes(keyLabel) || this.locked.includes(keyLabel)).join('');
    this.armed = '';
    this.lastModifier = '';
    const caps = this.capsLock && /^[A-Z]$/.test(label) ? 32 : 0;
    this.onKey(keyCode(label), modifierBits(modifiers) | caps);
  }

  private press(cap: Keycap): void {
    const label = cap.label;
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
    if (this.locked.includes(label) || (label === '⇪' && this.capsLock)) { return '#406A67'; }
    if (this.armed.includes(label)) { return '#315850'; }
    return base;
  }

  @Builder
  vectorSymbol(label: string) {
    Stack() {
      Path({ width: '16px', height: '12px', commands: keySymbol(label) })
        .fill(Color.Transparent).stroke('#E5EDF2').strokeWidth('1.25px')
        .strokeLineJoin(LineJoinStyle.Round).strokeLineCap(LineCapStyle.Round)
        .scale({ x: this.getUIContext().vp2px(1), y: this.getUIContext().vp2px(1) })
    }.width(16).height(12).hitTestBehavior(HitTestMode.None)
  }

  @Builder
  keycap(cap: Keycap, fontSize: number, background: string, fill: boolean = true) {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 0 }) {
        if (cap.legend.length > 0) {
          Text(cap.legend).fontSize(8).fontColor('#9BABB8')
        }
        if (keySymbol(cap.label).length > 0) {
          this.vectorSymbol(cap.label)
        } else if (cap.label !== 'Space') {
          Text(cap.label).fontSize(fontSize).fontColor('#E5EDF2').maxLines(1)
        }
        if (cap.title) {
          Text(cap.title).fontSize(7).fontColor('#AFBAC3').maxLines(1)
        }
      }
    }
    .height(fill ? '100%' : '50%')
    .padding(0)
    .borderRadius(4)
    .backgroundColor(this.keyColor(cap.label, background))
    .layoutWeight(cap.units)
    .accessibilityText(cap.title ?? cap.label)
    .onClick(() => this.press(cap))
  }

  @Builder
  keyRow(row: Keycap[], fontSize: number, background: string) {
    Row({ space: 3 }) {
      ForEach(row, (cap: Keycap) => {
        this.keycap(cap, fontSize, background)
      }, (_cap: Keycap, index: number) => index.toString())
    }.width('100%').height('100%')
  }

  @Builder
  verticalArrows() {
    Column({ space: 2 }) {
      ForEach(['↑', '↓'], (label: string) => {
        Button({ type: ButtonType.Normal }) {
          this.vectorSymbol(label)
        }.padding(0)
          .width('100%').layoutWeight(1).borderRadius(4).backgroundColor('#35444D')
          .accessibilityText(label === '↑' ? '向上' : '向下')
          .onClick(() => this.emit(label))
      })
    }.height('100%').layoutWeight(4)
  }

  build() {
    Column({ space: 3 }) {
      Column() {
        this.keyRow(FUNCTION_ROW, 9, '#26363E')
      }.width('100%').layoutWeight(3)
      ForEach(TYPING_ROWS, (row: Keycap[]) => {
        Column() {
          this.keyRow(row, 11, '#2D3A43')
        }.width('100%').layoutWeight(4)
      }, (_row: Keycap[], index: number) => index.toString())
      Row({ space: 3 }) {
        ForEach(MODIFIER_ROW, (cap: Keycap) => {
          this.keycap(cap, 11, '#35444D')
        }, (_cap: Keycap, index: number) => index.toString())
        this.keycap(key('←'), 11, '#35444D', false)
        this.verticalArrows()
        this.keycap(key('→'), 11, '#35444D', false)
      }.width('100%').layoutWeight(4).alignItems(VerticalAlign.Bottom)
    }.width('100%')
  }
}
