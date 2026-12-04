// Run with: node tests/heartbeat.test.cjs [directory containing index.html]
// Drive the actual UI scripts with a deterministic animation clock and inspect
// the SVG attributes/text they emit. Visual appearance is checked in a browser.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const site = process.argv[2] || path.join(__dirname, '..', 'dist');

function fixture(reducedMotion = false) {
  const ids = new Map(), frames = new Map(), events = {};
  let frameId = 0, now = 0;
  class Element {
    children = [];
    attributes = {};
    dataset = {};
    events = {};
    textContent = '';
    innerHTML = '';
    className = '';
    style = {setProperty(name, value) { this[name] = value; }};
    classList = {toggle: (name, on) => {
      const values = new Set(this.className.split(/\s+/).filter(Boolean));
      if (on) values.add(name); else values.delete(name);
      this.className = [...values].join(' ');
    }};
    set id(key) { ids.set(key, this); }
    setAttribute(key, value) {
      this.attributes[key] = String(value);
      if (key === 'class') this.className = String(value);
    }
    getAttribute(key) { return this.attributes[key]; }
    append(...nodes) { this.children.push(...nodes); }
    replaceChildren(...nodes) { this.children = nodes; }
    addEventListener(type, callback) { this.events[type] = callback; }
  }
  const document = {
    documentElement: new Element(), hidden:false,
    createElement: () => new Element(), createElementNS: () => new Element(),
    getElementById: id => ids.get(id),
    addEventListener: (name, fn) => { events[name] = fn; }
  };
  const read = name => fs.readFileSync(path.join(site, name), 'utf8');
  for (const match of read('index.html').matchAll(/\bid="([^"]+)"/g)) ids.set(match[1], new Element());
  const context = vm.createContext({document, performance:{now: () => now},
    matchMedia: () => ({matches: reducedMotion, addEventListener() {}}),
    requestAnimationFrame: fn => { frames.set(++frameId, fn); return frameId; },
    cancelAnimationFrame: id => frames.delete(id)
  });
  context.window = context;
  for (const file of ['engine.js', 'studio.js']) vm.runInContext(read(file), context, {filename:file});
  function tick(ms = 10) {
    now += ms;
    const scheduled = [...frames.values()];
    frames.clear();
    for (const fn of scheduled) fn(now);
  }
  function descendants(node) { return node.children.flatMap(child => [child, ...descendants(child)]); }
  const byClass = (nodes, cls) => nodes.find(n => n.className.split(' ').includes(cls));
  const boardObjects = descendants(ids.get('board'));
  const pes = boardObjects.filter(n => n.className.split(' ').includes('pe'));
  assert.equal(pes.length, 16);
  const cells = pes.map(pe => {
    const children = descendants(pe);
    const shell = byClass(children, 'pe-pulse'), sum = byClass(children, 'pe-sum');
    assert.ok(shell && sum, 'Each PE must expose its pulsing group and visible accumulator');
    return {
      scale: () => Number(/scale\(([^, )]+)/.exec(shell.getAttribute('transform') || '')?.[1] || 1),
      value: () => Number(sum.textContent),
      select: () => pe.events.click()
    };
  });
  const el = id => ids.get(id);
  const value = id => String(el(id).textContent);
  const control = (id, event, newValue) => {
    const node = el(id);
    if (newValue !== undefined) node.value = String(newValue);
    (node['on'+event] || node.events[event])({target:node});
  };
  const packets = boardObjects.filter(n => n.getAttribute('aria-hidden') === 'true');
  const wires = boardObjects.filter(n => /^wire-[ab]$/.test(n.className));
  return {el, cells, packets, wires, value, tick, control, click:id => control(id,'click'),
    cycle:() => parseInt(el('cycle').innerHTML || value('cycle'),10),
    high:() => /1/.test(value('largeClk')), busy:() => frames.size > 0,
    hide() { document.hidden = true; events.visibilitychange(); document.hidden = false; }
  };
}

function until(ui, predicate, limit = 10000) {
  for (let elapsed=0; elapsed<=limit; elapsed+=10) {
    if (predicate()) return;
    ui.tick();
  }
  assert.fail('Timed out waiting for clock/animation state');
}

