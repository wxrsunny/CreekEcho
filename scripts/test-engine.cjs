const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const ts = require(process.argv[2] || 'typescript');
const source = path.join(__dirname,'../entry/src/main/ets/engine');
const modules = new Map();

function load(name) {
  if (modules.has(name)) return modules.get(name);
  const module = { exports: {} };
  modules.set(name, module.exports);
  const filename = path.join(source,name+'.ets');
  const code = ts.transpileModule(fs.readFileSync(filename,'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  vm.runInThisContext('(function(require,exports){'+code+'\n})',{filename})(
    id => load(id.replace(/^\.\//,'')),module.exports
  );
  return module.exports;
}

const { cell, clearStep, closestPassable, COLS, ROWS, passable, distance, reachable, findPath, Place, SITES } = load('ValleyMap');
const { Valley, ValleySave, DeviceStatus, Part, decode, powerDemand } = load('Valley');
let count=0;
function check(label,fn) {
  fn();
  console.log('PASS '+label);
  count++;
}
function arrive(valley, at) {
  at=closestPassable(at%COLS,Math.floor(at/COLS));
  valley.player.go(at);
  for (let i=0;i<80;i++) valley.step(0.1);
  assert.equal(valley.player.at,at,'player arrived');
}
function fullyRepaired() {
  const valley=new Valley();
  const s=valley.save;
  s.wheel.repaired=s.pump.repaired=s.lamp.repaired=true;
  s.clock=18*60;
  s.moisture=20;
  return valley;
}

check('寻路在两岸之间通过桥，所有步均为相邻可通行地块',()=>{
  const start=cell(8,9);
  const end=closestPassable(23,6);
  const route=findPath(start,end);
  assert.equal(route.at(-1),end);
  assert.ok(route.includes(cell(15,7)));
  for(const [i,at] of route.entries()) {
    assert.ok(clearStep(i===0?start:route[i-1],at));
    assert.ok(passable(at%COLS,Math.floor(at/COLS)));
  }
  assert.deepEqual(findPath(start,cell(15,9)),[]);
  assert.deepEqual(findPath(-1,end),[]);
});

check('改变点击目标时，角色继续从当前路段出发',()=>{
  const valley=new Valley();
  valley.player.go(cell(23,7));
  valley.step(0.05);
  arrive(valley,cell(3,13));
});

check('远程采集被拒绝，每处当日只采一次',()=>{
  const valley=new Valley();
  const wood=SITES[4];
  assert.equal(valley.gather(wood),false);
  arrive(valley,cell(5,11));
  assert.ok(valley.gather(wood));
  assert.equal(valley.gather(wood),false);
  assert.equal(valley.save.wood,2);
  valley.save.clock=1439.99;
  valley.step(0.1);
  assert.equal(valley.save.day,2);
  assert.ok(valley.gather(wood));
});

check('制作、修复扣费且禁止重复修复',()=>{
  const valley=new Valley();
  const wheel=SITES[1];
  assert.equal(valley.craft(Part.Gear),false);
  arrive(valley,cell(8,7));
  assert.equal(valley.craft(Part.Gear),false);
  valley.save.wood=3;
  valley.save.copper=2;
  assert.ok(valley.craft(Part.Gear));
  assert.deepEqual([valley.save.wood,valley.save.copper,valley.save.parts[0]],[1,1,1]);
  assert.equal(valley.repair(wheel),false);
  arrive(valley,cell(12,5));
  assert.ok(valley.repair(wheel));
  assert.equal(valley.save.parts[0],0);
  assert.equal(valley.repair(wheel),false);
  valley.step(0.1);
  assert.ok(valley.wheelOn);
});

check('湿度等于阈值时水泵待机，电量低于下限时自动设备待机',()=>{
  const valley=fullyRepaired();
  valley.save.moisture=valley.save.moistureBelow;
  valley.save.battery=40;
  assert.equal(powerDemand(valley.save).pump,false);
  valley.save.moisture-=1;
  valley.save.battery=29;
  assert.equal(powerDemand(valley.save).pump,false);
  assert.equal(powerDemand(valley.save).lamp,false);
  valley.save.battery=30;
  assert.equal(powerDemand(valley.save).pump,true);
});

check('两台负载同时请求时，根据供电优先级分配有限电量',()=>{
  const valley=fullyRepaired();
  valley.save.battery=31;
  valley.step(0.1);
  assert.equal(valley.pumpOn,true);
  assert.equal(valley.lampOn,false);
  assert.equal(valley.deviceStatus(Place.Lamp),DeviceStatus.DeferredByPriority);
  valley.save.irrigationFirst=false;
  valley.step(0.1);
  assert.equal(valley.pumpOn,false);
  assert.equal(valley.lampOn,true);
  assert.equal(valley.deviceStatus(Place.Pump),DeviceStatus.DeferredByPriority);
  valley.save.battery=42;
  valley.step(0.1);
  assert.ok(valley.pumpOn&&valley.lampOn);
});

check('设备面板区分未修复、手动关闭与可用功率不足', () => {
  const valley = new Valley();
  valley.step(0.1);
  assert.equal(valley.deviceStatus(Place.Pump), DeviceStatus.NeedsRepair);
  valley.save.pump.repaired = true;
  valley.save.pump.auto = false;
  valley.step(0.1);
  assert.equal(valley.deviceStatus(Place.Pump), DeviceStatus.ManualOff);
  valley.save.pump.manual = true;
  valley.save.battery = 0;
  valley.step(0.1);
  assert.equal(valley.deviceStatus(Place.Pump), DeviceStatus.InsufficientPower);
  assert.equal(valley.pumpOn, false);
});

check('自动状态随湿度、设定电量与亮灯时段同步更新', () => {
  const valley = fullyRepaired();
  valley.save.clock = 12 * 60;
  valley.save.battery = 50;
  valley.save.moisture = valley.save.moistureBelow;
  valley.step(0.1);
  assert.equal(valley.deviceStatus(Place.Pump), DeviceStatus.MoistureSatisfied);
  assert.equal(valley.deviceStatus(Place.Lamp), DeviceStatus.OutsideLightingHours);
  valley.save.moistureBelow += 10;
  valley.save.pump.batteryFloor = 60;
  valley.step(0.1);
  assert.equal(valley.deviceStatus(Place.Pump), DeviceStatus.BelowBatteryFloor);
  valley.save.pump.batteryFloor = 30;
  valley.step(0.1);
  assert.equal(valley.deviceStatus(Place.Pump), DeviceStatus.Running);
  assert.equal(valley.pumpOn, true);
});

check('下雨比晴天发电快，手动开启水泵能使湿度上升',()=>{
  const valley=fullyRepaired();
  valley.save.pump.auto=valley.save.lamp.auto=false;
  let before=valley.save.battery;
  valley.step(1);
  const sun=valley.save.battery-before;
  valley.save.rain=true;
  before=valley.save.battery;
  valley.step(1);
  assert.ok(valley.save.battery-before>sun);
  const dry=valley.save.moisture;
  valley.save.pump.manual=true;
  valley.step(1);
  assert.ok(valley.pumpOn);
  assert.ok(valley.save.moisture>dry+1);
});

check('晴天白天五位居民外出，下雨后仅剩两位',()=>{
  const valley=new Valley();
  valley.save.clock=600;
  for(let i=0;i<120;i++) valley.step(0.1);
  assert.equal(valley.people.filter(p=>p.visible).length,5);
  assert.ok(valley.people.every(p=>p.walker.at!==p.definition.home));
  valley.save.rain=true;
  for(let i=0;i<120;i++) valley.step(0.1);
  assert.equal(valley.people.filter(p=>p.visible).length,2);
});

check('工坊可跳过等待，已到傍晚时进入次日并刷新采集',()=>{
  const valley=new Valley();
  valley.waitUntilEvening();
  assert.equal(valley.save.clock,480);
  arrive(valley,cell(8,7));
  valley.waitUntilEvening();
  assert.equal(valley.save.clock,1080);
  valley.save.harvested=['wood-a'];
  valley.waitUntilEvening();
  assert.equal(valley.save.day,2);
  assert.deepEqual(valley.save.harvested,[]);
});

check('存档往返，过滤无效位置、重复采集记录与越界参数',()=>{
  const data=new ValleySave();
  data.position=cell(15,10);
  data.harvested=['wood-a','wood-a','bogus','workshop'];
  data.battery=300;
  data.pump.repaired=true;
  data.moistureBelow=49;
  data.irrigationFirst=false;
  const restored=decode(JSON.stringify(data));
  assert.equal(restored.position,closestPassable(15,10));
  assert.deepEqual(restored.harvested,['wood-a']);
  assert.equal(restored.battery,100);
  assert.equal(restored.pump.repaired,true);
  assert.equal(restored.moistureBelow,49);
  assert.equal(restored.irrigationFirst,false);
  assert.throws(()=>decode('{"version":99}'), /Unsupported save/);
  assert.throws(()=>decode('{broken'), SyntaxError);
});
check('从旧镇可达山脊、果园和南岸，河湾路线经过新增桥梁',()=>{
  for (const site of SITES) {
    const to=closestPassable(site.col,site.row);
    assert.equal(findPath(cell(8,9),to).at(-1),to,site.id);
    assert.ok(distance(to,cell(site.col,site.row))<=1,site.id);
  }
  assert.ok(findPath(cell(8,20),cell(23,20)).includes(cell(15,20)));
});

check('自动灌溉有八个百分点回差，到上限后停止',()=>{
  const valley=fullyRepaired();
  const s=valley.save;
  s.battery=90;
  s.moisture=40;
  valley.step(0.1);
  assert.ok(valley.pumpOn);
  s.moisture=44;
  valley.step(0.1);
  assert.ok(valley.pumpOn);
  s.moisture=50;
  valley.step(0.1);
  assert.equal(valley.pumpOn,false);
});

check('播种、适湿生长、收获、在工坊兑换电量形成闭环',()=>{
  const valley=new Valley();
  const seed=SITES.find(s=>s.id==='seed-orchard');
  const bed=SITES.find(s=>s.id==='seedbed');
  arrive(valley,cell(seed.col,seed.row));
  assert.ok(valley.gather(seed));
  assert.equal(valley.save.seeds,2);
  arrive(valley,cell(bed.col,bed.row));
  assert.ok(valley.plant(bed));
  assert.equal(valley.reap(bed),false);
  valley.save.moisture=85;
  valley.step(1);
  assert.equal(valley.save.growth,0);
  valley.save.moisture=55;
  for (let i=0;i<270;i++) valley.step(0.1);
  assert.ok(valley.reap(bed));
  assert.equal(valley.save.berries,2);
  assert.equal(valley.exchangeBattery(),false);
  arrive(valley,cell(8,7));
  const before=valley.save.battery;
  assert.ok(valley.exchangeBattery());
  assert.equal(valley.save.battery,before+20);
  assert.equal(valley.save.berries,0);
});

check('0.1 存档迁移旧地图坐标、设施和库存',()=>{
  const raw=new ValleySave();
  raw.version=1;
  raw.position=7*30+23;
  raw.wood=6;
  raw.lamp.repaired=true;
  const next=decode(JSON.stringify(raw));
  assert.equal(next.version,2);
  assert.equal(next.position,cell(23,7));
  assert.equal(next.wood,6);
  assert.equal(next.lamp.repaired,true);
});

check('河道只可经桥横穿，桥边不能转入水里',()=>{
  for (let row=1;row<ROWS-1;row++) {
    assert.equal(clearStep(cell(14,row),cell(15,row)),[7,13,20].includes(row),row);
  }
  for (const row of [7,13,20]) {
    assert.ok(clearStep(cell(15,row),cell(16,row)));
    assert.equal(clearStep(cell(15,row),cell(15,row+1)),false);
    assert.equal(clearStep(cell(15,row),cell(15,row-1)),false);
  }
});

check('建筑、围栏、育苗田和灯柱不可进入，窄障碍也封锁相邻路段',()=>{
  for (const [x,y] of [[8,5],[21,3],[24,13],[26,16],[37,19],[23,6],[35,2],[36,11]]) {
    assert.equal(passable(x,y),false,[x,y]);
    assert.ok(reachable(closestPassable(x,y)));
  }
  const from=cell(35,10);
  const to=cell(36,10);
  assert.ok(reachable(from)&&reachable(to));
  assert.equal(clearStep(from,to),false);
  assert.ok(findPath(from,to).length>1);
});
console.log(count+' checks passed');
