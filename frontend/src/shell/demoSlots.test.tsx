// @vitest-environment jsdom
import { render, screen } from '@testing-library/react'
import { expect, test, vi } from 'vitest'

// A demo chunk that cannot be loaded (offline, a stale deploy): the dynamic import rejects.
vi.mock('../demo/DemoLabel.tsx', () => {
  throw new Error('Failed to fetch dynamically imported module')
})

import { DemoLabelSlot } from './demoSlots.tsx'

const CONTENT = 'Screen content'

test('a demo chunk that fails to load renders nothing and leaves the rest of the screen working', async () => {
  vi.spyOn(console, 'error').mockImplementation(() => {})
  expect(DemoLabelSlot).not.toBeNull()
  const Slot = DemoLabelSlot!
  render(
    <main>
      <Slot />
      <p>{CONTENT}</p>
    </main>,
  )
  expect(await screen.findByText(CONTENT)).toBeInTheDocument()
  await new Promise((resolve) => setTimeout(resolve, 20))
  expect(screen.getByText(CONTENT)).toBeInTheDocument()
  expect(screen.queryByText('Demo data')).toBeNull()
})
