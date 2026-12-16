import type { NationTheme } from './theme.ts';

/**
 * Ready-made looks a central bank can start from in the branding studio, then adjust.
 * Each one only sets the look (colours, fonts, shape, spacing, menu); the bank keeps its
 * own name, tagline, currency symbol, number format and labels. Every preset must pass
 * validateTheme (checked in the tests), dark palette included.
 */
export interface ThemePreset {
	name: string;
	/** A few words for the picker. */
	about: string;
	look: Pick<NationTheme, 'light' | 'dark' | 'headingFont' | 'bodyFont' | 'radius' | 'density' | 'layout'>;
}

export const THEME_PRESETS: ThemePreset[] = [
	{
		name: 'JEX default',
		about: 'Black and green, clean and modern',
		look: {
			light: { primary: '#0b0c0c', onPrimary: '#ffffff', background: '#ffffff', surface: '#f5f7f6', ink: '#0b0c0c', accent: '#0a7a45' },
			dark: { primary: '#b8f5d0', onPrimary: '#0b0c0c', background: '#0b0c0c', surface: '#141716', ink: '#f2f4f3', accent: '#7fe8ad' },
			headingFont: 'space-grotesk',
			bodyFont: 'inter',
			radius: 'rounded',
			density: 'comfortable',
			layout: 'sidebar'
		}
	},
	{
		name: 'Forest',
		about: 'Deep green on warm paper, serif headings',
		look: {
			light: { primary: '#1f4d2b', onPrimary: '#ffffff', background: '#fbfaf5', surface: '#eef1e6', ink: '#14210f', accent: '#2f7a3b' },
			dark: { primary: '#9ed4a5', onPrimary: '#0e1a10', background: '#0e1410', surface: '#17201a', ink: '#e8efe6', accent: '#7cc98a' },
			headingFont: 'merriweather',
			bodyFont: 'noto-sans',
			radius: 'soft',
			density: 'comfortable',
			layout: 'sidebar'
		}
	},
	{
		name: 'Royal',
		about: 'Indigo and gold, formal and square',
		look: {
			light: { primary: '#2a1f6e', onPrimary: '#ffffff', background: '#ffffff', surface: '#f3f1fb', ink: '#151133', accent: '#8a5a00' },
			dark: { primary: '#c9c0ff', onPrimary: '#151133', background: '#110e24', surface: '#1b1734', ink: '#eeebff', accent: '#e0b44a' },
			headingFont: 'source-serif',
			bodyFont: 'ibm-plex-sans',
			radius: 'square',
			density: 'comfortable',
			layout: 'sidebar'
		}
	},
	{
		name: 'Harbour',
		about: 'Teal and signal red, menu across the top',
		look: {
			light: { primary: '#005f73', onPrimary: '#ffffff', background: '#ffffff', surface: '#eef6f7', ink: '#0b1f24', accent: '#ae2012' },
			dark: { primary: '#7fd3e3', onPrimary: '#06232a', background: '#071a1f', surface: '#0f262c', ink: '#e4f3f6', accent: '#ff8a7a' },
			headingFont: 'space-grotesk',
			bodyFont: 'inter',
			radius: 'rounded',
			density: 'comfortable',
			layout: 'top-nav'
		}
	},
	{
		name: 'Heritage',
		about: 'Navy, cream and crimson, like an old banknote',
		look: {
			light: { primary: '#1d3557', onPrimary: '#ffffff', background: '#fbf8f1', surface: '#f1ead9', ink: '#1b1b1b', accent: '#a4161a' },
			dark: { primary: '#b9cbe6', onPrimary: '#13233a', background: '#12161d', surface: '#1c222c', ink: '#f1ece0', accent: '#f08a8c' },
			headingFont: 'merriweather',
			bodyFont: 'source-serif',
			radius: 'square',
			density: 'comfortable',
			layout: 'sidebar'
		}
	},
	{
		name: 'Crimson',
		about: 'Rich red with copper, confident',
		look: {
			light: { primary: '#8b1e2d', onPrimary: '#ffffff', background: '#fffdfb', surface: '#f7efe9', ink: '#2a1214', accent: '#a8501a' },
			dark: { primary: '#f2a7b0', onPrimary: '#2a1214', background: '#170c0d', surface: '#231416', ink: '#f7e9e9', accent: '#f0a36b' },
			headingFont: 'source-serif',
			bodyFont: 'inter',
			radius: 'rounded',
			density: 'comfortable',
			layout: 'sidebar'
		}
	},
	{
		name: 'Desert',
		about: 'Sand, clay and terracotta, soft corners',
		look: {
			light: { primary: '#7a4a12', onPrimary: '#ffffff', background: '#fdf8f0', surface: '#f5ead8', ink: '#2b1d0e', accent: '#b04a2a' },
			dark: { primary: '#e9c48f', onPrimary: '#2b1d0e', background: '#18120b', surface: '#241b12', ink: '#f5ead8', accent: '#f09a75' },
			headingFont: 'merriweather',
			bodyFont: 'noto-sans',
			radius: 'soft',
			density: 'comfortable',
			layout: 'top-nav'
		}
	},
	{
		name: 'Tropical',
		about: 'Lagoon green and coral, bright and friendly',
		look: {
			light: { primary: '#00695c', onPrimary: '#ffffff', background: '#ffffff', surface: '#e9f6f3', ink: '#0d2420', accent: '#c8374d' },
			dark: { primary: '#7ee0cf', onPrimary: '#04231e', background: '#06191a', surface: '#0d2526', ink: '#e3f7f3', accent: '#ff8fa0' },
			headingFont: 'space-grotesk',
			bodyFont: 'inter',
			radius: 'soft',
			density: 'comfortable',
			layout: 'top-nav'
		}
	},
	{
		name: 'Ocean',
		about: 'Deep blue, calm and trustworthy',
		look: {
			light: { primary: '#0b3d91', onPrimary: '#ffffff', background: '#f6f9ff', surface: '#e8effb', ink: '#0a1733', accent: '#0062b8' },
			dark: { primary: '#8ab4ff', onPrimary: '#0a1733', background: '#0a1220', surface: '#121c2e', ink: '#e6edf9', accent: '#6fb1ff' },
			headingFont: 'ibm-plex-sans',
			bodyFont: 'ibm-plex-sans',
			radius: 'rounded',
			density: 'comfortable',
			layout: 'sidebar'
		}
	},
	{
		name: 'Glacier',
		about: 'Ice blue and cyan, light and airy',
		look: {
			light: { primary: '#0e7490', onPrimary: '#ffffff', background: '#f8fdff', surface: '#e6f4f8', ink: '#072a33', accent: '#0369a1' },
			dark: { primary: '#86dcef', onPrimary: '#072a33', background: '#061a20', surface: '#0c252d', ink: '#e2f6fb', accent: '#7cc8f5' },
			headingFont: 'space-grotesk',
			bodyFont: 'noto-sans',
			radius: 'soft',
			density: 'comfortable',
			layout: 'top-nav'
		}
	},
	{
		name: 'Alpine',
		about: 'Slate grey and steel blue, compact and businesslike',
		look: {
			light: { primary: '#33475b', onPrimary: '#ffffff', background: '#fafbfc', surface: '#eef1f4', ink: '#17202a', accent: '#2b6cb0' },
			dark: { primary: '#b5c7da', onPrimary: '#17202a', background: '#11161c', surface: '#1a212a', ink: '#e8edf2', accent: '#7fb3ea' },
			headingFont: 'ibm-plex-sans',
			bodyFont: 'ibm-plex-sans',
			radius: 'square',
			density: 'compact',
			layout: 'sidebar'
		}
	},
	{
		name: 'Sunrise',
		about: 'Burnt orange on warm white, energetic',
		look: {
			light: { primary: '#b93d0a', onPrimary: '#ffffff', background: '#fffaf5', surface: '#fdeee2', ink: '#2d1606', accent: '#9a3412' },
			dark: { primary: '#ffb58a', onPrimary: '#2d1606', background: '#1a0f08', surface: '#26170d', ink: '#fdeee2', accent: '#ffa36b' },
			headingFont: 'space-grotesk',
			bodyFont: 'noto-sans',
			radius: 'rounded',
			density: 'comfortable',
			layout: 'top-nav'
		}
	},
	{
		name: 'Lavender',
		about: 'Plum and rose, gentle and elegant',
		look: {
			light: { primary: '#5b3a8e', onPrimary: '#ffffff', background: '#fdfcff', surface: '#f1ecfa', ink: '#1e1430', accent: '#a8336f' },
			dark: { primary: '#d3bdf5', onPrimary: '#1e1430', background: '#140f1d', surface: '#1f182b', ink: '#f1ecfa', accent: '#f29ac6' },
			headingFont: 'source-serif',
			bodyFont: 'inter',
			radius: 'soft',
			density: 'comfortable',
			layout: 'sidebar'
		}
	},
	{
		name: 'Monochrome',
		about: 'Black, white and grey, nothing else',
		look: {
			light: { primary: '#111111', onPrimary: '#ffffff', background: '#ffffff', surface: '#f2f2f2', ink: '#111111', accent: '#555555' },
			dark: { primary: '#f2f2f2', onPrimary: '#111111', background: '#0d0d0d', surface: '#1a1a1a', ink: '#f2f2f2', accent: '#bdbdbd' },
			headingFont: 'system',
			bodyFont: 'system',
			radius: 'square',
			density: 'compact',
			layout: 'top-nav'
		}
	},
	{
		name: 'Midnight',
		about: 'Dark navy panels with gold, dark mode first',
		look: {
			light: { primary: '#14213d', onPrimary: '#fca311', background: '#ffffff', surface: '#eef0f5', ink: '#14213d', accent: '#9a6200' },
			dark: { primary: '#fca311', onPrimary: '#14213d', background: '#0b1222', surface: '#14213d', ink: '#f1f3f8', accent: '#fcc15a' },
			headingFont: 'space-grotesk',
			bodyFont: 'ibm-plex-sans',
			radius: 'rounded',
			density: 'comfortable',
			layout: 'sidebar'
		}
	}
];

/** A theme with a preset's look applied, keeping the bank's own name, symbol, format and labels. */
export function applyPreset(t: NationTheme, p: ThemePreset): NationTheme {
	return { ...t, ...structuredClone(p.look) };
}
