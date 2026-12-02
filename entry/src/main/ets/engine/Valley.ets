import { cell, clearStep, closestPassable, COLS, distance, findPath, isResource, Place, reachable, ROWS,
  Site, SITES, TILE } from './ValleyMap';

export enum Part {
  Gear,
  Valve,
  Lamp
}

export interface Recipe {
  name: string;
  wood: number;
  copper: number;
}

export const RECIPES: Recipe[] = [
  { name: '传动齿轮', wood: 2, copper: 1 },
  { name: '灌溉阀门', wood: 1, copper: 2 },
  { name: '路灯灯具', wood: 2, copper: 2 }
];

export class DeviceSettings {
  repaired: boolean = false;
  manual: boolean = false;
  auto: boolean = true;
  batteryFloor: number = 30;
}

export class ValleySave {
  version: number = 2;
  position: number = cell(8, 9);
  day: number = 1;
  clock: number = 480;
  rain: boolean = false;
  wood: number = 0;
  copper: number = 0;
  seeds: number = 0;
  berries: number = 0;
  planted: boolean = false;
  growth: number = 0;
  parts: number[] = [0, 0, 0];
  harvested: string[] = [];
  battery: number = 24;
  moisture: number = 27;
  moistureBelow: number = 42;
  irrigationCycle: boolean = false;
  lampsAfter: number = 18;
  irrigationFirst: boolean = true;
  wheel: DeviceSettings = new DeviceSettings();
  pump: DeviceSettings = new DeviceSettings();
  lamp: DeviceSettings = new DeviceSettings();
}

export class Walker {
  at: number;
  x: number;
  y: number;
  goal: number = -1;
  route: number[] = [];
  facing: number = 1;
  vertical: number = 1;
  walking: boolean = false;
  private next: number = -1;

  constructor(position: number) {
    if (!reachable(position)) {
      position = closestPassable(position % COLS, Math.floor(position / COLS));
    }
    this.at = position;
    this.x = (position % COLS + 0.5) * TILE;
    this.y = (Math.floor(position / COLS) + 0.5) * TILE;
  }

  go(destination: number): void {
    if (!reachable(destination)) {
      destination = closestPassable(destination % COLS, Math.floor(destination / COLS));
    }
    if (destination !== this.goal) {
      this.goal = destination;
      this.route = findPath(this.next < 0 ? this.at : this.next, destination);
    }
  }

  step(seconds: number, speed: number): void {
    let budget = seconds * speed;
    this.walking = false;
    while (budget > 0) {
      if (this.next < 0) {
        if (this.route.length === 0) {
          return;
        }
        this.next = this.route.shift() ?? -1;
      }
      const x = (this.next % COLS + 0.5) * TILE;
      const y = (Math.floor(this.next / COLS) + 0.5) * TILE;
      const dx = x - this.x;
      const dy = y - this.y;
      const span = Math.hypot(dx, dy);
      if (dx !== 0) {
        this.facing = dx < 0 ? -1 : 1;
        this.vertical = 0;
      } else if (dy !== 0) {
        this.vertical = dy < 0 ? -1 : 1;
      }
      if (span > budget) {
        this.x += dx / span * budget;
        this.y += dy / span * budget;
        this.walking = true;
        return;
      }
      this.x = x;
      this.y = y;
      this.at = this.next;
      this.next = -1;
      budget -= span;
    }
    this.walking = this.next >= 0 || this.route.length > 0;
  }
}

export interface ResidentDefinition {
  name: string;
  color: string;
  home: number;
  morning: number;
  noon: number;
  evening: number;
  hint: string;
}

export const RESIDENTS: ResidentDefinition[] = [
  { name: '木匠 阿枫', color: '#ba7851', home: cell(8, 7), morning: cell(11, 8), noon: cell(5, 12),
    evening: cell(12, 19), hint: '林地和南岸河湾都有木材。两份木材和一份铜矿，就能做水车齿轮。' },
  { name: '园丁 槐姨', color: '#7f9958', home: cell(21, 5), morning: cell(19, 8), noon: cell(32, 12),
    evening: cell(26, 16), hint: '果园和河湾都有种荚。育苗田湿度在 38% 到 74% 才会生长，成熟后可以去工坊换电。' },
  { name: '矿工 小汀', color: '#7b86b1', home: cell(27, 4), morning: cell(23, 7), noon: cell(26, 8),
    evening: cell(23, 8), hint: '旧矿洞附近露出的铜矿可以采。要给夜路点灯，先做一套灯具。' },
  { name: '巡路人 程远', color: '#a5839c', home: cell(19, 5), morning: cell(18, 7), noon: cell(11, 10),
    evening: cell(10, 8), hint: '夜晚电力紧张时，可以在路灯或水泵面板里选出优先供电的设备。' },
  { name: '行商 岑青', color: '#cfaa65', home: cell(39, 14), morning: cell(33, 12), noon: cell(27, 16),
    evening: cell(35, 18), hint: '两份溪莓可以换一块备用电池。缺电的时候，去溪边工坊换电吧。' }
];

