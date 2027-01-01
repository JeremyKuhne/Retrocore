# Documentation comments

Status: **implemented** (2026-11-06); see section 7 for where.

This is the format for documenting assembly sources in this repository: the SDK's ROM sources, samples,
and any program assembled with Retrocore. It plays the role C#'s XML documentation comments play for .NET:

- The **language server** renders it in hover and completion.
- The **debugger** shows each frame's routine documentation in the Variables pane, and checks `Keeps:`
  contracts when routines return.
- The **source generator** copies summaries into the `/// <summary>` comments of exported C# members.

Exporting an HTML reference is a follow-up, planned in [the doc export backlog](backlog/DocExport.md). This
specification keeps the comment text compatible with [Natural Docs](https://www.naturaldocs.org) formatting
(headings, lists, code blocks, links) so that export can use it, but nothing here depends on it.

## 1. Where documentation comments go

### 1.1 The `;;` marker

`;;` is the documentation marker, as `///` is in C#. Only lines that start with `;;`, after any indentation,
or trailing comments that start with `;;`, are documentation. A plain `;` comment is always an ordinary
comment, whatever it contains and wherever it is.

```asm
;; Plots one lo-res block in the current color.
;; In:    A = row (0-47), Y = column (0-39), COLOR = the color in both nibbles
PLOT:
    lsr a                           ; $F800 ordinary comment
```

To every assembler and dialect we support, `;;` is still an ordinary comment, so documented sources stay
valid for ca65, Merlin 32 and MACRO-10. In MACRO-10, `;;` inside a macro definition traditionally means
the comment is not copied into expansions.

A `.macro`'s body, native or ca65, may hold documentation: a `;;` block above a definition in the body documents
the symbol each expansion defines, as a shared module written as macros (Microsoft 6502 BASIC's) needs. Its topic
has the name the body writes, in the scopes around the macro's definition (`Draw::name` for `name:` in a macro
defined in `.scope Draw`), wherever it's expanded. When that body's definition is the only one of the name the build expands, and it
expands the line once, the topic has the value of the symbol that expansion defines, which a scope around the
expansion qualifies (`Basic::COMBYT` for `COMBYT` expanded in `.scope Basic`); otherwise, as when a definition
outside the macro or another expanded macro's body shares the name, it has the value of a symbol of the name the
body writes, if any. A label or constant the build doesn't expand is not checked, as one in a branch of
conditional assembly the build leaves out isn't; one it expands, in a named scope or more than once, is checked
like any other. Historical names in a macro's body follow section 2.4.

### 1.2 What a comment documents

A **documentation comment** is a block of consecutive `;;` lines. It documents the definition on the line
directly below it. Conditional lines (`.if`, `.else`, `.endif` and the rest of the family) may come between
them, as in a routine whose label differs by model. A blank line or a plain `;` line between the block and
the definition is a lint error,
not a silent change of meaning. A `;;` block followed by an instruction or anything else that can't be
documented is also a lint error.

| Definition below the comment | Topic kind | Facts the tools add |
| --- | --- | --- |
| A label followed by an instruction | Routine | Address in each model, and the model if under `.if` |
| A label followed by data (`.byte`, `.word`, `.res`, a data macro, `.repeat`) | Table | Address and size |
| `NAME = value`, `NAME := value` or `NAME: .equ value` | Constant | Value |
| `NAME .set value`, `NAME: .set value` or `.set NAME, value` | Variable | First value |
| `.macro NAME params` | Macro | Parameter list |
| `.enum`, `.struct`, `.union` | Enum, Struct | Members and their values or offsets |
| A member of a `.struct`, `.union` or `.enum` | Member | Its offset or value, named as the assembler names it (`Iob::COMMAND`) |
| `.scope`, `.proc` | Scope | Members |
| `.define NAME` | Definition | Parameter list |

Rules:

- **Several labels in a row** share the comment of the first one. The others are listed as entry points (see
  `Entry:` below), unless they have their own comment.
- **Trailing comments** document the definition on their own line when they start with `;;`: a constant in
  an equate list, or a member of an `.enum` or `.struct`. For example, `KEY_CR = $8D ;; Control-M, Return`.
  The SDK sources' trailing address comments (`; $F800`) stay ordinary comments. A member may have a trailing
  `;;` comment or a `;;` block above it, not both.
- **Members** of a `.struct`, `.union` or `.enum` are definitions like any other: a `;;` block above one
  documents it, with every section a definition can have, `Also:` among them. Its topic has the name the
  assembler gives the member: the type's (`Iob::COMMAND`), the members of an anonymous `.union` or `.struct`
  inside a named type being the named type's, and those of a named nested type being in its scope too
  (`Outer::Inner::FIELD`). A block above a member that opens a nested type (`INNER .struct Inner`) documents the
  member, `Outer::INNER`; the nested type has no topic of its own.
- **Headings over a group** are plain `;` comments. A `;;` block above a definition that has its own trailing
  `;;` comment is a lint error, because it reads as the group's heading but would document only the first
  definition:

  ```text
  ; Ports.
  DATA_PORT = $10                     ;; the data
  STATUS_PORT = $11                   ;; the status
  ```
- **The file comment** is a `;;` block at the top of the file, after any `; retrocore:` pragma, followed by a
  blank line. It becomes the file's topic and is exempt from the blank-line error.
- **Explicit topics.** A `;;` block whose first line is a Natural Docs keyword line (`Section: Title`,
  `Group: Title`, `Topic: Title`) is a free-standing topic, kept as written, and is followed by a blank line.
  Use `Group:` to divide a long file in the reference's menu.
- **Conditional code.** A definition documented in more than one branch of an `.if` is one topic. Each
  branch's sections apply to the builds that branch assembles for: the IIe's `ENHANCED` switch by the launched
  model, and any other condition by the symbol values the running build was assembled with, so `MODEL = 1`'s
  `Keeps:` is checked in the Model I's Level II and not in the Model III's. Where the documentation comes from
  an assembly of the source (the lint, the editor, the generated reference), the assembler says which lines it
  skipped, so a branch's sections are the build's when the line they document was assembled, for any kind of
  definition, as the assembler chose: an `.ifdef` of a macro defined after it is not taken, and a file the
  assembly never opened has nothing in the build. Only sections that differ between branches depend on the
  build; those every branch shares, and a definition documented once, apply to every build. The editor trusts
  the assembler's answer while the source has errors too, as far as an error can't have changed it: what the root
  file chose before the first error found while expanding the source (a line that doesn't parse counts), and what
  any file assembled before it. An error found only once code is laid out, such as an undefined name, leaves the
  answer whole. Where the assembler's answer can't be trusted, and for documentation from a debug file, which has
  no source, the condition is evaluated from the build's symbols and the macros the files define. A condition that can't be evaluated, such as one on a symbol the build lacks, applies. The tools label
  sections by model or condition.
- **MACRO-10 sources** follow the same rules. Overlay markers (`;@REPLACE`, `;@END`) are plain comments and
  never part of a documentation comment. Microsoft's `m6502.asm` is pinned and can't gain `;;` lines, so its
  routines are documented from the overlay (an `;@INSERT BEFORE` block holding the `;;` comment) or with
  `Include:`.
- **Undocumented definitions** stay out of the reference, unless they are exported or listed in an `Entry:`
  section.

## 2. Structure of a comment

The compact form is the default. Each section takes one line, the layout the SDK sources already use:

```asm
;; Plots one lo-res block in the current color.
;; In:    A = row (0-47), Y = column (0-39), COLOR = the color in both nibbles
;; Uses:  A, GBASL, GBASH, MASK
;; Keeps: X, Y
;; See:   <SCRN>, <SETCOL>
PLOT:
```

When the entries are long, or need more than one line, a section can use the expanded form instead: the
heading on a line of its own, then one entry per line. Both forms mean the same thing and can be mixed in one
comment:

```asm
;; Reads a line of input into IN ($0200) after printing the prompt character in PROMPT.
;;
;; Backspace deletes a character, Control-X cancels the line, and the right arrow copies the
;; character under the cursor.
;;
;; Out:
;;   X       = the line's length
;;   IN,X    = a carriage return, ending the line
;; Uses:  A, Y
GETLN:
```

- **Summary:** the text before the first section or empty `;;` line, which should be one sentence. Hover,
  completion, the debugger's documentation scope and the generated C# `<summary>` use it.
- **Remarks:** further paragraphs, after an empty `;;` line, that come before the first section.
- **Sections:** a comment line that starts with a recognized section name and a colon (section 2.1) starts a
  section, with or without an empty `;;` line before it.
  - **Compact form:** the content follows on the same line. A section continues onto the next line when that
    line is indented by two or more spaces, which lets a long comma list wrap.
  - **Expanded form:** the heading stands alone, and the indented lines below it are its entries.
  - **Entries:** in `In:`, `Out:`, `Errors:`, `Entry:` and `Parameters:`, each entry is `name =
    meaning`. Compact entries are separated by commas, and a comma inside a meaning is fine, because an entry
    only starts at `, NAME =`. Natural Docs' `name - meaning` is accepted too. A compact section with no `=`
    is a bare list of names (`Out: BASL/BASH`), documenting what is set without saying more. In `Uses:`,
    `Keeps:` and `See:`, entries are a comma list, and an item may end with a note in parentheses:
    `BAS2L (scroll)`.
  - **Names** in entries and lists are the routine's own CPU's registers and flags (section 2.2), symbols,
    numbers, and combinations of them such as `A1L/A1H`, `IN,X`, `SOFTEV+1` and `IN..IN+$FF`. Apple's convention of a
    pair name such as `A1` for `A1L`/`A1H` is accepted when both halves exist. A 68000 range of registers such as
    `d0-d2` or `a1-a4` names each register in it, and an 8086 address such as `ES:BX` its two. `none`, `nothing` and `all`
    are accepted in `Uses:` and `Keeps:`.
  - **Other headings:** any other line ending in a colon, after an empty `;;` line, is a plain heading, as
    in Natural Docs.

Both forms parse to the same sections, so every tool treats them alike.

### 2.1 Sections

| Section | XML equivalent | Content | Checked by the tools |
| --- | --- | --- | --- |
| `In:` | `<param>` | Entries: register, flag or memory name `=` its meaning | Names must be the CPU's registers or flag words, or symbols |
| `Out:` | `<returns>` | Entries for the results, flags included: `carry = set when the key was Return` | Same |
| `Errors:` | `<exception>` | How failure is reported: `carry = set on a checksum error`, or error codes | |
| `Uses:` | | A comma list of what the routine changes beyond `Out:` | Optionally checked by the debugger |
| `Keeps:` | | A comma list of registers, flags and memory the routine preserves | Checked by the debugger (section 5) |
| `Entry:` | | Other labels that enter this routine, each with how it differs: `PLOT1 = skips the address calculation`; a meaning that ends in `; keeps X, Y` or `; keeps nothing` says what that entry keeps, in place of `Keeps:` | Names must be labels inside the routine |
| `Calls:` | | Hooks or routines called indirectly, which the tools cannot see | |
| `Cycles:` | | Timing, as text or a formula: `17`, `26 + 27A + 5A^2, halved` | |
| `Stack:` | | Bytes of stack used, including calls | |
| `Model:` | | `Original`, `Enhanced`, or both (on IIe sources) | Generated from `.if` when omitted |
| `Parameters:` | `<param>`, `<typeparam>` | Macro and `.define` parameters | Names must match the signature |
| `Members:` | | Enum or struct members documented by neither a block nor a trailing comment | Names must be members without documentation of their own |
| `Example:` | `<example>` | Text and code blocks | |
| `See:` (or `See also:`) | `<seealso>` | A comma list of links | Every link resolves |
| `Deprecated:` | `[Obsolete]` | Why, and what to use instead | Callers get a warning |
| `Also:` | | Historical names, each with the documents that give it: `COUT (A2RM78)` (section 2.4) | Keys are in the bibliography |
| `Inherit:` | `<inheritdoc>` | See section 3 | Target resolves; no cycles |
| `Include:` | `<include>` | See section 3 | File and topic exist |

There is no `Flags:` section: flags go in `In:` and `Out:` with the registers. The check reports one and says
so.

Memory names are symbols such as `GBASL`, or ranges such as `IN..IN+$FF`.

### 2.2 Registers and flags

Names follow the CPU the routine is assembled for, taken from the assembly, so a file that switches CPUs is
checked line by line:

- **Registers** are the CPU's own letters: `A X Y S P PC` on the 6502; `A F B C D E H L I R`, the pairs
  `AF BC DE HL IX IY SP PC` and the alternates `AF' BC' DE' HL'` on the Z80, where alternates may run
  together, as in `C'H'L'`; `A B D X Y U S DP CC PC` on the 6809, with
  `E F W Q V MD` on the 6309; `A X Y S PS PC` on the MELPS 740; and `A F B C D E H L BC DE HL PSW SP PC` on
  the 8080 and 8085.
- **Flags** are always words, the same on every CPU, so a flag never reads as a register: the Z80's `C` is
  the register and its carry is `carry`. An entry says what the flag means when set, or says set and clear:
  `Out: zero = found`, `Out: carry = clear on success`.

| Word | 6502 | Z80 | 6809 | 8080 / 8085 | Meaning |
| --- | --- | --- | --- | --- | --- |
| `carry` | C | C | C | CY | Carry out of the top bit, or no borrow (6502) or a borrow (Z80, 6809, 8080) from a subtract or compare |
| `zero` | Z | Z | Z | Z | A zero result, or an equal compare |
| `negative` | N | S | N | S | Most significant bit of the result, a negative number in two's complement; Zilog and Intel call it the sign |
| `overflow` | V | P/V | V | | A signed result out of range |
| `parity` | | P/V | | P | An even number of 1 bits, after logical operations, rotates and IN (or arithmetic and logical operations on the 8080) |
| `half-carry` | | H | H | AC | A carry out of or borrow into bit 3, for DAA (Intel calls it auxiliary carry) |
| `subtract` | | N | | | The last arithmetic was a subtract, for DAA |
| `decimal` | D | | | | Binary-coded decimal arithmetic |
| `interrupt` | I | | I | | IRQ masked |
| `fast-interrupt` | | | F | | FIRQ masked |
| `memory-mode` | T, on the MELPS 740 | | | | A zero-page byte stands in for A |
| `entire` | | | E | | Complete register state stacked for RTI |

A flag's letter is reported with its word (`name the C flag by its word, 'carry'`), as are branch conditions
such as `NZ`, which say the same as `zero` with its meaning turned around. The words come from the CPU's
instruction-set description (the `flag` lines of `OpcodeTables.txt`, `Z80Isa.txt`, `M6809Isa.txt`, `HD6309Isa.txt`, `M740Isa.txt` and
`I8080Isa.txt`), with what each flag means. Comment hovers are shown only for explicit links, not for bare symbol or flag names. Hovering anywhere
inside a link shows its target's documentation, including on its display text or module qualifier. A
new CPU names its flags with the same words, adding one only for a flag no CPU has had. Instruction-link
hovers use the CPU at the include site; when the same line is included under different CPUs, no instruction
hover is shown until their CPUs agree.

### 2.3 Text formatting

These follow Natural Docs:

- Paragraphs are separated by an empty `;;` line.
- Bullet lists: lines starting with `-`, `*` or `+`.
- Definition lists: `name - description`, aligned or not. Inside the sections of 2.1, `name = description`
  is the usual spelling.
- Code blocks: lines starting with `>`, or a block between `(start code)` and `(end)`.
- Emphasis: `*bold*` and `_underline_`.
- Links: see section 4.

Two additions:

- Inline code in backticks: `` `lda #$A0` ``.
- A **register or parameter reference** in braces, such as `{A}`, refers to an entry of the routine's own
  `In:`, `Out:` or `Parameters:` section. This is the equivalent of `<paramref>`. The tools check the name,
  and the reference renders in code style.

### 2.4 Historical names

A definition whose name differs from the one a manual, listing or other source gave it keeps the old name in an
`Also:` section. A name from a document is never dropped: it is the definition's name, or in its `Also:`, or,
where an `Also:` would clash with another definition or old name in the same assembly or can't apply (in a macro's
body, one the build expands more than once or whose name differs in each expansion, below), named in the definition's prose with the document that gives it.

```asm
;; Prints a character through the output hook.
;; In: A = the character, with its high bit set
;; Also: COUT (A2RM78)
CharacterOut = $FDED
```

- **Items** are comma-separated: the name, then in parentheses the keys of the documents that use it, from
  the bibliography (`COUT (A2RM78, A2RM79)`). A definition may have several names.
- **The bibliography** is the table in [Bibliography.md](Bibliography.md), which the SDK ships. A
  `Bibliography.md` in a source's folder, or any folder above it, adds documents of its own or replaces a key.
  The citing file's nearest bibliography takes precedence.
  Hover on a definition lists the historical names without citations. In the source comment, hover on a key
  for an **Open bibliography** link to the cited row in VS Code's Markdown Preview. Go to Definition opens
  the same row in the Markdown source. If Markdown Preview scroll synchronization is disabled, the link
  also opens the Markdown source at that row.
- **The assembler** reads `Also:` sections and resolves an old name to its definition wherever no symbol has
  that name, so a listing typed in from a book (`jsr COUT`) assembles. A definition of the same name wins. An
  old name that two definitions in the assembly give is an error where code uses it, naming both. Old names are
  plain: `Monitor::RDKEY` does not reach `Monitor::ReadKey`'s `RDKEY`. Conditional assembly sees old names as
  code does, for definitions earlier in the source (`.ifdef COUT`, `.if COUT = $FDED`).
- **What can have one:** a label, constant or `.proc` entry, or a member of a `.struct`, `.union` or `.enum`,
  including one in a macro's body (below). An `Also:` on a `.scope` or a named `.struct`, `.union` or `.enum` is a
  lint error and names nothing (`OLD::Member` does not resolve); one on a member that opens a nested type
  (`INNER .struct Inner`) names the member. A member's own name may be its old name too (`;; Also: COMMAND (DOS33)` on
  `Iob::COMMAND`), since it does not resolve outside its type without a `.using`; two types that both do that for
  the same name clash, as any shared old name does. `.sizeof` takes only a `.proc`'s current name. An old name for a
  `.set` variable is the value it had where it was documented, not where code uses it. Two definitions in different
  branches of conditional assembly (one model's routine and another's) can share an old name: each build has only
  one of them.
