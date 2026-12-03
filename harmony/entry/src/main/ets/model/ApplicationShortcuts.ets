export enum ShortcutIcon {
  NewWindow, NewFolder, GoToFolder, NewTab, ClearScrollback, Interrupt,
  Search, OpenFile, Save, CommandPalette, SplitColumns, SplitRows, MaximizePane,
  Terminal, Settings, Reload, ReopenTab, NewDocument, Link, Build, Run, Trim, RotateLeft, Home
}

export interface ShortcutHint {
  caption: string;
  keys: string;
  code: string;
  modifiers: number;
  icon?: ShortcutIcon;
  shortLabel?: string;
}

export interface ApplicationShortcuts {
  applicationId: string;
  name: string;
  hints: ShortcutHint[];
}

const COMMAND = 8;
const SHIFT_COMMAND = 9;
const OPTION_COMMAND = 12;

function shortcut(caption: string, keys: string, code: string, modifiers: number,
  icon?: ShortcutIcon, shortLabel?: string): ShortcutHint {
  return { caption, keys, code, modifiers, icon, shortLabel };
}

const NEW_TAB = shortcut('新建标签页', '⌘T', 'KeyT', COMMAND, ShortcutIcon.NewTab);
const FIND = shortcut('查找', '⌘F', 'KeyF', COMMAND, ShortcutIcon.Search);
const SAVE = shortcut('保存', '⌘S', 'KeyS', COMMAND, ShortcutIcon.Save);
const OPEN_FILE = shortcut('打开文件', '⌘O', 'KeyO', COMMAND, ShortcutIcon.OpenFile);
const SETTINGS = shortcut('设置', '⌘,', 'Comma', COMMAND, ShortcutIcon.Settings);
const COMMENT = shortcut('切换行注释', '⌘/', 'Slash', COMMAND, undefined, '注释');