export class Resident {
  readonly definition: ResidentDefinition;
  walker: Walker;
  visible: boolean = false;
  constructor(definition: ResidentDefinition) {
    this.definition = definition;
    this.walker = new Walker(definition.home);
  }

  update(clock: number, rain: boolean, lit: boolean, seconds: number): void {
    const hour = clock / 60;
    const index = RESIDENTS.indexOf(this.definition);
    const beginning = 7 + index * 0.8;
    const ending = index === 0 ? 21 : (index === 4 ? 17 : 20 - index * 0.7);
    const outside = hour >= beginning && hour < ending && (!rain || index === 0 || index === 2);
    let goal = this.definition.home;
    if (outside) {
      this.visible = true;
      if (hour < 11) {
        goal = this.definition.morning;
      } else if (hour < 17) {
        goal = this.definition.noon;
      } else if (lit && index === 3) {
        goal = cell(35, 7);
      } else {
        goal = this.definition.evening;
      }
    }
    this.walker.go(goal);
    this.walker.step(seconds, 37 + 3 * index);
    if (!outside && this.walker.at === this.walker.goal && !this.walker.walking) {
      this.visible = false;
    }
  }
}

export function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

export interface PowerDemand {
  pump: boolean;
  lamp: boolean;
  wheel: boolean;
}

export enum DeviceStatus {
  NeedsRepair,
  ManualOff,
  BelowBatteryFloor,
  MoistureSatisfied,
  OutsideLightingHours,
  DeferredByPriority,
  InsufficientPower,
  Running
}

function requestedStatus(save: ValleySave, kind: Place): DeviceStatus {
  const device = kind === Place.Pump ? save.pump : (kind === Place.Lamp ? save.lamp : save.wheel);
  if (!device.repaired) {
    return DeviceStatus.NeedsRepair;
  }
  if (!device.auto) {
    return device.manual ? DeviceStatus.Running : DeviceStatus.ManualOff;
  }
  if (kind !== Place.Wheel && save.battery < device.batteryFloor) {
    return DeviceStatus.BelowBatteryFloor;
  }
  if (kind === Place.Pump) {
    const limit = save.irrigationCycle ? Math.min(100, save.moistureBelow + 8) : save.moistureBelow;
    if (save.moisture >= limit) {
      return DeviceStatus.MoistureSatisfied;
    }
  }
  if (kind === Place.Lamp && save.clock >= 6 * 60 && save.clock < save.lampsAfter * 60) {
    return DeviceStatus.OutsideLightingHours;
  }
  return DeviceStatus.Running;
}

export function powerDemand(save: ValleySave): PowerDemand {
  return {
    wheel: requestedStatus(save, Place.Wheel) === DeviceStatus.Running,
    pump: requestedStatus(save, Place.Pump) === DeviceStatus.Running,
    lamp: requestedStatus(save, Place.Lamp) === DeviceStatus.Running
  };
}

function allocatePower(request: DeviceStatus, allowed: boolean, available: number, cost: number): DeviceStatus {
  if (request !== DeviceStatus.Running) {
    return request;
  }
  if (!allowed) {
    return DeviceStatus.DeferredByPriority;
  }
  return available >= cost ? DeviceStatus.Running : DeviceStatus.InsufficientPower;
}

export function growthStatus(save: ValleySave): string {
  if (!save.planted) {
    return '尚未播种';
  }
  if (save.growth >= 100) {
    return '已成熟';
  }
  if (save.moisture < 38) {
    return '缺水 · 暂停生长';
  }
  return save.moisture > 74 ? '过湿 · 暂停生长' : '正在生长';
}

