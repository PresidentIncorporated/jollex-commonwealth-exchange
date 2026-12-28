import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
	CWU_SCALE,
	CWU_TOTAL_SUPPLY,
	sellCurrency,
	buyCurrency,
	quoteCrossSwap,
	quoteLeastInput,
	withdrawableCwu,
	cwuFloor,
	paidInCwu,
	type Pool
} from '../src/amm.ts';
import { formatAddress, parseAddress, checkDigits } from '../src/address.ts';
import { TIER_RULES, remainingTradingRoom, withinTradingLimit } from '../src/tiers.ts';
import { DEFAULT_THEME, validateTheme, themeToCss, contrast, formatMoney, type NationTheme } from '../src/theme.ts';

const cwu = (n: number) => BigInt(n) * CWU_SCALE;

// 1,000,000 EXC (0 decimals) and 2,000 CWU: price 0.002 CWU per EXC.
const fresh: Pool = { currencyReserve: 1_000_000n, cwuReserve: cwu(2000), startingCwu: cwu(2000), feeBps: 30 };

test('supply cap is one billion CWU', () => {
	assert.equal(CWU_TOTAL_SUPPLY, 1_000_000_000_000_000n);
});

test('the floor is 75% of the starting CWU', () => {
	assert.equal(cwuFloor(cwu(2000)), cwu(1500));
	assert.equal(cwuFloor(3n), 3n, 'the release rounds down, so the floor rounds up');
	assert.equal(withdrawableCwu(fresh), cwu(500));
});

test('dumping into a fresh pool pays at most 25% of its starting CWU', () => {
	const r = sellCurrency(fresh, 1_000_000_000n);
	assert.equal(r.capped, true);
	assert.equal(r.amountOut, cwu(500));
	assert.ok(r.amountIn < 1_000_000_000n, 'capped seller is only charged what the payout needs');
	assert.equal(r.pool.cwuReserve, cwuFloor(fresh.startingCwu));
	assert.equal(withdrawableCwu(r.pool), 0n);
	const again = sellCurrency(r.pool, 1_000n);
	assert.equal(again.amountOut, 0n);
	assert.equal(again.amountIn, 0n);
});

test('a small first sale into a fresh pool goes through', () => {
	const r = sellCurrency(fresh, 1_000n);
	assert.equal(r.capped, false);
	assert.ok(r.amountOut > 0n);
});

test('buying adds withdrawable CWU on top of the release', () => {
	const bought = buyCurrency(fresh, cwu(300));
	assert.equal(withdrawableCwu(bought.pool), cwu(800));
	assert.equal(paidInCwu(bought.pool), cwu(300));
	const dump = sellCurrency(bought.pool, 1_000_000_000n);
	assert.equal(dump.capped, true);
	assert.equal(dump.amountOut, cwu(800));
	assert.equal(dump.pool.cwuReserve, cwuFloor(fresh.startingCwu));
	assert.equal(paidInCwu(dump.pool), 0n);
});

test('uncapped sale matches the constant-product formula and keeps k from falling', () => {
	const pool: Pool = { ...fresh, startingCwu: 0n };
	const r = sellCurrency(pool, 100_000n);
	// 2000 * 99,700 / 1,099,700 = 181.322... CWU
	assert.equal(r.amountOut, 181_322_178n);
	assert.equal(r.capped, false);
	const kBefore = pool.currencyReserve * pool.cwuReserve;
	const kAfter = r.pool.currencyReserve * r.pool.cwuReserve;
	assert.ok(kAfter >= kBefore);
});

test('cross swap A -> CWU -> B', () => {
	const a: Pool = { currencyReserve: 1_000_000n, cwuReserve: cwu(3000), startingCwu: cwu(2000), feeBps: 30 };
	const b: Pool = { currencyReserve: 500_000n, cwuReserve: cwu(5000), startingCwu: cwu(5000), feeBps: 30 };
	const q = quoteCrossSwap(a, b, 10_000n);
	assert.equal(q.capped, false);
	assert.ok(q.amountOut > 0n);
	assert.equal(q.to.amountIn, q.from.amountOut);
});

