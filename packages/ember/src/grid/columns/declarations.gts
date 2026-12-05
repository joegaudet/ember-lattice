// The declarations of the template form (ADR 0028): `<g.Column>`, `<g.ColumnGroup>`,
// `<g.SelectionColumn>` and `<g.RowNumberColumn>`. A declaration renders no element.
//
// The grid yields its declarations block in three modes, with the same names:
// - declare: before `div.lt-grid-root`. Each declaration adds itself to the registry, and
//   renders one comment node that gives its place in the template.
// - portal: one time, after `div.lt-grid-root`. Glimmer cannot give a block to another component
//   as a value, so the declaration of a column with a `<:cell>` block renders the block into the
//   anchor element of each rendered cell of its column, with `in-element` (spike FW-1).
// - part: in the header cell of a column with a `<:header>` or `<:headerEnd>` block, and in the
//   overlay for the editor of a column with an `<:editor>` block.
import Component from '@glimmer/component'
import { cached } from '@glimmer/tracking'
import { hash } from '@ember/helper'
import type { TOC } from '@ember/component/template-only'
import type Owner from '@ember/owner'
import type { ComponentLike, WithBoundArgs } from '@glint/template'
import { latticeLocale } from '@ember-lattice/core'
import type { LatticeLocale } from '@ember-lattice/core'
import { ColumnRegistry } from './registry.ts'
import { columnDefOf, NO_BLOCKS } from './column-def.ts'
import type {
  DeclaredBlocks,
  GridColumnDef,
  LatticeColumnArgs,
  TypedColumnArgs,
} from './column-def.ts'
import { selectionColumn } from '../selection.gts'
import { rowNumberColumn } from '../row-number.ts'
import type { CellState } from '../cell-state.ts'
import type { GridCell, GridColumn, GridEditorSignature, GridHeaderApi, GridRow } from '../types.ts'

/** What a `<:cell>` block gets. */
export interface GridCellBlock<T = unknown> {
  /**
   * The text of the cell, as the grid shows it with no block: `@format`, the format of `@type`,
   * or the value as text.
   */
  text: string
  /** The value of the cell. Use `text` to show it, or `data` for a typed field of the row. */
  value: unknown
  /** The data row: the item of `@data`. */
  data: T
  row: GridRow
  column: GridColumn
  cell: GridCell
  /** The state of the cell (ADR 0002). With `@cellKind='cheap'`, it moves with the row slot. */
  state: CellState
}

/** What a `<:header>` or `<:headerEnd>` block gets. */
export interface GridHeaderBlock {
  column: GridColumn
  /** The header text: `@label`. */
  label: string
  grid: GridHeaderApi
}

/** What an `<:editor>` block gets: the args of an `@editing` editor. */
export type GridEditorBlock = GridEditorSignature['Args']

/** A declaration in a registry. */
export interface Declaration {
  readonly marker: Node
  readonly columnDef: GridColumnDef
  /** The args, for the initial state (`@pinned`, `@hidden`). Null for a group. */
  readonly columnArgs: LatticeColumnArgs | null
  readonly children: ColumnRegistry<Declaration> | null
}

export interface LatticeColumnSignature<T = unknown> {
  Args: TypedColumnArgs<T>
  Blocks: {
    /** The content of each cell of the column. */
    cell: [GridCellBlock<T>]
    /** The content of the header cell, in place of the label text. */
    header: [GridHeaderBlock]
    /** Content after the label in the header cell: a menu button, for example. */
    headerEnd: [GridHeaderBlock]
    /**
     * The editor of a cell, in place of the editor of `@editing`. Put `id` on its focusable
     * element, and call `onChange` with each new value. The grid needs `@editing`.
     */
    editor: [GridEditorBlock]
  }
}

export interface LatticeColumnGroupSignature<T = unknown> {
  Args: { id: string; label: string }
  Blocks: { default: [GridColumns<T>] }
}

