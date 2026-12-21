import { useSyncExternalStore } from 'react'
import { session } from '../data/index.ts'

/**
 * The last `GET /api/v1/session` answer while it says `demo: true`, otherwise null (a 401, `demo: false`, or not
 * answered yet). The label and the switcher show only when this is not null.
 */
export function useDemoSession() {
  const info = useSyncExternalStore(session.subscribe, () => session.info())
  return info?.demo === true ? info : null
}
