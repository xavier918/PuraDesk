import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { image } from '@kit.ImageKit';
import { InputGlyph, InputGlyphKind } from '../components/InputGlyph';
import { Trackpad } from '../components/Trackpad';
import { VirtualKeyboard } from '../components/VirtualKeyboard';
import { DiagnosticProfile, diagnosticFailure, LanDiagnostic } from '../services/LanDiagnostic';

enum InputLayout { Combined, Keyboard, Trackpad }

@Entry
@Component
struct Index {
  @State private host: string = '';
  @State private port: string = '7443';
  @State private status: string = '未连接';
  @State private inputLayout: InputLayout = InputLayout.Combined;
  @State private choosingLayout: boolean = false;
  @State private showingConnection: boolean = false;
  @State private hasProfile: boolean = false;
  @State private checking: boolean = false;
  @State private previewing: boolean = false;
  @State private desktopFrame?: image.PixelMap = undefined;
  @State private fitDesktop: boolean = false;
  @StorageProp('keyboardCutoutInsetPx') private keyboardCutoutInsetPx: number = 0;
  private profile?: DiagnosticProfile;

  private diagnostic(): LanDiagnostic {
    return new LanDiagnostic(this.getUIContext().getHostContext() as common.UIAbilityContext);
  }

  private setProfile(profile: DiagnosticProfile): void {
    this.profile = profile;
    this.hasProfile = true;
    this.host = profile.host;
    this.port = profile.port.toString();
    this.status = '已导入诊断配置';
  }

  private toggleConnection(): void {
    this.showingConnection = !this.showingConnection;
    if (!this.showingConnection || this.checking) { return; }
    try {
      const profile = this.diagnostic().loadSavedProfile();
      if (profile && (!this.profile || profile.pin !== this.profile.pin)) {
        this.setProfile(profile);
      } else if (!profile) {
        this.status = '请先导入诊断配置，再连接 Mac';
      }
    } catch (error) {
      this.profile = undefined;
      this.hasProfile = false;
      this.status = (error as BusinessError).message === 'profile-expired' ?
        '诊断配置已过期，请导入新配置' : '无法读取诊断配置，请重新导入';
    }
  }

  private async importProfile(): Promise<void> {
    this.checking = true;
    try {
      const profile = await this.diagnostic().selectProfile();
      if (profile) {
        this.setProfile(profile);
      }
    } catch {
      this.status = '无法读取诊断配置';
    } finally {
      this.checking = false;
    }
  }

  private async checkConnection(): Promise<void> {
    const profile = this.profile;
    if (!profile || this.checking) { return; }
    this.checking = true;
    this.status = '正在验证连接…';
    try {
      const duration = await this.diagnostic().check({ host: this.host.trim(), port: Number(this.port) }, profile);
      this.status = `加密诊断通过 · ${duration} ms`;
    } catch (error) {
      this.status = diagnosticFailure(error as BusinessError);
    } finally {
      this.checking = false;
    }
  }

  private async startPreview(): Promise<void> {
    const profile = this.profile;
    if (!profile || this.checking) { return; }
    this.checking = true;
    this.previewing = true;
    this.showingConnection = false;
    this.status = '正在获取桌面画面…';
    try {
      await this.diagnostic().preview({ host: this.host.trim(), port: Number(this.port) }, profile,
        () => this.previewing, (frame) => { this.desktopFrame = frame; });
    } catch (error) {
      if (this.previewing) {
        const failure = error as BusinessError;
        this.status = failure.message === 'preview-unavailable' ? 'Mac 尚未提供画面，请检查录屏权限' :
          diagnosticFailure(failure);
      }
    } finally {
      this.previewing = false;
      this.checking = false;
      this.desktopFrame = undefined;
    }
  }

  private stopPreview(): void {
    this.previewing = false;
    this.desktopFrame = undefined;
    this.status = '已停止预览';
  }

  onPageHide(): void {
    if (this.previewing) { this.stopPreview(); }
  }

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

  private inputBottomInset(): number {
    if (this.inputLayout !== InputLayout.Keyboard) { return 16; }
    const ui = this.getUIContext();
    // Preserve room for the Pura X Max corner camera even when a cutout is not reported.
    return Math.max(ui.px2vp(this.keyboardCutoutInsetPx), 28) + ui.px2vp(12);
  }

  @Builder
  layoutOption(label: string, layout: InputLayout, glyph: InputGlyphKind) {
    Button({ type: ButtonType.Normal }) {
      InputGlyph({ kind: glyph })
    }.width(42).height(32).padding(0).borderRadius(7)
      .backgroundColor(this.inputLayout === layout ? '#6F5199' : '#28353D')
      .accessibilityText(label)
      .onClick(() => this.selectLayout(layout))
  }

