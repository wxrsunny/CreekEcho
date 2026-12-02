import { MAP_LINKS } from './MapGeometry';

export const COLS: number = 42;
export const ROWS: number = 24;
export const TILE: number = 20;
export const WIDTH: number = COLS * TILE;
export const HEIGHT: number = ROWS * TILE;

export enum Place {
  Workshop,
  Wheel,
  Pump,
  Lamp,
  Wood,
  Copper,
  Seeds,
  Seedbed,
  Lookout
}

export interface Site {
  id: string;
  name: string;
  kind: Place;
  col: number;
  row: number;
}

export const SITES: Site[] = [
  { id: 'workshop', kind: Place.Workshop, name: '溪边工坊', col: 8, row: 7 },
  { id: 'wheel', kind: Place.Wheel, name: '河边水车', col: 12, row: 5 },
  { id: 'pump', kind: Place.Pump, name: '菜园水泵', col: 20, row: 11 },
  { id: 'lamp', kind: Place.Lamp, name: '矿道路灯', col: 23, row: 6 },
  { id: 'wood-a', kind: Place.Wood, name: '木材', col: 5, row: 11 },
  { id: 'wood-b', kind: Place.Wood, name: '木材', col: 8, row: 13 },
  { id: 'wood-c', kind: Place.Wood, name: '木材', col: 3, row: 14 },
  { id: 'copper-a', kind: Place.Copper, name: '铜矿', col: 25, row: 4 },
  { id: 'copper-b', kind: Place.Copper, name: '铜矿', col: 27, row: 7 },
  { id: 'copper-c', kind: Place.Copper, name: '铜矿', col: 26, row: 9 },
  { id: 'wood-bank', kind: Place.Wood, name: '河湾木料', col: 8, row: 20 },
  { id: 'copper-ridge', kind: Place.Copper, name: '山脊露矿', col: 35, row: 6 },
  { id: 'seed-orchard', kind: Place.Seeds, name: '果园种荚', col: 34, row: 13 },
  { id: 'seed-bank', kind: Place.Seeds, name: '河湾种荚', col: 23, row: 20 },
  { id: 'seedbed', kind: Place.Seedbed, name: '育苗田', col: 26, row: 16 },
  { id: 'lookout', kind: Place.Lookout, name: '望风台', col: 38, row: 5 }
];

export function isResource(kind: Place): boolean {
  return kind === Place.Wood || kind === Place.Copper || kind === Place.Seeds;
}

export function district(col: number, row: number): string {
  if (row >= 18) {
    return '南岸河湾';
  }
  if (col >= 30) {
    return row < 9 ? '东部山脊' : '旧果园';
  }
  if (col >= 22 && row < 11) {
    return '旧矿道';
  }
  if (col >= 18 && row >= 10) {
    return '公共菜园';
  }
  return '溪边工坊';
}

export function cell(col: number, row: number): number {
  return row * COLS + col;
}

export function passable(col: number, row: number): boolean {
  return col >= 0 && col < COLS && row >= 0 && row < ROWS && links(cell(col, row)) >= 16;
}

const LINK_CODES: string = '0123456789ABCDEFGHIJKLMNOPQRSTUV';

function links(at: number): number {
  return LINK_CODES.indexOf(MAP_LINKS[Math.floor(at / COLS)][at % COLS]);
}

export function distance(a: number, b: number): number {
  return Math.abs(a % COLS - b % COLS) + Math.abs(Math.floor(a / COLS) - Math.floor(b / COLS));
}

export function clearStep(from: number, to: number): boolean {
  if (distance(from, to) !== 1) {
    return false;
  }
  const delta = to - from;
  const direction = delta === -1 ? 0 : (delta === 1 ? 1 : (delta < 0 ? 2 : 3));
  return (links(from) & (1 << direction)) !== 0;
}

// Breadth-first search gives a shortest route on this small, unweighted map.
export function findPath(start: number, target: number): number[] {
  if (!Number.isInteger(start) || !Number.isInteger(target) || start < 0 || target < 0 ||
    start >= COLS * ROWS || target >= COLS * ROWS ||
    !passable(start % COLS, Math.floor(start / COLS)) || !passable(target % COLS, Math.floor(target / COLS))) {
    return [];
  }
  if (start === target) {
    return [];
  }
  const previous: number[] = new Array<number>(COLS * ROWS).fill(-1);
  const queue: number[] = [start];
  previous[start] = start;
  for (let head = 0; head < queue.length && previous[target] === -1; head++) {
    const current = queue[head];
    const allowed = links(current);
    const neighbors: number[] = [current - 1, current + 1, current - COLS, current + COLS];
    for (let i = 0; i < neighbors.length; i++) {
      const next = neighbors[i];
      if (!(allowed & (1 << i)) || previous[next] !== -1) {
        continue;
      }
      previous[next] = current;
      queue.push(next);
    }
  }
  if (previous[target] === -1) {
    return [];
  }
  const route: number[] = [];
  for (let cursor = target; cursor !== start; cursor = previous[cursor]) {
    route.push(cursor);
  }
  return route.reverse();
}

function reachableFromTown(): Set<number> {
  const start = cell(8, 9);
  const reachable: Set<number> = new Set<number>([start]);
  const queue: number[] = [start];
  for (let head = 0; head < queue.length; head++) {
    const at = queue[head];
    const allowed = links(at);
    const neighbors: number[] = [at - 1, at + 1, at - COLS, at + COLS];
    for (let i = 0; i < neighbors.length; i++) {
      const next = neighbors[i];
      if ((allowed & (1 << i)) && !reachable.has(next)) {
        reachable.add(next);
        queue.push(next);
      }
    }
  }
  return reachable;
}

const WALKABLE: Set<number> = reachableFromTown();

export function reachable(at: number): boolean {
  return WALKABLE.has(at);
}

export function closestPassable(col: number, row: number): number {
  const requested = cell(col, row);
  if (col >= 0 && col < COLS && reachable(requested)) {
    return requested;
  }
  let best = cell(8, 9);
  let bestScore = Infinity;
  for (let y = 1; y < ROWS - 1; y++) {
    for (let x = 1; x < COLS - 1; x++) {
      const score = (x - col) ** 2 + (y - row) ** 2;
      if (score < bestScore && reachable(cell(x, y))) {
        best = cell(x, y);
        bestScore = score;
      }
    }
  }
  return best;
}

