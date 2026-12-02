import { common } from '@kit.AbilityKit';
import { clamp, DeviceSettings, DeviceStatus, growthStatus, Part, Recipe, RECIPES, Resident, Valley } from '../engine/Valley';
import { closestPassable, COLS, district, isResource, Place, ROWS, Site, SITES, TILE } from '../engine/ValleyMap';
import { PixelValley } from '../render/PixelValley';
import { ValleyStore } from '../storage/ValleyStore';

const INK: string = '#382F2B';
const DIM: string = '#615048';
const PAPER: string = '#F5E4C6';
const EDGE: string = '#CFAB7C';
const FOREST: string = '#375745';

function deviceStatusText(status: DeviceStatus): string {
  switch (status) {
    case DeviceStatus.NeedsRepair: return '需要修复';
    case DeviceStatus.ManualOff: return '待机 · 手动关闭';
    case DeviceStatus.BelowBatteryFloor: return '待机 · 电量低于设定下限';
    case DeviceStatus.MoistureSatisfied: return '待机 · 土壤湿度已达标';
    case DeviceStatus.OutsideLightingHours: return '待机 · 未到亮灯时段';
    case DeviceStatus.DeferredByPriority: return '待机 · 另一台设备优先供电';
    case DeviceStatus.InsufficientPower: return '待机 · 储备电量不足';
    case DeviceStatus.Running: return '运行中';
  }
}

@Entry
@Component
struct Index {
  @State private ready: boolean = false;
  @State private error: string = '';
  @State private vw: number = 0;
  @State private vh: number = 0;
  @State private time: string = '第 1 天 · 08:00';
  @State private population: string = '0 位居民在外';
  @State private stock: string = '木材 0  ·  铜矿 0';
  @State private produce: string = '种子 0  ·  溪莓 0';
  @State private location: string = '溪边工坊';
  @State private crop: string = '';
  @State private growth: number = 0;
  @State private seeds: number = 0;
  @State private berries: number = 0;
  @State private battery: number = 0;
  @State private moisture: number = 0;
  @State private rain: boolean = false;
  @State private nearby: string = '';
  @State private panel: string = '';
  @State private speaker: string = '';
  @State private response: string = '';
  @State private tip: string = '';
  @State private firstMove: boolean = false;
  @State private repaired: boolean = false;
  @State private auto: boolean = true;
  @State private manual: boolean = false;
  @State private deviceStatus: DeviceStatus = DeviceStatus.NeedsRepair;
  @State private threshold: number = 0;
  @State private floor: number = 0;
  @State private pumpFirst: boolean = true;
  @State private counts: string = '';
  @State private wood: number = 0;
  @State private copper: number = 0;
  @State private partStock: number = 0;

