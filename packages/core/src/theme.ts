/**
 * Nation branding for the hosted banking app and console.
 *
 * Each central bank picks its own colours, font, shape, logo and wording. The app turns
 * a validated theme into CSS custom properties. Nations never supply raw CSS, HTML or
 * scripts: every value is checked here, so a theme can't break the page, hide safety
 * screens or be used for phishing.
 *
 * Locked regardless of theme (rendered by JEX, not themable): swap/deal confirmation
 * screens, price-impact and risk warnings, trust badges, fees, the JEX footer.
 */

export const FONTS = {
	inter: '"Inter", system-ui, sans-serif',
	'space-grotesk': '"Space Grotesk", system-ui, sans-serif',
	'ibm-plex-sans': '"IBM Plex Sans", system-ui, sans-serif',
	'source-serif': '"Source Serif 4", Georgia, serif',
	merriweather: '"Merriweather", Georgia, serif',
	'noto-sans': '"Noto Sans", system-ui, sans-serif',
	system: 'system-ui, sans-serif'
} as const;
export type FontKey = keyof typeof FONTS;

export const RADII = { square: '2px', rounded: '10px', soft: '18px' } as const;
export type RadiusKey = keyof typeof RADII;

export const DENSITIES = { compact: '0.75', comfortable: '1' } as const;
export type DensityKey = keyof typeof DENSITIES;

export const LAYOUTS = ['sidebar', 'top-nav'] as const;
export type LayoutKey = (typeof LAYOUTS)[number];

export interface Palette {
	/** Main brand colour: buttons, active menu items. */
	primary: string;
	/** Text drawn on top of `primary`. */
	onPrimary: string;
	background: string;
	surface: string;
	ink: string;
	/** Secondary highlight: links, charts. */
	accent: string;
}

export interface NationTheme {
	displayName: string;
	/** Short line under the bank name, optional. */
	tagline?: string;
	light: Palette;
	/** Optional dark palette; when missing, only the light palette is used. */
	dark?: Palette;
	headingFont: FontKey;
	bodyFont: FontKey;
	radius: RadiusKey;
	density: DensityKey;
	layout: LayoutKey;
	/** Storage path of an uploaded logo (PNG/SVG, checked on upload). */
	logoPath?: string;
	currencySymbol: string;
	symbolPosition: 'before' | 'after';
	/** BCP 47 locale for number and date formatting, e.g. "en-GB". */
	locale: string;
	/** Labels a nation may rename, e.g. { checking: "Everyday account" }. */
	labels?: Partial<Record<LabelKey, string>>;
}

export const LABEL_KEYS = ['checking', 'savings', 'business', 'wallets', 'sendAbroad', 'swap', 'dealBoard'] as const;
export type LabelKey = (typeof LABEL_KEYS)[number];

export const DEFAULT_THEME: NationTheme = {
	displayName: 'National Bank',
	light: { primary: '#0b0c0c', onPrimary: '#ffffff', background: '#ffffff', surface: '#f5f7f6', ink: '#0b0c0c', accent: '#0a7a45' },
	dark: { primary: '#b8f5d0', onPrimary: '#0b0c0c', background: '#0b0c0c', surface: '#141716', ink: '#f2f4f3', accent: '#7fe8ad' },
	headingFont: 'space-grotesk',
	bodyFont: 'inter',
	radius: 'rounded',
	density: 'comfortable',
	layout: 'sidebar',
	currencySymbol: '¤',
	symbolPosition: 'before',
	locale: 'en-US'
};

const HEX = /^#[0-9a-f]{6}$/i;

