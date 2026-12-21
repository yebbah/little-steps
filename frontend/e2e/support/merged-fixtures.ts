import { mergeTests, test as base } from '@playwright/test'
import { log } from '@seontechnologies/playwright-utils'
import { test as apiRequestFixture } from '@seontechnologies/playwright-utils/api-request/fixtures'
import { test as recurseFixture } from '@seontechnologies/playwright-utils/recurse/fixtures'
import { test as interceptFixture } from '@seontechnologies/playwright-utils/intercept-network-call/fixtures'
import { test as networkErrorFixture } from '@seontechnologies/playwright-utils/network-error-monitor/fixtures'

// The app asks `GET /api/v1/session` when it starts (the data layer, Story 25.2). The UI suite runs without a
// backend, and the network error monitor fails a test on a 5xx, so the session is answered here. Set `API_URL`
// to run against a real backend instead.
// Story 25.5: the session lists both demo Caregivers of one Family and honours `X-Demo-Caregiver` like the backend
// does: the named Caregiver, or the first when no header is sent. An unknown ID is a 401.
const demoCaregivers = [
  { id: '01900000-0000-7000-8000-0000000000a1', sub: 'demo-a', displayName: 'Demo Caregiver A' },
  { id: '01900000-0000-7000-8000-0000000000a2', sub: 'demo-b', displayName: 'Demo Caregiver B' },
]
const demoFamilyId = '01900000-0000-7000-8000-000000000001'
const sessionFor = (caregiverId: string | undefined) => {
  const current = caregiverId === undefined ? demoCaregivers[0] : demoCaregivers.find((c) => c.id === caregiverId)
  if (!current) return null
  return {
    caregiverId: current.id,
    sub: current.sub,
    displayName: current.displayName,
    familyId: demoFamilyId,
    demo: true,
    caregivers: demoCaregivers.map(({ id, displayName }) => ({ id, displayName })),
  }
}
const sessionStub = base.extend({
  context: async ({ context }, provide) => {
    if (!process.env.API_URL) {
      await context.route('**/api/v1/session', (route) => {
        const answer = sessionFor(route.request().headers()['x-demo-caregiver'])
        return answer
          ? route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(answer) })
          : route.fulfill({
              status: 401,
              contentType: 'application/problem+json',
              body: JSON.stringify({ type: 'urn:littlesteps:problem:unauthenticated', title: 'Unauthenticated', status: 401 }),
            })
      })
    }
    await provide(context)
  },
})

// The only place specs import `test` from. No auth fixture yet: sign-in arrives in Epic 3, and
// auth-session is added here then (an AuthProvider for Keycloak, see auth-session.md).
export const test = mergeTests(sessionStub, apiRequestFixture, recurseFixture, interceptFixture, networkErrorFixture)

export { expect } from '@playwright/test'
export { log }
