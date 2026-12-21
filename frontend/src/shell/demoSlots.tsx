import { Component, lazy, Suspense, type ComponentType, type ReactNode } from 'react'

/**
 * The demo label and Caregiver switcher (Story 25.5). They are reached only here, through a dynamic import behind
 * the build flag `VITE_ENABLE_DEMO`. Vite replaces the flag with a literal, so in a default build (flag off) the
 * condition is false, the import is removed with it, and the bundle holds none of the demo code or copy.
 * The components themselves show only when `GET /api/v1/session` answers `demo: true`.
 *
 * A demo chunk that fails to load (offline, a stale deploy) renders nothing: the boundary keeps the rejection away
 * from the router's error element, so every other screen still works.
 */
const ENABLED = import.meta.env.VITE_ENABLE_DEMO === 'true'

class SlotBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  state = { failed: false }

  static getDerivedStateFromError() {
    return { failed: true }
  }

  render() {
    return this.state.failed ? null : this.props.children
  }
}

function slot(load: () => Promise<{ default: ComponentType }>): ComponentType {
  const Lazy = lazy(load)
  return function DemoSlot() {
    return (
      <SlotBoundary>
        <Suspense fallback={null}>
          <Lazy />
        </Suspense>
      </SlotBoundary>
    )
  }
}

export const DemoLabelSlot = ENABLED ? slot(() => import('../demo/DemoLabel.tsx')) : null
export const CaregiverSwitcherSlot = ENABLED ? slot(() => import('../demo/CaregiverSwitcher.tsx')) : null