export interface LatticeBuiltInColumnSignature {
  Args: {
    label?: string
    size?: number
    /** Pins the column at the start or the end, at the first render (`columnPinning`). */
    pinned?: 'start' | 'end'
    /** Hides the column at the first render (`columnVisibility`). */
    hidden?: boolean
  }
}

/** The declarations that the grid yields. */
export interface GridColumns<T = unknown> {
  /** One column. */
  Column: ComponentLike<LatticeColumnSignature<T>>
  /** A header over the columns in its block. */
  ColumnGroup: ComponentLike<LatticeColumnGroupSignature<T>>
  /** The row selection column (`selectionColumn()`). The grid needs the row selection feature. */
  SelectionColumn: ComponentLike<LatticeBuiltInColumnSignature>
  /** The row number column (`rowNumberColumn()`). */
  RowNumberColumn: ComponentLike<LatticeBuiltInColumnSignature>
}

const eq = (a: unknown, b: unknown) => a === b
/** The part decides the type of the context: the grid gives the context of the part. */
const asHeader = (ctx: unknown) => ctx as GridHeaderBlock
const asEditor = (ctx: unknown) => ctx as GridEditorBlock
/** Inside the grid, a data row has the row type of the app: Glint checks it at the call site. */
const anyRow = (row: unknown) => row as never

/** A comment node: the place of a declaration in the template. */
const marker = () => document.createComment('')

// Declare mode ------------------------------------------------------------------------------

interface Registers {
  registry: ColumnRegistry<Declaration>
}

export class ColumnDeclaration
  extends Component<{
    Args: TypedColumnArgs<never> & Registers
    Blocks: LatticeColumnSignature<never>['Blocks']
  }>
  implements Declaration
{
  readonly marker = marker()
  readonly children = null
  /** Plain fields: the template sets them before the grid reads `columnDef`. */
  private blocks: DeclaredBlocks = NO_BLOCKS

  constructor(owner: Owner, args: TypedColumnArgs<never> & Registers) {
    super(owner, args)
    args.registry.add(this)
  }

  override willDestroy() {
    super.willDestroy()
    this.args.registry.remove(this)
  }

  get columnArgs(): LatticeColumnArgs {
    return this.args as LatticeColumnArgs
  }

  /** The blocks are fixed for one invocation, so the first render sets them once. */
  noteBlocks = (cell: boolean, header: boolean, headerEnd: boolean, editor: boolean) => {
    this.blocks = { cell, header, headerEnd, editor }
  }

  @cached get columnDef(): GridColumnDef {
    return columnDefOf(this.columnArgs, this.blocks)
  }

  <template>
    {{~this.marker~}}
    {{~this.noteBlocks
      (has-block 'cell')
      (has-block 'header')
      (has-block 'headerEnd')
      (has-block 'editor')
    ~}}
  </template>
}

export class ColumnGroupDeclaration
  extends Component<{
    Args: LatticeColumnGroupSignature['Args'] & Registers & { locale: LatticeLocale | undefined }
    Blocks: LatticeColumnGroupSignature<never>['Blocks']
  }>
  implements Declaration
{
  readonly marker = marker()
  readonly children = new ColumnRegistry<Declaration>()
  readonly columnArgs = null

  constructor(
    owner: Owner,
    args: LatticeColumnGroupSignature['Args'] & Registers & { locale: LatticeLocale | undefined },
  ) {
    super(owner, args)
    args.registry.add(this)
  }

  override willDestroy() {
    super.willDestroy()
    this.args.registry.remove(this)
  }

  @cached get columnDef(): GridColumnDef {
    return {
      id: this.args.id,
      header: this.args.label,
      columns: this.children.items.map(child => child.columnDef),
    }
  }

  <template>
    {{~this.marker~}}
    {{~yield
      (hash
        Column=(component ColumnDeclaration registry=this.children)
        ColumnGroup=(component ColumnGroupDeclaration registry=this.children locale=@locale)
        SelectionColumn=(component SelectionColumnDeclaration registry=this.children locale=@locale)
        RowNumberColumn=(component RowNumberColumnDeclaration registry=this.children locale=@locale)
      )
    ~}}
  </template>
}

