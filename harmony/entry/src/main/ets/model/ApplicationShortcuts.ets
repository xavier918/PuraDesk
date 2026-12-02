export interface ShortcutHint {
  caption: string;
  keys: string;
}

export interface ApplicationShortcuts {
  name: string;
  hints: ShortcutHint[];
}

export function shortcutsFor(applicationId: string): ApplicationShortcuts | undefined {
  switch (applicationId) {
    case 'com.apple.Terminal':
      return { name: '终端', hints: [
        { caption: '新建标签页', keys: '⌘T' },
        { caption: '清除回滚记录', keys: '⌘K' },
        { caption: '中断当前命令', keys: '⌃C' }
      ] };
    case 'com.apple.finder':
      return { name: '访达', hints: [
        { caption: '新建窗口', keys: '⌘N' },
        { caption: '新建文件夹', keys: '⇧⌘N' },
        { caption: '前往文件夹', keys: '⇧⌘G' }
      ] };
    default:
      return undefined;
  }
}
