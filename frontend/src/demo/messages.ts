/**
 * The demo catalog (Story 25.5): every sentence of the demo label and the Caregiver switcher. It is a catalog of its
 * own, imported only by the lazily loaded demo module, so a production build holds none of this copy. Same rules as
 * the main catalog: keys are stable `group.name` strings, text never sits in JSX, and every string passes the tone
 * check (demoMessages.test.ts).
 */
export const demoMessages = {
  // UX-DR138: shown in the shell on every screen while the demo identity is active. Text, never colour alone.
  'demo.label': 'Demo data',
  // UX-DR139: the Caregiver switcher in Settings.
  'demo.switcher.legend': 'Demo Caregiver',
  'demo.switcher.intro': 'Switch to see LittleSteps as another demo Caregiver. What is saved on this device is cleared when you switch.',
  'demo.switcher.switched': 'Now viewing as {name}.',
  'demo.switcher.failed': "Couldn't switch just now. Still viewing as {name}.",
} as const

export type DemoMessageKey = keyof typeof demoMessages

export function td(key: DemoMessageKey, values: Record<string, string | number> = {}): string {
  return demoMessages[key].replace(/\{(\w+)\}/g, (whole, name: string) =>
    Object.prototype.hasOwnProperty.call(values, name) ? String(values[name]) : whole,
  )
}
