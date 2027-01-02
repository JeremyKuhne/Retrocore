# Native assembly language reference

The native dialect is Retrocore's own assembly language. It reads the same on every CPU: 6502-family, Z80, 6800, 6809,
8080, 8085, 8086, 68000 and TMS 9900 sources, and the TI-99/4A's GPL byte code, share their directives, expressions,
preprocessing and scopes, and differ only in their instructions. The SDK's ROM sources are written in it.

Native borrows ca65's preprocessing (macros, `.define`, `.struct`, `.charmap` and its functions) but has its own
expression syntax, and it writes Z80, 8086 and 68000 memory operands in brackets so that parentheses always group.

Every example in an `asm` block on this page assembles; [`NativeAssemblyDocsTests`](../tests/Retrocore.Tests/NativeAssemblyDocsTests.cs)
checks them.

- [Selecting the dialect](#selecting-the-dialect)
- [Lines, labels and comments](#lines-labels-and-comments)
- [Expressions](#expressions)
- [Symbols](#symbols)
- [Data](#data)
- [Layout and sections](#layout-and-sections)
- [CPUs and instructions](#cpus-and-instructions)
- [6502 operands](#6502-operands)
- [W65C816 tooling](#w65c816-tooling)
- [Z80 operands](#z80-operands)
- [6800 operands](#6800-operands)
- [6809 operands](#6809-operands)
- [8080 and 8085 operands](#8080-and-8085-operands)
- [68000 operands](#68000-operands)
- [68030 operands](#68030-operands)
- [TMS 9900 operands](#tms-9900-operands)
- [GPL operands](#gpl-operands)
- [Macros](#macros)
- [Conditionals](#conditionals)
- [Repeats](#repeats)
- [Textual definitions](#textual-definitions)
- [Structures and enumerations](#structures-and-enumerations)
- [Character maps](#character-maps)
- [Functions](#functions)
- [Includes](#includes)
- [Exports, assertions and messages](#exports-assertions-and-messages)
- [Documentation comments](#documentation-comments)
- [Hosting the assembler](#hosting-the-assembler)
- [Limits](#limits)
- [Directive index](#directive-index)

## Selecting the dialect

Native is the default. A file's first line can name its dialect explicitly:

```asm
; retrocore: dialect=native
```

The other values are `ca65`, `merlin` and `macro10`. The same line can also opt the file in to the
[style guide's](AssemblyStyle.md) checks with `style=strict`, alone or after the dialect:
`; retrocore: dialect=native style=strict`. The documentation lint's `ignore=` word, with the rule IDs it turns
off, may follow (`; retrocore: style=strict ignore=line-length`), and text after ` -- ` is a reason for the
reader. Neither word changes what the file assembles to, and either may stand without `dialect=`. The same
`; retrocore: ignore=` comment can also end a line of code or sit above a `;;` block, for that line or block
alone (see [AssemblyStyle.md](AssemblyStyle.md#turning-a-rule-off)). An `.include` can also name the dialect of the file it
includes (see [Includes](#includes)). In VS Code, a file whose language is `retrocore-asm` is native unless its
first line says otherwise.

For a ROM source in the configured SDK directory, `; retrocore: sdk-image=$FE000, $2000` gives the editor the
image origin and size in bytes without affecting assembly outside the editor. See
[Checking a source](AssemblyStyle.md#checking-a-source).

## Lines, labels and comments

A line holds at most one statement: an optional label, then an instruction, a directive or a macro call, then
its operand. There is no statement separator and no line continuation. Indentation does not matter.

```asm
Start:  lda #1          ; a label, an instruction and its operand
        sta $0200
Done:                   ; a label on its own line
```

**Labels** end with a colon, wherever they start; a word without a colon is read as an instruction. A line
holds one label. A label names the address of the statement after it on the line, or of the next statement.
A label on a preprocessing directive's line, such as `Table: .repeat 4`, names the address where the
directive appears. As in ca65, it is defined only when the code just before the directive is assembled, so a
label on `.else` or `.endif` belongs to the block that line closes. A label cannot be on a `.endmacro` or `.endrepeat` line, which ends
every expansion of its body.

**Comments** start with `;` and run to the end of the line, except inside a string or character. `;;` starts a
[documentation comment](#documentation-comments), which the assembler treats as an ordinary comment.

**Identifiers** start with an ASCII letter, `_` or `@`, and continue with letters, digits and `_`. Characters
after the first may be any Unicode letter or digit. `.` is never part of a name. An identifier starting with `@`
is a [cheap local](#cheap-local-labels).

**Case.** Mnemonics, directives, register names and `.cpu` names ignore case. Symbols, scopes, macros and
`.define` names do not: `Label` and `label` are different symbols.

## Expressions

Expressions are evaluated in 64-bit signed integers, and overflow is an error.

### Literals

| Form | Example | Notes |
| --- | --- | --- |
| Decimal | `42` | |
| Hexadecimal | `$1F`, `0x1F` | |
| Binary | `%1010` | `%` is never the remainder operator; use `.mod`. |
| Character | `'A'` | One character, no escapes; its code goes through the [character map](#character-maps). `'AB'` is an error: strings use double quotes. |
| String | `"text"` | Used in data directives and string functions. Backslashes are literal by default; see [string escapes](#string-escapes) for data. |
| Current address | `*` | The address of the current instruction, or of the current element in a data list. |

### Operators

From tightest to loosest; binary operators associate to the left.

| Operators | Meaning |
| --- | --- |
| `-` `+` `~` `<` `>` `.not` (unary) | Negate, plus, bitwise NOT, low byte, high byte, logical NOT. They apply to the next primary: `<Label+1` is `(<Label)+1`, so write `<(Label+1)`. |
| `.lobyte(e)` `.hibyte(e)` `.bankbyte(e)` | Bits 0-7, 8-15 and 16-23. The parentheses are required. |
| `*` `/` `.mod` | Multiply, divide (truncating), remainder (with the dividend's sign). |
| `+` `-` | Add, subtract. |
| `<<` `>>` | Shift; the count is 0-63. |
| `&` | Bitwise AND. |
| `^` | Bitwise XOR. |
| `\|` | Bitwise OR. |
| `=` `==` `!=` `<` `>` `<=` `>=` | Comparisons, giving 1 or 0. `=` and `==` both test equality. |
| `&&` `.and` | Logical AND, giving 1 or 0. |
| `.xor` | Logical exclusive OR. |
| `\|\|` `.or` | Logical OR. |

Both operands of a logical operator are evaluated: `0 && (1/0)` is a division by zero.

Native's precedence is C's, which is not ca65's: in ca65, `&` binds like `*` and `|` like `+`. Write
parentheses when a source must read the same in both.

```asm
Mask = %1010 | $F0 & ~$0F         ; | is looser than &: %1010 | ($F0 & $F0) = $FA
Low = <$1234                      ; $34
High = >$1234                     ; $12
Bank = .bankbyte($123456)         ; $12
Ok = (Low = $34) && (High = $12)  ; 1
Left = -7 .mod 3                  ; -1
```

Not part of the dialect: `<>` for inequality, which is an error (use `!=`), unary `!` (use `.not`), and `%`
as remainder.

## Symbols

### Constants, variables and labels

| Form | Defines |
| --- | --- |
| `Name = expr`, `Name := expr` or `Name: .equ expr` | A constant. It may use labels and later symbols, and is fixed once defined. |
| `Name .set expr`, `Name: .set expr` or `.set Name, expr` | A variable. Each assignment is a new value; a use sees the latest assignment before it in the source. |
| `Name:` | A label: the address of what follows. |

Constants, variables and labels share one namespace per scope, and defining a name twice is an error. Forward
references are allowed anywhere the value is needed only at the end: the assembler lays the program out again
until every address settles. A few places need a value already known at that point in the source: conditionals,
repeat counts, `.incbin` offsets, `.charmap`, structure counts and numeric function arguments.

```asm
Count .set 1
Count .set Count + 1     ; 2
Size = End - Start       ; a forward reference
Start:  .byte Count
End:
```

A host can predefine symbols, which then behave like constants at the top of the source. The SDK's sources
use this for variants:

```asm
.ifndef ENHANCED
ENHANCED = 1             ; the default when the host does not set it
.endif
```

### Scopes

`.scope Name` ... `.endscope` opens a namespace, and `.scope` without a name opens an anonymous one.
`.proc Name` ... `.endproc` does the same and also defines `Name` as the address of its first statement.
`A::B` names `B` in scope `A`, and `::Name` starts at the outermost scope.

```asm
.proc Clear
        ldx #0
Loop:   sta $0400,x      ; Clear::Loop
        inx
        bne Loop
        rts
.endproc

        jsr Clear
        jmp Clear::Loop
```

The rules follow ca65:

- A plain name resolves to the innermost enclosing scope that defines it, even later in the source.
- In `A::B`, `A` is a scope already opened at that point, or else a later one.
- Symbols and scopes are separate: `Value = 1` and `.scope Value` can coexist.

A `.scope` or `.proc` line cannot carry a label.

#### Continued scopes

`.scope Name continued` goes on with a scope opened and closed earlier in the same enclosing scope, for a family
whose code is spread among other code, as in a ROM whose routines sit at fixed addresses. The pieces are one
scope: a name defined in any piece is visible in all of them, `Name::Member` reaches it from outside, and a name
defined in two pieces is a duplicate. A plain second `.scope Name` is still an error, and a `.proc` cannot be
continued. A scope in pieces has no one size, so `.sizeof` refuses it, in an equate as anywhere else. Retrocore's own syntax: ca65 has no
equivalent.

```asm
.cpu Mos6502
.org $0300

;; The Monitor's commands.
.scope Commands

;; Starts a program.
.proc Go
    jmp List
.endproc

.endscope

;; Code between the pieces.
.proc Other
    rts
.endproc

; Commands: the listing command, after the other code.
.scope Commands continued

;; Lists memory.
.proc List
    jmp Go
.endproc

.endscope
```

#### Using a scope's names

`.using Scope[, Scope ...]` makes the named scopes' names usable without their `Scope::` prefix, from the line
after it to the end of the `.scope` or `.proc` that contains it, or to the end of its file at file level. It does
not reach into an included file, an included file's `.using` does not leak out of it, and one in a continued
scope's piece applies to that piece only. There is no `.endusing`: a stretch that needs one is a scope.

Each operand names an existing scope or `.proc` (a named `.struct`, `.union` or `.enum` is a scope too, so
`.using Iob` reaches `Iob`'s members), defined before or after the directive, as code at that point
would write it: plain (`Columns`), qualified (`Firmware::Columns`) or absolute (`::Columns`), resolved as a
qualified name's first part is. A plain name then resolves in this order:

1. The scopes that contain the use, innermost first, as without `.using`: a name the code's own scopes define
   wins, even later in the source.
2. The scopes the `.using` directives in effect name, the innermost (latest) directive first. One directive's
   scopes are searched together: a name two of them define is an error where it is used, "'N' is in both A and
   B; qualify it".
3. [Historical names](#historical-names).

So a `.using` only lets an otherwise unresolved name be found; it never changes what a resolving name means.
Qualified names, cheap locals and anonymous labels are not affected, and neither are definitions: a label defined
after `.using A` is in the current scope, not in `A`, and `.export` and `.global` do not reach into a used scope.
Conditional assembly sees the same names as code. A `.using` that names no scope is an error; one whose scopes give
the code no name is not, but the editor shows it as unnecessary (code and conditionals count as uses; a `;;` link
does not). A `.using` line cannot carry a label. Retrocore's own syntax, in the native dialect only: ca65 has no
equivalent.

```asm
.cpu Mos6502
.org $0300

;; The 80-column firmware's state.
.scope Columns

;; The cursor's column.
CursorColumn = $057B

;; The display mode.
Mode = $04FB

.endscope

;; Moves the cursor to the left edge.
.proc Home
    .using Columns
    lda #0
    sta CursorColumn            ; Columns::CursorColumn
    lda Mode
    rts
.endproc
```

### Cheap local labels

A name starting with `@` belongs to the stretch of source since the last ordinary symbol was defined, so the
same `@name` can be reused after each routine's label. It cannot be qualified with `::`.

```asm
First:  ldx #3
@loop:  dex
        bne @loop
Second: ldy #3
@loop:  dey
        bne @loop
```

### Anonymous labels

A `:` alone defines an anonymous label. `:+` refers to the next one, `:++` to the one after, and `:-`/`:--` to
those before.

```asm
:       dex
        bne :-
        beq :+
        nop
:       rts
```

### Names shaped like registers

A word in a register's place in an operand is the register, even when a symbol has that name: with `X = $12`,
`lda X,x` loads from `$12` indexed by X.

### Historical names

A `;; Also:` section gives a definition its historical names ([DocComments.md](DocComments.md), section 2.4).
Where no symbol has such a name, it resolves to the definition, so code written with the old name assembles:

```asm
.cpu Mos6502
.org $0300
    jsr COUT                    ; assembles as jsr CharacterOut
    rts

;; Prints a character through the output hook.
;; In: A = the character, with its high bit set
;; Also: COUT (A2RM78)
CharacterOut = $FDED
```

A symbol of the same name wins. An old name that two definitions give is an error where code uses it.

In a macro's body, an `Also:` names the symbol the expansion defines, such as `Basic::COMBYT` for a macro
expanded in `.scope Basic`, when the build expands that line exactly once. A definition expanded more than once
gets no old name, and the documentation lint reports it, as it does for one whose name differs from one expansion
to the next (named by a parameter, a `.local` name or a cheap local such as `@loop`) and for a `.set` variable.

## Data

| Directive | Emits |
| --- | --- |
| `.byte e, "text", ...` | One byte per expression (0-255) or per string character (ASCII). `.byt` is a synonym. |
| `.hiascii e, "text", ...` | Bytes and string characters with bit 7 set, as Apple II text uses. |
| `.ascii "text", ...` | The strings concatenated, without a terminator. |
| `.asciiz "text", ...` | The strings concatenated, then one zero byte. |
| `.word e, ...` | 16-bit little-endian values, 0-$FFFF. |
| `.dbyt e, ...` | 16-bit big-endian values. |
| `.faraddr e, ...` | 24-bit little-endian values. |
| `.dword e, ...` | 32-bit little-endian values; negative values are stored in two's complement. |
| `.lobytes e, ...` / `.hibytes e, ...` | The low or high byte of each value. |
| `.res count[, fill]` | `count` bytes of `fill` (default 0). |

A byte value outside 0-255 is an error that suggests `<` or `>`; negative values are not wrapped.

```asm
Table:  .byte 1, 2, "AB", $0D
        .hiascii "OK"
        .asciiz "DONE"
        .word Table, $1234
        .dbyt $1234          ; $12 $34
        .faraddr $123456
        .dword -1
        .lobytes Table, $1234
        .res 4, $FF
```

### String escapes

`.feature string_escapes` enables escapes in subsequent double-quoted `.byte` (or `.byt`), `.ascii`, and
`.asciiz` operands. It does not change character literals, `.hiascii`, or include paths. The character map
applies after escape decoding, but not to numeric operands or the zero byte added by `.asciiz`.

Use `\\`, `\"`, and `\'` for literal punctuation; `\0`, `\a`, `\b`, `\f`, `\n`, `\r`, `\t`, and `\v`
for NUL, bell, backspace, form feed, line feed, carriage return, horizontal tab, and vertical tab;
and `\xNN` for exactly two hexadecimal digits. Unknown or incomplete escapes are errors.

```asm
.feature string_escapes
    .ascii "line one\r\n"
    .byte "line two\r\n\0"
    .asciiz "DONE\r"
```

## Layout and sections

| Directive | Does |
| --- | --- |
| `.org address` | Moves forward to an address, filling the gap. It cannot move backward. |
| `.align size[, fill]` | Pads to a multiple of `size`, a power of two up to the size of the CPU's address space (64K for the 8-bit CPUs). |
| `.logicalorg [address]` | Assembles following code for another address without moving in the output, as for code copied elsewhere before it runs; an empty operand returns to the output's own addresses. |
| `.dum address` ... `.dend` | Lays out labels from `address` without emitting bytes, for storage maps. |
| `.checksum` | Emits the XOR of every byte before it in the current section. |
| `.section Name, origin, size[, fill[, trim]]` | Starts a separate output section, with its own address space and capacity. A nonzero `trim` drops its unused tail. `.section Name` returns to a defined section, and `.section .text` to the default one. |

The default section starts at the host's origin and has its image size; its unused space is zero. A section
defines `__Name_SIZE__` (the bytes it uses), `__Name_LOAD__` and `__Name_RUN__`. The CPUs in the source
determine the address space; each instruction must still fit its own CPU's addresses.

For an instruction set with a program bank smaller than its address space, sequential placement of instructions,
data, reserves and alignment padding stays in that bank. An instruction must fit before the end of its **run**
bank. `.org` advances linearly by the gap to its target. `.logicalorg` changes only where the source runs;
ending it resumes the section's own run cursor. The physical load cursor can wrap at a different byte than
the run cursor. The byte order in the section does not change, and debug spans describe run addresses.

Automatic section placement follows the preceding physical load cursor, even when it lands exactly at the
start of the same bank after a wrap. Overlap is an error; use explicit placement to start in another bank.
A linear `.org` gap can make an image larger than one bank; sequential allocation, including unused tail
padding, cannot reuse load addresses. Sequential allocations within a `.dum` storage map cannot reuse
addresses after a wrap either. Actual ranges and address-based padding are checked after layout settles.
Linker `MEMORY` regions remain linear: a segment whose load ranges wrap is rejected, and linker `run=`
is not supported. The public assembler and raw-file output reject nonlinear loads; the public result does not
give the caller a load map for them.

A label on an `.org` or `.align` line names the address before the padding; put it on the next line to name the
address after.

```asm
        .org $1000
Code:   nop
        .align 16, $EA
Copied:
        .logicalorg $0300
Relocated:              ; $0300, though it follows $1010 in the output
        jmp Relocated
        .logicalorg
        .dum $80
Pointer: .res 2
Count:  .res 1
        .dend
        .checksum
        .section Vectors, $FFFA, 6
        .word Code, Code, Code
```

When the host supplies an ld65-style linker configuration, `.section Name` selects one of its segments instead,
and code before any `.section` goes to `CODE`.

## CPUs and instructions

`.cpu Name` selects the instruction set for the instructions that follow. The first `.cpu` in a source also
applies to any instructions before it; without one, the host's CPU applies.

| Name | Instructions |
| --- | --- |
| `Mos6502` | The NMOS 6502, with its undocumented opcodes (`LAX`, `SAX`, `DCP`, `ISC`, `SLO`, `RLA`, `SRE`, `RRA`, `ANC`, `ALR`, `ARR`, `AXS`, `XAA`, `LAS`, `TAS`, `AHX`, `SHX`, `SHY`, `JAM` and the extra `NOP`s). |
| `Wdc65C02` | The WDC 65C02, with `BRA`, `PHX`/`PHY`/`PLX`/`PLY`, `STZ`, `TRB`, `TSB`, `WAI`, `STP`, and the bit instructions `BBR0`-`BBR7`, `BBS0`-`BBS7`, `RMB0`-`RMB7`, `SMB0`-`SMB7`. |
| `Rockwell65C02` | The Rockwell 65C02: the WDC set without `WAI` and `STP`. |
| `Ncr65C02` | The NCR 65C02 of the Apple IIc and IIc Plus: the instructions of `65SC02`. Every other opcode does nothing, and disassembles as `NOP`. |
| `65SC02` | The 65SC02: the WDC set without `WAI`, `STP` and the bit instructions. |
| `W65C816` | The WDC 65C816, with [explicit immediate widths](#w65c816-tooling), 24-bit addresses, and a 16-bit program counter within each bank. The [Apple IIgs](AppleIIgs.md) runs it, from a launch or a [project](AppleIIgs.md#projects). |
| `Z80` | The Z80, documented and undocumented instructions alike. |
| `R800` | The R800 of the [MSX turbo R](Msx.md#the-msx-turbo-r): the Z80's instructions with `MULUB A,B` (or `C`, `D`, `E`), which multiplies `A` into `HL`, and `MULUW HL,BC` (or `SP`), which multiplies `HL` into `DE` and `HL`. |
| `M6809` | The Motorola MC6809, with page-`$10` and page-`$11` instructions, indexed postbytes, register pairs and stack register lists. |
| `HD6309` | The Hitachi HD6309: the MC6809's documented instructions and [its own](#hd6309-operands), with emulation mode's cycle counts. |
| `M6800` | The documented Motorola MC6800 instruction set. Indexed operands use an unsigned byte offset from X, not a 6809 postbyte. |
| `M6801` | The Motorola MC6801 (and MC6803): the MC6800's instructions with `ABX`, `ADDD`, `ASLD`, `LSRD`, `BRN`, `LDD`, `STD`, `MUL`, `PSHX`, `PULX`, `SUBD` and a direct-page `JSR`, and its own cycle counts. |
| `HD6301` | The Hitachi HD6301V1 (and HD6303R): the MC6801's instructions with `AIM`, `OIM`, `EIM`, `TIM`, `XGDX` and `SLP`, and its own cycle counts. |
| `M50740` | Mitsubishi's MELPS 740, as in the M50740 and M50741: the 6502 with `BRA`, and [bit instructions and others of its own](#melps-740-operands). |
| `I8080` | The Intel 8080. Its undocumented opcodes disassemble as the `NOP`, `JMP`, `RET` and `CALL` they act as. |
| `I8085` | The Intel 8085: the 8080's instructions with `RIM` and `SIM`, and the undocumented `DSUB`, `ARHL`, `RDEL`, `LDHI`, `LDSI`, `RSTV`, `SHLX`, `LHLX`, `JNK` and `JK`. |
| `I8086` | The Intel 8086 and 8088, [with memory in brackets](#8086-operands) and 20-bit addresses. The opcodes that Intel lists as not used disassemble as what they do. |
| `I80186` | The Intel 80186 and 80188: the 8086's instructions and [those they add](#80186-operands), with 20-bit addresses. |
| `I80286` | The Intel 80286: the 8086's instructions and [its own](#80286-operands), for real and protected mode, with 24-bit addresses. |
| `V30` | The NEC V30 and V20: the 8086's instructions, the 80186's and [its own](#v30-operands), with 20-bit addresses. |
| `M68000` | The Motorola 68000, with 24-bit addresses, and the 68008, which has fewer address lines. |
| `M68030` | The Motorola 68030: the 68000's instructions and [those it adds](#68030-operands), with its memory management unit's, the 68882's and 32-bit addresses. Code and data can be placed below `$7FFFFFFF`; operands reach every address. |
| `TMS9900` | The Texas Instruments TMS 9900. |
| `GPL` | The TI-99/4A's GPL byte code, from the GPL Programmer's Guide (1979). |
| `Pcode` | Apple Pascal's p-code, which has no instructions of its own: [`Pcode.asm`](../src/Retrocore.Pascal/Pcode.asm) writes each p-code as a macro. |

An instruction is a mnemonic and its operand. Where one instruction has several encodings, such as the Z80's
duplicate `NEG`s, the documented one is used.

```asm
.cpu Wdc65C02
        stz $10
        bbr0 $10, Next
Next:   bra Next
.cpu Z80
        ld a,1
```

## 6502 operands

| Operand | Addressing |
| --- | --- |
| (none) or `A` | Implied, or the accumulator: `asl` and `asl a` are the same. |
| `#e` | Immediate. |
| `e` | Zero page or absolute, or a branch target. |
| `e,x` / `e,y` | Indexed. |
| `(e,x)` | Indexed indirect (and the 65C02's `jmp (a,x)`). |
| `(e),y` | Indirect indexed. |
| `(e)` | Indirect (`jmp`, and the 65C02's zero-page indirect). The whole operand must be one parenthesized group: `(1)+(2)` is an absolute address. |
| `zp, target` | The 65C02's `BBRn` and `BBSn`. |

**Zero page or absolute.** An address that is known and below $100 assembles as zero page; one not yet known
assembles as absolute until it is. `$0010` is still zero page, since only the value decides. To choose:

- `a:e`, `!e` or a `.w` mnemonic suffix forces absolute;
- `z:e` forces zero page.

```asm
        lda #<Message
        lda $10           ; zero page
        lda a:$10         ; absolute
        lda.w $10         ; absolute
        lda !$10          ; absolute
        ldx z:$10,y       ; zero page, Y
        lda ($20),y
        jmp ($FFFC)
Message: .byte 0
```

A branch target must be within -128 to +127 bytes.

## W65C816 tooling

Use `.cpu W65C816` for native assembly and language-server completions. A near branch, `JMP` or `JSR` stays in
the program bank; use `JML` or `JSL` for a long jump or call. `l:` selects a long address where a form supports it.
`a:` can choose a 16-bit encoded offset, but does not establish a data bank. See the
[bank and operand rules](Development.md#w65c816-encoding-contract) for address qualification and width selection.

Use `.a8` or `.a16` for accumulator immediates and `.i8` or `.i16` for index immediates. These directives take
no label or operand and emit no bytes. Each controls only its own class of immediates; both start unknown
and reset to unknown on every `.cpu` directive.

```asm
.cpu W65C816
.a16
.i8
        lda #$1234
        ldx #$56
```

The directives describe the encoding, not the running CPU. They do not execute `REP` or `SEP`. The assembler
does not track E, M, X, the direct-page register, or the data bank, so `SEP #$20` alone does not establish a width
for `LDA #$12`. The assembler rejects an immediate whose required width has not been declared. Disassembly
preserves bytes where the width is unknown; it does not guess where the next instruction begins.
When disassembly knows an immediate's width and can place the instruction without crossing a bank seam
or hiding an annotation, the export emits the needed `.a8`/`.a16` or `.i8`/`.i16` directive and the instruction.

For disassembly, `--hints` can give the known mode at exact instruction addresses, for example
`"modes": { "$128000": { "e": false, "m": false }, "$128003": { "x": true } }`. The flags are CPU bits:
`m: false` selects a 16-bit accumulator immediate in native mode, and `x: true` selects an 8-bit index immediate.
Omitted bits are unknown, and `e: true` fixes both widths to eight bits. A hint does not mark its address as an
entry point or carry to the next instruction. The assembler reads the exported width directives, not the hints.

With `"inferModes": true`, W65C816 flow analysis can infer widths along statically known paths in the same bank.
It tracks carry for `XCE` and the width changes from `REP` and `SEP`. Paths must agree at joins. An unknown
saved status forgets its flags, a call return supplies no mode, and an opaque transfer leaves only explicit
mode hints in effect. Indirect jumps remain opaque for mode inference, even when discovery follows an image pointer.
A 16-bit `LDA` immediate followed by `TCD` establishes D. A native `PHK` followed by `PLB` or a completed
block move with a destination outside PBR establishes DBR. Analysis uses those facts for unindexed memory
and pointer references only where every modeled incoming path agrees. If a reachable successor leaves the
image, hits a data or code-reservation boundary the analysis cannot follow, or can be rewritten by a block
move in PBR, the analysis withholds those address facts. Software traps and waits likewise leave unmodeled
handler edges. A pointer reference names its cell, not a dereferenced target.
A return is opaque unless its saved address still belongs to a modeled call. This is not
default behavior and it does not generally track register values or infer call/return summaries.

For library callers, `Disassembler.AnalyzeBanks` can follow code references across disjoint program-bank images
without allocating the unmapped addresses between them. Supply one flow project per bank, with explicit mode hints
where needed. Each result still exports its own exact image; this does not produce a raw multi-bank load.

For a raw binary above `$FFFF`, give **both** `--cpu W65C816` and the load origin. On assembly, `--cpu` chooses
the starting image's bounds; a `.cpu` in the source chooses instructions, not those command-line bounds.
For example, after building the host:

```powershell
dotnet .\artifacts\AnyCPU\Release\Retrocore.Debug\net11.0\Retrocore.Debug.dll --disassemble image.bin exported.asm --cpu W65C816 --origin '$128000'
dotnet .\artifacts\AnyCPU\Release\Retrocore.Debug\net11.0\Retrocore.Debug.dll --assemble exported.asm rebuilt.bin --cpu W65C816 --origin '$128000'
```

The export includes `.cpu W65C816` and `.org`; pass the same options to rebuild a linear image. With
`--cpu W65C816`, the default section ends at its last emitted byte rather than padding to its capacity.
Raw output accepts one native section with contiguous load addresses starting at `--origin`, without a
linker or Merlin output file. `.logicalorg` can change its run address, not where the raw bytes load.
An explicit `.org` can fill a linear gap into the next bank; that differs from a sequential PC wrap back to the
start of the same bank. Disassembly takes file-order bytes from at most one program bank, not a linear span of
multiple banks. It can verify a wrapped export internally, but `--assemble` cannot write it as a raw loadable binary.

A launch of the [Apple IIgs](AppleIIgs.md) assembles and runs a W65C816 `source`, or a project whose CPU is
`w65c816`. SDK firmware builds and debugger patch requests reject W65C816 source. The debugger can
[disassemble mapped program banks](Breakpoints.md#the-disassembly-view),
and [inspect mapped bank windows](Memory.md). Named storage-bank
disassembly and Retrocore Memory's banked listing and export remain disabled for W65C816.

In the Merlin dialect, a first `XC` selects 65C02 and a second selects 65816. `XC XC` also selects 65816
from that line. `MX` changes the assembler's widths without emitting code: bit 1 selects an eight-bit
accumulator and bit 0 selects eight-bit indexes when set. Both start set, including when the build
starts with W65C816. `IF MX` sees width assertions in native includes, and `REP` and `SEP` with constant
masks change only the bits they name. Use `MX` to assert widths after other status changes. An `L`
suffix forces a long address, for example `LDAL $12`.

## Z80 operands

Mnemonics, registers and operand order are Zilog's. Memory and port operands are written in **brackets**, and
parentheses always group an expression:

| Operand | Means |
| --- | --- |
| `A` `B` `C` `D` `E` `H` `L` `I` `R`, `AF` `BC` `DE` `HL` `SP` `IX` `IY`, `AF'` | Registers. The undocumented halves `IXH`, `IXL`, `IYH`, `IYL` work too. |
| `[HL]` `[BC]` `[DE]` `[SP]` | Memory at a register. |
| `[IX+d]` `[IX-d]` `[IX]` | Memory at IX or IY plus a signed 8-bit displacement, which may be any expression; `[IX]` is `[IX+0]`. |
| `[nn]` | Memory at an address. |
| `[n]` and `[C]` | I/O ports, in `IN` and `OUT`. |
| `NZ` `Z` `NC` `C` `PO` `PE` `P` `M` | Conditions; `JR` takes only the first four. |
| `n`, `nn` | Immediate values: `LD A,(2+3)*2` loads 10. |

`RST` takes the restart address ($00, $08, ... $38), and `IM` takes 0, 1 or 2. `BIT`, `SET` and `RES` take a bit
number 0-7, which may be an expression. `JR` and `DJNZ` targets must be within -128 to +127 bytes.

```asm
.cpu Z80
Offset = 5
Start:  ld a,[hl]
        ld [ix+Offset],a
        ld b,[iy-1]
        ld hl,[Data]
        ld [Data],hl
        ld a,(2+3)*2
        in a,[$FF]
        out [c],a
        ex af,af'
        bit 7,[hl]
        set 0,[ix+2]
        jr nz,Start
        djnz Start
        jp [hl]
        call nz,Start
        rst $38
        im 1
        ld ixh,5
Data:   .word 0
```

### From Zilog syntax

| Zilog | Native |
| --- | --- |
| `LD A,(HL)`, `LD A,(1234H)`, `OUT (C),A` | `LD A,[HL]`, `LD A,[$1234]`, `OUT [C],A` |
| `JP (HL)` | `JP [HL]` |
| `1234H`, `1010B` | `$1234`, `%1010` |
| `$` (current address) | `*` |
| `LABEL EQU 5` | `LABEL = 5` |
| `DEFB`, `DEFW`, `DEFS`, `DEFM` | `.byte`, `.word`, `.res`, `.byte "text"` |
| `ORG` | `.org` |
| Labels without colons | Labels with colons |

A Zilog `(HL)` in native source is an expression in parentheses, so it reports "Unresolved expression '(HL)'".
`[HL+5]` is memory at the address `HL+5`, which needs a symbol named `HL`; only IX and IY take displacements.

## 6800 operands

The MC6800 uses separate A and B accumulators and one index register, X. Its 16-bit instruction operands are
big-endian. It does not have the 6809's D, Y, U or direct-page registers. The MC6801 (`.cpu M6801`) treats A and B
as the 16-bit D for `LDD`, `STD`, `ADDD`, `SUBD`, `ASLD`, `LSRD` and `MUL`, but D is never an operand.

| Operand | Addressing |
| --- | --- |
| (none) | Inherent (`NOP`, `ASLA`, `RTS`, `RTI`, `WAI`, `SWI`). |
| `#e` | 8-bit or 16-bit immediate (`LDAA #$A5`, `LDX #$1234`). |
| `e`, `>e` | Direct page for `$00`–`$FF` when available, or extended (forced with `>`); branches take a relative target. |
| `e,X` | X plus an **unsigned** byte offset, from 0 to 255 (`LDAA 0,X`, `STAA $FF,X`). |
| `#e,e` and `#e,e,X` | The HD6301's `AIM`, `OIM`, `EIM` and `TIM`: an immediate byte, then a direct-page or indexed one (`TIM #$80,$11`, `OIM #1,5,X`). |

`JMP` and `JSR` use extended or indexed addressing, not direct page; the MC6801 adds a direct-page `JSR`. `LSL`,
`LSLA`, `LSLB`, `BHS` and `BLO` are accepted as synonyms for `ASL` and `BCC`/`BCS`. The MC6801's `LSLD`, Motorola's
other name for `ASLD`, is not accepted yet.

```asm
.cpu M6800
.org $1000
Entry:
    ldx #$2000
    ldaa $FF,x
    staa $20
    bne Entry
    rts
```

## 6809 operands

Mnemonics, registers and width prefixes (`<` and `>`) follow Motorola; indirection uses **brackets** (`[...]`) so
parentheses always group an expression:

| Operand | Addressing |
| --- | --- |
| (none) | Inherent (`NOP`, `ASLA`/`LSLA`, `RTS`, `RTI`, `MUL`, `DAA`, `SEX`, `ABX`, `SYNC`, `SWI`/`SWI2`/`SWI3`). |
| `#e` | 8-bit or 16-bit immediate (`LDA #$A5`, `LDD #$1234`). |
| `e`, `<e`, `>e` | Direct page (`$00`–`$FF` when unforced, or forced with `<`) or extended (`>`), or a relative branch target. |
| `,R`, `e,R`, `<e,R`, `<<e,R`, `>e,R` | Indexed by `X`, `Y`, `U` or `S`: no offset, or 5-bit (`<<`), 8-bit (`<`) or 16-bit (`>`). Unforced, a known offset takes the smallest that holds it (an indirect one has no 5-bit form), and `0,R` is `,R`. |
| `A,R` `B,R` `D,R` | Accumulator-offset indexed. |
| `,R+` `,R++` `,-R` `,--R` | Auto-increment and auto-decrement indexed. |
| `target,PCR` / `>target,PCR` | PC-relative indexed (8-bit or 16-bit displacement). |
| `[,R]` `[e,R]` `[A,R]` `[,R++]` `[target,PCR]` `[nn]` | Indirect indexed and extended indirect (`[nn]`); `,R+` and `,-R` have no indirect form. |
| `R1,R2` | `TFR` and `EXG` register pairs (`D`, `X`, `Y`, `U`, `S`, `PC` or `A`, `B`, `CC`, `DP`). |
| `CC,A,B,DP,X,Y,U,PC` (or `#mask`) | `PSHS`/`PULS` (`U` allowed) and `PSHU`/`PULU` (`S` allowed); `D` stands for `A,B`. |

`LSL`, `LSLA`, `LSLB`, `BHS`, `BLO`, `LBHS` and `LBLO` are accepted as synonyms for `ASL` and `BCC`/`BCS`.

```asm
.cpu M6809
        .org $1000
Entry:  lds #$2000
        lda <$10
        lda >$0010
        lda [,x]
        lda 5,x
        lda ,x++
        leax -2,u
        leay Table,pcr
        pshs d,x,y,pc
        tfr d,u
        lbne Done
Done:   puls d,x,y,pc
Table:  .dbyt $1234
```

### HD6309 operands

`.cpu HD6309` takes the 6809's operands and these, with the mnemonics of "The 6309 Book" (Burke & Burke):

| Operand | Addressing |
| --- | --- |
| `#e` | 32-bit immediate, for `LDQ`. |
| `,W` `e,W` `,W++` `,--W` | Indexed by W, with a 16-bit offset, or stepping by two; in brackets, indirect. |
| `E,R` `F,R` `W,R` | Indexed by `X`, `Y`, `U` or `S` with E, F or W added. |
| `#e,address` | `OIM`, `AIM`, `EIM` and `TIM`: a mask, then a direct-page, extended or indexed address (`OIM #$80,<Flags`). |
| `R1,R2` | `TFR`, `EXG` and `ADDR`, `ADCR`, `SUBR`, `SBCR`, `ANDR`, `ORR`, `EORR`, `CMPR`: any two of `D`, `X`, `Y`, `U`, `S`, `PC`, `W`, `V`, `A`, `B`, `CC`, `DP`, `E`, `F` and `0`, the register of zeros. |
| `R1+,R2+` `R1-,R2-` `R1+,R2` `R1,R2+` | `TFM`: the source's and destination's addresses, from `D`, `X`, `Y`, `U` or `S`, and how they step. W is the length. |
| `R,bit,address,bit` | `BAND`, `BIAND`, `BOR`, `BIOR`, `BEOR`, `BIEOR`, `LDBT` and `STBT`: `A`, `B` or `CC` and its bit, then a direct-page byte and its bit. A bit is a digit, 0 to 7. |

`LSLD` is accepted for `ASLD`. The 6309 has none of the 6809's undocumented
instructions: their opcodes trap on the 6309 or are its own instructions.

```asm
.cpu HD6309
Flags = $20
        .org $1000
Copy:   ldw #$0100
        tfm x+,y+
        oim #$80,<Flags
        ldbt a,7,Flags,2
        ldq [,w]
        addr e,b
        rts
```

## MELPS 740 operands

`.cpu M50740` takes the 6502's operands and these, in the syntax of Mitsubishi's software manual:

| Operand | Addressing |
| --- | --- |
| `bit,A` `bit,zp` | `SEB` and `CLB`: a bit of A or of a zero-page byte (`SEB 5,Flags`). A bit is a number, 0 to 7. |
| `bit,A,label` `bit,zp,label` | `BBS` and `BBC`: the same, then where to branch to. |
| `#e,zp` | `LDM`: a value and the zero-page byte to store it in. |
| `\address` | `JSR` into the special page, the last 256 bytes of the chip's 8 KB, in two bytes. |
| `(zp)` | `JMP` and `JSR` through a zero-page word. |

```asm
.cpu M50740
Flags = $20
        .org $1F00
Wait:   bbc 7,Flags,Wait
        clb 7,Flags
        ldm #$05,Flags+1
        jsr \Send
        rts
Send:   seb 0,a
        rts
```

## 8080 and 8085 operands

Mnemonics, registers and operand order are Intel's, so 8080 source reads as Intel wrote it:

| Operand | Means |
| --- | --- |
| `A` `B` `C` `D` `E` `H` `L` | Registers. |
| `M` | Memory at HL, where a register may go: `MOV A,M`, `INR M`, `ADD M`, `MVI M,5`. |
| `B` `D` `H` `SP` | Register pairs BC, DE, HL and the stack pointer, in `LXI`, `DAD`, `INX` and `DCX`; `STAX` and `LDAX` take `B` and `D`. |
| `B` `D` `H` `PSW` | Register pairs in `PUSH` and `POP`; `PSW` is A with the flags. |
| `e` | An immediate byte (`MVI`, `ADI`, `CPI`, `IN`, `OUT`), word (`LXI`), or address (`LDA`, `STA`, `LHLD`, `SHLD`, jumps and calls). |

The condition is part of the mnemonic, as Intel writes it: `JNZ`, `CC`, `RPE` and so on, where `CP` is call if
plus and `CPI` is compare immediate. `RST` takes the restart number 0-7, not its address. `IN` and `OUT` put the
port number on both halves of the address bus.

```asm
.cpu I8080
Count = 8
Start:  lxi sp,$F000
        lxi h,Table
        mvi b,Count
Loop:   mov a,m
        adi 1
        mov m,a
        inx h
        dcr b
        jnz Loop
        push psw
        lda Table
        sta Table+1
        lhld Table
        dad d
        xchg
        cpi 'A'
        cc Start
        rst 7
        out $10
        hlt
Table:  .byte 0, 0
.cpu I8085
        rim
        sim
        dsub
        ldhi 4
        jnk Start
```

### From Intel syntax

| Intel | Native |
| --- | --- |
| `1234H`, `1010B`, `17Q` | `$1234`, `%1010`, `15` |
| `$` (current address) | `*` |
| `LABEL EQU 5`, `LABEL SET 5` | `LABEL = 5` |
| `DB`, `DW`, `DS` | `.byte`, `.word`, `.res` |
| `ORG` | `.org` |
| Labels without colons | Labels with colons |

## 68000 operands

Each size is its own mnemonic, as the disassembler writes it: `MOVE.B`, `MOVE.W` and `MOVE.L`; an instruction of one
size has none, as `LEA`, `MOVEQ` and `EXG`. A branch is short (a byte displacement) unless it says `.W`, as
`BRA.W`, `BNE.W` and `BSR.W`; a short branch cannot go to the next instruction, since that displacement is the word
branch's opcode. Memory operands are in brackets:

| Operand | Addressing |
| --- | --- |
| `D0`-`D7`, `A0`-`A7`, `SP` | A data or address register; `SP` is `A7`. |
| `[An]` `[An]+` `-[An]` | Indirect, postincrement and predecrement. |
| `[d,An]` | A signed 16-bit displacement from an address register. |
| `[d,An,Xn.W]` `[d,An,Xn.L]` | A signed 8-bit displacement and an index register's low word or whole value; no size is `.W`. |
| `[e].W` `[e]` | A short absolute address (a word the 68000 sign-extends: `-$8000` to `$FFFF`, `$FF8000`-`$FFFFFF`, or `$FFFF8000` and up) or a long one. |
| `[target,PC]` `[target,PC,Xn.W]` | Relative to the program counter, written by the target, as a branch is. |
| `#e` | An immediate, at the instruction's size; a byte one may be -128 to 255, or a whole word up to `$FFFF`. |
| `D0-D3/A6` | A `MOVEM` register list, or `#mask` with D0 in bit 0. |

The other operands are as Motorola writes them, with numbers where it has registers: `MOVEQ #e,D0`, `ADDQ.L #8,A1`
(1-8), `TRAP #15`, `LINK A6,#-4`, `MOVE A0,USP`, `ORI #$2700,SR`, `MOVEP.W [2,A0],D0`. Each instruction reads back as
the one it was written as: an operand the instruction cannot take is an error rather than another instruction.
`.word` keeps its little-endian order; `.dbyt` writes the 68000's big-endian words.

```asm
.cpu M68000
Start:  moveq #1,d0
Loop:   addq.l #1,d0
        cmp.l #10,d0
        bne Loop
        lea [Table,PC],a0
        move.w [2,a0],d1
        movem.l d0-d1/a0,-[sp]
        movem.l [sp]+,d0-d1/a0
        move.l d1,[$FC0000]
        move.w [Low].W,d2
        bra.w Start
Low = $0400
Table:  .dbyt $1234, $5678
```

## 68030 operands

The 68030's operands are [the 68000's](#68000-operands), and a branch may also say `.L`. Every index register may be
scaled by 2, 4 or 8, and memory operands may have larger displacements, leave parts out, and go through a pointer in
memory, in inner brackets:

| Operand | Addressing |
| --- | --- |
| `[d,An,Xn.W*2]` | A signed 8-bit displacement and an index, as the 68000 has them, with a scale. |
| `[bd.W,An,Xn]` `[bd.L,An,Xn]` | A 16- or 32-bit base displacement. Without a size it is the 8-bit one above. |
| `[bd.L,An]` `[bd.W,Xn.L*4]` `[Xn.L*4]` | The same with the index, the base register, or more left out. |
| `[[bd,An,Xn],od]` | The pointer at the address in the inner brackets, plus an outer displacement. |
| `[[bd,An],Xn,od]` | The pointer at the inner address, plus an index and an outer displacement. |
| `[target,PC,Xn]` `[[target,PC],Xn,od]` | Any of these from the program counter, written by the target. |

`.W` or `.L` after a displacement gives its size. `[bd,An]` and `[bd,PC]`, with `.W` or no size, are the 68000's; a base
displacement without a base register, or in inner brackets, has 32 bits unless it says `.W`. An outer displacement has
16 bits unless it says `.L`, and is a number or a constant defined earlier. The disassembler writes `ZA0`, `ZD0.W` or
`ZPC` for a register the encoding names but leaves out, where its place would be lost otherwise.

The instructions the 68000 does not have are written as Motorola writes them, with these operands:

| Operand | Used by |
| --- | --- |
| `D0:D1` | The register pairs of `MULU.L`, `DIVU.L` and `DIVUL.L` (high half or remainder first) and `CAS2`, as in `CAS2.L D0:D1,D2:D3,[A0]:[A1]`. |
| `{offset:width}` | The bit field of `BFEXTU` and the like, after the operand that holds it: `BFEXTU [A0]{4:D1},D0`. Each is a number, a constant defined earlier or a data register. |
| `VBR` `CACR` `CAAR` `SFC` `DFC` `USP` `MSP` `ISP` | The control registers of `MOVEC`. |
| `TC` `SRP` `CRP` `TT0` `TT1` `MMUSR` | The memory management registers of `PMOVE` and `PMOVEFD`. |
| `#fc` `Dn` `SFC` `DFC` | The function code of `PFLUSH`, `PLOADR`, `PLOADW`, `PTESTR` and `PTESTW`. |

The instructions of the floating-point coprocessor, the 68882 or 68881, name their operand's format: `.B`, `.W`, `.L`,
`.S`, `.D`, `.X` or `.P`. Their operands are these:

| Operand | Used by |
| --- | --- |
| `FP0` to `FP7` | The registers. An operation between two is always in format `.X`: `FADD.X FP1,FP0`. An operation of one number may name its register once, as in `FSQRT.X FP0`. |
| `FP1:FP2` | The cosine and sine registers of `FSINCOS`. |
| `#1.5` `#-2E10` `#$3FC00000` | An immediate operand of a real format: a number, or the format's bits. It isn't an expression. |
| `{17}` `{D1}` | The k-factor of `FMOVE.P` to memory, after the address. |
| `FP0-FP3/FP7` `D1` | The registers of `FMOVEM.X`, as a list or a data register that holds one. |
| `FPCR` `FPSR` `FPIAR` | The control registers of `FMOVE.L`, and a list of two or three of them for `FMOVEM.L`. Constants come one for each register: `FMOVEM.L #1,#2,FPCR/FPSR`. |

A branch such as `FBEQ.W` is a word one without its size.

```asm
.cpu M68030
Start:  move.l [[Table,PC],d0.w*4,8],d1
        bfextu d1{4:8},d2
        divul.l #10,d3:d2
        movec d2,VBR
        pflush #5,#7,[a0]
        bne.l Start
        fmove.x fp2,-[a7]
        fmul.d #0.5,fp2
        fbge Start
        rtd #4
Table:  .dbyt $4080, $0000
```

## TMS 9900 operands

Instructions take TI's operand forms, with the native `$` for hexadecimal rather than TI's `>`. The workspace
registers are `R0`-`R15`; a byte instruction such as `MOVB` names the register and works on its left byte.

| Operand | Addressing |
| --- | --- |
| `R5` | A workspace register. |
| `*R5` `*R5+` | Indirect through a register, and indirect with the register stepped by 1 for a byte or 2 for a word. |
| `@e` | A symbolic (direct) address. A cheap local's keeps its own `@`, as in `b @@loop`. |
| `@e(R5)` | An address indexed by `R1`-`R15`; `R0` cannot index, since its code is the symbolic address. |

The other operands are as TI writes them: an immediate is a plain expression, as `LI R1,10` and `LWPI $8300`; a
jump takes its target within -256 to 254 bytes of the next instruction, as `JNE Loop`; `SBO`, `SBZ` and `TB` take a
signed CRU bit displacement, -128 to 127; a shift count is 0 (the count in `R0`) to 15, as `SRC R5,0`; `LDCR` and
`STCR` take a count of 1 to 16, which the disassembler writes as 16 where the encoding has 0; and `XOP` takes 0 to 15.
Encodings whose bits the TMS 9900 ignores, such as the low five bits of `LWPI` and `RTWP`, are
listed only with those bits clear, so the disassembler writes those words as data. `.word` keeps its little-endian
order; `.dbyt` writes the TMS 9900's big-endian words.

```asm
.cpu TMS9900
Start:  lwpi $8300
        li r1,10
Loop:   dec r1
        jne Loop
        mov @Table(r2),*r3+
        movb *r4,@Table
        bl @Start
        sbo 1
        tb -1
        src r5,0
        ldcr @Table,8
Table:  .dbyt $1234, $5678
```

## GPL operands

GPL is the byte code the TI-99/4A's console ROM interprets from GROM. Its instructions and operands follow the GPL
Programmer's Guide (May 1979), with the native `$` for hexadecimal. A general operand (the guide's GS or GD) addresses
CPU RAM or VDP RAM:

| Operand | Addressing |
| --- | --- |
| `@a` | CPU RAM at `a`, an offset in the interpreter's CPU RAM. |
| `*a` | Indirect: the address is in CPU RAM at `a`. |
| `RAM(a)` `RAM(@a)` | VDP RAM at `a`, and VDP RAM at the address in CPU RAM at `a`. |
| `@a(i)` `*a(i)` `RAM(a(i))` `RAM(@a(i))` | Indexed: the word in CPU RAM at `i` is added. |

The address's text picks its encoding (the guide's forms I-V): a number takes the shortest form that holds it,
unless written in hexadecimal with three digits (at least the 12-bit form) or four (the 16-bit form). An expression of
numbers and constants defined earlier in the source takes the shortest form for its value. One that needs a label's
address or the location counter, itself or through a constant, takes the 16-bit form, since its value is not known when
the instruction's length is. An index `i` is an expression of the first kind. The disassembler
writes the digits of the form it read, so its text assembles back to the same bytes.

Format 1 instructions take a source then a destination, as `ADD 3,@$4A`; a plain value is an immediate, one byte, or two
in the `D` forms (`DADD`), and an optional `#` may mark it, which does not change its width (the guide requires `#` on a
double-byte value only in `DATA`). The shifts take the destination first, as the guide writes them, as `SRL @$4A,2`. `B`
and `CALL` take any GROM address; `BR` and `BS` one in the same 8K. `MOVE` writes its count, source and destination with
commas for the guide's `FROM` and `TO`, as `MOVE 8,ROM(Table),RAM($0300)`, where `ROM(a)` is a GROM source; the guide's
`I/O` is written `IO`; `COINC` takes the mapping byte and GROM table address that follow its operands as two more, as
`COINC RAM($300),RAM($304),0,Table`; and `RAND` always takes its range. `MOVE` also takes an indexed GROM source,
`ROM(Table($10))`, and as its destination GROM, for a cartridge with RAM there, or the VDP's registers from one on, as
`MOVE 8,ROM(Table),VDP(0)`. `FMT`'s format codes are not encoded, since the guide gives no encoding for them. The
guide's macros (`RB`, `SB`, `TBR`, `POP`, `HOME` and Appendix A's) and its `TOP` operand are not supported. Appendix J's
`A`, `S`, `M` and `D` assemble as `ADD`, `SUB`, `MUL` and `DIV`.

```asm
.cpu GPL
Start:  ST 3,@$4A
Loop:   DEC @$4A
        CZ @$4A
        BR Loop
        CALL Sub
        MOVE 2,ROM(Table),RAM($0300)
        DADD #$0100,RAM(@$7E)
        B Start
Sub:    RTN
Table:  .byte 1, 2
```

## 8086 operands

The 8086's and 8088's instructions have Intel's names. Memory is in brackets, and what Intel's assembler learns from how
a name was declared, its size or its distance, the instruction says itself:

| Operand | Addressing |
| --- | --- |
| `AX` `BL` `ES` | A word, byte or segment register. |
| `[e]` | The word or byte at an offset. |
| `[BX]` `[BP]` `[SI]` `[DI]` `[BX+SI]` `[BX+DI]` `[BP+SI]` `[BP+DI]` | The word or byte that one or two registers address. |
| `[BX+e]` `[BX-e]` `[e+BX+SI]` | The same with a displacement, before, after or between the registers. |
| `BYTE [BX]` `WORD [BX]` | Memory with its size, which is needed only where no register gives it, as in `INC BYTE [BX]`. |
| `$F000:$E05B` | A far address: a segment, from numbers and constants defined earlier, and an offset. |

An immediate is a plain expression, as `MOV AX,5`. A displacement takes a byte when it is a number, or an expression of
constants defined earlier, from -128 to 127. A number written in hexadecimal with more than two digits, as `[BX+$0005]`,
takes a word, and so does a label's address. `ADD`, `SUB`, `CMP` and the other operations with a word and an immediate
use the short form, which extends a byte's sign, in the same way but only for a number: a constant's name takes a word.
With `AX` they always take a word, in an opcode of its own that makes the instruction the same length. For `AND`, `OR`
and `XOR` Intel lists the short form as not used, though the processors run it. The disassembler writes the digits of the
form it read.

- `JMP` and `CALL` stay in the segment, `JMPS` is the two-byte jump, and `JMPF`, `CALLF` and `RETF` go to another segment.
  Each jump takes the form that its name says, whatever the distance.
- A jump's target is an address, and an address has 20 bits. An offset is a word, so a label above `$FFFF` needs its
  segment's base subtracted, as `MOV BX,Table-$F0000`.
- A prefix is an instruction on the line before the one it applies to: `REP`, `REPNE`, `LOCK`, and `ES`, `CS`, `SS` and
  `DS` for a segment override.
- `INT3` is the one-byte breakpoint, and `INT 3` takes two. `ESC n,rm` passes operation `n` (0 to 63) to an 8087.
- Between two registers the assembler uses the opcode whose first operand is the register field, as IBM's listings do,
  where there are two.
- `XCHG` takes its register first and memory second, as `XCHG AX,[Flag]`, and `TEST` memory first, as `TEST [Flag],AX`.

```asm
.cpu I8086
Start:  cld
        mov si,Text
        mov ah,$0E
Next:   cs
        lodsb
        or al,al
        jz Done
        int $10
        jmps Next
Done:   inc word [Count]
        jmpf $F000:$E05B
Text:   .byte "HELLO", 0
Count:  .word 0
```

## 80186 operands

The 80186's operands are [the 8086's](#8086-operands). Its own instructions have Intel's names:

- Shifts and rotates take a count as well as `1` and `CL`, as `SHL AX,4`.
- `PUSH` takes an immediate. `PUSHA` pushes every general word register, and `POPA` pops them, except `SP`.
  `ENTER bytes,level` and `LEAVE` make and drop a stack frame.
- `IMUL AX,[Width],10` multiplies by an immediate. Where the register is multiplied itself, both are written, as
  `IMUL AX,AX,10`.
- `PUSH` and `IMUL` use the short form, which extends a byte's sign, for a number from -128 to 127, as `ADD` does.
- `INSB`, `INSW`, `OUTSB` and `OUTSW` are the string instructions for ports, and `BOUND BX,[Limits]` checks an index.

`MOV CS,AX` and `POP CS` are errors. The processor takes interrupt 6 for `POP CS`, and the core does for both. The
interrupt controller, timers, DMA channels and chip selects that share its chip have no instructions of their own. A
program reaches them with `IN` and `OUT`, or as memory.

```asm
.cpu I80186
Start:  enter 4,0
        pusha
        shl ax,4
        bound bx,[Limits]
        popa
        leave
        ret
Limits: .word 0, 99
```

## 80286 operands

The 80286's operands are [the 8086's](#8086-operands), and its addresses have 24 bits. It has
[the 80186's instructions](#80186-operands), and its own have Intel's names:

- `LGDT`, `SGDT`, `LIDT`, `SIDT`, `LMSW`, `SMSW` and `CLTS` run in either mode, and `LLDT`, `SLDT`, `LTR`, `STR`, `LAR`,
  `LSL`, `VERR`, `VERW` and `ARPL` in protected mode only.
- In protected mode a far address is a selector and an offset. The assembler writes both words as they are, so the
  offset is a plain number or a label whose segment's base is subtracted.

`MOV CS,AX` and `POP CS` are errors, since the processor refuses the one and has other instructions in the other's
place.

```asm
.cpu I80286
Start:  cli
        lgdt [Table]
        mov ax,1
        lmsw ax
        jmpf $0008:Inside
Inside: push $10
        pop ds
        hlt

; The table of descriptors: none, code and data, each 64K at address 0
Table:  .word $0017, First, 0
First:  .word 0, 0, 0, 0
        .word $FFFF, 0, $9A00, 0
        .word $FFFF, 0, $9200, 0
```

## V30 operands

The V30's operands are [the 8086's](#8086-operands). It has Intel's names for the instructions that Intel's processors
have too, among them the [80186](#80186-operands)'s, and NEC's for its own:

- `TEST1`, `CLR1`, `SET1` and `NOT1` test and change one bit, whose number is `CL` or an immediate, as `SET1 AX,4`.
- `INS DL,CL` puts the low bits of `AX` in the bit field at `ES:DI`, and `EXT DL,CL` brings the one at `DS:SI` to `AX`. The
  first register is the field's first bit and the second, which can be an immediate, its length less one.
- `ADD4S`, `SUB4S` and `CMP4S` work on strings of `CL` packed decimal digits, and `ROL4` and `ROR4` move a digit through `AL`.
- `REPC` and `REPNC` are prefixes that repeat `CMPSB` and its like while CF is 1 or 0.
- `FPO2` is a second `ESC`, and `BRKEM` starts code for the 8080 through an interrupt vector.

What `BRKEM` starts is assembled with `.cpu I8080`. That has no `CALLN` or `RETEM`, which only the V30's 8080 mode has: write
them as `.byte $ED,$ED,type` and `.byte $ED,$FD`.

```asm
.cpu V30
Start:  mov cl,6
        add4s
        set1 byte [Flags],3
        repnc
        cmpsb
        hlt
Flags:  .byte 0
```

## Macros

```asm
.macro Store value, address
        lda #value
        sta address
.endmacro

        Store 1, $0200
        Store <(Table+1), $0201
Table:  .byte 0
```

`.macro Name p1, p2` begins a macro, and `.endmacro` ends it. A macro must be defined before it is used.

- **Calls.** A macro is called by writing its name where an instruction goes. Its name matches exactly,
  including case, and a macro takes the place of an instruction with the same spelling. A label on the call
  line names the address of the expansion.
- **Arguments** are separated by commas outside parentheses and strings. Missing arguments are empty, and
  parentheses written in a call stay part of its argument. A parameter is replaced wherever its whole name
  appears in the body, outside strings and comments, including as one part of a `::` name.
- **`.paramcount`** is the number of arguments given.
- **`.local` names, ...** gives each invocation its own copy of those labels.
- **`.exitmacro`** ends the expansion early.
- **Recursion** is allowed, up to the depth limit.
- **Macro-only CPUs.** A macro defined while `.cpu Pcode` is in effect belongs to it, and expands only while
  `.cpu Pcode` is in effect again. So `Pcode.asm`'s `LDA`, `INC`, `NOP` and `STP`, which are p-codes, leave the
  6502's alone in an assembled procedure written under `.cpu Mos6502` in the same file; and under `.cpu Pcode`, an
  instruction that is no macro's is an error. `.cpu Cop421` is another, whose instructions the Lisa's `Cop421.asm`
  writes for National's COP421, and `.cpu Pic1654`, whose instructions the Macintosh SE's
  `Pic1654.asm` writes for General Instrument's PIC1654.

```asm
.macro Delay count
        .local again
        ldx #count
again:  dex
        bne again
.endmacro

        Delay 5
        Delay 10
```

## Conditionals

| Directive | Takes the block when |
| --- | --- |
| `.if e` / `.elseif e` / `.else` / `.endif` | `e` is nonzero. |
| `.ifdef Name` / `.ifndef Name` | A symbol or macro of that name was defined earlier (or was not). |
| `.ifblank text` / `.ifnblank text` | The text is empty (or is not), as for a macro argument. |
| `.ifconst e` / `.ifnconst e` | `e` is a constant known at that point (or is not). |
| `.ifp02`, `.ifpsc02`, `.ifpc02`, `.ifpwc02` | The CPU is `Mos6502`, `65SC02` (or `Ncr65C02`), `Rockwell65C02` or `Wdc65C02`. |

The CPU tests follow the latest `.cpu` before them, or the host's CPU before the first `.cpu`. On the Z80, the
6809, the 8080 and the 8085 none of them is true.

A condition's value must be known at that point in the source: constants and variables count, labels and `*`
do not. Inactive blocks are skipped without being read, except for the conditional directives in them, which
keep the nesting, including one a [`.define`](#textual-definitions) spells. Every file closes the conditionals it
opens.

```asm
Model = 2
.if Model = 1
        nop
.elseif Model = 2
        brk
.else
        rts
.endif
```

The assembly reports the lines it skipped, per file it opened (`AssemblyResult.SkippedLines`, also on a failed
result and on `AssemblyParseResult`), which the documentation tools and the editor use to know which branch is in
the build:

- A line is assembled if any pass over it took it, so a file included twice, with a branch taken in one place and
  not the other, has both branches assembled. A file only a skipped branch includes is never opened and has no
  lines in the report.
- A conditional directive's own line goes with the branch around the whole conditional, except that a label on it
  (`Done: .endif`) is defined only when the branch it closes was taken, and its line goes with the label. Inside a
  skipped branch, nested conditionals are skipped whole.
- Each expansion of a macro is a pass over its body, so a body line is assembled where some expansion took it: a
  branch no expansion took, and the body of a macro never invoked, are skipped. The `.macro` and `.endmacro` lines
  go with the definition. A `.repeat` body is likewise assembled where an iteration took it, so one repeated no
  times is skipped.
- Branches are chosen while the source is expanded, so an error found once code is laid out (an undefined name, a
  branch out of range) leaves the report whole. After an error found while expanding (a line that doesn't parse
  counts), every line decided from that error on, or never reached, is undecided rather than skipped. A line
  skipped before the error stays skipped only in a root source outside a macro's body: the error may have
  prevented a later inclusion or expansion that would take it. Every line not assembled when expansion stops at
  its line limit is undecided too.
- A MACRO-10 source's conditionals are expanded with the rest of its text, so its lines its expander didn't pass on
  are undecided, and every line of one whose expansion reported an error. A source without preprocessing directives
  has no conditionals: its lines are assembled but for those that didn't parse, which are undecided.

## Repeats

`.repeat count[, counter]` ... `.endrepeat` repeats its block. The count must be known at that point, and the
counter, from 0, is substituted as a number in the block's own lines.

```asm
Squares:
.repeat 8, I
        .byte I * I
.endrepeat
```

## Textual definitions

`.define Name text` replaces the word `Name` with `text` on later lines, outside strings and comments, and
`.undefine Name` removes it. A definition can take parameters. The call does not use parentheses (they would
become part of the argument), and braces group an argument that contains commas.

```asm
.define WIDTH 40
.define AT(row, column) (row) * WIDTH + (column)
Cell = AT 2, 5          ; 85
.undefine WIDTH
```

## Structures and enumerations

`.struct Name` ... `.endstruct` defines field offsets as constants `Name::field`, and `.sizeof(Name)` gives its
size. Fields are `.byte`, `.res n`, `.word`, `.addr`, `.dbyt`, `.faraddr`, `.dword`, or `.tag Type` for a nested
structure, each with an optional count. `.union` overlays its fields at offset 0. `.tag Type[, count]` outside
a structure reserves room for one or more.

`.enum Name` ... `.endenum` defines `Name::MEMBER` constants, counting from 0 or from a member's `= value`.

```asm
.struct Point
        column .word
        row .word
.endstruct

.enum Color
        BLACK
        WHITE
        RED = 4
        GREEN
.endenum

Origin: .tag Point
Size = .sizeof(Point)          ; 4
        .byte Point::row, Color::GREEN   ; 2, 5
```

**Names inside a type.** A named type is a scope, so its members are `Type::MEMBER`. An anonymous `.union` or
`.struct` inside a named type opens no scope of its own: its members are the named type's, at offsets that go on
from the members before it. A named type nested in another is a scope inside its parent's: its members are
`Outer::Inner::MEMBER`, at offsets from the nested type's own start, and it takes its size in the parent. A field
reserved with `.tag Type` is the containing type's member, the size of the tagged type; the tagged type's fields
keep their own names, so an offset inside it is a sum (`Record::WHERE + Pair::HIGH`).

```asm
.struct Pair
    LOW .byte
    HIGH .byte
.endstruct

.struct Record
    FIRST .byte                 ; Record::FIRST = 0
    .union
        CHOICE .word            ; Record::CHOICE = 1
        OTHER .byte             ; Record::OTHER = 1
    .endunion
    WHERE .tag Pair             ; Record::WHERE = 3
    .struct Inner
        DEEP .byte              ; Record::Inner::DEEP = 0, from Inner's start
    .endstruct
.endstruct

        .byte Record::WHERE + Pair::HIGH, Record::Inner::DEEP, .sizeof(Record)   ; 4, 0, 6
```

**Documented members.** Each member can have a `;;` block of its own, with every section a
[documentation comment](#documentation-comments) can have. Its `Also:` section gives it the names a manual or
listing used ([DocComments.md](DocComments.md), section 2.4), and code written with one assembles against the
member wherever no symbol has that name:

```asm
;; The start of RWTS's I/O block.
.struct Iob
    ;; The table's type, always 1.
    ;; Also: IBTYPE (DOS33)
    TYPE .byte
    ;; The slot, times 16.
    ;; Also: IBSLOT (DOS33)
    SLOT .byte
.endstruct

        lda #IBSLOT             ; 1, as lda #Iob::SLOT
```

## Character maps

`.charmap from, to` maps a character code to a byte for every later string and character literal. The Apple
II's text has bit 7 set, so the Apple II sources map every character once:

```asm
.repeat 128, character
.charmap character, character | $80
.endrepeat
        .byte "HI"              ; $C8 $C9
        lda #'A'                ; $C1
```

`.hiascii` sets bit 7 itself and does not go through the map.

## Functions

These are expanded before a line is assembled; their numeric arguments must be known at that point. Names ignore
case.

| Function | Gives |
| --- | --- |
| `.defined(name)`, `.def(name)` | 1 when a symbol was defined earlier. |
| `.definedmacro(name)` | 1 when a macro is defined. |
| `.const(e)` | 1 when `e` is a constant known now. |
| `.sizeof(name)` | The size of a structure, a field, a `.tag`ged label, a `.proc` or `.scope`, or a labeled statement. |
| `.strlen("s")`, `.strat("s", i)` | A string's length, and its character code at an index (through the map). |
| `.concat("a", "b", ...)`, `.string(name)` | Joined strings, and a name's spelling as a string. |
| `.sprintf("format", ...)` | A string formatted with `%d %i %u %x %X %o %c %s %%`, flags, width and precision. |
| `.ident("name")` | The identifier the string spells, so a name can be computed: `.ident(.sprintf("ENTRY_%d", 3)) = 1`. |
| `.min(a, b)`, `.max(a, b)` | The smaller or larger value. |
| `.loword(e)`, `.hiword(e)` | Bits 0-15 and 16-31. |
| `.blank(tokens)`, `.tcount(tokens)` | Whether a token list is empty, and how many tokens it has. |
| `.match(a, b)`, `.xmatch(a, b)` | Whether two token lists have the same kinds of tokens, or the same tokens. |
| `.left(n, tokens)`, `.right(n, tokens)`, `.mid(start, n, tokens)` | Part of a token list. |

```asm
.macro NAMED number, value
.ident(.sprintf("ENTRY_%d", number)) = value
.endmacro
        NAMED 1, $10
        NAMED 2, $20
Length = .strlen("HELLO")       ; 5
First = .strat("HELLO", 0)      ; 'H'
Larger = .max(3, 7)             ; 7
```

`.lobyte`, `.hibyte` and `.bankbyte` are part of [expressions](#operators) rather than functions, so they
also work with values not yet known.

A structure's or union's size is known as soon as it is defined, so after its definition `.sizeof` of it works
everywhere, conditional assembly included. The size of a `.proc`, a `.scope` or a labeled statement is known
only once it is assembled, as is that of a structure defined later. That `.sizeof` works wherever a value can
wait for layout: in data, operands, `.assert`, and an equate, before or after what it names. Conditional
assembly, `.repeat` counts and `.incbin` ranges are decided first, so they report such a size, directly or through
an equate, as not yet known; `.ifconst`, `.ifnconst` and `.const` report it too rather than call it unknown.
ca65 refuses `.sizeof` of anything defined later; Retrocore accepts it in both dialects.

A `.proc` or `.scope` has a size only when its code is contiguous in its section or storage map. `.sizeof` refuses
one that changes section or holds a `.logicalorg`, and a continued scope. It also refuses one whose start or end falls inside a
`.dum` storage map that the other end is outside. An `.org` only moves forward, filling the gap, so like `.align`
it keeps one run, and the size counts the fill. A bank wrap does not change the byte count.
A storage map wholly inside a procedure adds nothing to its size,
and a scope wholly inside a storage map has the size of the storage it lays out.

```asm
.cpu Mos6502
.org $0300
FILE_CONTROL_SIZE = .sizeof(FileControl)   ; 3, before the procedure
.proc FileControl
Opcode:   .byte 0
Buffer:   .word 0
.endproc
        .byte FILE_CONTROL_SIZE
        .assert FILE_CONTROL_SIZE = 3
```

## Includes

`.include "file"` reads another source at that point. A quoted path is looked for beside the including file,
then in the host's include paths. `.include <file>` looks in the host's SDK paths. The standard
[ASCII header](../sdk/1/README.md#ascii-characters), `.include <ascii.inc>`, is also available to standalone
assembly without SDK paths. A suffix
`dialect=native|ca65|merlin|macro10` names the included file's dialect. Includes nest up to the depth limit and
cannot form a cycle.

A path is either relative, joined to the folder it's looked for in, or fully qualified: `/lib/x.inc` on Linux and
macOS, `C:\lib\x.inc`, `C:/lib/x.inc` or `\\server\share\x.inc` on Windows. On Windows, a path that's rooted but not
fully qualified, such as `\lib\x.inc`, `/lib/x.inc` or `C:x.inc`, is an error, because where it points depends on
the current directory; so is such a host include or SDK path. On Linux and macOS a backslash and a colon are
ordinary file-name characters. The same rule applies to `.incbin`, Merlin's `PUT` and `USE`, and a MACRO-10
overlay's base.

`.incbin "file"[, start[, size]]` inserts a file's bytes.

```text
.include "hardware.inc"
.include "routines.s" dialect=ca65
.incbin "font.bin", 0, 1024
```

## Exports, assertions and messages

| Directive | Does |
| --- | --- |
| `.export Name, ...` | Publishes symbols to the host, such as a ROM's entry points to generated C#; an export that never gets defined is an error. |
| `.global Name, ...` | Like `.export`, but an undefined name is ignored. |
| `.assert e[, "message"]` | Fails when `e` is zero once every address is known. |
| `.error "message"`, `.fatal "message"` | Fails with the message. |
| `.warning "message"` | A warning with the message, under the lint rule `user-warning`: `retrocore build` prints it and the editor shows it, and an `ignore=` exclusion turns it off. |
| `.out` | Accepted and ignored. |

```asm
Size = End - Start
Start:  .res 16
End:
        .assert Size = 16, "The buffer is 16 bytes."
        .assert * = $10
        .export Start
```

## Documentation comments

`;;` comments document routines, tables, constants, macros and scopes for hover, completion and the debugger,
in a compact form:

```asm
;; Prints the character in A.
;; In: A = the character
;; Keeps: X, Y
COUT:   rts
```

[Documentation comments](DocComments.md) specifies the format: topics, sections such as `In:`, `Out:`,
`Uses:` and `Keeps:`, links, and inheritance.

## Hosting the assembler

A host runs the assembler through [`AssemblyOptions`](../src/Retrocore.Assembler/Assembler/AssemblyOptions.cs):

- the CPU, origin and image size;
- a `SourceResolver` for includes. `FileAssemblySourceResolver` reads files (and binary files for `.incbin`),
  and the assembler never reads a file on its own;
- `IncludePaths` and `SdkPaths`;
- `PredefinedSymbols`;
- the dialect;
- an ld65-style `LinkerConfiguration`;
- the limits below.

`WidthPolicy` chooses whether zero-page addressing may shrink instructions in later layout passes (`Shrink`, the
default) or keeps each instruction's first-pass width (`SourceOrder`). Several root sources can share one
preprocessing environment through the overloads that take a list of sources.

A source map ties each statement to its source line: its logical address, its offset in its section, and its
section. A macro or include line keeps the chain of lines it was expanded from. Diagnostics give the innermost
line and list the chain.

The source generator assembles `.rom` sources at build time. It resolves includes only from the project's
`AdditionalFiles`, with `RetrocoreIncludePaths` and `RetrocoreSdkPaths` naming the search directories and
`RetrocoreDialect` an included file's dialect. Its resolver reads text only, so `.incbin` is unavailable
there:

```xml
<AdditionalFiles Include="sdk\api.inc" RetrocoreDialect="native" />
```

Model projects ([`AssemblyProject`](../src/Retrocore.Assembler/Assembler/AssemblyProject.cs)) can also declare
sections that a source cannot. These are sections placed automatically, aligned, run at another address, or
holding no output (BSS).

The disassembler writes native syntax, and its export reassembles to the same bytes. Undocumented aliases that
the assembler would encode differently export as `.byte`.

For a banked instruction set, analysis takes at most one program bank of bytes in file order.
The PC wraps within that bank. Flow can return from the end of storage to its start only when the full bank is
present; a partial image does not supply missing bytes. Explicit code and data reservations take precedence over
inferred code, vector and pointer data, and inline call arguments. Static references distinguish pointer reads,
memory operands and control targets; an unknown data bank or register-relative offset does not name a cell.

Export keeps file order and uses symbols only where the native assembler can reproduce the original encoding.
Instructions crossing the bank or file seam, and those whose width needs unknown CPU mode, remain `.byte`.
A code reservation does not establish a following instruction boundary if its width cannot be decoded.
Reassembly of wrapped output needs a mapped-load path, which is not part of the public assembler API or CLI.

## Limits

| Limit | Default |
| --- | --- |
| Include depth | 32 |
| Macro and function nesting | 64 |
| Repeat count | 1,000,000 |
| Lines after expansion | 1,000,000 |
| Layout passes | 32 |

## Directive index

| Directive | Section |
| --- | --- |
| `.align` | [Layout](#layout-and-sections) |
| `.ascii`, `.asciiz` | [Data](#data) |
| `.feature string_escapes` | [String escapes](#string-escapes) |
| `.assert` | [Exports, assertions](#exports-assertions-and-messages) |
| `.byte`, `.byt` | [Data](#data) |
| `.charmap` | [Character maps](#character-maps) |
| `.checksum` | [Layout](#layout-and-sections) |
| `.cpu` | [CPUs](#cpus-and-instructions) |
| `.dbyt` | [Data](#data) |
| `.define`, `.undefine` | [Textual definitions](#textual-definitions) |
| `.dum`, `.dend` | [Layout](#layout-and-sections) |
| `.dword` | [Data](#data) |
| `.enum`, `.endenum` | [Structures](#structures-and-enumerations) |
| `.equ` | [Symbols](#constants-variables-and-labels) |
| `.error`, `.fatal`, `.out`, `.warning` | [Messages](#exports-assertions-and-messages) |
| `.exitmacro` | [Macros](#macros) |
| `.export`, `.global` | [Exports](#exports-assertions-and-messages) |
| `.faraddr` | [Data](#data) |
| `.hiascii` | [Data](#data) |
| `.hibytes`, `.lobytes` | [Data](#data) |
| `.if`, `.elseif`, `.else`, `.endif` | [Conditionals](#conditionals) |
| `.ifblank`, `.ifnblank` | [Conditionals](#conditionals) |
| `.ifconst`, `.ifnconst` | [Conditionals](#conditionals) |
| `.ifp02`, `.ifpsc02`, `.ifpc02`, `.ifpwc02` | [Conditionals](#conditionals) |
| `.ifdef`, `.ifndef` | [Conditionals](#conditionals) |
| `.include`, `.incbin` | [Includes](#includes) |
| `.local` | [Macros](#macros) |
| `.logicalorg` | [Layout](#layout-and-sections) |
| `.macro`, `.endmacro` | [Macros](#macros) |
| `.org` | [Layout](#layout-and-sections) |
| `.proc`, `.endproc` | [Scopes](#scopes) |
| `.repeat`, `.endrepeat` | [Repeats](#repeats) |
| `.res` | [Data](#data) |
| `.scope`, `.endscope` | [Scopes](#scopes) |
| `.section` | [Layout](#layout-and-sections) |
| `.set` | [Symbols](#constants-variables-and-labels) |
| `.struct`, `.endstruct`, `.union`, `.endunion`, `.tag` | [Structures](#structures-and-enumerations) |
| `.using` | [Using a scope's names](#using-a-scopes-names) |
| `.word` | [Data](#data) |

ca65's `.debuginfo`, `.list` and `.feature ubiquitous_idents` are accepted and ignored, so shared sources assemble.
In ca65 source, `.p816` or `.setcpu "65816"` selects W65C816 from that line (`.ifp816` tests for it). Its
accumulator and index immediates start at eight bits and keep their declared widths across CPU switches.
In 65816 mode, relocatable labels in absolute segments use word operands even if placed below `$100`.
An absolute `.org` instead gives its labels numeric values, so low addresses can use a byte operand.
For relative branches, those values are full targets: a branch cannot reach another program bank.
Zero-page declarations, including `.importzp` and `.import name: zeropage`, allow byte relocations
in 65816 mode. `.exportzp` describes the export to the linker; it does not change how a source-local
reference is encoded. Operand sizing on flat 6502 and 65C02 code is unchanged.
Relocations add offsets linearly. A near word relocation keeps the low word; it does not turn a `JSR` into
a cross-bank call. `.addr` retains the low word in 65816 mode and checks the ordinary word range on 6502.
`z:`, `a:` and `f:` override the address size where a form supports it. Use `JML` and `JSL` for long
jumps and calls; ca65 also accepts `JMP [pointer]` for the long-indirect jump. In `MVN` and `MVP`,
an address operand contributes its bank and a `#` operand gives the bank byte directly.
With `.smart on`, known `REP` and `SEP` masks update the widths in source order; `.smart off` stops those updates.
Masks can use a stable absolute counter or a label defined there. Masks that still need relocation or native
layout relaxation leave the widths unchanged and produce a warning. This does not follow runtime control flow
or track status changes through other instructions. In ca65 source, `.align` pads the segment offset even
when `.org` sets an absolute logical PC.