  private readonly engine: Valley = new Valley();
  private readonly canvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(false));
  private readonly painter: PixelValley = new PixelValley(this.canvas);
  private store: ValleyStore | undefined = undefined;
  private dialogResident: Resident | undefined = undefined;
  private ignoredResidents: Set<string> = new Set<string>();
  private loop: number = -1;
  private tipTimer: number = -1;
  private previous: number = 0;
  private autosave: number = 0;
  private visible: boolean = true;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.initialize(context);
  }

  onPageShow(): void {
    this.visible = true;
    this.start();
  }

  onPageHide(): void {
    this.visible = false;
    this.stop();
    this.write();
  }

  aboutToDisappear(): void {
    this.stop();
    clearTimeout(this.tipTimer);
  }

  onBackPress(): boolean {
    if (this.panel) {
      this.panel = '';
      return true;
    }
    if (this.speaker) {
      this.closeTalk();
      return true;
    }
    return false;
  }

  private async initialize(context: common.UIAbilityContext): Promise<void> {
    try {
      await this.painter.load(context.resourceManager);
    } catch (error) {
      this.error = '地图加载失败，请重新打开应用';
      return;
    }
    this.store = new ValleyStore(context);
    try {
      this.engine.restore(await this.store.load());
    } catch (error) {
      this.notice('存档不可读，已载入新山谷');
    }
    this.ready = true;
    this.start();
  }

  private start(): void {
    if (this.ready && this.visible && this.loop < 0) {
      this.previous = Date.now();
      this.loop = setInterval(() => this.frame(), 33);
    }
  }

  private stop(): void {
    if (this.loop >= 0) {
      clearInterval(this.loop);
      this.loop = -1;
    }
  }

  private write(): void {
    if (this.ready && this.store) {
      this.store.save(this.engine.save).catch(() => this.notice('存档写入失败'));
    }
  }

  private notice(text: string): void {
    clearTimeout(this.tipTimer);
    this.tip = text;
    this.tipTimer = setTimeout(() => this.tip = '', 1800);
  }

  private tickTalk(): void {
    const player = this.engine.player;
    for (const resident of this.engine.people) {
      const name = resident.definition.name;
      const delta = Math.hypot(resident.walker.x - player.x, resident.walker.y - player.y);
      if (!resident.visible || delta > 36) {
        this.ignoredResidents.delete(name);
        if (this.dialogResident === resident) {
          this.closeTalk();
          this.ignoredResidents.delete(name);
        }
        continue;
      }
      if (!this.panel && !this.speaker && delta < 20 && !this.ignoredResidents.has(name)) {
        this.dialogResident = resident;
        this.ignoredResidents.add(name);
        this.speaker = name;
        this.response = '';
      }
    }
  }

  private closeTalk(): void {
    this.speaker = '';
    this.response = '';
    this.dialogResident = undefined;
  }

  private frame(): void {
    const now = Date.now();
    const delta = clamp((now - this.previous) / 1000, 0.001, 0.12);
    this.previous = now;
    this.engine.step(delta);
    const state = this.engine.save;
    const hours = Math.floor(state.clock / 60).toString().padStart(2, '0');
    const minutes = Math.floor(state.clock % 60).toString().padStart(2, '0');
    this.time = '第 ' + state.day + ' 天  ·  ' + hours + ':' + minutes;
    this.population = this.engine.people.filter((resident: Resident) => resident.visible).length + ' 位居民在外';
    this.stock = '木材 ' + state.wood + '  ·  铜矿 ' + state.copper;
    this.produce = '种子 ' + state.seeds + '  ·  溪莓 ' + state.berries;
    this.location = district(this.engine.player.at % COLS, Math.floor(this.engine.player.at / COLS));
    this.crop = growthStatus(state);
    this.growth = Math.floor(state.growth);
    this.seeds = state.seeds;
    this.berries = state.berries;
    this.battery = Math.round(state.battery);
    this.moisture = Math.round(state.moisture);
    this.rain = state.rain;
    const site = this.engine.nearestSite();
    this.nearby = site?.id ?? '';
    if (this.panel && this.panel !== 'weather' && !this.engine.canReach(this.site(this.panel))) {
      this.panel = '';
    }
    this.tickTalk();
    this.painter.draw(this.engine, site);
    this.updatePanel();
    this.autosave += delta;
    if (this.autosave > 4) {
      this.write();
      this.autosave = 0;
    }
  }

  private site(id: string): Site {
    return SITES.find((value: Site) => value.id === id) ?? SITES[0];
  }

  private mapTap(x: number, y: number): void {
    if (!this.ready || this.painter.factor() <= 0) {
      return;
    }
    if (this.panel) {
      this.panel = '';
      return;
    }
    const col = Math.floor((x - this.painter.offsetX()) / this.painter.factor() / TILE);
    const row = Math.floor((y - this.painter.offsetY()) / this.painter.factor() / TILE);
    if (col < 0 || col >= COLS || row < 0 || row >= ROWS) {
      return;
    }
    this.closeTalk();
    this.firstMove = true;
    const destination = closestPassable(col, row);
    this.engine.player.go(destination);
    this.painter.select(destination, this.engine.elapsed);
  }

  private openSite(): void {
    const site = this.site(this.nearby);
    if (!this.engine.canReach(site)) {
      return;
    }
    this.closeTalk();
    if (isResource(site.kind)) {
      if (this.engine.gather(site)) {
        this.notice(site.name + ' +2');
        this.write();
      } else {
        this.notice('这里今天已经采过了');
      }
      return;
    }
    if (site.kind === Place.Lookout) {
      this.notice(this.engine.lampOn ? '循着灯光，能看到河湾尽头。' : '风从旧矿道吹过，带来河水的声音。');
      return;
    }
    this.panel = site.id;
    this.updatePanel();
  }

  private updatePanel(): void {
    if (!this.panel || this.panel === 'weather') {
      return;
    }
    const site = this.site(this.panel);
    const saved = this.engine.save;
    this.wood = saved.wood;
    this.copper = saved.copper;
    this.counts = '零件  ·  齿轮 ' + saved.parts[0] + '  /  阀门 ' + saved.parts[1] + '  /  灯具 ' + saved.parts[2];
    if (site.kind === Place.Workshop || site.kind === Place.Seedbed) {
      return;
    }
    const device = this.engine.device(site.kind);
    this.repaired = device.repaired;
    this.auto = device.auto;
    this.manual = device.manual;
    this.floor = device.batteryFloor;
    this.threshold = site.kind === Place.Pump ? saved.moistureBelow : saved.lampsAfter;
    this.deviceStatus = this.engine.deviceStatus(site.kind);
    this.partStock = saved.parts[site.kind - Place.Wheel];
    this.pumpFirst = saved.irrigationFirst;
  }

  private openWeather(): void {
    this.closeTalk();
    this.panel = 'weather';
  }

  private weather(rain: boolean): void {
    this.engine.save.rain = rain;
    this.write();
  }

  private make(part: Part): void {
    if (this.engine.craft(part)) {
      this.notice('已制作 ' + RECIPES[part].name);
      this.updatePanel();
      this.write();
    } else {
      this.notice('材料不足');
    }
  }

  private repair(): void {
    if (this.engine.repair(this.site(this.panel))) {
      this.updatePanel();
      this.notice('修复完成');
      this.write();
    } else {
      this.notice('先去工坊制作对应零件');
    }
  }

  private tendPlant(): void {
    const site = this.site(this.panel);
    if (this.engine.reap(site)) {
      this.notice('收获溪莓 +2');
      this.write();
    } else if (this.engine.plant(site)) {
      this.notice('已播种');
      this.write();
    }
  }

  private exchange(): void {
    if (this.engine.exchangeBattery()) {
      this.notice('备用电池 · 电量 +20%');
      this.write();
    }
  }

  private control(): DeviceSettings {
    return this.engine.device(this.site(this.panel).kind);
  }

  private setAuto(): void {
    const device = this.control();
    device.auto = !device.auto;
    this.updatePanel();
    this.write();
  }

  private setManual(): void {
    const device = this.control();
    const wasManual = !device.auto && device.manual;
    device.auto = false;
    device.manual = !wasManual;
    this.updatePanel();
    this.write();
  }

  private setThreshold(value: number, mode: number): void {
    if (mode === SliderChangeMode.Begin || mode === SliderChangeMode.Moving) {
      return;
    }
    if (this.panel === 'pump') {
      this.engine.save.moistureBelow = value;
    } else {
      this.engine.save.lampsAfter = value;
    }
    this.updatePanel();
    this.write();
  }

  private setFloor(value: number, mode: number): void {
    if (mode === SliderChangeMode.Begin || mode === SliderChangeMode.Moving) {
      return;
    }
    this.control().batteryFloor = value;
    this.updatePanel();
    this.write();
  }

  private setPriority(): void {
    this.engine.save.irrigationFirst = !this.engine.save.irrigationFirst;
    this.updatePanel();
    this.write();
  }

  private evening(): void {
    this.engine.waitUntilEvening();
    this.panel = '';
    this.write();
    this.notice('到了傍晚');
  }

  @Builder
  ButtonText(label: string, key: string, emphasis: boolean, action: () => void) {
    Button(label, { type: ButtonType.Normal })
      .id(key).fontSize(12).fontWeight(FontWeight.Medium).height(40)
      .padding({ left: 13, right: 13 }).borderRadius(5)
      .fontColor(emphasis ? '#FFF2D5' : INK).backgroundColor(emphasis ? FOREST : '#F8E9CD')
      .border({ width: 1, color: emphasis ? '#628565' : EDGE }).onClick(action)
  }

  @Builder
  HUD() {
    Column({ space: 3 }) {
      Text('溪谷回响').fontSize(19).fontWeight(FontWeight.Bold).letterSpacing(2).fontColor(INK)
      Text(this.location).id('district').fontSize(11).fontWeight(FontWeight.Medium).fontColor(FOREST)
      Text(this.time).id('clock').fontSize(11).fontColor(DIM)
    }.alignItems(HorizontalAlign.Start).padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .backgroundColor(PAPER).borderRadius(5).border({ width: 1, color: EDGE })
      .position({ x: 12, y: 10 }).hitTestBehavior(HitTestMode.None)

    Column({ space: 3 }) {
      Text(this.stock).id('inventory').fontSize(12).fontWeight(FontWeight.Medium).fontColor(INK)
      Text(this.produce).id('produce').fontSize(11).fontColor(INK)
      Text(this.population).id('population').fontSize(11).fontColor(DIM)
    }.alignItems(HorizontalAlign.Start).width(126)
      .padding({ left: 11, right: 5, top: 7, bottom: 7 })
      .backgroundColor(PAPER).borderRadius(5).border({ width: 1, color: EDGE })
      .position({ x: this.vw - 138, y: 10 }).hitTestBehavior(HitTestMode.None)

    Button(this.rain ? '雨天' : '晴天', { type: ButtonType.Normal })
      .id('weather').fontSize(12).height(36).width(60).borderRadius(5)
      .fontColor(INK).backgroundColor(PAPER).border({ width: 1, color: EDGE })
      .position({ x: 12, y: this.vh - 48 }).onClick(() => this.openWeather())

    if (!this.firstMove) {
      Text('轻点小路，去山谷里走走')
        .fontSize(11).fontColor(INK).padding({ top: 8, bottom: 8, left: 10, right: 10 })
        .backgroundColor(PAPER).borderRadius(5).position({ x: 80, y: this.vh - 45 })
        .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  NearbyAction() {
    Button(isResource(this.site(this.nearby).kind) ? '采集 ' + this.site(this.nearby).name : this.site(this.nearby).name,
      { type: ButtonType.Normal })
      .id('site-action').height(44).width(142).padding({ left: 8, right: 8 })
      .fontSize(13).fontColor('#FFF0CE')
      .backgroundColor(FOREST).border({ width: 1, color: '#B9C390' }).borderRadius(5)
      .position({ x: this.vw - 154, y: this.vh - 54 })
      .onClick(() => this.openSite())
  }

  @Builder
  Dialog() {
    Column({ space: 7 }) {
      Row() {
        Text(this.speaker).id('resident-name').fontSize(15).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
        this.ButtonText('离开', 'close-dialog', false, () => this.closeTalk())
      }.width('100%')
      if (this.response) {
        Text(this.response).fontSize(12).fontColor(DIM).width('100%')
      } else {
        Row({ space: 7 }) {
          this.ButtonText('打招呼', 'greet', false, () => { this.response = '今天也适合沿溪走一走。'; })
          this.ButtonText('问问镇上的事', 'ask', true, () => { this.response = this.dialogResident?.definition.hint ?? ''; })
        }
      }
    }.alignItems(HorizontalAlign.Start).width(Math.min(330, this.vw - 130)).padding(10)
      .backgroundColor(PAPER).borderRadius(7).border({ width: 1, color: EDGE })
      .position({ x: Math.max(78, (this.vw - 316) / 2), y: Math.max(56, this.vh - 128) })
  }

  @Builder
  Workshop() {
    Text(this.counts).id('parts').fontSize(11).fontColor(DIM).width('100%')
    ForEach(RECIPES, (recipe: Recipe, index: number) => {
      Row({ space: 7 }) {
        Column({ space: 3 }) {
          Text(recipe.name).fontSize(13).fontColor(INK)
          Text('木材 ' + recipe.wood + '  ·  铜矿 ' + recipe.copper)
            .fontSize(10).fontColor(DIM)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Button('制作', { type: ButtonType.Normal }).id('craft-' + index)
          .height(37).fontSize(12).borderRadius(5).fontColor('#FFF1D2').backgroundColor(FOREST)
          .enabled(this.wood >= recipe.wood && this.copper >= recipe.copper)
          .onClick(() => this.make(index as Part))
      }.width('100%')
    }, (recipe: Recipe) => recipe.name)
    Divider().color(EDGE)
    this.ButtonText('等到傍晚', 'evening', false, () => this.evening())
    Button('溪莓 × 2 换电量 20%', { type: ButtonType.Normal }).id('exchange')
      .height(40).fontSize(12).borderRadius(5).fontColor(INK).backgroundColor('#F8E9CD')
      .border({ width: 1, color: EDGE }).enabled(this.berries >= 2 && this.battery <= 80)
      .onClick(() => this.exchange())
  }

  @Builder
  Seedbed() {
    Text(this.crop).id('crop-status').fontSize(15).fontWeight(FontWeight.Bold).fontColor(FOREST)
    Text('生长 ' + this.growth + '%  ·  土壤湿度 ' + this.moisture + '%')
      .id('crop-reading').fontSize(12).fontColor(INK)
    Progress({ value: this.growth, total: 100, type: ProgressType.Linear })
      .height(8).color(FOREST).backgroundColor(EDGE)
    Text('适宜湿度 38% 至 74%。种子从果园或南岸河湾采集。成熟后收获两份溪莓。')
      .fontSize(12).fontColor(DIM).width('100%')
    Button(this.growth >= 100 ? '收获溪莓' : '播种溪莓', { type: ButtonType.Normal })
      .id('tend').height(40).fontSize(12).borderRadius(5).fontColor('#FFF2D5').backgroundColor(FOREST)
      .enabled(this.growth >= 100 || (this.crop === '尚未播种' && this.seeds > 0))
      .onClick(() => this.tendPlant())
  }

  @Builder
  Settings() {
    Text(deviceStatusText(this.deviceStatus))
      .id('device-status').fontSize(13).fontWeight(FontWeight.Bold)
      .fontColor(this.deviceStatus === DeviceStatus.Running ? FOREST : DIM).width('100%')
    Text('电量 ' + this.battery + '%  ·  土壤湿度 ' + this.moisture + '%')
      .id('sensor').fontSize(11).fontColor(DIM).width('100%')
    if (!this.repaired) {
      Text('需要 ' + RECIPES[this.site(this.panel).kind - Place.Wheel].name + '  ·  背包 ' + this.partStock)
        .fontSize(12).fontColor(DIM).width('100%')
      this.ButtonText('修复设备', 'repair', true, () => this.repair())
    } else {
      Row({ space: 7 }) {
        Button(this.auto ? '自动已开启' : '启用自动', { type: ButtonType.Normal })
          .id('auto').fontSize(12).height(40).borderRadius(5)
          .fontColor(this.auto ? '#FFF2D5' : INK).backgroundColor(this.auto ? FOREST : '#F8E9CD')
          .border({ width: 1, color: EDGE }).onClick(() => this.setAuto())
        Button(this.manual && !this.auto ? '手动停机' : '手动启动', { type: ButtonType.Normal })
          .id('manual').fontSize(12).height(40).borderRadius(5)
          .fontColor(INK).backgroundColor('#F8E9CD').border({ width: 1, color: EDGE })
          .onClick(() => this.setManual())
      }.width('100%')
      if (this.panel === 'wheel') {
        Text('晴天缓慢发电，雨天水流加快。自动模式下水车持续供电。').fontSize(12).fontColor(DIM).width('100%')
      } else {
        Text(this.panel === 'pump' ? '湿度低于 ' + this.threshold + '%' : '开启时间  ' + this.threshold + ':00')
          .id('rule-threshold-label').fontSize(12).fontColor(INK).width('100%')
        Slider({ value: this.threshold, min: this.panel === 'pump' ? 0 : 16,
          max: this.panel === 'pump' ? 100 : 23, step: 1 })
          .id('rule-threshold').height(34).selectedColor(FOREST).trackColor('#D9BE96')
          .onChange((value: number, mode: number) => this.setThreshold(value, mode))
        if (this.panel === 'pump') {
          Text('自动启动后会继续灌溉到阈值上方 8 个百分点。')
            .fontSize(10).fontColor(DIM)
        }
        Text('最低电量 ' + this.floor + '%').fontSize(12).fontColor(INK).width('100%')
        Slider({ value: this.floor, min: 0, max: 100, step: 1 })
          .id('rule-power').height(34).selectedColor(FOREST).trackColor('#D9BE96')
          .onChange((value: number, mode: number) => this.setFloor(value, mode))
        Button(this.pumpFirst ? '优先供电 · 水泵' : '优先供电 · 路灯', { type: ButtonType.Normal })
          .id('power-priority').fontSize(12).height(40).borderRadius(5)
          .fontColor(INK).backgroundColor('#F8E9CD').border({ width: 1, color: EDGE })
          .onClick(() => this.setPriority())
      }
    }
  }

  @Builder
  Panel() {
    Column({ space: 0 }) {
      Row() {
        Text(this.panel === 'weather' ? '天气模拟' : this.site(this.panel).name)
          .fontSize(17).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
        this.ButtonText('关闭', 'close-panel', false, () => { this.panel = ''; })
      }.width('100%').padding({ left: 13, right: 9, top: 8, bottom: 8 })
      Divider().color(EDGE)
      Scroll() {
        Column({ space: 7 }) {
          if (this.panel === 'weather') {
            Text('改变天气，看看居民、水车和菜园如何响应。').width('100%').fontSize(12).fontColor(DIM)
            Row({ space: 7 }) {
              Button('晴天', { type: ButtonType.Normal }).id('sun').fontSize(12).height(40).borderRadius(5)
                .fontColor(this.rain ? INK : '#FFF2D5').backgroundColor(this.rain ? '#F8E9CD' : FOREST)
                .border({ width: 1, color: EDGE }).onClick(() => this.weather(false))
              Button('下雨', { type: ButtonType.Normal }).id('rain').fontSize(12).height(40).borderRadius(5)
                .fontColor(this.rain ? '#FFF2D5' : INK).backgroundColor(this.rain ? FOREST : '#F8E9CD')
                .border({ width: 1, color: EDGE }).onClick(() => this.weather(true))
            }.width('100%')
          } else if (this.panel === 'workshop') {
            this.Workshop()
          } else if (this.panel === 'seedbed') {
            this.Seedbed()
          } else {
            this.Settings()
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding(12)
      }.width('100%').layoutWeight(1).scrollBar(BarState.Auto)
    }.width(Math.min(270, this.vw * 0.51)).height(Math.min(345, this.vh - 20))
      .backgroundColor(PAPER).borderRadius(8).border({ width: 1, color: EDGE }).clip(true)
      .position({ x: this.vw - Math.min(270, this.vw * 0.51) - 10, y: 10 })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Canvas(this.canvas).width('100%').height('100%').id('valley-canvas')
        .accessibilityText('山谷地图')
        .onSizeChange((_old: SizeOptions, area: SizeOptions) => {
          this.vw = Number(area.width);
          this.vh = Number(area.height);
          this.painter.width = this.vw;
          this.painter.height = this.vh;
        })
        .onClick((event: ClickEvent) => this.mapTap(event.x, event.y))
      if (this.ready) {
        this.HUD()
        if (this.panel) {
          this.Panel()
        } else {
          if (this.nearby) {
            this.NearbyAction()
          }
          if (this.speaker) {
            this.Dialog()
          }
        }
        if (this.tip) {
          Text(this.tip).id('notice').fontSize(12).fontColor('#FFF2D4').backgroundColor('#40372F')
            .borderRadius(5).padding(8).position({ x: 83, y: 15 }).hitTestBehavior(HitTestMode.None)
        }
      } else {
        Column() {
          Text(this.error || '溪谷回响').fontSize(22).fontColor(PAPER)
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      }
    }.width('100%').height('100%').backgroundColor('#263D35')
  }
}