export class Valley {
  save: ValleySave = new ValleySave();
  player: Walker = new Walker(this.save.position);
  people: Resident[] = RESIDENTS.map((definition: ResidentDefinition) => new Resident(definition));
  elapsed: number = 0;
  private wheelStatus: DeviceStatus = DeviceStatus.NeedsRepair;
  private pumpStatus: DeviceStatus = DeviceStatus.NeedsRepair;
  private lampStatus: DeviceStatus = DeviceStatus.NeedsRepair;

  get wheelOn(): boolean { return this.wheelStatus === DeviceStatus.Running; }
  get pumpOn(): boolean { return this.pumpStatus === DeviceStatus.Running; }
  get lampOn(): boolean { return this.lampStatus === DeviceStatus.Running; }

  deviceStatus(kind: Place): DeviceStatus {
    if (kind === Place.Pump) {
      return this.pumpStatus;
    }
    if (kind === Place.Lamp) {
      return this.lampStatus;
    }
    return this.wheelStatus;
  }

  restore(value: ValleySave): void {
    this.save = value;
    this.player = new Walker(value.position);
  }

  step(seconds: number): void {
    this.elapsed += seconds;
    this.player.step(seconds, 89);
    this.save.position = this.player.at;
    this.save.clock += seconds * 2;
    if (this.save.clock >= 1440) {
      this.save.clock -= 1440;
      this.save.day++;
      this.save.harvested = [];
    }
    const pumpRequest = requestedStatus(this.save, Place.Pump);
    const lampRequest = requestedStatus(this.save, Place.Lamp);
    this.save.irrigationCycle = this.save.pump.auto && pumpRequest === DeviceStatus.Running;
    this.wheelStatus = requestedStatus(this.save, Place.Wheel);
    const generated = this.wheelOn ? (this.save.rain ? 1.35 : 0.77) : 0;
    const pumpCost = 1.18;
    const lampCost = 0.61;
    // Below the reserve, allocate power to one load in the configured order.
    const shared = this.save.battery >= 32;
    let available = this.save.battery > 0.1 ? this.save.battery / Math.max(seconds, 0.01) + generated : generated;
    if (this.save.irrigationFirst) {
      this.pumpStatus = allocatePower(pumpRequest, true, available, pumpCost);
      if (this.pumpOn) {
        available -= pumpCost;
      }
      this.lampStatus = allocatePower(lampRequest, !this.pumpOn || shared, available, lampCost);
    } else {
      this.lampStatus = allocatePower(lampRequest, true, available, lampCost);
      if (this.lampOn) {
        available -= lampCost;
      }
      this.pumpStatus = allocatePower(pumpRequest, !this.lampOn || shared, available, pumpCost);
    }
    this.save.battery = clamp(this.save.battery +
      (generated - (this.pumpOn ? pumpCost : 0) - (this.lampOn ? lampCost : 0)) * seconds, 0, 100);
    this.save.moisture = clamp(this.save.moisture +
      ((this.save.rain ? 0.22 : -0.09) + (this.pumpOn ? 1.06 : 0)) * seconds, 0, 100);
    if (this.save.planted && this.save.moisture >= 38 && this.save.moisture <= 74) {
      this.save.growth = clamp(this.save.growth + seconds * 3.8, 0, 100);
    }
    this.people.forEach((resident: Resident) => resident.update(this.save.clock, this.save.rain, this.lampOn, seconds));
  }

  nearestSite(): Site | undefined {
    return SITES.find((site: Site) => this.canReach(site));
  }

  canReach(site: Site): boolean {
    const target = cell(site.col, site.row);
    const span = distance(this.player.at, target);
    return span === 0 || (span === 1 && (!reachable(target) || clearStep(this.player.at, target)));
  }

  gather(site: Site): boolean {
    if (!this.canReach(site) || !isResource(site.kind) || this.save.harvested.includes(site.id)) {
      return false;
    }
    if (site.kind === Place.Wood) {
      this.save.wood += 2;
    } else if (site.kind === Place.Copper) {
      this.save.copper += 2;
    } else {
      this.save.seeds += 2;
    }
    this.save.harvested.push(site.id);
    return true;
  }

  plant(site: Site): boolean {
    if (site.kind !== Place.Seedbed || !this.canReach(site) || this.save.planted || this.save.seeds < 1) {
      return false;
    }
    this.save.seeds--;
    this.save.planted = true;
    this.save.growth = 0;
    return true;
  }

  reap(site: Site): boolean {
    if (site.kind !== Place.Seedbed || !this.canReach(site) || !this.save.planted || this.save.growth < 100) {
      return false;
    }
    this.save.planted = false;
    this.save.growth = 0;
    this.save.berries += 2;
    return true;
  }

