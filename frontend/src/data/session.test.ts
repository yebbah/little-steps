// @vitest-environment jsdom
import { afterEach, beforeEach, expect, test, vi } from 'vitest'
import { createQueryClient } from './queryClient.ts'
import { ApiError, getJson, setHeaderProvider } from './http.ts'
import { createDemoSession } from './session.ts'
import { createOutbox } from './outbox.ts'
import { freshDb } from './testing.ts'
import { createStore } from './store.ts'

const answer = (sub: string, demo = true) => ({ sub, demo, caregiverId: `id-${sub}` })

beforeEach(() => localStorage.clear())
afterEach(() => {
  vi.unstubAllGlobals()
  setHeaderProvider(() => ({}))
})

test('the demo session publishes the sub from GET /api/v1/session', async () => {
  const session = createDemoSession(async () => answer('demo-anna'))
  expect(session.state()).toEqual({ resolved: false, sub: null })
  await session.refresh()
  expect(session.state()).toEqual({ resolved: true, sub: 'demo-anna' })
  expect(session.info()?.caregiverId).toBe('id-demo-anna')
})

test('no sub when the session answers 401 or demo is false', async () => {
  const off = createDemoSession(async () => answer('demo-anna', false))
  await off.refresh()
  expect(off.state()).toEqual({ resolved: true, sub: null })
  const denied = createDemoSession(async () => {
    throw new ApiError(401)
  })
  await denied.refresh()
  expect(denied.state()).toEqual({ resolved: true, sub: null })
  expect(denied.info()).toBeNull()
})

test('choose sends X-Demo-Caregiver on every request and goes through "unknown" before the new sub', async () => {
  const fetchMock = vi.fn().mockImplementation(async () => new Response('{"demo":true,"sub":"demo-ben"}', { headers: { 'content-type': 'application/json' } }))
  vi.stubGlobal('fetch', fetchMock)
  const session = createDemoSession(() => getJson('/api/v1/session'))
  const seen: (string | null)[] = []
  session.subscribe(() => seen.push(session.state().sub))
  await session.choose('id-ben')
  expect(seen).toEqual([null, 'demo-ben'])
  expect(fetchMock.mock.calls[0][1].headers).toMatchObject({ 'X-Demo-Caregiver': 'id-ben' })
  expect(localStorage.getItem('littlesteps.demoCaregiver')).toBe('id-ben')
  // A new session reads the remembered choice.
  createDemoSession(() => getJson('/api/v1/session'))
  await getJson('/api/v1/x')
  expect(fetchMock.mock.calls[1][1].headers).toMatchObject({ 'X-Demo-Caregiver': 'id-ben' })
  await session.choose(null)
  expect(localStorage.getItem('littlesteps.demoCaregiver')).toBeNull()
})

test('the newest refresh wins over a slower older one', async () => {
  const resolvers: ((v: ReturnType<typeof answer>) => void)[] = []
  const session = createDemoSession(() => new Promise((resolve) => resolvers.push(resolve)))
  const first = session.refresh()
  const second = session.refresh()
  resolvers[1](answer('new'))
  await second
  resolvers[0](answer('old'))
  await first
  expect(session.state().sub).toBe('new')
})

test('blocked storage does not break the choice', async () => {
  vi.spyOn(Storage.prototype, 'getItem').mockImplementation(() => {
    throw new Error('blocked')
  })
  vi.spyOn(Storage.prototype, 'setItem').mockImplementation(() => {
    throw new Error('blocked')
  })
  const session = createDemoSession(async () => answer('demo-anna'))
  await session.choose('id-anna')
  expect(session.state().sub).toBe('demo-anna')
  vi.restoreAllMocks()
})

test('the Query client does not retry a 4xx but retries a 5xx twice', () => {
  const retry = createQueryClient().getDefaultOptions().queries!.retry as (n: number, e: Error) => boolean
  expect(retry(0, new ApiError(404))).toBe(false)
  expect(retry(0, new ApiError(503))).toBe(true)
  expect(retry(2, new ApiError(503))).toBe(false)
  expect(retry(0, new TypeError('offline'))).toBe(true)
})

test('the store notifies on change only', () => {
  const store = createStore(1)
  const listener = vi.fn()
  const off = store.subscribe(listener)
  store.set(1)
  store.set(2)
  off()
  store.set(3)
  expect(listener).toHaveBeenCalledTimes(1)
  expect(store.get()).toBe(3)
})

test('offline cold start: a network failure keeps the last known sub, and saving still works', async () => {
  const online = createDemoSession(async () => answer('demo-anna'))
  await online.refresh()
  const offline = createDemoSession(async () => {
    throw new TypeError('Failed to fetch')
  })
  await offline.refresh()
  expect(offline.state()).toEqual({ resolved: true, sub: 'demo-anna' })
  const db = freshDb()
  const outbox = createOutbox({ db, session: offline, send: async () => ({ kind: 'retry' }), schedule: () => () => {} })
  const saved = await outbox.enqueue({ method: 'PUT', path: '/api/v1/dev/echo/a', targetId: 'a', body: 1 })
  expect(saved.sub).toBe('demo-anna')
})

test('a network failure with no stored sub is signed out', async () => {
  const session = createDemoSession(async () => {
    throw new TypeError('Failed to fetch')
  })
  await session.refresh()
  expect(session.state()).toEqual({ resolved: true, sub: null })
})