test('at 0% fee from set size, swapping there and back restores both jars exactly', () => {
	const jar = (whole: bigint, decimals: bigint): Pool => ({ currencyReserve: whole * 10n ** decimals, setCurrency: whole * 10n ** decimals, cwuReserve: cwu(Number(whole)), startingCwu: cwu(Number(whole)), feeBps: 0 });
	let tested = 0;
	for (const [sa, da, sb, db] of [[20_000n, 2n, 500_000n, 0n], [500_000n, 0n, 20_000n, 2n], [1_000_000n, 0n, 1_000_000n, 0n], [3_000n, 6n, 777_777n, 2n]] as const) {
		const a = jar(sa, da), b = jar(sb, db);
		for (const whole of [1n, 2n, 5n, 37n, 99n, 100n, 101n, 499n]) {
			let go;
			try { go = quoteLeastInput(a, b, whole * 10n ** da); } catch { continue; } // too small to pay anything
			tested++;
			if (go.amountOut === 0n) continue;
			assert.ok(go.from.amountIn <= whole * 10n ** da);
			assert.equal(quoteCrossSwap(a, b, go.from.amountIn).amountOut, go.amountOut);
			const back = quoteLeastInput(go.to.pool, go.from.pool, go.amountOut);
			assert.equal(back.from.amountIn, go.amountOut);
			assert.equal(back.amountOut, go.from.amountIn, `${whole} of ${sa}/${sb}`);
			assert.deepEqual([back.from.pool, back.to.pool], [b, a]);
		}
	}
	assert.ok(tested > 20);
});

test('no run of swaps takes value out of the jars', () => {
	let seed = 7;
	const rnd = (n: number) => (seed = (seed * 48271) % 2147483647) % n;
	for (let run = 0; run < 150; run++) {
		const fee = run % 3 ? 0 : 30;
		const mk = (whole: number, d: number): Pool => ({ currencyReserve: BigInt(whole * 10 ** d), setCurrency: BigInt(whole * 10 ** d), cwuReserve: cwu(whole), startingCwu: cwu(whole), feeBps: fee });
		const jars = [mk(1000 + rnd(50_000), rnd(3)), mk(1000 + rnd(50_000), rnd(3)), mk(1000 + rnd(50_000), rnd(3))];
		const total = jars.reduce((t, j) => t + j.cwuReserve, 0n);
		for (let i = 0; i < 60; i++) {
			const f = rnd(3), t = (f + 1 + rnd(2)) % 3;
			// Often try to bring a jar back to its set size, where the exact restore applies.
			const gap = jars[f].setCurrency! - jars[f].currencyReserve;
			const amt = gap > 0n && rnd(2) ? gap : BigInt(1 + rnd(30_000));
			let q;
			try { q = quoteLeastInput(jars[f], jars[t], amt); } catch { continue; }
			if (q.amountOut <= 0n) continue;
			jars[f] = q.from.pool; jars[t] = q.to.pool;
			for (const j of jars) assert.ok(j.currencyReserve * j.cwuReserve >= j.setCurrency! * j.startingCwu, 'k never falls below the start');
			assert.equal(jars.reduce((s, j) => s + j.cwuReserve, 0n), total, 'CWU only moves between jars');
		}
	}
});

test('rejects bad pools and amounts', () => {
	assert.throws(() => sellCurrency({ ...fresh, startingCwu: cwu(3000) }, 1n));
	assert.doesNotThrow(() => sellCurrency({ ...fresh, startingCwu: cwu(2600) }, 1n), 'below start but above the floor is fine');
	assert.throws(() => buyCurrency(fresh, 0n));
	assert.throws(() => sellCurrency({ ...fresh, feeBps: 10_000 }, 1n));
});

test('addresses round-trip and catch typos', () => {
	const addr = formatAddress('xa', 'cb', '0000123456');
	assert.match(addr, /^XA-CB-0000123456-\d{2}$/);
	assert.deepEqual(parseAddress(addr), { nation: 'XA', bank: 'CB', number: '0000123456' });
	assert.equal(parseAddress(' ' + addr.toLowerCase() + ' ')?.number, '0000123456');
	assert.equal(parseAddress(addr.replace('0000123456', '0000123457')), null, 'one wrong digit');
	assert.equal(parseAddress(addr.replace('0000123456', '0000124356')), null, 'swapped digits');
	assert.equal(parseAddress('XA-CB-12-00'), null);
	const long = formatAddress('abcde', 'cb', '0000123456');
	assert.deepEqual(parseAddress(long), { nation: 'ABCDE', bank: 'CB', number: '0000123456' });
	assert.throws(() => formatAddress('abcdef', 'cb', '0000123456'), 'country codes stop at 5 letters');
	assert.equal(checkDigits('XA', 'CB', '0000123456').length, 2);
});

