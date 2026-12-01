export interface FoldLayout {
  isHalfFolded: boolean;
  foldAngle?: number;
  creaseY?: number;
  source: 'platform' | 'fallback';
}

/** DEVICE_VERIFY: Pura X Max posture and crease APIs must be confirmed on hardware. */
export class FoldPostureProvider {
  private current: FoldLayout = { isHalfFolded: false, source: 'fallback' };
  get layout(): FoldLayout { return this.current; }

  updateFromWindow(width: number, height: number): FoldLayout {
    this.current = { isHalfFolded: false, creaseY: height / 2, source: 'fallback' };
    return this.current;
  }
}