type BuiltInArgs = LatticeBuiltInColumnSignature['Args'] &
  Registers & { locale: LatticeLocale | undefined }

class BuiltInDeclaration extends Component<{ Args: BuiltInArgs }> implements Declaration {
  readonly marker = marker()
  readonly children = null

  /** The args for the initial state: `@pinned` and `@hidden`. */
  get columnArgs(): LatticeColumnArgs {
    const { pinned, hidden } = this.args
    return {
      id: this.columnDef.id,
      label: this.args.label ?? '',
      ...(pinned && { pinned }),
      ...(hidden && { hidden }),
    }
  }

  constructor(owner: Owner, args: BuiltInArgs) {
    super(owner, args)
    args.registry.add(this)
  }

  override willDestroy() {
    super.willDestroy()
    this.args.registry.remove(this)
  }

  get options() {
    return {
      header: this.args.label,
      size: this.args.size,
      locale: this.args.locale ?? latticeLocale(undefined),
    }
  }

  get columnDef(): GridColumnDef {
    return {} as GridColumnDef
  }

  <template>{{~this.marker~}}</template>
}

export class SelectionColumnDeclaration extends BuiltInDeclaration {
  @cached override get columnDef(): GridColumnDef {
    return selectionColumn(this.options) as unknown as GridColumnDef
  }
}

export class RowNumberColumnDeclaration extends BuiltInDeclaration {
  @cached override get columnDef(): GridColumnDef {
    return rowNumberColumn(this.options) as unknown as GridColumnDef
  }
}

/** The declarations of declare mode, curried with a registry. */
export type DeclareColumns = {
  Column: WithBoundArgs<typeof ColumnDeclaration, 'registry'>
  ColumnGroup: WithBoundArgs<typeof ColumnGroupDeclaration, 'registry' | 'locale'>
  SelectionColumn: WithBoundArgs<typeof SelectionColumnDeclaration, 'registry' | 'locale'>
  RowNumberColumn: WithBoundArgs<typeof RowNumberColumnDeclaration, 'registry' | 'locale'>
}

/** Yields the declarations of declare mode. */
export const DeclareMode: TOC<{
  Args: { registry: ColumnRegistry<Declaration>; locale: LatticeLocale | undefined }
  Blocks: { default: [DeclareColumns] }
}> = <template>
  {{~yield
    (hash
      Column=(component ColumnDeclaration registry=@registry)
      ColumnGroup=(component ColumnGroupDeclaration registry=@registry locale=@locale)
      SelectionColumn=(component SelectionColumnDeclaration registry=@registry locale=@locale)
      RowNumberColumn=(component RowNumberColumnDeclaration registry=@registry locale=@locale)
    )
  ~}}
</template>

// Portal mode and part mode ----------------------------------------------------------------

/** A declaration that renders nothing: the built-in columns in portal mode and part mode. */
const Nothing: TOC<{ Args: LatticeBuiltInColumnSignature['Args'] }> = <template></template>

/** A cell of a column with a `<:cell>` block: the block renders into `anchor`. */
export interface BlockCell {
  key: string
  anchor: HTMLElement
  row: GridRow
  column: GridColumn
}

/** What portal mode reads from the grid. */
export interface BlockHost {
  blockCellsOf(id: string): ReadonlyArray<BlockCell>
  valueFor(row: GridRow, column: GridColumn): unknown
  textFor(row: GridRow, column: GridColumn): string
  stateFor(rowId: string, column: GridColumn): CellState
  cellFor(row: GridRow, column: GridColumn): GridCell
}

