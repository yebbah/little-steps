import { describe, expect, it } from 'vitest'
import { findBannedPhrases } from '../i18n/tone.ts'
import { demoMessages, td } from './messages.ts'

describe('demo catalog', () => {
  it('uses stable group.name keys and non-empty strings', () => {
    for (const [key, text] of Object.entries(demoMessages)) {
      expect(key).toMatch(/^demo(\.[a-z][a-zA-Z0-9]*)+$/)
      expect(text.trim(), key).not.toBe('')
    }
  })

  it('passes the tone check (UX-DR135, UX-DR136)', () => {
    const hits = Object.entries(demoMessages)
      .map(([key, text]) => ({ key, found: findBannedPhrases(text) }))
      .filter(({ found }) => found.length > 0)
    expect(hits).toEqual([])
  })

  it('holds the label text of UX-DR138', () => {
    expect(td('demo.label')).toBe('Demo data')
  })

  it('fills placeholders and leaves a missing one visible', () => {
    expect(td('demo.switcher.switched', { name: 'Demo Caregiver B' })).toBe('Now viewing as Demo Caregiver B.')
    expect(td('demo.switcher.switched')).toBe('Now viewing as {name}.')
  })
})
