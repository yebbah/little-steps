// @vitest-environment jsdom
import { act, render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'
import { StatusContext } from '../status/statusContext.ts'
import { createStore } from '../data/store.ts'

type Info = { demo?: boolean; caregiverId?: string; caregivers?: { id: string; displayName: string }[] } | null

const { store, choose } = vi.hoisted(() => ({ store: { current: null as unknown }, choose: vi.fn() }))
vi.mock('../data/index.ts', () => {
  const info = createStore<Info>(null)
  store.current = info
  return { session: { subscribe: info.subscribe, info: info.get, choose } }
})
const info = () => store.current as { set: (value: Info) => void }

import CaregiverSwitcher from './CaregiverSwitcher.tsx'
import DemoLabel from './DemoLabel.tsx'

const DEMO: Info = {
  demo: true,
  caregiverId: 'id-a',
  caregivers: [
    { id: 'id-a', displayName: 'Demo Caregiver A' },
    { id: 'id-b', displayName: 'Demo Caregiver B' },
  ],
}
const announce = vi.fn()
const withStatus = (ui: React.ReactNode) => <StatusContext value={{ announce }}>{ui}</StatusContext>

beforeEach(() => {
  announce.mockReset()
  choose.mockReset()
  info().set(null)
})
afterEach(() => info().set(null))

test('the label is the text "Demo data" while the session says demo: true', () => {
  render(<DemoLabel />)
  expect(screen.queryByText('Demo data')).toBeNull()
  act(() => info().set(DEMO))
  expect(screen.getByText('Demo data')).toBeInTheDocument()
})

test('no label and no switcher with no session answer (a 401) or demo: false', () => {
  render(withStatus(<><DemoLabel /><CaregiverSwitcher /></>))
  expect(screen.queryByText('Demo data')).toBeNull()
  expect(screen.queryByRole('radio')).toBeNull()
  act(() => info().set({ ...DEMO, demo: false }))
  expect(screen.queryByText('Demo data')).toBeNull()
  expect(screen.queryByRole('radio')).toBeNull()
})

test('the switcher lists the session Caregivers as radios with the current one selected', () => {
  info().set(DEMO)
  render(withStatus(<CaregiverSwitcher />))
  expect(screen.getByRole('group', { name: 'Demo Caregiver' })).toBeInTheDocument()
  expect(screen.getByRole('radio', { name: 'Demo Caregiver A' })).toBeChecked()
  expect(screen.getByRole('radio', { name: 'Demo Caregiver B' })).not.toBeChecked()
})

test('choosing another Caregiver calls choose and announces it in the status region', async () => {
  choose.mockResolvedValue('switched')
  info().set(DEMO)
  render(withStatus(<CaregiverSwitcher />))
  await userEvent.setup().click(screen.getByRole('radio', { name: 'Demo Caregiver B' }))
  expect(choose).toHaveBeenCalledWith('id-b')
  expect(announce).toHaveBeenCalledWith('Now viewing as Demo Caregiver B.')
})

test('choosing the current Caregiver does nothing', async () => {
  info().set(DEMO)
  render(withStatus(<CaregiverSwitcher />))
  await userEvent.setup().click(screen.getByRole('radio', { name: 'Demo Caregiver A' }))
  expect(choose).not.toHaveBeenCalled()
  expect(announce).not.toHaveBeenCalled()
})

test('a failed switch keeps the current Caregiver and says so', async () => {
  choose.mockResolvedValue('failed')
  info().set(DEMO)
  render(withStatus(<CaregiverSwitcher />))
  await userEvent.setup().click(screen.getByRole('radio', { name: 'Demo Caregiver B' }))
  expect(announce).toHaveBeenCalledWith("Couldn't switch just now. Still viewing as Demo Caregiver A.")
  expect(screen.getByRole('radio', { name: 'Demo Caregiver A' })).toBeChecked()
})

test('a switch that a newer one overtook stays silent', async () => {
  choose.mockResolvedValue('superseded')
  info().set(DEMO)
  render(withStatus(<CaregiverSwitcher />))
  await userEvent.setup().click(screen.getByRole('radio', { name: 'Demo Caregiver B' }))
  expect(choose).toHaveBeenCalledWith('id-b')
  expect(announce).not.toHaveBeenCalled()
})