function luminance(hex: string): number {
	const ch = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
	const [r, g, b] = ch.map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
	return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/** WCAG contrast ratio between two #rrggbb colours (1 to 21). */
export function contrast(a: string, b: string): number {
	const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
	return (hi + 0.05) / (lo + 0.05);
}

const MIN_TEXT = 4.5;
const MIN_UI = 3;

function checkPalette(p: Palette | undefined, name: string, errors: string[]): void {
	if (!p || typeof p !== 'object') {
		errors.push(`${name}: missing colours`);
		return;
	}
	const keys: (keyof Palette)[] = ['primary', 'onPrimary', 'background', 'surface', 'ink', 'accent'];
	const bad = keys.filter((k) => typeof p[k] !== 'string' || !HEX.test(p[k]));
	for (const k of bad) errors.push(`${name}.${k}: use a colour like #1a2b3c`);
	if (bad.length) return;
	if (contrast(p.ink, p.background) < MIN_TEXT) errors.push(`${name}: text is too hard to read on the background`);
	if (contrast(p.ink, p.surface) < MIN_TEXT) errors.push(`${name}: text is too hard to read on panels`);
	if (contrast(p.onPrimary, p.primary) < MIN_TEXT) errors.push(`${name}: button text is too hard to read`);
	if (contrast(p.accent, p.background) < MIN_UI) errors.push(`${name}: accent colour doesn't stand out from the background`);
}

const SAFE_TEXT = /^[^<>{}`\\]*$/;

function checkText(v: unknown, name: string, max: number, errors: string[], required = true): void {
	if (v === undefined && !required) return;
	if (typeof v !== 'string' || !v.trim()) errors.push(`${name}: required`);
	else if (v.length > max) errors.push(`${name}: at most ${max} characters`);
	else if (!SAFE_TEXT.test(v)) errors.push(`${name}: can't contain < > { } \` or \\`);
}

/** Returns a list of problems in plain words; an empty list means the theme can be saved. */
export function validateTheme(t: NationTheme): string[] {
	const errors: string[] = [];
	checkText(t.displayName, 'Bank name', 60, errors);
	checkText(t.tagline, 'Tagline', 100, errors, false);
	checkText(t.currencySymbol, 'Currency symbol', 4, errors);
	checkPalette(t.light, 'Light colours', errors);
	if (t.dark !== undefined) checkPalette(t.dark, 'Dark colours', errors);
	if (!(t.headingFont in FONTS)) errors.push('Heading font: choose one from the list');
	if (!(t.bodyFont in FONTS)) errors.push('Body font: choose one from the list');
	if (!(t.radius in RADII)) errors.push('Corner shape: choose square, rounded or soft');
	if (!(t.density in DENSITIES)) errors.push('Spacing: choose compact or comfortable');
	if (!LAYOUTS.includes(t.layout)) errors.push('Layout: choose sidebar or top-nav');
	if (t.symbolPosition !== 'before' && t.symbolPosition !== 'after') errors.push('Symbol position: before or after');
	try {
		new Intl.NumberFormat(t.locale);
	} catch {
		errors.push('Number format: unknown locale');
	}
	if (t.logoPath !== undefined && !/^[a-z0-9/_-]+\.(png|svg|webp)$/i.test(t.logoPath)) errors.push('Logo: upload a PNG, SVG or WebP');
	for (const [k, v] of Object.entries(t.labels ?? {})) {
		if (!(LABEL_KEYS as readonly string[]).includes(k)) errors.push(`Label "${k}" can't be renamed`);
		else checkText(v, `Label "${k}"`, 30, errors);
	}
	return errors;
}

function paletteVars(p: Palette): string {
	return [
		`--n-primary:${p.primary}`,
		`--n-on-primary:${p.onPrimary}`,
		`--n-bg:${p.background}`,
		`--n-surface:${p.surface}`,
		`--n-ink:${p.ink}`,
		`--n-accent:${p.accent}`
	].join(';');
}

/** CSS for a validated theme. Throws if the theme is invalid, so bad values never reach a page. */
export function themeToCss(t: NationTheme, selector = ':root'): string {
	const errors = validateTheme(t);
	if (errors.length) throw new Error('invalid theme: ' + errors.join('; '));
	const shared = [
		`--n-font-heading:${FONTS[t.headingFont]}`,
		`--n-font-body:${FONTS[t.bodyFont]}`,
		`--n-radius:${RADII[t.radius]}`,
		`--n-density:${DENSITIES[t.density]}`
	].join(';');
	let css = `${selector}{${shared};${paletteVars(t.light)}}`;
	if (t.dark) css += `@media (prefers-color-scheme:dark){${selector}{${paletteVars(t.dark)}}}`;
	return css;
}

export function label(t: NationTheme, key: LabelKey, fallback: string): string {
	return t.labels?.[key] ?? fallback;
}

/** Format an amount in minor units with the nation's symbol, position and locale. */
export function formatMoney(t: NationTheme, minor: bigint, decimals: number): string {
	const neg = minor < 0n;
	const abs = neg ? -minor : minor;
	const scale = 10n ** BigInt(decimals);
	const whole = new Intl.NumberFormat(t.locale).format(abs / scale);
	const frac = decimals ? new Intl.NumberFormat(t.locale, { minimumFractionDigits: 1 }).format(1.5).charAt(1) + (abs % scale).toString().padStart(decimals, '0') : '';
	const num = whole + frac;
	const body = t.symbolPosition === 'before' ? `${t.currencySymbol}${num}` : `${num} ${t.currencySymbol}`;
	return neg ? `−${body}` : body;
}
