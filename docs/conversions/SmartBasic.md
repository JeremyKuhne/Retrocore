# SmartBASIC: naming log

`src/Retrocore.Machines.Coleco/Roms/SmartBasic.asm`: SmartBASIC 1.0, the Coleco Adam's BASIC (Lazer MicroSystems,
1983), the file `BASICPGM` on MAME's `smartbas` Data Pack (`smartbasic v1.0 (1983) (coleco).ddp`): the 28 1K blocks
from block 2, which the tape's boot block loads at `$0100`. It assembles byte for byte to those 28K
(`ColecoRomSourceTests`). Like [SmartWriter's](SmartWriter.md), its labels are **named but not yet converted** to
the maintained style ([ConvertingSources.md](../ConvertingSources.md)). Coleco documented none of SmartBASIC's
internals except its memory map (SBM, below), so every name is the SDK's own; the main routines, tables and
variables, and every statement's, function's and DOS command's handler, have doc blocks. Converting it, with a
rename table for the owner to review, is a later step.

## Sources and citations

- **SDK**: every routine, label, table, text and variable name, made for this source in Coleco's style (upper case
  with underscores).
- **SmartBASIC's own tables**: the statements', operators', functions' and DOS commands' names, from which the
  handlers are named (`STMT_GOSUB`, `FN_ASC`, `DOS_CATALOG`).
- **SBM**: the language the handlers implement, and its memory map (appendix C): LOMEM at 27407 (`PROGRAM_END`) and
  HIMEM at 53632 (`LINE_INDEX`'s initial value).
- **ADAMTRM**: the names of EOS's entries, which SmartBASIC calls by EOS's source's names.
- Not used: any listing or reconstructed source of SmartBASIC; the plan ([ColecoAdam.md](../backlog/ColecoAdam.md),
  SmartBASIC) writes the SDK's own source.

## How it was done

1. **Finding the code.** SmartBASIC runs from tables (statements, syntax steps, functions, operators, DOS
   commands, keys, plotting cases) and from addresses its routines push, so tracing from its entry reaches only
   part of it. A scratch test ran SmartBASIC on the Adam through scripts typed at its prompt (arithmetic and
   functions, a program with each statement, low- and high-resolution graphics, input, files and errors), recording
   every address the Z80 ran; those, every table's handlers and a few pieces read by hand were the disassembler's
   entry points. What is left as data is the tables, the texts, the variables and the `$FF` after the program.
2. **Naming.** Each routine, label, table, text and variable, read from its code.
3. **Writing the source.** A script wrote the source from the trace, the names and the doc blocks; from here it is
   maintained by hand. Each step was assembled and compared with the tape's blocks.

## Decisions

The IDs are SB.

- SB-1. The names are the SDK's, in Coleco's style, after what each routine does: a routine's inner labels add a
  word to its name (`FIND_LINE_SEARCH`). A statement's handler is `STMT_` and its BASIC name, a function's `FN_`, a
  DOS command's `DOS_`, and the handler of a DOS command typed on its own `DIRECT_`; a binary operator's is `OP_`.
- SB-2. The name tables are macros that build each entry from its name: `STATEMENT`, `OPERATOR`, `FUNCTION` and
  `DOS_NAME` (not `DOS_COMMAND`, the routine that runs a typed DOS command), which count the name's length. The
  handler and step tables are `.word` lists of names.
- SB-3. Where SmartBASIC indexes a table from below its start, the operand is an expression of the table
  (`STATEMENT_HANDLERS - 2`, tokens counting from 1; `DIRECT_DOS_HANDLERS_BASE`, `DIRECT_DOS_HANDLERS - 14`, the
  direct commands' offsets starting at 14). A routine's list of handlers after its `CALL` (`CALL VARIABLE_FAC`, five
  words by the variable's type) is a `.word` list after the call.
- SB-4. An entry that skips the next instruction by hiding it in an operand (`$E6`, `AND $37`, before an `SCF`;
  `$01`, `LD BC,`, before an `LD A`) is a `.byte` with a comment that names the instruction and what it skips. The
  two entries that overlap other ways are written so both read: `PRINT_LINE_NUMBER` loads `[LIST_SPACE]` with an
  operand whose high byte is `PRINT_WORD_AT_HL`'s `CCF`, and `SET_PROMPT`'s `LD A,']'` is `SET_INT_PROMPT`'s
  skipped operand.
- SB-5. The VDP's NMI handler, which `INITIALIZE` copies to `$0066`, is assembled where it runs, with `.logicalorg`
  (`NMI_HANDLER`, `NMI_BLINK_CURSOR`). Its jump into its own tail goes to SmartBASIC's copy, as the program does:
  `NMI_CODE + (BLINK_STORE_COUNT - NMI_HANDLER)`.
- SB-6. Memory that SmartBASIC reuses keeps the name of what it holds first and gets an equate for the second use:
  `LINE_BUFFER` is `FUNCTION_TABLE`, which `INITIALIZE` reads once, and `TOKEN_BUFFER` is `$4077`, within
  `INITIALIZE`'s own code. A byte within a variable is an offset from it (`FAC + 2`, `RND_SEED + 1`).
- SB-7. A number that only looks like an address (a video RAM address, a count, a screen window) stays a number.
