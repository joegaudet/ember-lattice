// The collab server of the sheet demo, in a SharedWorker: every window on the origin shares it.
import { servePorts } from './collab-hub.ts'

servePorts(self)