const PortalColumn: TOC<{
  Args: TypedColumnArgs<never> & { host: BlockHost }
  Blocks: LatticeColumnSignature<never>['Blocks']
}> = <template>
  {{~#if (has-block 'cell')~}}
    {{~#each (@host.blockCellsOf @id) key='key' as |t|~}}
      {{~#in-element t.anchor insertBefore=null~}}
        {{~yield
          (hash
            text=(@host.textFor t.row t.column)
            value=(@host.valueFor t.row t.column)
            data=(anyRow t.row.original)
            row=t.row
            column=t.column
            cell=(@host.cellFor t.row t.column)
            state=(@host.stateFor t.row.id t.column)
          )
          to='cell'
        ~}}
      {{~/in-element~}}
    {{~/each~}}
  {{~/if~}}
</template>

const PortalGroup: TOC<{
  Args: LatticeColumnGroupSignature['Args'] & { host: BlockHost }
  Blocks: LatticeColumnGroupSignature<never>['Blocks']
}> = <template>
  {{~yield
    (hash
      Column=(component PortalColumn host=@host)
      ColumnGroup=(component PortalGroup host=@host)
      SelectionColumn=Nothing
      RowNumberColumn=Nothing
    )
  ~}}
</template>

/**
 * Yields the declarations of portal mode: each column with a `<:cell>` block renders the block
 * into the anchor of each of its rendered cells.
 */
export const PortalMode: TOC<{
  Args: { host: BlockHost }
  Blocks: { default: [GridColumns<never>] }
}> = <template>
  {{~yield
    (hash
      Column=(component PortalColumn host=@host)
      ColumnGroup=(component PortalGroup host=@host)
      SelectionColumn=Nothing
      RowNumberColumn=Nothing
    )
  ~}}
</template>

type Part = 'header' | 'headerEnd' | 'editor'
type PartBlock = GridHeaderBlock | GridEditorBlock

const PartColumn: TOC<{
  Args: TypedColumnArgs<never> & { target: string; part: Part; ctx: PartBlock }
  Blocks: LatticeColumnSignature<never>['Blocks']
}> = <template>
  {{~#if (eq @id @target)~}}
    {{~#if (eq @part 'header')~}}
      {{~yield (asHeader @ctx) to='header'~}}
    {{~else if (eq @part 'headerEnd')~}}
      {{~yield (asHeader @ctx) to='headerEnd'~}}
    {{~else~}}
      {{~yield (asEditor @ctx) to='editor'~}}
    {{~/if~}}
  {{~/if~}}
</template>

const PartGroup: TOC<{
  Args: LatticeColumnGroupSignature['Args'] & { target: string; part: Part; ctx: PartBlock }
  Blocks: LatticeColumnGroupSignature<never>['Blocks']
}> = <template>
  {{~yield
    (hash
      Column=(component PartColumn target=@target part=@part ctx=@ctx)
      ColumnGroup=(component PartGroup target=@target part=@part ctx=@ctx)
      SelectionColumn=Nothing
      RowNumberColumn=Nothing
    )
  ~}}
</template>

/**
 * Yields the declarations of part mode: only the column `@target` renders its `@part` block, the
 * header, the header end or the editor.
 */
export const PartMode: TOC<{
  Args: { target: string; part: Part; ctx: PartBlock }
  Blocks: { default: [GridColumns<never>] }
}> = <template>
  {{~yield
    (hash
      Column=(component PartColumn target=@target part=@part ctx=@ctx)
      ColumnGroup=(component PartGroup target=@target part=@part ctx=@ctx)
      SelectionColumn=Nothing
      RowNumberColumn=Nothing
    )
  ~}}
</template>

/** The column defs of a registry, and the args of its columns, in template order. */
export function declaredColumns(registry: ColumnRegistry<Declaration>) {
  return registry.items.map(item => item.columnDef)
}

export function declaredArgs(registry: ColumnRegistry<Declaration>): LatticeColumnArgs[] {
  return registry.items.flatMap(item =>
    item.children ? declaredArgs(item.children) : item.columnArgs ? [item.columnArgs] : [],
  )
}
