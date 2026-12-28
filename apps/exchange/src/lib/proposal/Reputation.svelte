<script lang="ts">
	// @ts-nocheck: widget code moved as-is from the proposal page
	import { onMount } from 'svelte';
	onMount(() => {
const el=id=>document.getElementById(id);
const fmt=(n,d=0)=>n.toLocaleString('en-US',{minimumFractionDigits:d,maximumFractionDigits:d});
const sig=n=>Number(n.toPrecision(3)).toLocaleString('en-US',{maximumSignificantDigits:3});
const scores=[['On time',97],['Steady prices',82],['Honest reports',100],['Room to grow',75],['Few problems',90],['Helpfulness',88]];
el('meters').innerHTML=scores.map(([k,v])=>`<div class="meter"><span>${k}</span><i><span style="width:${v}%"></span></i><b>${v}</b></div>`).join('')+'<div class="meter" style="border-top:1px solid var(--line);margin-top:6px;padding-top:10px"><span style="font-weight:600">Overall score</span><i><span style="width:89%"></span></i><b>89</b></div>';
		return () => {};
	});
</script>

<!-- Moved from docs/proposal.html (#reputation). -->
<section class="band" id="reputation">
  <div class="wrap g2">
    <div>
      <h2>Every country gets a public report card</h2>
      <p>Anyone can see how each member behaves. Most of the score comes from things JEX measures itself, so it can't be faked:</p>
      <ul>
        <li><b>On time:</b> how often payments and deals finish when they should</li>
        <li><b>Steady prices:</b> how much the currency's price jumps around</li>
        <li><b>Honest reports:</b> whether money reports and balances match what we see</li>
        <li><b>Room to grow:</b> how much of its trading limit the country is using (Trusted countries have none)</li>
        <li><b>Problems:</b> brakes, suspensions and complaints that turned out to be true</li>
        <li><b>Helpfulness:</b> how fast the country answers problems</li>
      </ul>
      <p>Each currency's page also shows who holds it, like "62% held abroad is owned by 3 accounts", and every trade by its central bank.</p>
      <p><b>Nothing is ever erased.</b> Every problem gets a number, a date, the decision, and the country's side of the story. JEX publishes a daily fingerprint of the record so anyone can prove it was never secretly changed.</p>
    </div>
    <div>
      <div class="score" aria-label="Sample report card">
        <div class="top"><h3 style="margin:0">Nation A</h3><span class="pill">Member level</span></div>
        <div id="meters"></div>
        <p class="note" style="margin:12px 0 0">Problems on record: 1 (a price brake in March, cleared after 6 hours). Member for 7 months. Made-up example.</p>
      </div>
      <h3 style="margin-top:24px">A better score unlocks more</h3>
      <div class="scroll">
        <table class="stack">
          <thead><tr><th>Level</th><th>How you get there</th><th>Daily limit</th><th>Trading limit (paid-in CWU)</th></tr></thead>
          <tbody>
            <tr><td data-l="Level">Probation</td><td data-l="How">Moved down after warnings</td><td data-l="Daily limit">2%</td><td data-l="Trading limit">10,000 CWU</td></tr>
            <tr><td data-l="Level">Member</td><td data-l="How">Just joined</td><td data-l="Daily limit">10%</td><td data-l="Trading limit">100,000 CWU</td></tr>
            <tr><td data-l="Level">Trusted</td><td data-l="How">12 months, high score</td><td data-l="Daily limit">20%</td><td data-l="Trading limit">No limit</td></tr>
            <tr><td data-l="Level">Suspended</td><td data-l="How">Flagged for a serious problem</td><td data-l="Daily limit">Paused</td><td data-l="Trading limit">Buying paused</td></tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</section>
