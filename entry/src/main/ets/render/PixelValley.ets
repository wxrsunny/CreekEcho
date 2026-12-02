import { image } from '@kit.ImageKit';
import { resourceManager } from '@kit.LocalizationKit';
import { MAP_PROPS, MapProp } from '../engine/MapGeometry';
import { Valley, Walker } from '../engine/Valley';
import { COLS, HEIGHT, Place, Site, SITES, TILE, WIDTH } from '../engine/ValleyMap';

interface ActorLayer {
  feet: number;
  walker?: Walker;
  coat: string;
  hat: string;
  site?: Site;
}

export class PixelValley {
  width: number = 0;
  height: number = 0;
  cameraX: number = 0;
  cameraY: number = 0;
  private bitmap: image.PixelMap | undefined = undefined;
  private atlas: image.PixelMap | undefined = undefined;
  private goal: number = -1;
  private marked: number = 0;

  private readonly ctx: CanvasRenderingContext2D;

  constructor(ctx: CanvasRenderingContext2D) {
    this.ctx = ctx;
  }

  async load(resources: resourceManager.ResourceManager): Promise<void> {
    this.bitmap = await this.loadImage(resources, 'valley.png');
    this.atlas = await this.loadImage(resources, 'valley-props.png');
  }

  private async loadImage(resources: resourceManager.ResourceManager, path: string): Promise<image.PixelMap> {
    const bytes = await resources.getRawFileContent(path);
    const decoder = image.createImageSource(bytes.buffer);
    try {
      return await decoder.createPixelMap();
    } finally {
      await decoder.release();
    }
  }

  factor(): number {
    return Math.max(this.width / 690, this.height / 340);
  }

  offsetX(): number {
    return -this.cameraX * this.factor();
  }

  offsetY(): number {
    return -this.cameraY * this.factor();
  }

  select(goal: number, time: number): void {
    this.goal = goal;
    this.marked = time;
  }

  draw(valley: Valley, near: Site | undefined): void {
    const scale = this.factor();
    if (scale <= 0 || !this.bitmap) {
      return;
    }
    const ctx = this.ctx;
    const hour = valley.save.clock / 60;
    this.cameraX = Math.max(0, Math.min(valley.player.x - this.width / scale / 2, WIDTH - this.width / scale));
    this.cameraY = Math.max(0, Math.min(valley.player.y - this.height / scale / 2, HEIGHT - this.height / scale));
    ctx.clearRect(0, 0, this.width, this.height);
    ctx.save();
    ctx.translate(this.offsetX(), this.offsetY());
    ctx.scale(scale, scale);
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(this.bitmap, 0, 0, WIDTH, HEIGHT);
    this.river(valley.elapsed);
    this.garden(valley);
    this.drawSeedbed(valley);
    this.drawForeground(valley, near);
    const fireflyTime = valley.elapsed;
    const age = valley.elapsed - this.marked;
    if (this.goal >= 0 && age < 1.4) {
      const x = (this.goal % COLS + 0.5) * TILE;
      const y = (Math.floor(this.goal / COLS) + 0.5) * TILE;
      ctx.strokeStyle = 'rgba(255,239,178,' + (0.92 - age * 0.59).toFixed(2) + ')';
      ctx.lineWidth = 1;
      ctx.strokeRect(x - 5, y - 5, 10, 10);
    }
    if (hour >= 18 || hour < 6) {
      ctx.fillStyle = hour >= 19 || hour < 6 ? 'rgba(31,41,75,0.46)' : 'rgba(95,49,67,0.28)';
      ctx.fillRect(0, 0, WIDTH, HEIGHT);
      if (!valley.save.rain) {
        for (let i = 0; i < 27; i++) {
          if (Math.sin(fireflyTime * 2 + i * 1.6) > 0.35) {
            this.box(342 + (i * 233) % 462 + Math.sin(fireflyTime + i) * 4,
              133 + (i * 89) % 303 + Math.cos(fireflyTime * 0.7 + i) * 3, 2, 2, '#e7c473');
          }
        }
      }
    }
    if (valley.lampOn) {
      for (const x of [449, 474, 505, 645, 695, 739]) {
        const y = x < 600 ? 114 : (x === 739 ? 108 : 126);
        const light = ctx.createRadialGradient(x, y, 2, x, y, 25);
        light.addColorStop(0, 'rgba(255,227,132,0.72)');
        light.addColorStop(1, 'rgba(255,201,104,0)');
        ctx.fillStyle = light;
        ctx.fillRect(x - 25, y - 25, 50, 50);
        this.box(x - 2, y - 4, 5, 6, '#fff1b2');
      }
    }
    if (valley.save.rain) {
      this.rain(valley.elapsed);
    }
    ctx.restore();
  }

