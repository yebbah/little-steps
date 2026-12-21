import { td } from './messages.ts'
import { useDemoSession } from './useDemoSession.ts'
import styles from './DemoLabel.module.css'

/** The persistent "Demo data" label (UX-DR138): text in the shell on every screen while the demo identity is active. */
export default function DemoLabel() {
  if (!useDemoSession()) return null
  return <p className={`${styles.label} type-meta`}>{td('demo.label')}</p>
}