function checkRun(period, reducedMotion = false) {
  const ui = fixture(reducedMotion);
  ui.control('preset','change','rect');
  ui.control('period','input',period);
  ui.cells[5].select(); // PE[1][1]
  ui.click('play');
  const a=[[1,2,3],[4,5,6]], b=[[7,8],[9,10],[11,12]];
  const sums=Array(16).fill(0);
  for (let edge=1; edge<=10; edge++) {
    until(ui,() => ui.cycle()===edge && ui.high());
    const maxima=Array(16).fill(1), revealed=Array(16).fill(false), returned=Array(16).fill(false);
    const next=sums.map((old,index)=>{
      const i=index>>2, j=index%4, k=edge-1-i-j;
      return old+(a[i]?.[k]||0)*(b[k]?.[j]||0);
    });
    let highDuration=0;
    while (ui.high()) {
      assert.equal(ui.cycle(),edge);
      ui.cells.forEach((cell,index)=>{
        const size=cell.scale(), value=cell.value(), before=sums[index], after=next[index];
        const k=edge-1-(index>>2)-(index%4), active=k>=0 && k<4;
        maxima[index]=Math.max(maxima[index],size);
        if (!active || reducedMotion) assert.equal(size,1);
        if (size>1.001) assert.equal(value,before,'expanded PE must show the old sum');
        if (maxima[index]>1.04 && Math.abs(size-1)<0.00001 && value===before) returned[index]=true;
        if (value!==before) {
          assert.equal(value,after);
          assert.equal(size,1,'PE must return to its original size before revealing the sum');
          if (!reducedMotion) assert.ok(returned[index],'old value should survive the return to resting size');
          revealed[index]=true;
        }
        if (revealed[index]) assert.equal(value,after,'no rollback while high');
      });
      assert.equal(Number(ui.value('acc')),ui.cells[5].value(),'probe and PE show the same sum');
      highDuration+=10;
      assert.ok(highDuration<=period*1000,'pulse overflowed its clock period');
      ui.tick();
    }
    assert.ok(Math.abs(highDuration-period*500)<=20,'high duration matches 50% duty cycle');
    ui.cells.forEach((cell,index)=>{
      const k=edge-1-(index>>2)-(index%4);
      if (!reducedMotion && k>=0 && k<4) assert.ok(maxima[index]>1.1,'valid zero terms also beat');
      if (next[index]!==sums[index]) assert.ok(revealed[index],'new sum must be legible before falling edge');
      assert.equal(cell.value(),next[index]);
    });
    sums.splice(0,16,...next);
  }
  until(ui,()=>!ui.busy());
  assert.equal(ui.cycle(),11);
  assert.deepEqual(ui.el('mat2').children.map(c=>Number(c.textContent)),[58,64,0,0,139,154,0,0,0,0,0,0,0,0,0,0]);
  console.log('PASS all 64 PE beats and rectangular output, period='+period+'s, reduced motion='+reducedMotion);
}

for (const period of [0.6,1.4,3]) checkRun(period);
checkRun(0.6,true);

function checkControls() {
  const ui=fixture();
  ui.control('preset','change','rect');
  ui.control('period','input',0.6);
  ui.click('play');
  until(ui,()=>ui.cells[0].scale()>1.08);
  const snapshot=()=>[ui.cycle(),ui.high(),ui.cells[0].scale(),ui.cells[0].value(),ui.value('acc')];
  const held=snapshot();
  ui.click('play'); // pause in the middle of expansion
  ui.tick(4000);
  assert.deepEqual(snapshot(),held);
  ui.control('period','input',3);
  assert.deepEqual(snapshot(),held);
  ui.click('play');
  until(ui,()=>ui.cells[0].value()===7);
  ui.hide();
  const background=snapshot();
  ui.tick(10000);
  assert.deepEqual(snapshot(),background);
  ui.click('reset');
  assert.deepEqual(snapshot(),[0,false,1,0,'0']);
  ui.control('period','input',0.6);
  ui.click('step');
  until(ui,()=>!ui.busy());
  assert.deepEqual(snapshot(),[1,true,1,0,'0']);
  ui.click('step');
  until(ui,()=>ui.cells[0].scale()>1.1);
  assert.equal(ui.cells[0].value(),0);
  until(ui,()=>!ui.busy());
  assert.deepEqual(snapshot(),[1,false,1,7,'7']);
  ui.click('step');
  ui.click('step');
  ui.click('step');
  until(ui,()=>!ui.busy());
  assert.equal(ui.cycle(),3);
  assert.equal(ui.high(),true);
  ui.click('play');
  until(ui,()=>ui.cells[0].scale()>1.05);
  ui.click('reset');
  ui.tick(5000);
  assert.deepEqual(snapshot(),[0,false,1,0,'0']);
  console.log('PASS pause, change speed, resume, background pause, half-step, queued steps and reset');
}
checkControls();