  private drawForeground(valley: Valley, near: Site | undefined): void {
    const player = valley.player;
    const actors: ActorLayer[] = [{ feet: player.y + 3, walker: player, coat: '#d3a15e', hat: '#314e55' }];
    for (const resident of valley.people) {
      if (resident.visible) {
        actors.push({ feet: resident.walker.y + 3, walker: resident.walker,
          coat: resident.definition.color, hat: '#684d46' });
      }
    }
    for (const site of SITES) {
      actors.push({ feet: (site.row + 0.5) * TILE + 5, site: site, coat: '', hat: '' });
    }
    actors.sort((a: ActorLayer, b: ActorLayer) => a.feet - b.feet);
    let index = 0;
    for (const layer of actors) {
      while (index < MAP_PROPS.length && MAP_PROPS[index].feet <= layer.feet) {
        this.drawProp(MAP_PROPS[index++]);
      }
      if (layer.walker) {
        this.character(layer.walker, layer.coat, layer.hat, valley.elapsed);
      } else if (layer.site) {
        this.site(layer.site, valley, near?.id === layer.site.id);
      }
    }
    while (index < MAP_PROPS.length) {
      this.drawProp(MAP_PROPS[index++]);
    }
  }

  private drawProp(prop: MapProp): void {
    const viewWidth = this.width / this.factor();
    const viewHeight = this.height / this.factor();
    if (this.atlas && prop.x + prop.width >= this.cameraX && prop.y + prop.height >= this.cameraY &&
      prop.x <= this.cameraX + viewWidth && prop.y <= this.cameraY + viewHeight) {
      this.ctx.drawImage(this.atlas, prop.u, prop.v, prop.width, prop.height,
        prop.x, prop.y, prop.width, prop.height);
    }
  }

  private box(x: number, y: number, w: number, h: number, color: string): void {
    this.ctx.fillStyle = color;
    this.ctx.fillRect(Math.floor(x), Math.floor(y), w, h);
  }

  private river(time: number): void {
    for (let i = 0; i < 32; i++) {
      const x = 282 + i * 23 % 43;
      const y = Math.floor((i * 47 + time * (12 + i % 7)) % HEIGHT);
      if ((y > 137 && y < 164) || (y > 257 && y < 288) || (y > 394 && y < 424)) {
        continue;
      }
      this.box(x, y, 3 + i % 5, 1, i % 4 === 0 ? '#92beb0' : '#65a3a3');
    }
  }

  private rain(time: number): void {
    this.ctx.fillStyle = 'rgba(81,108,125,0.23)';
    this.ctx.fillRect(0, 0, WIDTH, HEIGHT);
    this.ctx.strokeStyle = 'rgba(201,228,221,0.50)';
    this.ctx.lineWidth = 0.7;
    this.ctx.beginPath();
    for (let i = 0; i < 54; i++) {
      const x = (i * 123 + time * 54) % WIDTH;
      const y = (i * 137 + time * (110 + i % 7)) % HEIGHT;
      this.ctx.moveTo(x, y);
      this.ctx.lineTo(x - 2, y - 6);
    }
    this.ctx.stroke();
  }

  private garden(valley: Valley): void {
    const moisture = valley.save.moisture;
    for (const y of [232, 254, 276]) {
      this.box(432, y, 113, 10, moisture >= 35 ? '#6d6050' : '#aa7851');
      this.box(433, y + 1, 112, 1, moisture >= 35 ? '#948272' : '#cb9664');
      for (let i = 0; i < 8; i++) {
        const x = 437 + i * 14;
        this.box(x + 2, y - 1, 2, 8, '#435f43');
        this.box(x - 1, y, 5, 3, '#6f914d');
        this.box(x + 3, y - 3, 4, 4, '#93ac58');
        this.box(x + 2, y - 2, 2, 3, '#c3b864');
      }
    }
    if (valley.pumpOn) {
      this.box(419, 223, 5, 68, '#78aeaa');
      for (const y of [242, 264, 286]) {
        this.box(421, y, 125, 3, '#5e9e9b');
        for (let i = 0; i < 9; i++) {
          this.box(426 + (i * 14 + valley.elapsed * 23) % 115, y + 1, 5, 1, '#a5c7a5');
        }
      }
    }
  }

  private drawSeedbed(valley: Valley): void {
    const saved = valley.save;
    for (const y of [312, 321, 330]) {
      this.box(514, y, 42, 5, saved.moisture >= 38 ? '#6c5848' : '#ac8055');
      if (saved.planted) {
        const h = 2 + Math.floor(saved.growth / 17);
        for (let i = 0; i < 5; i++) {
          const x = 518 + i * 8;
          this.box(x, y + 3 - h, 2, h, '#466744');
          this.box(x - 2, y + 2 - h, 5, 2, '#8aac5b');
          if (saved.growth >= 100) {
            this.box(x + 2, y - 1 - h, 3, 3, '#dc8477');
          }
        }
      }
    }
  }

