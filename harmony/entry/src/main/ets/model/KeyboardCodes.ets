export function keyCode(label: string): string {
  if (/^[A-Z]$/.test(label)) { return 'Key' + label; }
  if (/^[0-9]$/.test(label)) { return 'Digit' + label; }
  switch (label) {
    case 'Esc': return 'Escape';
    case '⌫': return 'Backspace';
    case '←': return 'ArrowLeft';
    case '→': return 'ArrowRight';
    case '↑': return 'ArrowUp';
    case '↓': return 'ArrowDown';
    case '\x60': return 'Backquote';
    case '-': return 'Minus';
    case '=': return 'Equal';
    case '[': return 'BracketLeft';
    case ']': return 'BracketRight';
    case '\\': return 'Backslash';
    case ';': return 'Semicolon';
    case "'": return 'Quote';
    case ',': return 'Comma';
    case '.': return 'Period';
    case '/': return 'Slash';
    default: return label;
  }
}

export function modifierBits(modifiers: string): number {
  let bits = 0;
  if (modifiers.includes('⇧')) { bits |= 1; }
  if (modifiers.includes('⌃')) { bits |= 2; }
  if (modifiers.includes('⌥')) { bits |= 4; }
  if (modifiers.includes('⌘')) { bits |= 8; }
  if (modifiers.includes('fn')) { bits |= 16; }
  return bits;
}