  build() {
    Column() {
      Stack() {
        if (this.showingConnection) {
          Column({ space: 8 }) {
            Text('局域网诊断').fontSize(18).fontColor(Color.White)
            Row({ space: 6 }) {
              TextInput({ placeholder: 'Mac IP 或域名', text: this.host })
                .layoutWeight(1).onChange((value) => this.host = value)
              TextInput({ placeholder: '端口', text: this.port })
                .width(76).type(InputType.Number).onChange((value) => this.port = value)
            }.width('100%')
            Row({ space: 6 }) {
              Button('导入配置').enabled(!this.checking).onClick(() => this.importProfile())
              Button('测试连接').enabled(this.hasProfile && !this.checking).onClick(() => this.checkConnection())
              Button('显示桌面').enabled(this.hasProfile && !this.checking).onClick(() => this.startPreview())
            }
            Text(this.status).fontSize(12).fontColor('#AAB2C0')
          }.width('90%').constraintSize({ maxWidth: 360 }).padding(12).borderRadius(12).backgroundColor('#181B21')
        } else if (this.desktopFrame) {
          Image(this.desktopFrame).width('100%').height('100%')
            .objectFit(this.fitDesktop ? ImageFit.Contain : ImageFit.Cover)
        } else {
          Text(this.status).fontSize(14).fontColor('#AAB2C0')
        }
      }.layoutWeight(1).width('100%').backgroundColor('#090B0E').clip(true)
      Column({ space: 6 }) {
        Row({ space: 6 }) {
          if (this.choosingLayout) {
            this.layoutOption('键盘和触控板', InputLayout.Combined, InputGlyphKind.Combined)
            this.layoutOption('仅键盘', InputLayout.Keyboard, InputGlyphKind.Keyboard)
            this.layoutOption('仅触控板', InputLayout.Trackpad, InputGlyphKind.Trackpad)
          } else {
            Button({ type: ButtonType.Normal }) {
              InputGlyph({ kind: InputGlyphKind.Layout })
            }.width(45).height(32).padding(0).borderRadius(7).backgroundColor('#6F5199')
              .accessibilityText('当前布局：' + this.layoutTitle() + '，点击切换')
              .onClick(() => this.cycleLayout())
          }
          Blank()
          if (this.choosingLayout && this.previewing) {
            Button({ type: ButtonType.Normal }) {
              InputGlyph({ kind: InputGlyphKind.Fit })
            }.width(38).height(32).padding(0).borderRadius(7)
              .backgroundColor(this.fitDesktop ? '#6F5199' : '#28353D')
              .accessibilityText(this.fitDesktop ? '铺满上屏' : '显示完整桌面')
              .onClick(() => {
                this.fitDesktop = !this.fitDesktop;
                this.choosingLayout = false;
              })
          }
          Button({ type: ButtonType.Normal }) {
            InputGlyph({ kind: this.choosingLayout ? InputGlyphKind.Close : InputGlyphKind.More })
          }.width(38).height(32).padding(0).borderRadius(7).backgroundColor('#28353D')
            .accessibilityText(this.choosingLayout ? '关闭布局选择' : '选择布局')
            .onClick(() => this.choosingLayout = !this.choosingLayout)
          if (!this.choosingLayout) {
            Button({ type: ButtonType.Normal }) {
              InputGlyph({ kind: this.previewing ? InputGlyphKind.Stop :
                (this.showingConnection ? InputGlyphKind.Close : InputGlyphKind.Connection) })
            }.width(38).height(32).padding(0).borderRadius(7).backgroundColor('#28353D')
              .accessibilityText(this.previewing ? '停止预览' : (this.showingConnection ? '关闭连接面板' : '连接 Mac'))
              .onClick(() => this.previewing ? this.stopPreview() : this.toggleConnection())
          }
        }.width('100%').height(36)
        if (this.inputLayout !== InputLayout.Trackpad) {
          VirtualKeyboard({ onKey: (_key, _modifiers) => {} })
            .layoutWeight(this.inputLayout === InputLayout.Combined ? 2 : 1)
        }
        if (this.inputLayout !== InputLayout.Keyboard) {
          Trackpad({
            compact: this.inputLayout === InputLayout.Combined,
            onMove: (_dx, _dy) => {},
            onTap: (_button) => {}
          })
        }
      }.layoutWeight(1).width('100%')
        .padding({ top: 6, left: 6, right: 6, bottom: this.inputBottomInset() })
        .backgroundColor('#181B21')
    }.width('100%').height('100%')
  }
}
