import type { Page } from '@playwright/test'
import { test, expect } from '../support/merged-fixtures'
import { seriousViolations } from '../support/helpers/a11y'
import { FRAME_WIDTHS, viewport } from '../support/helpers/viewports'

// Story 25.5: the "Demo data" label (UX-DR138) and the Caregiver switcher (UX-DR139). The fixtures answer
// GET /api/v1/session with both Caregivers and honour X-Demo-Caregiver.

/** Writes a draft owned by `sub` straight into the app's Dexie database. */
async function storeDraft(page: Page, sub: string) {
  await page.evaluate(
    (owner) =>
      new Promise<void>((resolve, reject) => {
        const open = indexedDB.open('littlesteps')
        open.onerror = () => reject(open.error)
        open.onsuccess = () => {
          const tx = open.result.transaction('drafts', 'readwrite')
          tx.objectStore('drafts').put({ key: 'e2e-draft', sub: owner, value: 'unsent words', updatedAt: Date.now() })
          tx.oncomplete = () => {
            open.result.close()
            resolve()
          }
          tx.onerror = () => reject(tx.error)
        }
      }),
    sub,
  )
}

async function readDb(page: Page) {
  return page.evaluate(
    () =>
      new Promise<{ drafts: number; owner: string | null }>((resolve, reject) => {
        const open = indexedDB.open('littlesteps')
        open.onerror = () => reject(open.error)
        open.onsuccess = () => {
          const tx = open.result.transaction(['drafts', 'meta'], 'readonly')
          const count = tx.objectStore('drafts').count()
          const owner = tx.objectStore('meta').get('owner')
          tx.oncomplete = () => {
            open.result.close()
            resolve({ drafts: count.result, owner: owner.result?.value ?? null })
          }
          tx.onerror = () => reject(tx.error)
        }
      }),
  )
}

test.describe('demo label and Caregiver switcher', () => {
  test('[P0] "Demo data" is in the shell on every screen, as text', async ({ page }) => {
    for (const path of ['/today', '/plan', '/family', '/family/settings']) {
      await page.goto(path)
      await expect(page.getByText('Demo data')).toBeVisible()
    }
    // Navigating inside the app keeps the same label.
    await page.getByRole('link', { name: 'Today' }).first().click()
    await expect(page.getByText('Demo data')).toBeVisible()
  })

  test('[P0] a 401 from the session shows no label and no switcher', { annotation: [{ type: 'skipNetworkMonitoring' }] }, async ({ page }) => {
    await page.route('**/api/v1/session', (route) =>
      route.fulfill({ status: 401, contentType: 'application/problem+json', body: '{"type":"urn:littlesteps:problem:unauthenticated","status":401}' }),
    )
    await page.goto('/family/settings')
    await expect(page.getByRole('heading', { level: 1, name: 'Settings' })).toBeVisible()
    await expect(page.getByText('Demo data')).toHaveCount(0)
    await expect(page.getByRole('group', { name: 'Demo Caregiver' })).toHaveCount(0)
  })

  test('[P0] demo: false shows no label and no switcher', async ({ page }) => {
    await page.route('**/api/v1/session', (route) =>
      route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify({ demo: false, sub: 'x', caregiverId: 'x', caregivers: [] }) }),
    )
    await page.goto('/family/settings')
    await expect(page.getByRole('heading', { level: 1, name: 'Settings' })).toBeVisible()
    await expect(page.getByText('Demo data')).toHaveCount(0)
    await expect(page.getByRole('radio', { name: 'Demo Caregiver B' })).toHaveCount(0)
  })

  test('[P0] Settings lists the Caregivers, the first selected', async ({ page }) => {
    await page.goto('/family/settings')
    const group = page.getByRole('group', { name: 'Demo Caregiver' })
    await expect(group).toBeVisible()
    await expect(group.getByRole('radio', { name: 'Demo Caregiver A' })).toBeChecked()
    await expect(group.getByRole('radio', { name: 'Demo Caregiver B' })).not.toBeChecked()
  })

  test('[P0] switching sends the header, wipes stored data before anything is shown and announces it', async ({ page }) => {
    await page.goto('/family/settings')
    await expect(page.getByRole('radio', { name: 'Demo Caregiver A' })).toBeChecked()
    await expect.poll(async () => (await readDb(page)).owner).toBe('demo-a')
    await storeDraft(page, 'demo-a')
    expect((await readDb(page)).drafts).toBe(1)

    const header = page.waitForRequest((r) => r.url().endsWith('/api/v1/session') && r.headers()['x-demo-caregiver'] === '01900000-0000-7000-8000-0000000000a2')
    await page.getByRole('radio', { name: 'Demo Caregiver B' }).click()
    await header

    await expect(page.getByRole('status')).toHaveText('Now viewing as Demo Caregiver B.')
    await expect(page.getByRole('radio', { name: 'Demo Caregiver B' })).toBeChecked()
    await expect.poll(async () => readDb(page)).toEqual({ drafts: 0, owner: 'demo-b' })

    // The choice is remembered, and the new Caregiver owns the data after a reload.
    await page.reload()
    await expect(page.getByRole('radio', { name: 'Demo Caregiver B' })).toBeChecked()
  })

  test('[P1] a failed switch keeps the current Caregiver and says so', { annotation: [{ type: 'skipNetworkMonitoring' }] }, async ({ page }) => {
    await page.goto('/family/settings')
    await expect(page.getByRole('radio', { name: 'Demo Caregiver A' })).toBeChecked()
    await page.route('**/api/v1/session', (route) =>
      route.request().headers()['x-demo-caregiver'] ? route.fulfill({ status: 503, contentType: 'application/problem+json', body: '{"status":503}' }) : route.fallback(),
    )
    await page.getByRole('radio', { name: 'Demo Caregiver B' }).click()
    await expect(page.getByRole('status')).toHaveText("Couldn't switch just now. Still viewing as Demo Caregiver A.")
    await expect(page.getByRole('radio', { name: 'Demo Caregiver A' })).toBeChecked()
  })

  for (const scheme of ['light', 'dark'] as const) {
    test(`[P0] no serious axe violations with the label, on a screen and in Settings, ${scheme}`, async ({ page }) => {
      await page.setViewportSize(viewport(FRAME_WIDTHS.phone))
      await page.emulateMedia({ colorScheme: scheme })
      for (const path of ['/today', '/family/settings']) {
        await page.goto(path)
        await expect(page.getByText('Demo data')).toBeVisible()
        expect(await seriousViolations(page), path).toEqual([])
      }
    })
  }
})
