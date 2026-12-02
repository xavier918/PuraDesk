export interface ShortcutHint {
  caption: string;
  keys: string;
  code: string;
  modifiers: number;
}

export interface ApplicationShortcuts {
  applicationId: string;
  name: string;
  hints: ShortcutHint[];
}

export function shortcutsFor(applicationId: string): ApplicationShortcuts | undefined {
  switch (applicationId) {
    case 'com.apple.Terminal':
      return { applicationId, name: '终端', hints: [
        { caption: '新建标签页', keys: '⌘T', code: 'KeyT', modifiers: 8 },
        { caption: '清除回滚记录', keys: '⌘K', code: 'KeyK', modifiers: 8 },
        { caption: '中断当前命令', keys: '⌃C', code: 'KeyC', modifiers: 2 }
      ] };
    case 'com.apple.finder':
      return { applicationId, name: '访达', hints: [
        { caption: '新建窗口', keys: '⌘N', code: 'KeyN', modifiers: 8 },
        { caption: '新建文件夹', keys: '⇧⌘N', code: 'KeyN', modifiers: 9 },
        { caption: '前往文件夹', keys: '⇧⌘G', code: 'KeyG', modifiers: 9 }
      ] };
    default:
      return undefined;
  }
}
