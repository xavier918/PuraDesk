@Component
export struct VirtualKeyboard {
  onKey: (key: string, modifiers: string) => void = () => {};
  @State private modifiers: string = '';

  build() {
    Column({ space: 6 }) {
      ForEach([
        ['Esc','1','2','3','4','5','6','7','8','9','0','⌫'],
        ['Tab','Q','W','E','R','T','Y','U','I','O','P'],
        ['Caps','A','S','D','F','G','H','J','K','L','Enter'],
        ['⇧','Z','X','C','V','B','N','M','⇧'],
        ['fn','⌃','⌥','⌘','Space','⌘','⌥','←','↑','↓','→']
      ], (row: string[]) => {
        Row({ space: 4 }) {
          ForEach(row, (key: string) => {
            Button(key).fontSize(13).height(36).layoutWeight(key === 'Space' ? 5 : 1)
              .onClick(() => this.onKey(key, this.modifiers))
          })
        }.width('100%')
      })
    }.width('100%').padding(8)
  }
}

