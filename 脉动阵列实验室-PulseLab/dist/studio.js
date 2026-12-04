"use strict";
(() => {
  const $ = id => document.getElementById(id);
  const NS = "http://www.w3.org/2000/svg";
  const green = "#8be3b7", coral = "#ffac90";
  const examples = {
    square: [[[1,2,3,4],[2,1,0,3],[0,3,2,1],[4,0,1,2]], [[2,1,0,3],[1,3,2,0],[4,0,1,2],[0,2,3,1]]],
    rect: [[[1,2,3],[4,5,6]], [[7,8],[9,10],[11,12]]],
    identity: [[[2,3,5,7],[11,13,17,19],[23,29,31,37],[41,43,47,53]], [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]],
    max: Array.from({length:2}, () => Array.from({length:4}, () => Array(4).fill(255)))
  };
  let inputs=examples.square, model=PulseArray.create(...inputs), t=0, high=false;
  let playing=false, finished=false, fraction=0, lastTime=null, raf=0, period=1.4, selected=[0,0];
  let stepTarget=null, carry=0;
  const motionPreference=globalThis.matchMedia?.("(prefers-reduced-motion: reduce)");
  const pulseStart=.10, pulsePeak=.32, pulseEnd=.66, revealAt=.76;
  const isPulsingEdge=()=>high && t>=1 && t<=10;
  const valuePending=()=>isPulsingEdge() && fraction<revealAt;
  const halfIndex=()=>2*t-(high?1:0);
  const board=$("board"), wave=$("wave"), nodes=[], wires=[];
  const sx=j=>114+j*137, sy=i=>103+i*85, w=89, h=55;
  function svg(tag, attrs, parent, label) {
    const el=document.createElementNS(NS,tag);
    for (const [key,value] of Object.entries(attrs)) el.setAttribute(key,value);
    if (label!==undefined) el.textContent=label;
    parent.append(el);return el;
  }
  function txt(parent,x,y,label,attrs={}) { return svg("text",{x,y,...attrs},parent,label); }
  function addWire(x1,y1,x2,y2,type,i,j,port) {
    svg("line",{x1,y1,x2,y2,"class":"wire-"+type,"stroke-width":1.7,"marker-end":"url(#arrow-"+type+")"},wiresLayer);
    const pkt=svg("g",{"aria-hidden":true},packetLayer);
    svg("rect",{x:-10,y:-7.5,width:20,height:15,rx:5,fill:type==="a"?"#173c2e":"#45291e",stroke:type==="a"?green:coral,"stroke-width":.9},pkt);
    const ptxt=txt(pkt,0,3.5,"",{"text-anchor":"middle","font-size":10.5,"font-weight":"bold",fill:type==="a"?green:coral});
    wires.push({x1,y1,x2,y2,type,i,j,port,pkt,ptxt,value:null});
  }
  const defs=svg("defs",{},board);
  for (const [key,color] of [["a","#689781"],["b","#a47d66"]]) {
    const arrow=svg("marker",{id:"arrow-"+key,viewBox:"0 0 8 8",refX:6,refY:4,markerWidth:4,markerHeight:4,orient:"auto"},defs);
    svg("path",{d:"M0 0 7 4 0 8z",fill:color},arrow);
  }
  const wiresLayer=svg("g",{},board), packetLayer=svg("g",{},board), cellsLayer=svg("g",{},board), portsLayer=svg("g",{},board);
  const portCaption=txt(portsLayer,13,24,"送往 E1",{"class":"lane-name"});
  const portsA=[],portsB=[];
  for(let p=0;p<4;p++){
    const x=sx(p)+w/2,y=sy(p);
    txt(portsLayer,x,15,"B · 列"+p,{"text-anchor":"middle",fill:coral,"font-size":12});
    svg("rect",{x:x-17,y:20,width:34,height:19,rx:5,stroke:"#684737",fill:"#27221e"},portsLayer);
    portsB.push(txt(portsLayer,x,34,"—",{"class":"port-txt",fill:coral,"text-anchor":"middle"}));
    txt(portsLayer,35,y-15,"A · 行"+p,{"text-anchor":"middle",fill:green,"font-size":12});
    svg("rect",{x:16,y:y-10,width:38,height:20,rx:5,stroke:"#365e49",fill:"#1d2921"},portsLayer);
    portsA.push(txt(portsLayer,35,y+5,"—",{"class":"port-txt",fill:green,"text-anchor":"middle"}));
    addWire(56,y,sx(0)-3,y,"a",p,0,true);addWire(x,42,x,sy(0)-h/2-3,"b",0,p,true);
  }
  for(let i=0;i<4;i++)for(let j=0;j<4;j++){
    const x=sx(j),y=sy(i);
    if(j<3)addWire(x+w+2,y,sx(j+1)-3,y,"a",i,j,false);
    if(i<3)addWire(x+w/2,y+h/2+2,x+w/2,sy(i+1)-h/2-3,"b",i,j,false);
    const g=svg("g",{class:"pe",role:"button",tabindex:0,"aria-label":"查看 PE "+i+j+" 的寄存器",transform:"translate("+x+" "+(y-h/2)+")"},cellsLayer);
    const pulse=svg("g",{class:"pe-pulse"},g);
    svg("rect",{class:"pe-body",width:w,height:h,rx:8},pulse);
    txt(pulse,9,17,"PE "+i+j,{class:"pe-name"});svg("circle",{cx:w-10,cy:12,r:2.6,class:"pe-mark"},pulse);
    const sum=txt(pulse,9,43,"0",{class:"pe-sum"});
    const choose=()=>{selected=[i,j];render();};
    g.addEventListener("click",choose);
    g.addEventListener("keydown",e=>{if(e.key==="Enter"||e.key===" "){e.preventDefault();choose();}});
    nodes.push({i,j,g,pulse,sum});
  }
  const f=()=>model.frames[t];
  function makeInputs(){
    $("matrices").replaceChildren();
    for(const [p,name] of ["A","B","C"].entries()){
      const box=document.createElement("div");box.className="matrix-box";
      const title=document.createElement("div");title.className="mat-name";
      const letter=document.createElement("b");letter.textContent=name;const desc=document.createElement("span");
      desc.textContent=p===0?model.m+" × "+model.k+" 输入":p===1?model.k+" × "+model.n+" 输入":model.m+" × "+model.n+" 输出";
      title.append(letter,desc);const grid=document.createElement("div");grid.className="matrix-grid";grid.id="mat"+p;
      for(let i=0;i<4;i++)for(let j=0;j<4;j++){
        const el=document.createElement("span");
        const inside=p===0?(i<model.m&&j<model.k):p===1?(i<model.k&&j<model.n):(i<model.m&&j<model.n);
        if(!inside)el.className="pad";el.dataset.inside=String(inside);
        el.textContent=p===0?model.A[i][j]:p===1?model.B[i][j]:"·";grid.append(el);
      }
      box.append(title,grid);$("matrices").append(box);
    }
    $("dims").textContent=model.m+"×"+model.k+" 乘 "+model.k+"×"+model.n+" → "+model.m+"×"+model.n+"。显示补零后的 4×4；C 在 E11 锁存后显示。";
  }
  function render(){
    const frame=f(), shown=model.frames[valuePending()?t-1:t];
    const cell=frame.cells[selected[0]][selected[1]], shownCell=shown.cells[selected[0]][selected[1]];
    const receivingEdge=high?t:t+1;
    const incoming=receivingEdge<=10?model.frames[receivingEdge]:null;
    const sender=incoming?model.frames[receivingEdge-1]:null;
    $("cycle").innerHTML=String(t).padStart(2,"0")+" <i>/ 11</i>";
    $("active").innerHTML=String(frame.active).padStart(2,"0")+" <i>/ 16</i>";
    $("total").innerHTML=String(shown.macTotal).padStart(2,"0")+" <i>/ 64</i>";
    $("status").textContent=finished?"已完成":playing?(stepTarget===null?"运行中":"单步播放中"):(t||fraction||high)?"已暂停":"就绪";
    $("status").classList.toggle("running",playing);
    $("play").innerHTML='<svg><use href="#i-'+(playing?"pause":"play")+'"/></svg><span>'+(playing?"暂停":finished?"重播":(t||fraction)?"继续":"开始")+"</span>";
    $("step").disabled=finished;
    $("largeClk").textContent=high?"CLK 1":"CLK 0";
    portCaption.textContent=incoming?(high?"采样 E":"送往 E")+receivingEdge:"入口空闲";
    portsA.forEach((el,i)=>el.textContent=incoming?.left[i]??"—");
    portsB.forEach((el,j)=>el.textContent=incoming?.top[j]??"—");
    for(const wire of wires){
      const {type,i,j}=wire;
      wire.value=wire.port?(type==="a"?incoming?.left[i]:incoming?.top[j]):sender?.cells[i][j][type];
      wire.pkt.style.display=wire.value==null?"none":"";
      if(wire.value!=null)wire.ptxt.textContent=wire.value;
    }
    for(const {i,j,g,sum} of nodes){
      const c=frame.cells[i][j], visible=shown.cells[i][j], sel=i===selected[0]&&j===selected[1];
      g.setAttribute("class","pe"+(c.k!==null?" live":"")+(visible.count===4?" done":"")+(sel?" selected sel-halo":""));
      g.setAttribute("aria-pressed",sel);sum.textContent=visible.sum;
    }
    $("selected").textContent="PE "+selected.join("");$("coordinate").textContent="第 "+(selected[0]+1)+" 行 · 第 "+(selected[1]+1)+" 列";
    $("inA").textContent=cell.a??"—";$("inB").textContent=cell.b??"—";$("acc").textContent=shownCell.sum;
    $("equation").textContent=cell.k!==null?cell.prev+" + "+cell.a+" × "+cell.b+" = "+(valuePending()?"…":cell.sum):cell.count===4?"4 项点积已完成":"等待有效操作数";
    $("opCount").textContent=shownCell.count+" / 4";
    const terms=model.frames.slice(0,shown.t+1).map(fr=>({t:fr.t,c:fr.cells[selected[0]][selected[1]]})).filter(v=>v.c.k!==null);
    $("history").innerHTML=[0,1,2,3].map(k=>{const z=terms.find(v=>v.c.k===k);return '<li class="'+(z?"real":"")+'"><span class="history-k">k='+k+'</span><span>'+(z?z.c.a+" × "+z.c.b+" = "+z.c.product:"—")+"</span><time>"+(z?"E"+z.t:cell.k===k?"已采样":"待采样")+"</time></li>";}).join("");
    const arrival=1+selected[0]+selected[1];
    $("arrival").textContent="本单元在 E"+arrival+"～E"+(arrival+3)+" 累加。A 从左侧进入，B 从上方进入，结果保存在本地。";
    [...$("mat0").children].forEach((el,index)=>el.classList.toggle("aNow",cell.k!==null&&index===4*selected[0]+cell.k));
    [...$("mat1").children].forEach((el,index)=>el.classList.toggle("bNow",cell.k!==null&&index===4*cell.k+selected[1]));
    [...$("mat2").children].forEach((el,index)=>{const i=Math.floor(index/4),j=index%4,inside=el.dataset.inside==="true";el.textContent=t===11?frame.cells[i][j].sum:"·";el.className=(!inside?"pad ":"")+(i===selected[0]&&j===selected[1]?"pos ":"")+(t===11&&inside?"ready":"");});
    drawTime();
  }
  const smooth=x=>x*x*(3-2*x);
  function pulseStrength(phase){
    if(phase<=pulseStart || phase>=pulseEnd)return 0;
    if(phase<pulsePeak)return smooth((phase-pulseStart)/(pulsePeak-pulseStart));
    return 1-smooth((phase-pulsePeak)/(pulseEnd-pulsePeak));
  }
  function moveTokens(){
    const ratio=high?1:smooth(Math.min(1,fraction/.86));
    const progress=(motionPreference?.matches && !high) ? .55 : ratio;
    for(const wire of wires)if(wire.value!=null){
      const x=wire.x1+(wire.x2-wire.x1)*progress,y=wire.y1+(wire.y2-wire.y1)*progress;
      wire.pkt.setAttribute("transform","translate("+x+" "+y+")");
    }
    packetLayer.style.opacity=high?String(Math.max(0,1-fraction/.24)):"1";
    let stage="transfer", label="操作数向下一拍传递";
    if(isPulsingEdge()){
      if(fraction<pulseStart){stage="sample";label="已采样，准备搏动";}
      else if(fraction<pulsePeak){stage="expand";label="单元舒张";}
      else if(fraction<pulseEnd){stage="return";label="单元回缩";}
      else if(fraction<revealAt){stage="settled";label="回缩完成";}
      else{stage="reveal";label="新累加值已显示";}
    }else if(t===11){stage="latched";label="结果已锁存";}
    else if(t===10){stage="settled";label="点积完成，等待锁存";}
    else if(fraction>=.86){label="操作数到位，等待采样";}
    const intensity=isPulsingEdge() && !motionPreference?.matches ? pulseStrength(fraction) : 0;
    const scale=1+.18*intensity;
    for(const {i,j,pulse} of nodes){
      const size=f().cells[i][j].k!==null?scale:1;
      pulse.setAttribute("transform","translate("+w/2+" "+h/2+") scale("+size+") translate("+(-w/2)+" "+(-h/2)+")");
    }
    board.style.setProperty("--beat",String(intensity));
    const phaseLabel=(high?"↑ 高电平 1":t?"↓ 低电平 0":"低电平 0")+" · "+label;
    if(board.dataset.phaseLabel!==phaseLabel){
      board.dataset.beatStage=stage;
      board.dataset.phaseLabel=phaseLabel;
      $("phase").textContent=phaseLabel;
    }
  }
  const waveGrid=svg("g",{},wave);
  [11,34].forEach((y,i)=>{txt(waveGrid,4,y+3,i?"0":"1",{fill:"#bdc7ba","font-family":"monospace","font-size":12});svg("line",{x1:19,x2:670,y1:y,y2:y,stroke:"#354237","stroke-dasharray":"3 6"},waveGrid);});
  const ticks=svg("g",{},wave);const path=svg("path",{fill:"none",stroke:coral,"stroke-width":2.4,"vector-effect":"non-scaling-stroke"},wave);
  const cursor=svg("line",{y1:3,y2:43,stroke:"#d4fb8e","stroke-width":1},wave);
  const point=svg("circle",{r:3.6,fill:"#d4fb8e"},wave);
  const visibleHalf=13, scale=47.5, left=24;
  const tickWindow=svg("clipPath",{id:"clock-tick-window"},wave);
  svg("rect",{x:19,y:0,width:650,height:56},tickWindow);
  ticks.setAttribute("clip-path","url(#clock-tick-window)");
  const tickStrip=svg("g",{},ticks);
  for(let edge=1;edge<=11;edge++){
    const x=left+(2*edge-1)*scale;
    svg("line",{x1:x,x2:x,y1:3,y2:40,stroke:"#314035"},tickStrip);
    txt(tickStrip,x+3,53,"E"+edge,{fill:"#b0bba9","font-size":10,"font-family":"monospace"});
  }
  function drawTime(){
    moveTokens();
    const completed=t===0?0:2*t-(high?1:0);
    const now=completed+(finished?0:fraction),origin=Math.max(0,now-visibleHalf),x=p=>left+(p-origin)*scale;
    const y=h=>h%2?11:34, from=Math.floor(origin);
    let d="M"+left+","+y(from);
    for(let q=from+1;q<=Math.floor(now);q++)d+=" H"+x(q)+" V"+y(q);
    d+=" H"+x(now);path.setAttribute("d",d);
    tickStrip.setAttribute("transform","translate("+(-origin*scale)+" 0)");
    cursor.setAttribute("x1",x(now));cursor.setAttribute("x2",x(now));point.setAttribute("cx",x(now));point.setAttribute("cy",high?11:34);
  }
  function edge(){
    fraction=0;
    if(high){high=false;finished=t===11;}
    else{t++;high=true;}
    if(finished || halfIndex()===stepTarget){
      playing=false;stepTarget=null;lastTime=null;carry=0;
    }
    render();
  }
  function animate(stamp){
    if(!playing)return;
    const pending=valuePending();
    const delta=lastTime===null?0:Math.max(0,(stamp-lastTime)/(period*500));
    lastTime=stamp;
    // Four frames per half-cycle leave room for arrival, expansion, return and reveal.
    const next=fraction+Math.min(delta,.25)+carry;
    let present=next;
    if(isPulsingEdge()){
      const skipsPeak=fraction<pulsePeak && next>pulsePeak &&
        Math.max(pulseStrength(fraction),pulseStrength(next))<.7;
      if(skipsPeak)present=pulsePeak;
      else if(fraction<pulseEnd && next>=revealAt)present=pulseEnd;
      else if(fraction<revealAt && next>=1-1e-9)present=revealAt;
    }
    // Carry time owed by a required visual landmark into the following frames.
    carry=next-present;
    fraction=present;
    if(fraction>=1-1e-9){
      carry+=Math.max(0,fraction-1);edge();
    }else if(pending!==valuePending()){render();}
    else{drawTime();}
    if(playing)raf=requestAnimationFrame(animate);
  }
  function start(){
    playing=true;lastTime=null;render();raf=requestAnimationFrame(animate);
  }
  function stop(){playing=false;stepTarget=null;carry=0;cancelAnimationFrame(raf);lastTime=null;render();}
  function reset(){
    cancelAnimationFrame(raf);playing=false;finished=false;t=0;high=false;fraction=0;lastTime=null;stepTarget=null;carry=0;render();
  }
  $("play").onclick=()=>{
    if(playing){stop();return;}if(finished)reset();start();
  };
  $("step").onclick=()=>{
    if(finished)return;
    stepTarget=Math.min(22,(stepTarget??halfIndex())+1);
    if(playing)render();else start();
  };
  $("reset").onclick=reset;
  $("period").oninput=e=>{period=Number(e.target.value);$("periodValue").textContent=period.toFixed(1)+" s";};
  document.addEventListener("visibilitychange",()=>{if(document.hidden&&playing)stop();});
  motionPreference?.addEventListener?.("change",drawTime);
  function load(pair){
    const updated=PulseArray.create(pair[0],pair[1]);inputs=pair;model=updated;makeInputs();reset();
  }
  $("preset").onchange=e=>{if(examples[e.target.value])load(examples[e.target.value]);};
  $("edit").onclick=()=>{if(playing)stop();$("editA").value=inputs[0].map(r=>r.join(", ")).join("\n");$("editB").value=inputs[1].map(r=>r.join(", ")).join("\n");$("inputError").textContent="";$("inputDialog").showModal();};
  $("cancel").onclick=()=>$("inputDialog").close();
  function parse(s,name){
    const rows=s.trim().split(/\r?\n/).map(line=>line.trim());
    if(rows.length>4||!rows[0])throw Error(name+" 需有 1～4 行。");
    const out=rows.map((line,i)=>{
      const entries=line.includes(",")||line.includes("，")?line.split(/[,，]/).map(v=>v.trim()):line.split(/\s+/);
      if(entries.length>4)throw Error(name+" 第 "+(i+1)+" 行超过 4 列。");
      return entries.map((v,j)=>{if(!/^\d+$/.test(v)||Number(v)>255)throw Error(name+" 第 "+(i+1)+" 行第 "+(j+1)+" 列需填 0～255 的整数。");return Number(v);});
    });
    if(out.some(r=>r.length!==out[0].length))throw Error(name+" 每一行都应有相同的列数。");
    return out;
  }
  $("inputForm").onsubmit=e=>{
    e.preventDefault();
    try{
      const a=parse($("editA").value,"A"),b=parse($("editB").value,"B");
      if(a[0].length!==b.length)throw Error("A 的列数必须等于 B 的行数。");
      load([a,b]);if(!$("preset").querySelector('[value="custom"]'))$("preset").add(new Option("自定义输入","custom"));
      $("preset").value="custom";$("inputDialog").close();
    }catch(err){$("inputError").textContent=err.message;}
  };
  makeInputs();render();
})();
