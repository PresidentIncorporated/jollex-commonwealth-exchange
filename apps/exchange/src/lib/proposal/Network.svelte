<script lang="ts">
	// @ts-nocheck: widget code moved as-is from the proposal page
	import { onMount } from 'svelte';
	onMount(() => {
const el=id=>document.getElementById(id);
const fmt=(n,d=0)=>n.toLocaleString('en-US',{minimumFractionDigits:d,maximumFractionDigits:d});
const sig=n=>Number(n.toPrecision(3)).toLocaleString('en-US',{maximumSignificantDigits:3});
const net=el('net'),ns=net.querySelector('svg');
const nodes=['Jollaria','Nation A','Nation B','Nation C','Nation D','Nation E'];
const drawNet=()=>{
  const W=net.clientWidth,H=net.clientHeight,cx=W/2,cy=H/2,small=W<520;
  const rx=Math.min(W/2-(small?60:110),360),ry=H/2-48,hr=small?44:58;
  let s='';
  const pts=nodes.map((n,i)=>{const a=-Math.PI/2+i*2*Math.PI/nodes.length;return{n,x:cx+rx*Math.cos(a),y:cy+ry*Math.sin(a)}});
  pts.forEach(p=>{const dx=p.x-cx,dy=p.y-cy,d=Math.hypot(dx,dy);s+=`<line x1="${cx+dx/d*hr}" y1="${cy+dy/d*hr}" x2="${p.x-dx/d*30}" y2="${p.y-dy/d*30}" stroke="currentColor" stroke-width="2"/>`;
    s+=`<circle cx="${cx+dx*.55}" cy="${cy+dy*.55}" r="9" fill="var(--bg)" stroke="currentColor" stroke-width="2"/>`});
  s+=`<circle cx="${cx}" cy="${cy}" r="${hr}" fill="currentColor"/><text x="${cx}" y="${cy-4}" text-anchor="middle" fill="var(--mint)" style="stroke:none;font:700 ${small?18:22}px 'Space Grotesk',sans-serif">JEX</text><text x="${cx}" y="${cy+16}" text-anchor="middle" fill="var(--mint)" style="stroke:none;font-size:12px">Exchange</text>`;
  pts.forEach(p=>{s+=`<rect x="${p.x-28}" y="${p.y-20}" width="56" height="40" rx="8" fill="var(--bg)" stroke="currentColor" stroke-width="2"/><text x="${p.x}" y="${p.y+5}" text-anchor="middle" fill="currentColor" style="stroke:none;font:700 13px 'Space Grotesk',sans-serif">Bank</text>`;
    s+=`<text x="${p.x}" y="${p.y>=cy?p.y+40:p.y-30}" text-anchor="middle" fill="currentColor">${p.n}</text>`});
  if(!small){const a=-Math.PI/2+2*Math.PI/6;s+=`<text x="${cx+rx*.55*Math.cos(a)+4}" y="${cy+ry*.55*Math.sin(a)+28}" fill="currentColor" style="stroke:none;font-size:13px">one jar per currency</text>`}
  ns.innerHTML=s;
};
const ro1=new ResizeObserver(drawNet);ro1.observe(net);
		return () => {ro1.disconnect();};
	});
</script>

<!-- Moved from docs/proposal.html (#network). -->
<section class="band mint" aria-label="Network diagram">
  <div class="wrap">
    <div class="fig" id="net" role="img" aria-label="Diagram: each member country's bank connects to one JEX exchange in the middle. Each currency has one jar at the exchange."><svg></svg></div>
    <p class="note" style="color:inherit;margin:8px 0 0">Every country connects once, to the middle. JEX has an account at every member's bank. "Nation A" to "Nation E" are made-up examples.</p>
  </div>
</section>