  exchangeBattery(): boolean {
    if (!this.canReach(SITES[0]) || this.save.berries < 2 || this.save.battery > 80) {
      return false;
    }
    this.save.berries -= 2;
    this.save.battery += 20;
    return true;
  }

  craft(part: Part): boolean {
    const workshop = SITES[0];
    const recipe = RECIPES[part];
    if (!recipe || !this.canReach(workshop) || this.save.wood < recipe.wood || this.save.copper < recipe.copper) {
      return false;
    }
    this.save.wood -= recipe.wood;
    this.save.copper -= recipe.copper;
    this.save.parts[part]++;
    return true;
  }

  device(place: Place): DeviceSettings {
    if (place === Place.Pump) {
      return this.save.pump;
    }
    if (place === Place.Lamp) {
      return this.save.lamp;
    }
    return this.save.wheel;
  }

  repair(site: Site): boolean {
    const part = site.kind - Place.Wheel;
    if (!this.canReach(site) || part < Part.Gear || part > Part.Lamp ||
      this.device(site.kind).repaired || this.save.parts[part] <= 0) {
      return false;
    }
    this.save.parts[part]--;
    this.device(site.kind).repaired = true;
    return true;
  }

  waitUntilEvening(): void {
    if (!this.canReach(SITES[0])) {
      return;
    }
    if (this.save.clock >= 18 * 60) {
      this.save.day++;
      this.save.harvested = [];
    }
    this.save.clock = 18 * 60;
  }
}

function numberIn(value: number, fallback: number, min: number, max: number): number {
  return typeof value === 'number' && Number.isFinite(value) ? clamp(value, min, max) : fallback;
}

function restoreDevice(source: DeviceSettings, target: DeviceSettings): void {
  if (!source) {
    return;
  }
  target.repaired = source.repaired === true;
  target.manual = source.manual === true;
  target.auto = source.auto !== false;
  target.batteryFloor = numberIn(source.batteryFloor, target.batteryFloor, 0, 100);
}

export function decode(text: string): ValleySave {
  const save = new ValleySave();
  if (!text) {
    return save;
  }
  const data = JSON.parse(text) as ValleySave;
  if (!data || (data.version !== 1 && data.version !== 2) ||
    !Array.isArray(data.parts) || !Array.isArray(data.harvested)) {
    throw new Error('Unsupported save');
  }
  const legacyPosition = data.version === 1 && Number.isInteger(data.position) &&
    data.position >= 0 && data.position < 30 * 17;
  const at = data.version === 1 ?
    (legacyPosition ? cell(data.position % 30, Math.floor(data.position / 30)) : -1) : data.position;
  if (Number.isInteger(at) && at >= 0 && at < COLS * ROWS) {
    save.position = closestPassable(at % COLS, Math.floor(at / COLS));
  }
  save.day = Math.floor(numberIn(data.day, 1, 1, 100000));
  save.clock = numberIn(data.clock, save.clock, 0, 1439.99);
  save.wood = Math.floor(numberIn(data.wood, 0, 0, 9999));
  save.copper = Math.floor(numberIn(data.copper, 0, 0, 9999));
  save.seeds = Math.floor(numberIn(data.seeds, 0, 0, 9999));
  save.berries = Math.floor(numberIn(data.berries, 0, 0, 9999));
  save.planted = data.planted === true;
  save.growth = save.planted ? numberIn(data.growth, 0, 0, 100) : 0;
  save.irrigationCycle = data.irrigationCycle === true;
  save.parts = save.parts.map((_value: number, i: number) => Math.floor(numberIn(data.parts[i], 0, 0, 9999)));
  save.rain = data.rain === true;
  save.battery = numberIn(data.battery, save.battery, 0, 100);
  save.moisture = numberIn(data.moisture, save.moisture, 0, 100);
  save.moistureBelow = numberIn(data.moistureBelow, save.moistureBelow, 0, 100);
  save.lampsAfter = numberIn(data.lampsAfter, save.lampsAfter, 16, 23);
  save.irrigationFirst = data.irrigationFirst !== false;
  for (const site of SITES) {
    if (isResource(site.kind) && data.harvested.includes(site.id)) {
      save.harvested.push(site.id);
    }
  }
  restoreDevice(data.wheel, save.wheel);
  restoreDevice(data.pump, save.pump);
  restoreDevice(data.lamp, save.lamp);
  return save;
}
