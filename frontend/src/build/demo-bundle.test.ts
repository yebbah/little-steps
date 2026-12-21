import { build, type Rollup } from 'vite'
import { expect, test } from 'vitest'

// Story 25.5: the demo label and the Caregiver switcher are in a build only when VITE_ENABLE_DEMO=true. A default
// production build holds none of their code or copy. (The gallery's own guard is gallery-bundle.test.ts.)

// Copy and keys that only the demo module holds (src/demo/messages.ts). The session header name stays in the data layer.
const DEMO_MARKERS = ['Demo data', 'Demo Caregiver', 'demo.switcher', 'demo.label']

async function bundle(mode: string, flag: string | undefined): Promise<{ text: string; files: string[] }> {
  const previous = process.env.VITE_ENABLE_DEMO
  if (flag === undefined) delete process.env.VITE_ENABLE_DEMO
  else process.env.VITE_ENABLE_DEMO = flag
  try {
    const result = await build({ mode, logLevel: 'silent', build: { write: false } })
    const outputs = (Array.isArray(result) ? result : [result]) as Rollup.RollupOutput[]
    const chunks = outputs.flatMap((o) => o.output)
    return {
      text: chunks.map((chunk) => ('code' in chunk ? chunk.code : String(chunk.source))).join('\n'),
      files: chunks.map((chunk) => chunk.fileName),
    }
  } finally {
    if (previous === undefined) delete process.env.VITE_ENABLE_DEMO
    else process.env.VITE_ENABLE_DEMO = previous
  }
}

const holdsDemo = (text: string) => DEMO_MARKERS.filter((marker) => text.includes(marker))

test('[P0] the default production build holds no demo code or copy', async () => {
  const { text, files } = await bundle('production', undefined)
  expect(holdsDemo(text)).toEqual([])
  expect(files.filter((f) => /demo/i.test(f))).toEqual([])
}, 120_000)

test('[P0] an unset or false flag is off in every mode that is not dev or test', async () => {
  for (const flag of [undefined, 'false', '', 'TRUE', '1']) {
    for (const mode of ['production', 'staging']) {
      const { text } = await bundle(mode, flag)
      expect(holdsDemo(text), `${mode} with ${String(flag)}`).toEqual([])
    }
  }
}, 240_000)

test('[P0] the flag set to true builds the demo module in, as a chunk of its own behind a dynamic import', async () => {
  const { text, files } = await bundle('production', 'true')
  expect(holdsDemo(text)).toEqual(expect.arrayContaining(['Demo data', 'demo.switcher']))
  // Lazy: the entry chunk does not carry the copy, a separate demo chunk does.
  const entry = files.find((f) => /^assets\/index-.*\.js$/.test(f))
  expect(entry).toBeDefined()
  expect(files.some((f) => /^assets\/(DemoLabel|CaregiverSwitcher|useDemoSession)-.*\.js$/.test(f))).toBe(true)
}, 120_000)

test('[P1] test mode builds the demo module in through .env.test, so unit and accessibility tests reach it', async () => {
  const { text } = await bundle('test', undefined)
  expect(holdsDemo(text)).toContain('Demo data')
}, 120_000)
