<script lang="ts">
	// @ts-nocheck: widget code moved as-is from the proposal page
	import { onMount } from 'svelte';
	onMount(() => {
const el=id=>document.getElementById(id);
const fmt=(n,d=0)=>n.toLocaleString('en-US',{minimumFractionDigits:d,maximumFractionDigits:d});
const sig=n=>Number(n.toPrecision(3)).toLocaleString('en-US',{maximumSignificantDigits:3});
const P0=0.002,FEE=0.003;let dir='sell';
const st={depth:2000,size:100000,paid:300};
const plot=el('plot'),ps=plot.querySelector('svg');
let cur=null;
const calc=()=>{
  const y=st.depth,x=y/P0,N=st.size;let nx,ny,got,unit,sold=N,capped=false;
  if(dir==='sell'){
    // Same rule as sellCurrency in @jex/core: if the payout would exceed paid-in CWU,
    // sell only the EXC needed to pay that out and give the rest back.
    const d=N*(1-FEE),full=y*d/(x+d),lim=Math.min(st.paid,y);got=full;
    if(full>lim){capped=true;got=lim;sold=lim>0?Math.min(N,(lim*x/(y-lim))/(1-FEE)):0}
    nx=x+sold;ny=y-got;unit='CWU'}
  else{const spend=N*P0,d=spend*(1-FEE);got=x*d/(y+d);ny=y+spend;nx=x-got;unit='EXC'}
  const np=ny/nx,chg=(np/P0-1)*100,slip=sold>0?(1-got/(dir==='sell'?sold*P0:N))*100:0;
  el('depthO').textContent=fmt(y)+' CWU + '+fmt(x)+' EXC';
  el('sizeO').textContent=dir==='sell'?'sell '+fmt(N)+' EXC':'spend '+fmt(N*P0)+' CWU';
  el('paidO').textContent=fmt(st.paid)+' CWU';
  el('get').textContent=(unit==='CWU'?fmt(got,2):fmt(got))+' '+unit;
  el('np').textContent=sig(np)+' CWU per EXC';
  el('chg').textContent=(chg>0?'+':'')+chg.toFixed(1)+'%';
  el('slip').textContent=Math.max(0,slip).toFixed(1)+'%';
  el('cap').textContent=capped?(st.paid===0?'Stopped: no real buyers have put CWU in, so a seller gets nothing.':'Limited: only '+fmt(sold)+' of your '+fmt(N)+' EXC could be sold, because a seller can only take out the '+fmt(st.paid)+' CWU real buyers put in. The other '+fmt(N-sold)+' EXC stay with you.'):'';
  cur={x,y,nx,ny};drawPlot();
};
const drawPlot=()=>{
  if(!cur)return;const W=plot.clientWidth,H=plot.clientHeight,m={l:W<520?44:64,r:20,t:24,b:44};
  const k=cur.x*cur.y,xmax=Math.max(cur.x,cur.nx)*1.3,xmin=Math.min(cur.x,cur.nx)*.6;
  const ymax=k/xmin,X=v=>m.l+(v-xmin)/(xmax-xmin)*(W-m.l-m.r),Y=v=>m.t+(1-v/ymax)*(H-m.t-m.b);
  let d='';for(let i=0;i<=80;i++){const v=xmin+(xmax-xmin)*i/80;d+=(i?'L':'M')+X(v).toFixed(1)+','+Y(k/v).toFixed(1)}
  let s=`<line x1="${m.l}" y1="${H-m.b}" x2="${W-m.r}" y2="${H-m.b}" stroke="var(--line)"/><line x1="${m.l}" y1="${m.t}" x2="${m.l}" y2="${H-m.b}" stroke="var(--line)"/>`;
  s+=`<path d="${d}" fill="none" stroke="var(--ink2)" stroke-width="2"/>`;
  s+=`<line x1="${X(cur.x)}" y1="${Y(cur.y)}" x2="${X(cur.nx)}" y2="${Y(cur.ny)}" stroke="var(--acc)" stroke-width="3"/>`;
  s+=`<circle cx="${X(cur.x)}" cy="${Y(cur.y)}" r="7" fill="var(--bg)" stroke="var(--ink)" stroke-width="2.5"/><circle cx="${X(cur.nx)}" cy="${Y(cur.ny)}" r="7" fill="var(--acc)"/>`;
  const up=cur.ny>cur.y,lx=(v,y,t,dy)=>`<text x="${X(v)+12}" y="${Y(y)+dy}" fill="var(--ink)">${t}</text>`;
  s+=lx(cur.x,cur.y,'Before',up?18:-10)+lx(cur.nx,cur.ny,'After',up?-10:18);
  s+=`<text x="${W-m.r}" y="${H-12}" text-anchor="end" fill="var(--ink2)">EXC in the jar →</text>`;
  s+=`<text x="${m.l-8}" y="${m.t-8}" fill="var(--ink2)">CWU in the jar</text>`;
  s+=`<text x="${W-m.r}" y="${m.t+14}" text-anchor="end" fill="var(--ink2)">x × y stays the same</text>`;
  ps.innerHTML=s;
};
const ro2=new ResizeObserver(drawPlot);ro2.observe(plot);
const setDir=v=>{dir=v;el('sell').setAttribute('aria-pressed',v==='sell');el('buy').setAttribute('aria-pressed',v==='buy');calc()};
el('sell').addEventListener('click',()=>setDir('sell'));
el('buy').addEventListener('click',()=>setDir('buy'));
// Paid-in CWU is part of the jar's CWU, so it can't be more than the jar holds.
const syncPaid=()=>{const p=el('paid');p.max=st.depth;if(st.paid>st.depth){st.paid=st.depth;p.value=st.depth}};
for(const k of ['depth','size','paid'])el(k).addEventListener('input',e=>{st[k]=+e.target.value;syncPaid();calc()});
el('reset').addEventListener('click',()=>{Object.assign(st,{depth:2000,size:100000,paid:300});el('depth').value=2000;el('size').value=100000;el('paid').value=300;syncPaid();setDir('sell')});
syncPaid();calc();
		return () => {ro2.disconnect();};
	});
