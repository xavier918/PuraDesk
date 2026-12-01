import { Trackpad } from '../components/Trackpad';
import { VirtualKeyboard } from '../components/VirtualKeyboard';

enum InputLayout { Combined, Keyboard, Trackpad }

@Entry
@Component
struct Index {
  @State private host: string = '';
  @State private port: string = '7443';
  @State private status: string = '未连接';
  @State private inputLayout: InputLayout = InputLayout.Combined;
  @State private choosingLayout: boolean = false;

  private layoutTitle(): string {
    if (this.inputLayout === InputLayout.Keyboard) { return '仅键盘'; }
    if (this.inputLayout === InputLayout.Trackpad) { return '仅触控板'; }
    return '键盘＋触控板';
  }

  private cycleLayout(): void {
    switch (this.inputLayout) {
      case InputLayout.Combined: this.selectLayout(InputLayout.Keyboard); break;
      case InputLayout.Keyboard: this.selectLayout(InputLayout.Trackpad); break;
      case InputLayout.Trackpad: this.selectLayout(InputLayout.Combined); break;
    }
  }

  private selectLayout(layout: InputLayout): void {
    this.inputLayout = layout;
    this.choosingLayout = false;
  }

  @Builder
  layoutOption(label: string, layout: InputLayout) {
    Button(label)
      .fontSize(12)
      .layoutWeight(1)
      .backgroundColor(this.inputLayout === layout ? '#126B67' : '#303742')
      .onClick(() => this.selectLayout(layout))
  }

  build() {
    Column() {
      Stack() {
        Column({ space: 10 }) {
          Text('PuraDesk').fontSize(30).fontWeight(FontWeight.Bold).fontColor(Color.White)
          Text(this.status).fontColor('#AAB2C0')
          Row({ space: 8 }) {
            TextInput({ placeholder: 'Mac IP 或域名', text: this.host }).onChange((v) => this.host = v).layoutWeight(1)
            TextInput({ text: this.port }).type(InputType.Number).onChange((v) => this.port = v).width(90)
            Button('连接').onClick(() => this.status = '等待安全传输层实现')
          }.padding({ left: 16, right: 16 })
        }
      }.height('50%').width('100%').backgroundColor('#111318')
      Column({ space: 6 }) {
        Row({ space: 6 }) {
          if (this.choosingLayout) {
            this.layoutOption('组合', InputLayout.Combined)
            this.layoutOption('仅键盘', InputLayout.Keyboard)
            this.layoutOption('仅触控板', InputLayout.Trackpad)
          } else {
            Button(this.layoutTitle()).fontSize(13)
              .accessibilityText('当前布局：' + this.layoutTitle() + '，点击切换')
              .onClick(() => this.cycleLayout())
            Blank()
          }
          Button(this.choosingLayout ? '关闭' : '布局').fontSize(13)
            .onClick(() => this.choosingLayout = !this.choosingLayout)
        }.width('100%').height(36)
        if (this.inputLayout !== InputLayout.Trackpad) {
          VirtualKeyboard({ onKey: (_key, _modifiers) => {} })
            .layoutWeight(this.inputLayout === InputLayout.Combined ? 3 : 1)
        }
        if (this.inputLayout !== InputLayout.Keyboard) {
          Trackpad({ onMove: (_dx, _dy) => {}, onTap: (_button) => {} })
        }
      }.height('50%').width('100%').padding(8).backgroundColor('#181B21')
    }.width('100%').height('100%')
  }
}
