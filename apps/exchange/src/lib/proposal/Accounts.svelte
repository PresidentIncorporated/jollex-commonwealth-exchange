<script lang="ts">
	// @ts-nocheck: widget code moved as-is from the proposal page
	import { onMount } from 'svelte';
	onMount(() => {
const el=id=>document.getElementById(id);
const fmt=(n,d=0)=>n.toLocaleString('en-US',{minimumFractionDigits:d,maximumFractionDigits:d});
const sig=n=>Number(n.toPrecision(3)).toLocaleString('en-US',{maximumSignificantDigits:3});
const parts=[['B-coin jar',30000],['Deals on hold',4000],["Nation A citizens' wallets",12000],["Nation C citizens' wallets",3000],['Fees collected',1000]];
const tot=parts.reduce((a,p)=>a+p[1],0);
el('parts').innerHTML=parts.map(([k,v])=>`<div class="prow"><span>${k}</span><i><span style="width:${v/30000*100}%"></span></i><b>${fmt(v)}</b></div>`).join('')+`<div class="prow" style="border-top:1px solid var(--line);margin-top:6px;padding-top:10px"><span style="font-weight:600">Total B-coins</span><i style="background:none"></i><b>${fmt(tot)}</b></div>`;
		return () => {};
	});
</script>

<!-- Moved from docs/proposal.html (#accounts). -->
<section class="band" id="accounts">
  <div class="wrap g2">
    <div>
      <h2>JEX has one account at every member's bank</h2>
      <p>This is what makes the whole system work. JEX's account at Nation B's bank holds only B-coins. JEX's own records split it into parts, so it always knows whose money is whose.</p>
      <ul>
        <li><b>JEX never creates money.</b> It only moves money between its own accounts.</li>
        <li><b>Every few minutes,</b> each bank reports JEX's balance, and JEX checks it against its own records.</li>
        <li><b>Every day,</b> JEX publishes proof that what it holds matches what it owes, for every currency.</li>
        <li><b>A country can only take its own money.</b> Nation B can't touch A-coins or C-coins. Those are kept at other countries' banks.</li>
      </ul>
    </div>
    <div class="parts" aria-label="Example: JEX's account at Nation B's bank, split into parts">
      <h3>JEX's account at Nation B's bank</h3>
      <div id="parts"></div>
      <p class="note" style="margin:10px 0 0">Must equal Nation B's statement, checked every few minutes. Made-up numbers.</p>
    </div>
  </div>
</section>