</script>

<!-- Moved from docs/proposal.html (#rates). -->
<section class="band" id="rates">
  <div class="wrap">
    <h2>Prices go up and down with supply and demand, all by themselves</h2>
    <div class="g2">
      <div>
        <p>Each country's jar holds two kinds of coins: that country's money and CWU. The price is simple: <b>the CWU in the jar divided by the money in the jar.</b></p>
        <p>When lots of people <b>sell</b> a currency, the jar fills up with it, so the price goes <b>down</b>. When lots of people <b>buy</b> it, the price goes <b>up</b>. Nobody has to set prices by hand.</p>
      </div>
      <div>
        <p>The jar has one rule: its two piles multiplied together stay the same (x × y = k). The jar can always trade, but a big trade moves the price more than a small one. A bigger jar moves less.</p>
        <p>Two countries that trade a lot can also open a <b>direct jar</b> between their two currencies. The app always picks the cheapest route: direct jar, the CWU route, or a deal from the deal board.</p>
      </div>
    </div>
    <div class="calc" style="margin-top:12px">
      <div class="card ctl">
        <h3>Try a jar</h3>
        <p class="note">Made-up currency EXC. Starting price 0.002 CWU for each EXC. Fee 0.3%.</p>
        <div class="seg" role="group" aria-label="Trade direction"><button id="sell" aria-pressed="true">Sell EXC</button><button id="buy" aria-pressed="false">Buy EXC</button></div>
        <label for="depth">Jar size <output id="depthO"></output></label>
        <input type="range" id="depth" min="500" max="20000" step="500" value="2000">
        <label for="size">Trade size <output id="sizeO"></output></label>
        <input type="range" id="size" min="10000" max="500000" step="10000" value="100000">
        <label for="paid">Paid-in CWU (put in by real buyers) <output id="paidO"></output></label>
        <input type="range" id="paid" min="0" max="2000" step="50" value="300">
        <div class="res">
          <div><span>You get</span><b class="big" id="get"></b></div>
          <div><span>New price</span><b id="np"></b></div>
          <div><span>Price change</span><b id="chg"></b></div>
          <div><span>Lost to a big trade</span><b id="slip"></b></div>
        </div>
        <p id="cap" aria-live="polite"></p>
        <button class="btn" id="reset">Reset</button>
      </div>
      <div class="plot" id="plot" role="img" aria-label="Curve of the jar's two piles, with the trade moving the jar from one point to another"><svg></svg></div>
    </div>
    <p class="note" style="margin-top:12px">Fees stay inside the jars, so jars slowly grow and prices get steadier. Try setting paid-in CWU to 0 and selling: you get nothing. That's the first safety rule.</p>
  </div>
</section>