// E0 sends A[0,0] right and B[0,0] down. Both packets must already be
// waiting at the receiving end while CLK is still low, before PE00 expands.
const transfer = fixture();
transfer.control('period','input',0.6);
transfer.control('preset','change','rect');
transfer.click('play');
const firstPosition = transfer.packets.slice(0,2).map(p => p.getAttribute('transform'));
for (let i=0;i<29;i++) transfer.tick();
assert.equal(transfer.high(),false);
for (const [i,n] of [1,7].entries()) {
  const packet=transfer.packets[i], end=transfer.wires[i].attributes;
  assert.equal(Number(packet.children[1].textContent),n);
  assert.notEqual(packet.getAttribute('transform'),firstPosition[i]);
  assert.equal(packet.getAttribute('transform'),`translate(${end.x2} ${end.y2})`);
}
assert.equal(transfer.cells[0].scale(),1);
assert.equal(transfer.cells[0].value(),0);
until(transfer,()=>transfer.high());
assert.equal(transfer.value('inA'),'1');
assert.equal(transfer.value('inB'),'7');
console.log('PASS both operands at their input ports before E1, before the PE expands');

// A lower screen refresh rate may quantize an edge to the next displayed
// frame. It must not accumulate error and slow the whole demonstration down.
for (const hz of [15,24,60]) {
  const ui=fixture(), frameMs=1000/hz, totalMs=11*600;
  ui.control('period','input',0.6);
  ui.control('preset','change','max');
  ui.click('play');
  ui.tick(0);
  let elapsed=0, previousHalf=0;
  const beats=Array.from({length:11},()=>({expanded:false,rested:false,revealed:false}));
  while (ui.busy() && elapsed<2*totalMs) {
    ui.tick(frameMs);
    elapsed+=frameMs;
    const half=2*ui.cycle()-(ui.high()?1:0);
    assert.ok(half===previousHalf || half===previousHalf+1, 'display skipped a half-cycle');
    if (half!==previousHalf) {
      assert.ok(Math.abs(elapsed-half*300)<=2*frameMs+1,
        `${hz} Hz, half-cycle ${half}: edge appeared at ${elapsed.toFixed(0)} ms`);
      previousHalf=half;
    }
    // Follow one participating PE on every diagonal wave, including E10.
    const e=ui.cycle();
    if (ui.high() && e<=10) {
      const i=Math.min(3,e-1), j=Math.min(3,e-1-i), k=e-1-i-j;
      const cell=ui.cells[4*i+j], beat=beats[e];
      if (cell.scale()>1.01) {
        assert.equal(cell.value(),65025*k);
        beat.expanded=true;
      }
      if (beat.expanded && cell.scale()===1 && cell.value()===65025*k) beat.rested=true;
      if (cell.value()===65025*(k+1)) {
        assert.ok(beat.rested,`${hz} Hz E${e}: new sum appeared before a resting frame`);
        beat.revealed=true;
      }
    }
  }
  assert.equal(previousHalf,22);
  for (let e=1; e<=10; e++) assert.ok(beats[e].revealed,
    `${hz} Hz E${e}: pulse did not finish on-screen while high; ${JSON.stringify(beats[e])}`);
  assert.ok(!ui.busy() && Math.abs(elapsed-totalMs)<=2*frameMs+1);
  console.log(`PASS ${hz} Hz: all 22 half-cycles in ${elapsed.toFixed(1)} ms (target 6600)`);
}
