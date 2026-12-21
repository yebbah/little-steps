// @vitest-environment jsdom
import { act, render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { createMemoryRouter, RouterProvider } from 'react-router'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'

type Info = { demo?: boolean; caregiverId?: string; caregivers?: { id: string; displayName: string }[] } | null
// The demo module is imported lazily, so the fake session exists before the mock factory runs.
const { info, choose } = vi.hoisted(() => {
  let value: unknown = null
  const listeners = new Set<() => void>()
  return {
    choose: vi.fn(),
    info: {
      get: () => value as Info,
      set: (next: Info) => {
        value = next
        listeners.forEach((l) => l())
      },
      subscribe: (l: () => void) => {
        listeners.add(l)
        return () => void listeners.delete(l)
      },
    },
  }
})
vi.mock('../data/index.ts', () => ({ session: { subscribe: info.subscribe, info: info.get, choose } }))

import { routes } from './routes.tsx'

const DEMO: Info = {
  demo: true,
  caregiverId: 'id-a',
  caregivers: [
    { id: 'id-a', displayName: 'Demo Caregiver A' },
    { id: 'id-b', displayName: 'Demo Caregiver B' },
  ],
}
const frame = () => act(() => vi.advanceTimersByTime(20))

beforeEach(() => {
  vi.useFakeTimers({ toFake: ['requestAnimationFrame', 'cancelAnimationFrame'] })
  info.set(null)
  choose.mockReset()
})
afterEach(() => vi.useRealTimers())

function renderAt(path: string) {
  const router = createMemoryRouter(routes, { initialEntries: [path] })
  render(<RouterProvider router={router} />)
  return router
}

// The test build has VITE_ENABLE_DEMO=true (.env.test); the default build leaves the slots out (build/demo-bundle.test.ts).
test('the "Demo data" label is in the shell on every screen while the session is demo, and stays across routes', async () => {
  info.set(DEMO)
  const router = renderAt('/today')
  expect(await screen.findByText('Demo data')).toBeInTheDocument()
  await act(() => router.navigate('/plan'))
  expect(screen.getByText('Demo data')).toBeInTheDocument()
  await act(() => router.navigate('/family/settings'))
  expect(screen.getByText('Demo data')).toBeInTheDocument()
})

test('no label and no switcher when the session is not demo', async () => {
  const router = renderAt('/family/settings')
  await act(() => router.navigate('/family/settings'))
  expect(screen.queryByText('Demo data')).toBeNull()
  expect(screen.queryByRole('group', { name: 'Demo Caregiver' })).toBeNull()
  act(() => info.set({ ...DEMO, demo: false }))
  expect(screen.queryByText('Demo data')).toBeNull()
})

test('Settings shows the switcher, and choosing a Caregiver announces it in the one status region', async () => {
  choose.mockResolvedValue('switched')
  info.set(DEMO)
  renderAt('/family/settings')
  const user = userEvent.setup({ advanceTimers: vi.advanceTimersByTime })
  const radio = await screen.findByRole('radio', { name: 'Demo Caregiver B' })
  await user.click(radio)
  expect(choose).toHaveBeenCalledWith('id-b')
  await frame()
  expect(screen.getByRole('status')).toHaveTextContent('Now viewing as Demo Caregiver B.')
})
