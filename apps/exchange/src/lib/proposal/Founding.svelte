<script lang="ts">
	/** Heading level for the title: 1 on the Join tab, 2 inside the signed-in Info page. */
	let { level = 1 }: { level?: 1 | 2 } = $props();
</script>

<!-- Moved from docs/proposal.html (#join). -->
<section class="band mint" id="join">
  <div class="wrap g2">
    <div>
      <svelte:element this={`h${level}`}>Be a founding member</svelte:element>
      <p>We are looking for a small group of founding countries. Founders help write the Charter that every later member follows, and hold the Governing Council seats, which appoint the Membership Committee.</p>
    </div>
    <div>
      <h3>The application asks for</h3>
      <ul style="margin:0">
        <li>Your country's name and currency</li>
        <li>Hosted (use our software) or connected (plug in your own)</li>
        <li>About how many citizens would use it</li>
        <li>Which rules you would change</li>
      </ul>
      <p style="margin-top:1em"><a class="btn" href="/apply">Apply to join</a></p>
    </div>
  </div>
</section>
