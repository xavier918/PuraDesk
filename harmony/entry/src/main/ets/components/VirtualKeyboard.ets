@Component
export struct VirtualKeyboard {
  onKey: (key: string, modifiers: string) => void = () => {};
  @State private modifiers: string = '';

  build() {
    Column({ space: 3 }) {
      ForEach([
        ['Esc','F1','F2','F3','F4','F5','F6','F7','F8','F9','F10','F11','F12'],
        ['`','1','2','3','4','5','6','7','8','9','0','-','=','⌫'],
        ['Tab','Q','W','E','R','T','Y','U','I','O','P','[',']','\\'],
        ['Caps','A','S','D','F','G','H','J','K','L',';', "'",'Enter'],
        ['⇧','Z','X','C','V','B','N','M',',','.','/','⇧'],
        ['fn','⌃','⌥','⌘','Space','⌘','⌥','←','↑','↓','→']
      ], (row: string[]) => {
        Row({ space: 2 }) {
          ForEach(row, (key: string) => {
            Button(key).fontSize(10).height('100%').padding(0).borderRadius(5)
              .backgroundColor('#303742').layoutWeight(key === 'Space' ? 5 : 1)
              .onClick(() => this.onKey(key, this.modifiers))
          }, (_key: string, index: number) => index.toString())
        }.width('100%').layoutWeight(1)
      })
    }.width('100%')
  }
}

