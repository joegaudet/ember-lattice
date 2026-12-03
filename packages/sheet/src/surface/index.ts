// The Sheet surface (ADR 0017). It is not in the package index: the model must load in Node
// (the server, the collab client and their tests), and the surface loads Glimmer components.
export { default as LatticeSheet } from './lattice-sheet.gts'
export type { LatticeSheetSignature } from './lattice-sheet.gts'
export { ROW_COLUMN, SheetSurface, sheetCellEdit } from './surface.ts'
export type { SheetCollab, SheetPeer, SheetWireOp } from './surface.ts'
export { SheetCellValue, SheetRowRef } from './refs.ts'