export function shortcutsFor(applicationId: string): ApplicationShortcuts | undefined {
  switch (applicationId) {
    case 'com.apple.Terminal':
      return { applicationId, name: '终端', hints: [
        NEW_TAB, shortcut('清除回滚记录', '⌘K', 'KeyK', COMMAND, ShortcutIcon.ClearScrollback),
        shortcut('中断当前命令', '⌃C', 'KeyC', 2, ShortcutIcon.Interrupt)
      ] };
    case 'com.apple.finder':
      return { applicationId, name: '访达', hints: [
        shortcut('新建窗口', '⌘N', 'KeyN', COMMAND, ShortcutIcon.NewWindow),
        shortcut('新建文件夹', '⇧⌘N', 'KeyN', SHIFT_COMMAND, ShortcutIcon.NewFolder),
        shortcut('前往文件夹', '⇧⌘G', 'KeyG', SHIFT_COMMAND, ShortcutIcon.GoToFolder)
      ] };
    case 'com.googlecode.iterm2':
      return { applicationId, name: 'iTerm2', hints: [
        NEW_TAB, shortcut('左右分屏', '⌘D', 'KeyD', COMMAND, ShortcutIcon.SplitColumns),
        shortcut('上下分屏', '⇧⌘D', 'KeyD', SHIFT_COMMAND, ShortcutIcon.SplitRows), FIND,
        shortcut('最大化或还原窗格', '⇧⌘↵', 'Enter', SHIFT_COMMAND, ShortcutIcon.MaximizePane),
        shortcut('中断当前命令', '⌃C', 'KeyC', 2, ShortcutIcon.Interrupt),
        shortcut('撤销关闭会话', '⇧⌘T', 'KeyT', SHIFT_COMMAND, ShortcutIcon.ReopenTab),
        SETTINGS
      ] };
    case 'com.electron.dockerdesktop':
      return { applicationId, name: 'Docker Desktop', hints: [
        shortcut('全局搜索', '⌘K', 'KeyK', COMMAND, ShortcutIcon.Search), SETTINGS
      ] };
    case 'com.termius-dmg.mac':
      return { applicationId, name: 'Termius', hints: [
        NEW_TAB, shortcut('打开本地终端', '⌘L', 'KeyL', COMMAND, ShortcutIcon.Terminal),
        shortcut('搜索终端', '⌘F', 'KeyF', COMMAND, ShortcutIcon.Search),
        shortcut('跳转到会话', '⌘J', 'KeyJ', COMMAND, undefined, '跳转'),
        shortcut('打开命令片段', '⇧⌘S', 'KeyS', SHIFT_COMMAND, undefined, '片段'),
        shortcut('切换终端侧栏', '⌘.', 'Period', COMMAND, undefined, '侧栏'),
        shortcut('切换工作区视图', '⇧⌘M', 'KeyM', SHIFT_COMMAND, undefined, '工作区'),
        SETTINGS
      ] };
    case 'com.microsoft.VSCode':
      return { applicationId, name: 'Visual Studio Code', hints: [
        shortcut('命令面板', '⇧⌘P', 'KeyP', SHIFT_COMMAND, ShortcutIcon.CommandPalette),
        shortcut('快速打开文件', '⌘P', 'KeyP', COMMAND, ShortcutIcon.OpenFile),
        shortcut('搜索工作区', '⇧⌘F', 'KeyF', SHIFT_COMMAND, ShortcutIcon.Search),
        shortcut('切换终端', '⌃`', 'Backquote', 2, ShortcutIcon.Terminal),
        shortcut('拆分编辑器', '⌘\\', 'Backslash', COMMAND, ShortcutIcon.SplitColumns),
        SAVE, COMMENT, SETTINGS
      ] };
    case 'com.google.Chrome':
      return { applicationId, name: 'Google Chrome', hints: [
        NEW_TAB, shortcut('重新加载页面', '⌘R', 'KeyR', COMMAND, ShortcutIcon.Reload), FIND,
        shortcut('重新打开关闭的标签页', '⇧⌘T', 'KeyT', SHIFT_COMMAND, ShortcutIcon.ReopenTab),
        shortcut('打开开发者工具', '⌥⌘I', 'KeyI', OPTION_COMMAND, undefined, '开发工具'),
        SETTINGS
      ] };
    case 'com.apple.dt.Xcode':
      return { applicationId, name: 'Xcode', hints: [
        shortcut('构建', '⌘B', 'KeyB', COMMAND, ShortcutIcon.Build),
        shortcut('运行', '⌘R', 'KeyR', COMMAND, ShortcutIcon.Run),
        shortcut('停止', '⌘.', 'Period', COMMAND, ShortcutIcon.Interrupt),
        shortcut('运行测试', '⌘T', 'KeyT', COMMAND, undefined, '测试'),
        shortcut('搜索工作区', '⇧⌘F', 'KeyF', SHIFT_COMMAND, ShortcutIcon.Search)
      ] };
    case 'com.huawei.devecostudio.ds':
      return { applicationId, name: 'DevEco Studio', hints: [
        shortcut('查找文件', '⇧⌘O', 'KeyO', SHIFT_COMMAND, ShortcutIcon.OpenFile),
        shortcut('查找操作', '⇧⌘A', 'KeyA', SHIFT_COMMAND, ShortcutIcon.CommandPalette),
        COMMENT, shortcut('显示代码结构', '⌘7', 'Digit7', COMMAND, undefined, '代码结构'),
        shortcut('查找用法', '⌥F7', 'F7', 4, undefined, '查找引用')
      ] };
    case 'com.apple.iphonesimulator':
      return { applicationId, name: 'Simulator', hints: [
        shortcut('回到主屏幕', '⇧⌘H', 'KeyH', SHIFT_COMMAND, ShortcutIcon.Home)
      ] };
    case 'com.apple.Preview':
      return { applicationId, name: '预览', hints: [
        OPEN_FILE, SAVE, shortcut('向左旋转', '⌘L', 'KeyL', COMMAND, ShortcutIcon.RotateLeft)
      ] };
    case 'com.apple.Notes':
      return { applicationId, name: '备忘录', hints: [
        shortcut('新建备忘录', '⌘N', 'KeyN', COMMAND, ShortcutIcon.NewDocument),
        shortcut('搜索所有备忘录', '⌥⌘F', 'KeyF', OPTION_COMMAND, ShortcutIcon.Search),
        shortcut('插入链接', '⌘K', 'KeyK', COMMAND, ShortcutIcon.Link),
        shortcut('插入表格', '⌥⌘T', 'KeyT', OPTION_COMMAND, undefined, '表格')
      ] };
    case 'com.apple.QuickTimePlayerX':
      return { applicationId, name: 'QuickTime Player', hints: [
        OPEN_FILE, shortcut('修剪片段', '⌘T', 'KeyT', COMMAND, ShortcutIcon.Trim),
        shortcut('拆分片段', '⌘Y', 'KeyY', COMMAND, undefined, '拆分片段')
      ] };
    case 'com.apple.TextEdit':
      return { applicationId, name: '文本编辑', hints: [
        shortcut('新建文档', '⌘N', 'KeyN', COMMAND, ShortcutIcon.NewDocument), OPEN_FILE, SAVE, FIND
      ] };
    case 'com.kingsoft.wpsoffice.mac':
      return { applicationId, name: 'WPS Office', hints: [SAVE, FIND] };
    case 'ynote-desktop':
      return { applicationId, name: '有道云笔记', hints: [SETTINGS] };
    case 'com.tencent.xinWeChat':
      return { applicationId, name: '微信', hints: [SETTINGS] };
    case 'com.tencent.WeWorkMac':
      return { applicationId, name: '企业微信', hints: [
        shortcut('打开全局搜索', '⇧⌘F', 'KeyF', SHIFT_COMMAND, ShortcutIcon.Search), SETTINGS
      ] };
    default:
      return undefined;
  }
}
