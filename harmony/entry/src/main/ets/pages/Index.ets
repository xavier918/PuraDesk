import { Trackpad } from '../components/Trackpad';
import { VirtualKeyboard } from '../components/VirtualKeyboard';

@Entry
@Component
struct Index {
  @State private host: string = '';
  @State private port: string = '7443';
  @State private status: string = '未连接';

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
      Column() {
        VirtualKeyboard({ onKey: (_key, _modifiers) => {} })
        Trackpad({ onMove: (_dx, _dy) => {}, onTap: (_button) => {} })
      }.height('50%').width('100%').padding(8).backgroundColor('#181B21')
    }.width('100%').height('100%')
  }
}
