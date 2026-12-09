---
'@ember-lattice/collab': patch
---

`CollabSession.receive` ignores a presence message with no `clientId` or with the `clientId` of
the session, and a snapshot with a seq below the seq that the view holds. After a reconnect, a
replay can give the session its own presence message. Before this fix, that message made
`receive` throw, and the other messages of the batch were lost (ADR 0031, WI-1).
