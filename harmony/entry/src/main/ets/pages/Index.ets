import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { image } from '@kit.ImageKit';
import { ApplicationShortcutHelp } from '../components/ApplicationShortcutHelp';
import { ApplicationShortcutStrip } from '../components/ApplicationShortcutStrip';
import { DisplayContour } from '../components/DisplayContour';
import { InputGlyph, InputGlyphKind } from '../components/InputGlyph';
import { ApplicationShortcuts, ShortcutHint, shortcutsFor } from '../model/ApplicationShortcuts';
import { SharedDisplay, SharedDisplays } from '../model/SharedDisplays';
import { Trackpad } from '../components/Trackpad';
import { VirtualKeyboard } from '../components/VirtualKeyboard';
import { DiagnosticProfile, diagnosticFailure, LanDiagnostic } from '../services/LanDiagnostic';
import { DesktopPosture, FoldPostureProvider } from '../services/FoldPostureProvider';
import { RemoteInputEvent, RemoteInputQueue } from '../services/RemoteInput';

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
  private retiredFrames: image.PixelMap[] = [];
  @State private applicationShortcuts?: ApplicationShortcuts = undefined;
  @State private showingShortcutHelp: boolean = false;
  @State private highlightedShortcutKeys: string = '';
  @State private fullscreenDesktop: boolean = false;
  @State private viewportWidth: number = 0;
  @State private viewportHeight: number = 0;
  @State private frameWidth: number = 0;
  @State private frameHeight: number = 0;
  @State private sourceMode: string = '';
  @State private adjustingDisplay: boolean = false;
  @State private raisedDisplay: boolean = false;
  private transitionStarted: number = 0;
  private transitionTimer: number = -1;
  @State private showDisplayInfo: boolean = false;
  @State private sharedDisplays: SharedDisplay[] = [];
  @State private managedMirror: boolean = false;
  @State private selectedDisplay: number = 0;
  @State private showingDisplays: boolean = false;
  @State private controlGranted: boolean = false;
  @State private controlNotice: string = '';
  private noticeTimer: number = -1;
  private input: RemoteInputQueue = new RemoteInputQueue();
  private requestedDisplay: number = 0;
  private foregroundApplicationId: string = '';
  private posture: DesktopPosture = DesktopPosture.Unknown;
  private stopWatchingPosture?: () => void;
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
      if (profile && (!this.profile || (profile.pin !== this.profile.pin || profile.cert !== this.profile.cert))) {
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
    this.fullscreenDesktop = this.posture === DesktopPosture.Flat;
    this.status = '正在获取桌面画面…';
    try {
      await this.diagnostic().preview({ host: this.host.trim(), port: Number(this.port) }, profile,
        () => this.previewing, () => ({ width: this.viewportWidth, height: this.viewportHeight }),
        (pending) => { if (pending) { this.beginDisplayTransition(); } else { this.finishDisplayTransition(); } }, (frame, sourceMode) => {
          this.presentFrame(frame);
          this.sourceMode = sourceMode;
          if (this.showDisplayInfo) {
            const size = frame.getImageInfoSync().size;
            this.frameWidth = size.width;
            this.frameHeight = size.height;
          }
        }, (applicationId) => this.updateApplicationShortcuts(applicationId), {
          requested: () => this.requestedDisplay,
          update: (catalog: SharedDisplays) => {
            this.managedMirror = true;
            this.sharedDisplays = catalog.displays;
            this.selectedDisplay = catalog.selected;
            this.controlGranted = catalog.control === true;
            if (this.requestedDisplay > 0 && !catalog.displays.some((display) => display.id === this.requestedDisplay)) {
              this.requestedDisplay = 0;
            }
          },
          waiting: (reason: string) => {
            this.status = reason;
            if (reason === 'Mac 暂未共享屏幕') {
              this.clearFrame();
              this.cancelDisplayTransition();
            }
          }
        }, this.input, (status) => {
          if (status === 412) { this.showControlNotice('请在 Mac 上授予 PuraDesk 辅助功能权限'); }
          else if (status === 422) { this.showControlNotice('请先点击所选屏幕中的目标窗口'); }
          else if (status === 403) { this.showControlNotice('请在 Mac 上为此设备开启允许控制'); }
        });
    } catch (error) {
      if (this.previewing) {
        const failure = error as BusinessError;
        if (failure.message === 'display-resize-failed') {
          this.status = 'Mac 无法调整副屏，请检查显示提供器';
        } else if (failure.message === 'sharing-revoked') {
          this.status = 'Mac 已撤销此设备的共享权限';
        } else {
          this.status = failure.message === 'preview-unavailable' ? 'Mac 尚未提供画面，请检查录屏权限' :
            diagnosticFailure(failure);
        }
      }
    } finally {
      this.previewing = false;
      this.checking = false;
      this.clearFrame();
      this.updateApplicationShortcuts('');
      this.fullscreenDesktop = false;
      this.showDisplayInfo = false;
      this.cancelDisplayTransition();
      this.sourceMode = '';
      this.managedMirror = false;
      this.sharedDisplays = [];
      this.selectedDisplay = 0;
      this.requestedDisplay = 0;
      this.showingDisplays = false;
      this.controlGranted = false;
      this.controlNotice = '';
      if (this.noticeTimer !== -1) { clearTimeout(this.noticeTimer); this.noticeTimer = -1; }
    }
  }

  private presentFrame(frame: image.PixelMap): void {
    const previous = this.desktopFrame;
    this.desktopFrame = frame;
    if (previous) { this.retiredFrames.push(previous); }
    if (this.retiredFrames.length > 3) { this.retiredFrames.shift()?.release().catch(() => {}); }
  }

  private clearFrame(): void {
    if (this.desktopFrame) { this.retiredFrames.push(this.desktopFrame); }
    this.desktopFrame = undefined;
    const pending = this.retiredFrames;
    this.retiredFrames = [];
    if (pending.length > 0) {
      setTimeout(() => {
        pending.forEach((frame: image.PixelMap) => { frame.release().catch(() => {}); });
      }, 180);
    }
  }

  private stopPreview(): void {
    this.input.disconnect();
    this.previewing = false;
    this.clearFrame();
    this.updateApplicationShortcuts('');
    this.cancelDisplayTransition();
    this.status = '已停止预览';
  }

  onPageHide(): void {
    if (this.previewing) { this.stopPreview(); }
  }

  onBackPress(): boolean {
    if (!this.showingShortcutHelp) { return false; }
    this.showingShortcutHelp = false;
    return true;
  }

  aboutToAppear(): void {
    this.stopWatchingPosture = new FoldPostureProvider().watch((posture) => {
      if (this.posture === posture) { return; }
      this.posture = posture;
      if (this.previewing && posture !== DesktopPosture.Unknown) {
        this.beginDisplayTransition();
        this.fullscreenDesktop = posture === DesktopPosture.Flat;
      }
    });
  }

  aboutToDisappear(): void {
    this.stopWatchingPosture?.();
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
    this.input.discardPending();
    this.inputLayout = layout;
    this.choosingLayout = false;
  }

  private inputBottomInset(): number {
    if (this.inputLayout !== InputLayout.Keyboard) { return 16; }
    const ui = this.getUIContext();
    // Preserve room for the Pura X Max corner camera even when a cutout is not reported.
    return Math.max(ui.px2vp(this.keyboardCutoutInsetPx), 28) + ui.px2vp(12);
  }

  private updateApplicationShortcuts(applicationId: string): void {
    if (applicationId === this.foregroundApplicationId) { return; }
    this.showingShortcutHelp = false;
    this.foregroundApplicationId = applicationId;
    this.applicationShortcuts = shortcutsFor(applicationId);
  }

  private openShortcutHelp(applicationId: string, keys: string = ''): void {
    if (!this.applicationShortcuts || applicationId !== this.applicationShortcuts.applicationId) { return; }
    this.input.discardPending();
    this.choosingLayout = false;
    this.showingDisplays = false;
    this.highlightedShortcutKeys = keys;
    this.showingShortcutHelp = true;
  }

  private sendShortcut(applicationId: string, hint: ShortcutHint): void {
    if (applicationId !== this.foregroundApplicationId) { return; }
    this.sendInput({ kind: 'key', code: hint.code, modifiers: hint.modifiers, application: applicationId });
  }

  @Builder
  activeShortcutBar() {
    Row() {
      if (this.applicationShortcuts && !this.showingDisplays) {
        if (this.choosingLayout) {
          Button('快捷键说明').fontSize(11).height(32).padding({ left: 6, right: 6 })
            .backgroundColor('#353535')
            .onClick(() => this.openShortcutHelp(this.foregroundApplicationId))
        } else {
          ForEach([this.applicationShortcuts], (application: ApplicationShortcuts) => {
            ApplicationShortcutStrip({ application, canSend: this.controlGranted && !this.adjustingDisplay,
              onShortcut: (applicationId, hint) => this.sendShortcut(applicationId, hint),
              onHelp: (applicationId, keys) => this.openShortcutHelp(applicationId, keys) })
          }, (application: ApplicationShortcuts) => application.applicationId)
        }
      }
    }.layoutWeight(1).height(36)
  }

  @Builder
  displayInfo() {
    Column({ space: 3 }) {
      Text('显示区域 ' + this.viewportWidth + ' × ' + this.viewportHeight + ' px')
        .fontSize(12).fontColor('#F1EDF9')
      if (this.frameWidth > 0) {
        Text('传输画面 ' + this.frameWidth + ' × ' + this.frameHeight + ' px')
          .fontSize(12).fontColor('#F1EDF9')
      }
      if (this.sourceMode) {
        Text((this.managedMirror ? 'Mac 源屏幕 ' : 'Mac 副屏 ') + this.sourceMode.replace('x', ' × '))
          .fontSize(12).fontColor('#D8CBF2')
      }
    }.padding(8).borderRadius(7).backgroundColor('#E8242B32')
  }

  private beginDisplayTransition(): void {
    this.input.discardPending();
    if (!this.previewing || !this.desktopFrame) { return; }
    if (this.transitionTimer !== -1) { clearTimeout(this.transitionTimer); this.transitionTimer = -1; }
    if (this.adjustingDisplay) { return; }
    this.transitionStarted = Date.now();
    this.adjustingDisplay = true;
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.raisedDisplay = true;
    });
  }

  private finishDisplayTransition(): void {
    if (!this.adjustingDisplay || this.transitionTimer !== -1) { return; }
    this.transitionTimer = setTimeout(() => {
      this.transitionTimer = -1;
      this.getUIContext().animateTo({ duration: 270, curve: Curve.EaseInOut }, () => {
        this.adjustingDisplay = false;
        this.raisedDisplay = false;
      });
    }, Math.max(0, 950 - (Date.now() - this.transitionStarted)));
  }

  private cancelDisplayTransition(): void {
    if (this.transitionTimer !== -1) { clearTimeout(this.transitionTimer); }
    this.transitionTimer = -1;
    this.adjustingDisplay = false;
    this.raisedDisplay = false;
  }

  private showControlNotice(message: string): void {
    if (!this.previewing) { return; }
    this.controlNotice = message;
    if (this.noticeTimer !== -1) { clearTimeout(this.noticeTimer); }
    this.noticeTimer = setTimeout(() => { this.controlNotice = ''; this.noticeTimer = -1; }, 2400);
  }

  private sendInput(event: RemoteInputEvent): void {
    if (!this.desktopFrame || this.adjustingDisplay || !this.previewing || this.showingShortcutHelp) { return; }
    if (!this.controlGranted) {
      if (event.kind === 'click' || event.kind === 'key') { this.showControlNotice('请在 Mac 上为此设备开启允许控制'); }
      return;
    }
    this.input.offer(event);
  }

  @Builder
  desktopSurface() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.desktopFrame) {
        if (this.adjustingDisplay || this.raisedDisplay) {
          Image(this.desktopFrame).width('100%').height('100%').objectFit(ImageFit.Cover)
            .blur(36).scale({ x: 1.12, y: 1.12 }).opacity(this.raisedDisplay ? 0.33 : 0)
        }
        Stack() {
          Stack() {
            Image(this.desktopFrame).width('100%').height('100%').objectFit(ImageFit.Contain)
          }.width('100%').height('100%').backgroundColor('#090D13')
            .borderRadius(this.raisedDisplay ? 18 : 0).clip(true)
            .shadow({ radius: this.raisedDisplay ? 22 : 0, color: '#AA000000', offsetY: 8 })
        }.width('100%').height('100%').padding(this.raisedDisplay ? 17 : 0)
        if (this.adjustingDisplay) {
          DisplayContour()
          Column({ space: 4 }) {
            if (this.sourceMode) {
              Text(this.sourceMode.replace('x', ' × ')).fontSize(21).fontWeight(FontWeight.Medium)
                .fontColor('#EAF9F5')
            }
            Text('正在匹配显示区域').fontSize(12).fontColor('#C9DAD9')
          }.padding({ left: 14, right: 14, top: 8, bottom: 8 }).borderRadius(12).backgroundColor('#CE172329')
        }
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  @Builder
  displayButton() {
    Button({ type: ButtonType.Normal }) {
      InputGlyph({ kind: this.fullscreenDesktop ? InputGlyphKind.Combined : InputGlyphKind.Fullscreen })
    }.width(38).height(32).padding(0).borderRadius(7).backgroundColor('#E828353D')
      .accessibilityText(this.fullscreenDesktop ? '恢复折叠布局' : '整屏桌面')
      .onClick(() => {
        this.beginDisplayTransition();
        this.fullscreenDesktop = !this.fullscreenDesktop;
      })
  }

  @Builder
  screenPickerButton() {
    Button('屏幕').fontSize(12).height(32).backgroundColor('#E828353D')
      .accessibilityText('选择共享屏幕')
      .onClick(() => { this.showingShortcutHelp = false; this.showingDisplays = !this.showingDisplays; })
  }

  @Builder
  screenPicker() {
    Column({ space: 6 }) {
      Row() {
        Text('Mac 共享屏幕').fontSize(16).fontColor(Color.White)
        Blank()
        Button('关闭').fontSize(12).height(30).backgroundColor('#28353D')
          .onClick(() => { this.showingDisplays = false; })
      }.width('100%')
      if (this.sharedDisplays.length === 0) {
        Text('请在 Mac 上选择允许共享的屏幕').fontSize(12).fontColor('#AAB2C0')
      }
      ForEach(this.sharedDisplays, (display: SharedDisplay) => {
        Button({ type: ButtonType.Normal }) {
          Row() {
            Text(display.name).fontSize(13).fontColor(Color.White).maxLines(1).layoutWeight(1)
            Text(display.width + ' × ' + display.height).fontSize(11).fontColor('#E5EDF2')
          }.width('100%').padding({ left: 8, right: 8 })
        }.height(36).width('100%').borderRadius(7)
          .backgroundColor(display.id === this.selectedDisplay ? '#6F5199' : '#28353D')
          .onClick(() => {
            if (display.id !== this.selectedDisplay) {
              this.updateApplicationShortcuts('');
              this.requestedDisplay = display.id;
              this.status = '正在切换屏幕…';
              this.beginDisplayTransition();
            }
            this.showingDisplays = false;
          })
      }, (display: SharedDisplay) => display.id.toString())
    }.width('85%').constraintSize({ maxWidth: 360 }).padding(12).borderRadius(10).backgroundColor('#FA242B32')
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
      Stack({ alignContent: Alignment.Center }) {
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
          this.desktopSurface()
          if (!this.fullscreenDesktop && this.showDisplayInfo) {
            Column() {
              this.displayInfo()
              Blank()
            }.width('100%').height('100%').padding(8).hitTestBehavior(HitTestMode.None)
          }
        } else {
          Text(this.status).fontSize(14).fontColor('#AAB2C0')
        }
        if (this.fullscreenDesktop && this.previewing) {
          Column() {
            Blank()
            Row({ space: 6 }) {
              if (this.showDisplayInfo && this.desktopFrame) { this.displayInfo() }
              this.activeShortcutBar()
              if (this.managedMirror) { this.screenPickerButton() }
              this.displayButton()
            }.width('100%')
          }.width('100%').height('100%').padding({ left: 12, right: 12, bottom: 28 })
            .hitTestBehavior(HitTestMode.Transparent)
        }
        if (this.showingDisplays) { this.screenPicker() }
        if (this.showingShortcutHelp && this.applicationShortcuts) {
          Stack({ alignContent: Alignment.Center }) {
            Row().width('100%').height('100%').backgroundColor('#99000000')
              .onClick(() => { this.showingShortcutHelp = false; })
            ApplicationShortcutHelp({ application: this.applicationShortcuts, highlightedKeys: this.highlightedShortcutKeys,
              onClose: () => { this.showingShortcutHelp = false; } })
          }.width('100%').height('100%')
        }
        if (this.controlNotice) {
          Column() {
            Text(this.controlNotice).fontSize(12).fontColor('#EDF8F6')
              .padding(8).borderRadius(8).backgroundColor('#E8242B32')
            Blank()
          }.width('100%').height('100%').padding(10).hitTestBehavior(HitTestMode.None)
        }
      }.layoutWeight(1).width('100%').backgroundColor('#090B0E').clip(true)
        .onAreaChange((_previous, current) => {
          const ui = this.getUIContext();
          const width = Math.round(ui.vp2px(Number(current.width)));
          const height = Math.round(ui.vp2px(Number(current.height)));
          if (width === this.viewportWidth && height === this.viewportHeight) { return; }
          this.viewportWidth = width;
          this.viewportHeight = height;
          this.beginDisplayTransition();
        })
      if (!this.fullscreenDesktop) {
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
          this.activeShortcutBar()
          if (this.previewing) {
            if (this.managedMirror) { this.screenPickerButton() }
            this.displayButton()
            Button('尺寸').fontSize(12).height(32).backgroundColor('#353535')
              .onClick(() => this.showDisplayInfo = !this.showDisplayInfo)
          }
          Button({ type: ButtonType.Normal }) {
            InputGlyph({ kind: this.choosingLayout ? InputGlyphKind.Close : InputGlyphKind.More })
          }.width(38).height(32).padding(0).borderRadius(7).backgroundColor('#353535')
            .accessibilityText(this.choosingLayout ? '关闭布局选择' : '选择布局')
            .onClick(() => this.choosingLayout = !this.choosingLayout)
          if (!this.choosingLayout) {
            Button({ type: ButtonType.Normal }) {
              InputGlyph({ kind: this.previewing ? InputGlyphKind.Stop :
                (this.showingConnection ? InputGlyphKind.Close : InputGlyphKind.Connection) })
            }.width(38).height(32).padding(0).borderRadius(7).backgroundColor('#353535')
              .accessibilityText(this.previewing ? '停止预览' : (this.showingConnection ? '关闭连接面板' : '连接 Mac'))
              .onClick(() => this.previewing ? this.stopPreview() : this.toggleConnection())
          }
        }.width('100%').height(36)
        if (this.inputLayout !== InputLayout.Trackpad) {
          VirtualKeyboard({ onKey: (code, modifiers) => this.sendInput({ kind: 'key', code, modifiers }) })
            .layoutWeight(this.inputLayout === InputLayout.Combined ? 19 : 1)
        }
        if (this.inputLayout !== InputLayout.Keyboard) {
          Trackpad({
            compact: this.inputLayout === InputLayout.Combined,
            onMove: (dx, dy) => this.sendInput({ kind: 'move', x: dx * 1.7, y: dy * 1.7 }),
            onScroll: (dx, dy) => this.sendInput({ kind: 'scroll', x: dx * 2, y: dy * 2 }),
            onTap: (button, count) => this.sendInput({ kind: 'click', button, count })
          })
        }
      }.layoutWeight(1).width('100%')
        .padding({ top: 6, left: 6, right: 6, bottom: this.inputBottomInset() })
        .linearGradient({ angle: 155, colors: [['#454544', 0], ['#343433', 0.47], ['#292929', 1]] })
        .backgroundImage($r('app.media.keyboard_grain'), ImageRepeat.XY)
      }
    }.width('100%').height('100%')
  }
}