test('a 401 gives null and forgets the stored sub', async () => {
  await createDemoSession(async () => answer('demo-anna')).refresh()
  const denied = createDemoSession(async () => {
    throw new ApiError(401)
  })
  await denied.refresh()
  expect(denied.state()).toEqual({ resolved: true, sub: null })
  const offline = createDemoSession(async () => {
    throw new TypeError('Failed to fetch')
  })
  await offline.refresh()
  expect(offline.state().sub).toBeNull()
})

test('choose keeps the current Caregiver when the session read fails, and answers failed', async () => {
  let fail = false
  const session = createDemoSession(async () => {
    if (fail) throw new TypeError('Failed to fetch')
    return answer('demo-a')
  })
  await session.refresh()
  const before = session.info()
  const seen: (string | null)[] = []
  session.subscribe(() => seen.push(session.state().sub))
  fail = true
  expect(await session.choose('id-b')).toBe('failed')
  // Unknown while it asked, then the same sub again: the data layer wipes nothing for the same sub.
  expect(seen).toEqual([null, 'demo-a'])
  expect(session.state()).toEqual({ resolved: true, sub: 'demo-a' })
  expect(session.info()).toBe(before)
  expect(localStorage.getItem('littlesteps.demoCaregiver')).toBeNull()
})

test('choose keeps the previous choice when a 401 answers', async () => {
  let deny = false
  const session = createDemoSession(async () => {
    if (deny) throw new ApiError(401)
    return answer('demo-a')
  })
  await session.choose('id-a')
  deny = true
  expect(await session.choose('id-b')).toBe('failed')
  expect(localStorage.getItem('littlesteps.demoCaregiver')).toBe('id-a')
  expect(session.state().sub).toBe('demo-a')
})

test('choose answers switched when the new Caregiver was read', async () => {
  const session = createDemoSession(async () => answer('demo-b'))
  expect(await session.choose('id-demo-b')).toBe('switched')
  expect(session.state()).toEqual({ resolved: true, sub: 'demo-b' })
})

function deferred() {
  const reads: { resolve: (v: ReturnType<typeof answer>) => void; reject: (e: unknown) => void }[] = []
  const read = () => new Promise<ReturnType<typeof answer>>((resolve, reject) => reads.push({ resolve, reject }))
  return { reads, read }
}

test('an older choose that settles after a newer one never overwrites state, info or the stored sub', async () => {
  const { reads, read } = deferred()
  const session = createDemoSession(read)
  const first = session.choose('id-a')
  const second = session.choose('id-b')
  reads[1].resolve(answer('demo-b'))
  expect(await second).toBe('switched')
  reads[0].resolve(answer('demo-a'))
  expect(await first).toBe('superseded')
  expect(session.state()).toEqual({ resolved: true, sub: 'demo-b' })
  expect(session.info()?.sub).toBe('demo-b')
  expect(localStorage.getItem('littlesteps.lastSub')).toBe('demo-b')
  expect(localStorage.getItem('littlesteps.demoCaregiver')).toBe('id-b')
})

test('an older choose whose read fails after a newer one succeeded restores nothing', async () => {
  const { reads, read } = deferred()
  const session = createDemoSession(read)
  const first = session.choose('id-a')
  const second = session.choose('id-b')
  reads[1].resolve(answer('demo-b'))
  await second
  reads[0].reject(new TypeError('Failed to fetch'))
  expect(await first).toBe('superseded')
  expect(session.state()).toEqual({ resolved: true, sub: 'demo-b' })
  expect(localStorage.getItem('littlesteps.demoCaregiver')).toBe('id-b')
})

test('a second choose whose read fails goes back to the last settled Caregiver, not an unresolved state', async () => {
  const { reads, read } = deferred()
  const session = createDemoSession(read)
  const settled = session.choose('id-a')
  reads[0].resolve(answer('demo-a'))
  expect(await settled).toBe('switched')
  const first = session.choose('id-b')
  const second = session.choose('id-c')
  reads[0 + 2].reject(new TypeError('Failed to fetch'))
  expect(await second).toBe('failed')
  reads[1].resolve(answer('demo-b'))
  expect(await first).toBe('superseded')
  expect(session.state()).toEqual({ resolved: true, sub: 'demo-a' })
  expect(session.info()?.sub).toBe('demo-a')
  expect(localStorage.getItem('littlesteps.demoCaregiver')).toBe('id-a')
})

test('a refresh started after a choose wins over it, and the choose answers superseded', async () => {
  const { reads, read } = deferred()
  const session = createDemoSession(read)
  const choosing = session.choose('id-b')
  const refreshing = session.refresh()
  reads[1].resolve(answer('demo-b'))
  await refreshing
  reads[0].resolve(answer('demo-x'))
  expect(await choosing).toBe('superseded')
  expect(session.state()).toEqual({ resolved: true, sub: 'demo-b' })
})

test('a refresh that settles after a newer choose does not overwrite it', async () => {
  const { reads, read } = deferred()
  const session = createDemoSession(read)
  const refreshing = session.refresh()
  const choosing = session.choose('id-b')
  reads[1].resolve(answer('demo-b'))
  expect(await choosing).toBe('switched')
  reads[0].resolve(answer('demo-old'))
  await refreshing
  expect(session.state().sub).toBe('demo-b')
  expect(localStorage.getItem('littlesteps.lastSub')).toBe('demo-b')
})
