<!-- Moved from docs/proposal.html (#joining). -->
<section class="band" id="joining" style="border-top:1px solid var(--line)">
  <div class="wrap">
    <h2>Joining, step by step: what happens when a new country is approved</h2>
    <p>Here is the whole journey for a made-up country, <b>Aurelia</b>, whose money is the <b>Aurel (AUR)</b>. No country has to pay a deposit to join.</p>
    <div class="g2" style="margin-top:20px">
      <ol class="steps">
        <li><div><b>Approved</b>The Membership Committee checks Aurelia (a real government, citizens, some history, and a member who vouches for it) and says yes. Aurelia starts as a <b>Member</b>.</div></li>
        <li><div><b>Set up the bank</b>Aurelia picks <b>hosted</b> (it uses JEX's banking software) or <b>connected</b> (it plugs in its own). Either way, Aurelia's central bank opens one account for JEX, which holds only Aurels.</div></li>
        <li><div><b>Fund JEX's account</b>Aurelia's central bank moves the jar's money into JEX's account there. JEX checks the account holds <b>exactly</b> what its books say, every time.</div></li>
        <li><div><b>Fill the jar, 1:1</b>The jar gets <b>100,000 AUR</b> and the Commonwealth Reserve adds <b>100,000 CWU</b>. Every jar opens at 1 unit = 1 CWU; trading moves the price from there. Aurelia pays no CWU and no deposit.</div></li>
        <li><div><b>Most of the starting CWU is locked</b>75,000 of those CWU never leave the jar. Up to <b>25,000</b> (a quarter) can be paid to sellers, so the first swaps can happen. If Aurelia dumps newly printed Aurels on day one, it gets at most that quarter, and its trading limit and the insurance fund cover it.</div></li>
        <li><div><b>First trade</b>Alice in Jollaria starts a swap of <b>1,000 Jollars</b> and pays them into JEX's account at the Jollar Central Bank with her swap's reference. The Jollar jar turns them into about <b>987 CWU</b>, and the Aurel jar turns those into about <b>975 AUR</b>, which JEX pays into her account at Aurelia's central bank. The 987 CWU is now "paid-in" CWU in Aurelia's jar.</div></li>
        <li><div><b>Selling back</b>When someone sells Aurels, they can take out paid-in CWU plus what's left of the quarter, never the locked 75,000.</div></li>
        <li><div><b>The limit keeps it safe</b>As a Member, buyers can put in at most <b>100,000 CWU</b>. When the jar reaches that, buying Aurels pauses until Aurelia moves up a level. So even if Aurelia cheated, the loss has a ceiling, and the insurance fund would pay those people back.</div></li>
        <li><div><b>Growing up</b>After 12 months with a high score, Aurelia becomes <b>Trusted</b>, with no trading limit: any amount can be traded. It may also leave an optional bond to move up sooner. A country with warnings can be moved down to <b>Probation</b> (10,000 CWU).</div></li>
        <li><div><b>Leaving</b>Aurelia can leave with 30 days' notice. Anyone holding Aurels gets time to swap them back first. Then the starting CWU goes back to the Reserve, the leftover Aurels go back to Aurelia's central bank, and any optional bond is returned.</div></li>
      </ol>
      <div>
        <div class="card">
          <h3>Aurelia's jar on day one</h3>
          <div class="scroll">
            <table class="stack">
              <thead><tr><th>What</th><th>Amount</th></tr></thead>
              <tbody>
                <tr><td data-l="What">Aurels (from Aurelia's central bank)</td><td data-l="Amount">100,000 AUR</td></tr>
                <tr><td data-l="What">Starting CWU (from the Reserve)</td><td data-l="Amount">100,000 CWU</td></tr>
                <tr><td data-l="What">Locked for good</td><td data-l="Amount">75,000 CWU</td></tr>
                <tr><td data-l="What">Starting price</td><td data-l="Amount">1 CWU for 1 AUR</td></tr>
                <tr><td data-l="What">Sellers can take now</td><td data-l="Amount">25,000 CWU</td></tr>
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