  private site(site: Site, valley: Valley, close: boolean): void {
    const x = site.col * TILE + TILE / 2;
    const y = site.row * TILE + TILE / 2;
    if (site.kind === Place.Workshop) {
      this.box(x - 6, y + 3, 13, 3, '#a1875c');
    } else if (site.kind === Place.Wheel) {
      this.box(x - 19, y - 14, 34, 24, '#5a5945');
      this.box(x - 17, y - 16, 31, 18, '#8f7052');
      this.box(x - 15, y - 15, 26, 3, '#ba9561');
      const ctx = this.ctx;
      ctx.save();
      ctx.translate(x + 9, y);
      ctx.rotate(valley.wheelOn ? valley.elapsed * (valley.save.rain ? 2.0 : 1.05) : 0.35);
      ctx.strokeStyle = valley.wheelOn ? '#d1a66f' : '#9a8060';
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.arc(0, 0, 10, 0, Math.PI * 2);
      ctx.stroke();
      ctx.lineWidth = 2;
      ctx.beginPath();
      for (let i = 0; i < 8; i++) {
        const a = Math.PI * i / 4;
        ctx.moveTo(0, 0);
        ctx.lineTo(Math.cos(a) * 10, Math.sin(a) * 10);
      }
      ctx.stroke();
      ctx.restore();
    } else if (site.kind === Place.Pump) {
      this.box(x - 8, y, 21, 6, '#5c624f');
      this.box(x - 7, y - 9, 13, 11, '#4d7371');
      this.box(x - 5, y - 9, 7, 3, '#91a38a');
      this.box(x + 5, y - 5, 8, 4, '#a68662');
      this.box(x - 4, y - 3, 3, 2, valley.pumpOn ? '#f5e299' : '#a09b72');
    } else if (site.kind === Place.Lamp) {
      for (const lx of [449, 474, 505, 645, 695, 739]) {
        const ly = lx < 600 ? y : (lx === 739 ? 124 : 142);
        this.box(lx - 1, ly - 19, 3, 23, '#594e43');
        this.box(lx - 4, ly - 21, 9, 8, '#7a684d');
        this.box(lx - 2, ly - 20, 5, 5, valley.lampOn ? '#ffe5a1' : '#a89a74');
        this.box(lx - 5, ly - 23, 11, 2, '#535345');
      }
    } else if (site.kind !== Place.Seedbed && site.kind !== Place.Lookout && !valley.save.harvested.includes(site.id)) {
      if (site.kind === Place.Wood) {
        this.box(x - 8, y - 2, 15, 8, '#74583f');
        this.box(x - 8, y - 4, 13, 4, '#a4794f');
        this.box(x + 3, y - 2, 5, 6, '#dab07a');
        this.box(x + 4, y, 2, 2, '#aa7b4e');
      } else if (site.kind === Place.Copper) {
        this.box(x - 7, y - 4, 15, 9, '#6e7161');
        this.box(x - 4, y - 7, 9, 4, '#a5a28a');
        this.box(x - 4, y - 2, 4, 2, '#de9a69');
        this.box(x + 2, y - 4, 3, 3, '#efb17a');
        this.box(x + 4, y + 2, 3, 2, '#bd7b5c');
      } else {
        this.box(x - 5, y - 4, 11, 6, '#577647');
        this.box(x - 3, y - 7, 3, 4, '#e4c481');
        this.box(x + 2, y - 3, 3, 4, '#d9a779');
      }
    }
    if (close) {
      this.box(x - 3, y - 18, 6, 2, '#fff0b8');
      this.box(x - 1, y - 16, 2, 2, '#fff0b8');
    }
  }

  private character(walker: Walker, coat: string, headwear: string, t: number): void {
    const x = walker.x;
    const stride = walker.walking ? Math.floor(t * 10) % 2 : 0;
    const y = walker.y - (walker.walking ? stride : 0);
    this.box(x - 6, y + 3, 13, 2, '#5d784b');
    this.box(x - 4, y - 1, 3, 5 - stride, '#383f48');
    this.box(x + 1, y - 1, 3, 4 + stride, '#383f48');
    this.box(x - 6, y - 9, 13, 8, '#434f45');
    this.box(x - 5, y - 9, 11, 7, coat);
    this.box(x - 6, y - 17, 12, 9, headwear);
    this.box(x - 5, y - 18, 10, 2, coat);
    this.box(x - 7, y - 14, 15, 2, headwear);
    this.box(x - 4, y - 12, 9, 5, '#e0ac82');
    if (walker.vertical < 0) {
      this.box(x - 5, y - 13, 11, 6, headwear);
      this.box(x - 3, y - 7, 7, 6, '#947d57');
      this.box(x - 2, y - 7, 5, 2, '#d4ab74');
    } else if (walker.vertical > 0) {
      this.box(x - 2, y - 11, 1, 2, '#514c48');
      this.box(x + 2, y - 11, 1, 2, '#514c48');
    } else {
      this.box(x + walker.facing * 2, y - 11, 1, 2, '#514c48');
    }
    this.box(x - walker.facing * 4, y - 7, 3, 2, '#edc284');
  }
}