test('default theme is valid and produces CSS variables', () => {
	assert.deepEqual(validateTheme(DEFAULT_THEME), []);
	const css = themeToCss(DEFAULT_THEME);
	assert.match(css, /--n-primary:#0b0c0c/);
	assert.match(css, /prefers-color-scheme:dark/);
});

test('theme validation blocks unreadable colours and injection', () => {
	const bad: NationTheme = {
		...DEFAULT_THEME,
		displayName: '<script>alert(1)</script>',
		light: { ...DEFAULT_THEME.light, ink: '#fefefe' },
		headingFont: 'comic' as never,
		labels: { checking: 'Everyday', hacked: 'x' } as never
	};
	const errors = validateTheme(bad);
	assert.ok(errors.some((e) => e.startsWith('Bank name')));
	assert.ok(errors.some((e) => e.includes('too hard to read')));
	assert.ok(errors.some((e) => e.startsWith('Heading font')));
	assert.ok(errors.some((e) => e.includes('"hacked"')));
	assert.throws(() => themeToCss(bad));
	assert.ok(contrast('#000000', '#ffffff') > 20);
});

test('money formatting follows the nation theme', () => {
	const t: NationTheme = { ...DEFAULT_THEME, currencySymbol: 'Ɉ', symbolPosition: 'before', locale: 'en-US' };
	assert.equal(formatMoney(t, 123456789n, 2), 'Ɉ1,234,567.89');
	const de: NationTheme = { ...t, currencySymbol: 'K', symbolPosition: 'after', locale: 'de-DE' };
	assert.equal(formatMoney(de, -150n, 2), '−1,50 K');
	assert.equal(formatMoney(t, 5000n, 0), 'Ɉ5,000');
});

test('tier trading limits: 10k / 100k CWU, trusted has no limit, suspended has no room', () => {
	assert.equal(TIER_RULES.probation.tradingLimit, 10_000n * CWU_SCALE);
	assert.equal(TIER_RULES.member.tradingLimit, 100_000n * CWU_SCALE);
	assert.equal(TIER_RULES.trusted.tradingLimit, null);
	assert.equal(remainingTradingRoom('trusted', 5_000_000n * CWU_SCALE), null);
	assert.equal(withinTradingLimit('trusted', 900_000_000n * CWU_SCALE), true);
	assert.equal(withinTradingLimit('member', 100_000n * CWU_SCALE), true);
	assert.equal(withinTradingLimit('member', 100_000n * CWU_SCALE + 1n), false);
	assert.equal(withinTradingLimit('suspended', 1n), false);
	assert.equal(remainingTradingRoom('probation', 4_000n * CWU_SCALE), 6_000n * CWU_SCALE);
	assert.equal(remainingTradingRoom('probation', 12_000n * CWU_SCALE), 0n);
	assert.equal(remainingTradingRoom('suspended', 0n), 0n);
});

test('every theme preset passes the theme checks, light and dark', async () => {
	const { THEME_PRESETS, applyPreset } = await import('../src/presets.ts');
	assert.ok(THEME_PRESETS.length >= 12);
	assert.equal(new Set(THEME_PRESETS.map((p) => p.name)).size, THEME_PRESETS.length, 'names are unique');
	for (const p of THEME_PRESETS) {
		const t = applyPreset({ ...DEFAULT_THEME, displayName: 'Bank of Test', labels: { checking: 'Everyday' } }, p);
		assert.deepEqual(validateTheme(t), [], p.name);
		assert.ok(t.dark, `${p.name} has a dark palette`);
		assert.equal(t.displayName, 'Bank of Test', 'keeps the bank name');
		assert.equal(t.labels?.checking, 'Everyday', 'keeps renamed labels');
	}
});