- **In a macro's body:** each expansion defines the definition again, so an old name reaches it only when the
  build expands that line exactly once. It then reaches the symbol that expansion defines, qualified by any scope
  around the expansion, wherever any other old name does: in the assembler (and in conditionals after the
  expansion), links, the lint, the editor and the debugger; the quick fix writes the qualified name. An expansion in a branch
  of conditional assembly the build leaves out doesn't count, and one inside another macro's expansion does.
  - **Expanded more than once:** the old name reaches none of the definitions, and the lint reports an `also`
    error saying how many times the build defines it: give the old name in prose instead. A conditional between
    the first expansion and the second sees the first one's old name, since the assembler learns of the second
    only when it gets there.
  - **Not known:** where the documentation has no assembly's definitions (in the editor while the file has errors,
    or from a debug file), it can't count expansions, so these old names reach nothing there. Two expansions in
    the same scope are such an error: the assembler reports the duplicate symbol, and the lint can't count them.
  - **Never expanded:** the old name reaches nothing, and its `Also:` gets no diagnostic: the build has no
    definition, as for one in a branch it leaves out, and a build that expands the macro checks it. The exceptions
    are the names below that no build could give, which the lint reports either way. Unlike an old name in a
    branch the build leaves out, a link by it reaches nothing either, and the lint reports the link; link by the
    current name instead.
  - **Two macros' bodies that define the same name** share one topic, but each old name reaches the symbol its
    own macro's expansion defines. An old name that two definitions in the topic give (two macros' bodies, or one
    and a definition outside it) is a lint warning, as for any two definitions.
  - **A name that differs in each expansion** gets no old name: one a parameter gives (`name:` in
    `.macro Entry name`, or in the body of a macro defined in `Entry`'s), a `.local` name, or a cheap local
    (`@loop`). Nor does a `.set` variable in a macro's body, which has a version for each assignment. The lint
    reports an `also` error on each, whether or not the build expands the macro, and even where expansions are
    not known, since no build could give these names.
  - A definition outside the macro that shares the name keeps its own old names, whatever the macro's
    expansions, except one an expansion's `Also:` gives too: that old name is ambiguous, in code and in links,
    like any old name two definitions give.
  - This holds for a `.macro` body, native or ca65. Don't give old names in a Merlin (`MAC`) or MACRO-10
    (`DEFINE`) macro's body: the assembler gives them nothing there. In a ca65 source, the short `.mac` and
    `.endmac` count as `.macro` and `.endmacro`.
  - **In an anonymous `.scope`:** an expansion there defines a symbol the assembly doesn't publish. The assembler
    still gives it the old name when the build expands the line once, but the documentation and the editor can't
    see it, and the lint can't count such expansions: with one there and one elsewhere, the editor shows the old
    name reaching the other while the assembler resolves nothing. Name such a definition's old name in prose.
- **Members:** a member's old name reaches the qualified member: `;; Also: IBCMD (DOS33)` above `COMMAND .byte`
  in `.struct Iob` makes `lda #IBCMD` assemble as `lda #Iob::COMMAND`, and `<IBCMD>` link to it. Two types may
  have members of the same name (`Iob::VOLUME`, `FileParameters::VOLUME`), but not the same old name, as for any
  two definitions. The quick fix writes the qualified name, since a member's own name does not resolve outside
  its type unless a `.using` names the type.
- **The debugger** resolves an old name in a watch or expression to its definition's value. A watch has no place
  in the source, so no `.using` applies to it: an old name wins over a scoped member's plain name there.
- **A `.using`** comes before old names: where `.using Iob` is in effect, `VOLUME` is `Iob::VOLUME` even if
  another definition gives `VOLUME` as an old name. The editor warns at such a use (`using-shadow`), since code
  typed in from a listing means the old name's definition; its quick fixes write either full name, the one the
  `.using` gives first, which keeps the bytes the same.
- **The editor** treats an old name as its definition: hover (which says it is a historical name), go to
  definition, and links (`<COUT>`). Completion matches old names too, so typing `COUT` offers `CharacterOut`,
  and workspace symbol search finds `CharacterOut (COUT)`. With the `historical-name` rule on ([it is off by
  default](#rules-that-are-off-by-default)), each use in code gets an information message, with a quick fix that
  writes the current name.

## 3. Inheriting and including documentation

### 3.1 `Inherit:`

The `<inheritdoc>` equivalent copies another topic's documentation.

```asm
;; Inherit: <GETLN>
;; Does not print the prompt first.
GETLN1:
```

- **Target.** It can be any link target (section 4). Without one, `Inherit:` alone means:
  - the same name in the other model's branch, for a topic under `.if`;
  - otherwise, the first label of the routine this label is an `Entry:` of.
- **Merging.** Like `<inheritdoc>`, the comment's own parts win, and each part is inherited whole:
  - The summary, the remarks, and each section are inherited unless the comment gives its own.
  - A section given locally replaces the inherited one completely.
  - Local text after `Inherit:` (on the following lines, before any section) is added after the inherited
    remarks.
- **Choosing sections.** `Inherit: <GETLN> In, Out` inherits only those sections, like `<inheritdoc path>`.
- **Chains** are followed. A cycle, or a target with no documentation, is an error.
- **When shown,** inherited text carries an "Inherited from GETLN" note.

Typical uses:
- alternate entry points;
- one model's version of a routine documented once for both;
- a wrapper that only switches ROM banks and calls the real routine, such as the Monitor's `HOME` and the
  firmware's routine for it.

### 3.2 `Include:`

The `<include>` equivalent takes documentation from a documentation file instead of a symbol:

```asm
;; Include: <docs/firmware/cx-functions.txt#Function $10>
```

The file is in Natural Docs text format. The part after `#` names a topic in it, and its documentation is
merged like `Inherit:`. Use it for documentation shared by several sources, or written outside the code,
such as a protocol both a ROM and a program follow. The path is relative to the source file, then to the
repository root.

## 4. Links

### 4.1 Syntax

| Form | Meaning |
| --- | --- |
| `<Target>` | Link to a target, shown as its name |
| `<text at Target>` | Link shown as `text` (Natural Docs' named-link syntax) |
| `https://...` | A bare URL is linked as is |
| `<text at https://...>` | Named external link |
| `<text at doc:path/file.md#anchor>` | Link to a documentation file in the repository |

### 4.2 Targets

| Target | Resolves to |
| --- | --- |
| `NAME` | A symbol, macro or definition (4.3) |
| `Scope::NAME`, `::NAME` | A qualified symbol, as the assembler resolves it |
| `Module:NAME` | A symbol in a named SDK module, from its root file's name: `Monitor:COUT`, `Firmware:B_FUNC`, `AppleSoft:CHRGET`, `BlockController:BlockControllerDriver`, `Level2:READY` |
| `$F800` | The documented label at that address, in the topic's model and memory area |
| `NAME@Original`, `NAME@Enhanced` | That model's version of a name that differs between models |
| `NAME#Section` | A section of a topic: `<PLOT#Keeps>` |
| `.directive` | The assembler's documentation for a directive: `<.repeat>` |
| `LDA`, `lda` | The instruction's documentation, when no symbol has that name |
| `File.asm` | A file's topic |

### 4.3 Resolving a plain name

A plain `NAME` is looked up in this order. The first match wins.

1. The comment's own `{parameters}` and section entries, when written `{NAME}` (section 2.3).
2. The assembler's scope rules, from the scope the definition is in, outward to the file's root.
   Then the scopes named by the `.using` directives in effect at the comment, innermost directive first, as
   code there would find them ([NativeAssembly.md](NativeAssembly.md), "Using a scope's names"); a name two
   scopes of one directive define is ambiguous.
3. The rest of the current assembly: other files included or composed into it, such as `m6502.asm` under
   `applesoft.mac`.
4. The other SDK modules for the same machine (such as the Monitor, firmware, Applesoft, Integer BASIC, DOS
   and slot ROMs on the Apple II, or the Model I's ROMs), using the build for the topic's model.
5. Macros and `.define`s, then directives and instructions.

A macro of another module that has an instruction's name, such as the P-Code card's `LDA`, is reached only with its
module (`Ti99PcodeSystem:LDA`): the plain name means the instruction.

At each step, a name that is no definition's but is a historical name in an `Also:` section (section 2.4)
reaches that definition.

When modules of several folders define a name in step 4, the link means the one in the source's own folder, or in the
nearest folder above it that has one. Where none has, it means the one in the folder that holds all the others'. So a
Dragon's source reaches the Dragon's BASIC, and a Color Computer's its own.

If a step still finds the name in more than one place, the link is **ambiguous**. Examples are a name defined in
both firmware sources, or in both branches of an `.if` with different meanings. The lint reports it, the
link renders to the first match, and the author qualifies it (`Monitor:`, `@Enhanced`).

A source that builds several variants with `.if`, such as DOS 3.3 and 3.2, the Monitor's four models or
Applesoft's builds, is documented once and linted once per build. In each build a link reaches only what that build
assembles. Steps 2 and 3 pass over a definition in a branch the build leaves out, a macro defined there and the
definitions in its body, and a historical name only such a branch gives. If the build has no definition of the
name there, the link reaches nothing: it does not fall through to another module. A link that names the source's own
module (`Monitor:`) also reaches this build's definition first. It reaches another build's only through that build's
set, where the editor or the lint has one (`Firmware:SELFTEST@Original`). When no set has the definition, the lint
reports the link in each build that lacks it. A link in a branch the build leaves out is reported for this reason only
by the builds that take the branch. So in a comment every build assembles, link only what every build defines, and
name the others in backticks or describe them. The names in a section's entries (`In:`, `Uses:`) are not links and may
name another build's definitions. A macro the build defines but never expands keeps its body's definitions: a
library's macro that no build expands looks the same as one that only another build expands. In a macro the build
expands, a definition in a branch of the body that no expansion takes is another build's. A comment in the body of a
macro the build doesn't expand is checked by the builds that do. Documentation without the assembly's report of what
it skipped, such as a debug file's, links every branch as before, as does one whose assembly failed.

An unresolved link is a warning in the editor. It renders as plain text, never as a
broken link.

### 4.4 Rendering

| Output | A code link becomes | An external or `doc:` link becomes |
| --- | --- | --- |
| Hover and completion | A Markdown link that opens the definition's file and line | A Markdown link |
| Generated C# docs | `<see cref="..."/>` when the target is an exported member, otherwise `<c>NAME</c>` | `<see href="..."/>` |

`$address` and `@model` links render as the resolved name, so a reader sees `COUT` even when the source says
`<$FDED>`.

## 5. Checked contracts

- **`Keeps:`.** When a call to a documented routine returns (the PC returns to the caller with the stack
  back at its depth, as for cycle counting), the debugger compares each listed register, flag (by its word) and
  memory location with its value at entry. A difference is reported with the routine, the item and both values. It
  is a debugger warning, optionally a stop, not an assembly error. `Keeps: none` documents that nothing is
  preserved. Sections that apply only to one model (from `.if`) are checked only on that model.

  A call to an `Entry:` label is checked against the routine's `Keeps:` too, where the label has no comment of
  its own; a label with a comment of its own is checked against that comment's `Keeps:` and `Uses:`, if any. An
  entry whose meaning ends in a keeps clause, as `Aux = stores from an auxiliary byte; keeps A`, or
  `; keeps nothing` for one that relies on its caller to save the registers, is checked against that clause
  instead of the routine's `Keeps:`, and not for `Uses:`; where the label's own comment has a `Keeps:` or `Uses:`
  that applies in the build and model, that comment wins, and a label at the same address with no comment of its
  own takes the clause too. A routine's own contract at its start wins over another routine's entry at that
  address, and a keeps clause over another routine's entry without one. The clause names items as `Keeps:` does,
  each with an optional note in parentheses, separated by commas or, unlike `Keeps:`, "and"; the documentation
  check warns about one it does not know.

  The launch option `checkContracts` selects `warn` (the default: a Debug Console message), `stop` (also stops, with
  reason `exception`, at the instruction after the call) or `off`. With `warn`, ticking the **Routine broke
  its Keeps: promise** exception filter in VS Code's Breakpoints view also stops; its hover explains it. The
  filter is listed only when some loaded source has a `Keeps:` section and `checkContracts` is not `off`.
- **`Uses:`** is checked the same way when the launch option `checkUses` is true: a change to `A`, `X` or
  `Y` (on the 6502), `A`, `B`, `C`, `D`, `E`, `H`, `L`, `IX` or `IY` (on the Z80), `A`, `B` or `X` (on the
  6800), `A`, `B`, `X`, `Y` or `U` (on the 6809 and the 6309, not the 6309's added registers), or `A`, `B`, `C`, `D`,
  `E`, `H` or `L` (on the 8080 and 8085)
  that the routine's `Uses:`, `Out:` and `Keeps:` sections don't mention is reported.
- **Static contract analysis** ([`AnalysisContracts`](../src/Retrocore.Assembler/Assembler/AnalysisContracts.cs))
  also checks documented `Keeps:` and `Uses:` register contracts across an assembled program's control-flow paths
  without running the machine, using the instruction effects in each CPU's ISA description. The language server
  runs it after the other checks, off the edit path, and reports what it finds under `keeps`, `uses`,
  `never-taken` and `unreachable` below ([StaticAnalysis.md](StaticAnalysis.md#in-the-editor)).
  An MC6800 indexed write whose X value cannot be established may change any assembled byte not mapped as ROM.
  An unknown indexed call or jump, or a change to executable bytes or hardware vectors, may lead to a new writer,
  so affected routines are left unverified. Hardware vectors are sensitive even when their initial bytes are absent;
  the scan follows defined targets, including byte-emitted handlers, and treats conflicting vector or reachable
  instruction overlays as ambiguous. Unobserved transfers do not establish fixed branch conditions or limit an
  entry to its known callers. A path into code assembled for a different CPU is not followed, but compatible stores
  there can still mark a routine as patched; shared MC6800/MC6809 direct encodings account for the 6809's direct
  page. For MC6800 code, reaching a foreign-CPU path leaves writable code unverified.
- **The lint** checks the following. The language server leaves out the rules about style until they are turned on
  ([below](#rules-that-are-off-by-default)): `;;` placement, `Also:` items, the style guide's checks and
  undocumented exports.
  - section names and entries against section 2.1, and registers and flags against the routine's CPU
    (section 2.2);
  - `{references}`, links and `Inherit:` targets;
  - that `Entry:` labels lie inside the routine;
  - that each `;;` block sits directly above a definition it can document (section 1.2);
  - uses of a definition with a `Deprecated:` section, at each use; mnemonics, register operands, and
    section names are not symbol uses, even if a deprecated or historical name has the same spelling.
    Name-use diagnostics also skip lines known to be inactive in the build and definition tests such as
    `.defined(OLD_NAME)` and `.ifdef OLD_NAME`, where the spelling being tested matters;
  - `Also:` items: their form, that their keys are in the bibliography, and that an old name is not also a
    definition or another definition's old name; in a macro's body, that the build doesn't define it more than once
    and its name doesn't differ by expansion (section 2.4);
  - in a source whose first line is `; retrocore: style=strict`, the style guide's checks
    ([AssemblyStyle.md](AssemblyStyle.md));
  - that every exported symbol is documented, by its own comment or as an `Entry:` (or stacked label) of a
    documented routine;
  - when they are turned on ([below](#rules-that-are-off-by-default)), unlinked names in a strict source's prose and
    old names in code.

  Each diagnostic names its rule, by an ID the editor shows as the diagnostic's code and messages printed outside
  the editor end with in brackets (`Line is over 120 columns. [line-length]`). "Off by default" is everywhere; the
  style rules are off by default in VS Code only:

  | ID | What it reports |
  | --- | --- |
  | `line-length` | A line over 120 columns. |
  | `ascii` | A character outside plain ASCII. |
  | `trailing-doc` | A trailing `;;` comment, which goes above the definition instead (a type's member may have one). |
  | `label-alone` | A label sharing its line with code. |
  | `address-name` | A name that is only an address, such as `L_F8C2`. |
  | `column-zero` | A definition, label or block directive outside a routine not at column 0. |
  | `indent` | Instructions and data not 4 columns in; a routine's lines, labels included, not one level in from its `.proc`; a macro's body not one level in per block; a type's members not one level in, or a nested type's not one more. |
  | `comment-indent` | A comment not indented like the code it describes. |
  | `unlinked-name` | Prose naming a documented definition without a link. Off by default. |
  | `link` | A link to no definition, file or address. |
  | `ambiguous-link` | A link that names definitions in more than one place. |
  | `also` | Every `Also:` problem: its form, its bibliography keys, a name already taken, one in a macro's body that can't reach its definition. |
  | `sections` | The sections' form: `Entry:`, `Members:`, `Parameters:`, `Inherit:`, `Include:`, `Flags:`, register lists, `name = meaning` entries, `{name}` references. |
  | `historical-name` | Information on a use of an old name in code, with its quick fix. Off by default. |
  | `deprecated` | A use of a definition with a `Deprecated:` section. |
  | `using-shadow` | A use of an old name that a `.using` makes mean another definition, with quick fixes for either name. |
  | `undocumented-export` | An exported symbol with no `;;` documentation. |
  | `placement` | A `;;` block that documents nothing it can (section 1.2): errors only. |
  | `exclusion` | A problem with an exclusion itself: an unknown ID, a misplaced one, or one that turns nothing off. |
  | `keeps` | A register or flag `Keeps:` (or an entry's keeps clause) lists that a path to a return surely changes, at the instruction that changes it. |
  | `uses` | A register a routine with `Uses:` surely changes that `Uses:`, `Out:` and `Keeps:` don't list, at the instruction that changes it. |
  | `never-taken` | Information on a conditional branch, call or return whose flags are the same on every path to it, so it is never taken; faded as unnecessary. |
  | `unreachable` | Information on code that only the way a condition never goes reaches; faded as unnecessary. |
  | `user-warning` | The assembler's: a `.warning` directive's message. |
  | `indirect-page-wrap` | The assembler's: an NMOS 6502 `JMP ($xxFF)`, which reads its target's high byte from `$xx00`. |

  The IDs are a public contract: a rule may be split, with its old ID still covering both, but not renamed.

  An `ignore=` exclusion (AssemblyStyle.md, [Turning a rule off](AssemblyStyle.md#turning-a-rule-off)) turns a
  rule off for a file, a line of code or a `;;` block, and `unlinked-name`, `link`, `ambiguous-link`,
  `address-name`, `label-alone`, `historical-name`, `deprecated`, `using-shadow`, `keeps` and `uses` can be narrowed
  to names (`ignore=link:Nowhere`, `ignore=keeps:X|Y`); another rule with a name is an error. Errors can't be
  ignored, so naming `placement` or `exclusion` is an error. An unknown ID is a warning, and an exclusion that turns
  nothing off is information. That is reported only where the lint looked: `historical-name`, `deprecated`,
  `using-shadow`, the four analysis rules and the assembler's two are not the documentation lint's but the editor's
  (and the CI check of the repository's sources), the analysis rules and the assembler's only on an assembly without
  errors, not on a line conditional assembly left out, and in a file several builds include, by the build it belongs
  to; `retrocore build` reports the assembler's rules' unused exclusions too, when no target that read the file used
  them and every target built and was checked (none left out by `--target`); and a `;;` block of a definition
  another build assembles is checked by that build.

  A `keeps` or `uses` warning is in code, but breaks a promise in a `;;` block: an exclusion that covers that
  block's `Keeps:`, `Uses:` or `Entry:` line covers the warning too, so the reason can sit with the promise, on the
  plain comment line above the block (`; retrocore: ignore=keeps:X -- INX in GetNumber and DEX in PushNoun`). The
  warning's quick fixes write one there, where the block is in the warning's file, as well as on its own line where
  that line has room. A section a routine inherits is promised by the routine's own `;;` block, which inherits it, so
  the exclusion goes above that block, not above the routine it comes from. In a file several builds include, as a
  shared BASIC source, an analysis rule's exclusion is reported unused only by the build the file belongs to.

  Link an actual definition; use backticks for literal error messages, commands as typed, and spellings quoted from a
  listing.

### Rules that are off by default

The rules about style are off by default in VS Code, so that a user's sources are not held to this repository's style:
`line-length`, `ascii`, `trailing-doc`, `label-alone`, `address-name`, `column-zero`, `indent`, `comment-indent`,
`undocumented-export`, `placement` and `also`, and Pascal's ([PascalStyle.md](PascalStyle.md#checking-a-source)). The
setting `retrocore.lint.enabledRules` turns them on by ID; this repository's `.vscode/settings.json` names them all.
The first eight also need the source's `style=strict` line. Everything but the editor runs the style rules without
being asked: `DocumentationResolver` leaves out only what `DocumentationResolver.DisabledRules` names, so the tests CI
runs check the repository's sources with all of them. `retrocore build` prints none of them, on or off.

`unlinked-name` and `historical-name` are off by default, in the editor and in the CI check of the repository's
sources, as they report too much that is right as written. (`ConvertedSourceTests` still checks that converted sources
use current names, by the names their own build gives.) To turn one on in VS Code, add its ID to
`retrocore.lint.enabledRules`; other callers set `DocumentationResolver.EnabledRules`. While one is off, its
`ignore=` exclusions are still valid and are not reported as unused. Hover, links, go to definition and completion
still know a historical name, and `using-shadow` still reports one that a `.using` changes.

`unlinked-name` skips scopes, historical names, and other modules' definitions named by a plain capitalized word,
such as `Report`. For ordinary prose that should remain plain throughout a workspace, set `retrocore.lint.unlinkedNameWords`
to a list of case-sensitive names in VS Code's workspace or user settings. The editor combines the user, workspace
and folder lists; there are no default words. This affects `unlinked-name` warnings only, not explicit links or other
rules. The warning's quick fixes add its name to the workspace's or the user's list.

## 6. Open questions

- **Automatic linking.** Linking bare names that match symbols, without angle brackets, would suit the
  existing comments. It risks false links for short names such as `A1` or `CH`.

## 7. Implementation

| Part | Where |
| --- | --- |
| Parser and model (`;;` blocks, sections, links) | `src/Retrocore.Assembler/Documentation/DocumentationParser*.cs`, `DocumentationComment`, `DocumentationSection`, `DocumentationText` |
| Topics with assembly values, `.if` merging | `DocumentationSet`, `DocumentationTopic` |
| Links, `Inherit:`, `Include:`, the lint | `DocumentationResolver*.cs` |
| Rule IDs and exclusions | `DocumentationRules`, `DocumentationParser.Exclusions.cs`, `DocumentationExclusions` (the one filter the editor and the tests use) |
| Hover, completion, editor diagnostics | `src/Retrocore.Debug/Language/DocumentationMarkdown.cs`, `LanguageWorkspace.Documentation.cs`, `LintEditor.cs` (rule codes, exclusion quick fixes, rule completion and hover) |
| `Keeps:`/`Uses:` checks and the Variables scope | `src/Retrocore.Debug/DebugContracts.cs`, `DebugSession.cs` |
| C# summaries for exports | `src/Retrocore.Generators/ExportDocumentation.cs` |
| Highlighting | `extension/scripts/generate-grammar.mjs` (`comment.line.documentation.retrocore`, and `comment.line.pragma.retrocore` for `; retrocore:` words and rule IDs) |

The SDK's ROM sources use the format, and `SdkDocumentationTests` keeps them free of lint problems. Its
`EveryRepositorySourceIsCleanInTheEditor` lints every assembly source under `src` and `sample` as the editor reads
it, without a list of folders, so a new source is covered from its first commit, and CI runs it on every pull request.
