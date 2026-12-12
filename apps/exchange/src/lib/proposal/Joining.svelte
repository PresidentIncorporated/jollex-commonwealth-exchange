<!-- Moved from docs/proposal.html (#joining). -->
<section class="band" id="joining" style="border-top:1px solid var(--line)">
  <div class="wrap">
    <h2>Joining, step by step: what happens when a new country is approved</h2>
    <p>Here is the whole journey for a made-up country, <b>Aurelia</b>, whose money is the <b>Aurel (AUR)</b>. No country has to pay a deposit to join.</p>
    <div class="g2" style="margin-top:20px">
      <ol class="steps">
        <li><div><b>Approved</b>The Membership Committee checks Aurelia (a real government, citizens, some history, and a member who vouches for it) and says yes. Aurelia starts as a <b>Member</b>.</div></li>
        <li><div><b>Set up the bank</b>Aurelia picks <b>hosted</b> (it uses JEX's banking software) or <b>connected</b> (it plugs in its own). Either way, Aurelia's central bank opens one account for JEX, which holds only Aurels.</div></li>
        <li><div><b>Agree a starting price</b>Aurelia and the Membership Committee agree what one Aurel is worth to begin with, for example <b>0.1 CWU</b>.</div></li>
        <li><div><b>Fill the jar</b>Aurelia's central bank puts <b>500,000 AUR</b> into the jar. The Commonwealth Reserve adds <b>50,000 CWU</b>. 50,000 ÷ 500,000 = 0.1, so the price matches what was agreed. Aurelia pays no CWU and no deposit.</div></li>
        <li><div><b>The starting CWU is locked</b>Those 50,000 CWU never leave the jar. They are only there so trading can start. If Aurelia dumps newly printed Aurels on day one, it gets nothing.</div></li>
        <li><div><b>First trade</b>Alice in Jollaria swaps <b>1,000 Jollars</b>. The Jollar jar turns them into about <b>99.6 CWU</b>, and the Aurel jar turns those into about <b>991 AUR</b>, which land in her Aurel wallet. The 99.6 CWU is now "paid-in" CWU in Aurelia's jar.</div></li>
        <li><div><b>Selling back</b>When someone sells Aurels, they can only take out paid-in CWU, never the locked starting CWU.</div></li>
        <li><div><b>The limit keeps it safe</b>As a Member, buyers can put in at most <b>100,000 CWU</b>. When the jar reaches that, buying Aurels pauses until Aurelia moves up a level. So even if Aurelia cheated, the loss has a ceiling, and the insurance fund would pay those people back.</div></li>
        <li><div><b>Growing up</b>After 12 months with a high score, Aurelia becomes <b>Trusted</b> (1,000,000 CWU limit). It may also leave an optional bond to move up sooner. A country with warnings can be moved down to <b>Probation</b> (10,000 CWU).</div></li>
        <li><div><b>Leaving</b>Aurelia can leave with 30 days' notice. Anyone holding Aurels gets time to swap them back first. Then the starting CWU goes back to the Reserve, the leftover Aurels go back to Aurelia's central bank, and any optional bond is returned.</div></li>
      </ol>
      <div>
        <div class="card">
          <h3>Aurelia's jar on day one</h3>
          <div class="scroll">
            <table class="stack">
              <thead><tr><th>What</th><th>Amount</th></tr></thead>
              <tbody>
                <tr><td data-l="What">Aurels (from Aurelia's central bank)</td><td data-l="Amount">500,000 AUR</td></tr>
                <tr><td data-l="What">Starting CWU (from the Reserve, locked)</td><td data-l="Amount">50,000 CWU</td></tr>
                <tr><td data-l="What">Starting price</td><td data-l="Amount">0.1 CWU for 1 AUR</td></tr>
                <tr><td data-l="What">Paid-in CWU (sellers can take this)</td><td data-l="Amount">0 CWU</td></tr>
                <tr><td data-l="What">Trading limit as a Member</td><td data-l="Amount">100,000 CWU</td></tr>
              </tbody>
            </table>
          </div>
          <p class="note" style="margin:10px 0 0">The Jollar jar in the example holds 1,000,000 Jollars and 100,000 CWU. All numbers are made up. Fees of 0.3% are taken at each jar.</p>
        </div>
        <div class="card" style="margin-top:16px">
          <h3>Why no deposit?</h3>
          <p>Asking small countries to lock up lots of money before they can join would keep most of them out. Instead, the trading limit keeps the risk small at the start, and fees pay into an insurance fund that covers anyone hurt by a cheater.</p>
        </div>
      </div>
    </div>
  </div>
</section>
