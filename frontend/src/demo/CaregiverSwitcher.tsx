import { session } from '../data/index.ts'
import { useStatus } from '../status/statusContext.ts'
import { ChoiceChips } from '../ui/index.ts'
import { td } from './messages.ts'
import { useDemoSession } from './useDemoSession.ts'

/**
 * The demo Caregiver switcher (UX-DR139): a radio group of the session's Caregivers, the current one selected.
 * Choosing one calls the demo session's `choose`, which wipes the outbox, drafts and Query cache before anything is
 * shown. The change is announced through the status region.
 */
export default function CaregiverSwitcher() {
  const demo = useDemoSession()
  const { announce } = useStatus()
  const caregivers = demo?.caregivers ?? []
  if (!demo || caregivers.length === 0) return null

  const nameOf = (id: string | undefined) => caregivers.find((c) => c.id === id)?.displayName ?? ''

  const choose = async (id: string) => {
    if (id === demo.caregiverId) return
    const was = demo.caregiverId
    const result = await session.choose(id)
    // A newer switch or read took over: its own outcome is the one to announce, so this one stays silent.
    if (result === 'superseded') return
    announce(result === 'switched' ? td('demo.switcher.switched', { name: nameOf(id) }) : td('demo.switcher.failed', { name: nameOf(was) }))
  }

  return (
    <div>
      <p className="type-body">{td('demo.switcher.intro')}</p>
      <ChoiceChips
        mode="single"
        legend={td('demo.switcher.legend')}
        options={caregivers.map((c) => ({ value: c.id ?? '', label: c.displayName ?? '' }))}
        value={demo.caregiverId}
        onChange={(id) => void choose(id)}
      />
    </div>
  )
}
