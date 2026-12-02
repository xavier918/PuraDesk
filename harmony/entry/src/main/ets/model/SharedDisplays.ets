export interface SharedDisplay {
  id: number;
  name: string;
  width: number;
  height: number;
  builtIn: boolean;
  primary: boolean;
}

export interface SharedDisplays {
  displays: SharedDisplay[];
  selected: number;
  adaptive?: boolean;
  control?: boolean;
}

export interface DisplaySelection {
  requested: () => number;
  update: (catalog: SharedDisplays) => void;
  waiting: (reason: string) => void;
}
