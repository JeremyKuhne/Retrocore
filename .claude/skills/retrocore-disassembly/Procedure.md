# Disassembling an Apple II program, step by step

This is the procedure for turning one Apple II machine-language program into a maintained source. Follow the steps
in order. Do not skip a step, and do not start the next one until the step's check says so. [SKILL.md](SKILL.md) is
the reference behind it, and [the style guide](../../../docs/AssemblyStyle.md) has the full rules; you only need
them when a step points to them.

## What you are making

A source file that:

- assembles to exactly the same bytes as the original program;
- passes `--check-disassembly`, which prints `RESULT: PASS` at the end;
- reads like a program someone wrote: each routine a `.proc` named for what it does, every label and value named,
  and a `;;` comment above every definition that says what it is.

You are **done** when `--check-disassembly` prints `RESULT: PASS` and you have answered every question in
[the review checklist](#step-8-review-and-finish) in `NOTES.md`. A source that passes the check but has weak names is
*correct but unfinished*: say so in `NOTES.md` rather than stopping silently.

## The rules

These are fixed. Do not decide them again.

1. **Never change a byte.** Every edit must keep the bytes the same. Run the check after every edit.
2. **Work in `artifacts/disassembly/<Name>/`**, where `<Name>` is the program's name in PascalCase, such as
   `MasterCreate`. Never write into `src/`. A reviewer moves a finished System Master program into the repository.
3. **`Keeps:`** (the registers a routine leaves unchanged) is written only where the check confirms it. If the
   check's `KEEPS` line names a routine, delete that routine's `Keeps:` line. Never argue with the check.
4. **Guesses are marked.** A claim you worked out from evidence but did not confirm is written in the `;;` prose as
   `Inferred from <evidence>: <claim>.` Never put a guess in an `In:`, `Out:` or `Keeps:` line.
5. **Bytes you cannot explain** stay as `.byte`, under a `;;` block that says
   `Not reached by any code found; purpose unknown.` followed by what you tried. Give each range at most **two**
   hint attempts (step 3), then mark it this way and move on.
6. **Historical names** (`;; Also:` lines) are copied exactly from the SDK definition of the same thing, or not
   written at all. Never write a new citation.
7. **The hints file** is kept as `<Name>.hints.json` beside the source. It records how the code was found.

## Step 0: Set up

Build the tools once, from the repository root:

```bash
dotnet build src/Retrocore.Debug -c Release
RC="$PWD/artifacts/AnyCPU/Release/Retrocore.Debug/net11.0/Retrocore.Debug.dll"
```

`$RC` must be a full path, as above, because step 2 moves into the work folder. In PowerShell, write
`$RC = "$PWD/artifacts/AnyCPU/Release/Retrocore.Debug/net11.0/Retrocore.Debug.dll"` instead, and `$RC` wherever
these steps write `"$RC"`.

Make the work folder and a folder for backups:

```bash
mkdir -p artifacts/disassembly/<Name>/backups
```

## Step 1: Get the bytes

If you were given a disk image (`.dsk`, `.do`, `.po`, `.d13`), list its files and copy the program out:

```bash
dotnet "$RC" --dos catalog disk.dsk
dotnet "$RC" --dos extract disk.dsk "FILE NAME" artifacts/disassembly/<Name>/original.bin
```

The catalog line for a binary file (type `B`) gives its load address and length. If you were given a `.bin` file
and its address, copy it to `artifacts/disassembly/<Name>/original.bin`.

Start `artifacts/disassembly/<Name>/NOTES.md` with these facts, which every later step uses:

```text
Program: MASTER CREATE
From: DOS 3.3 System Master, 680-0051-00 (1980)
Origin: $0800
Length: $06FF (1791 bytes)
Machine: iiplus
DOS: 3.3-1980
```

- **Machine** is `ii`, `iiplus`, `iie` or `iie-enhanced`. Use `iiplus` unless you know the program is for another.
- **DOS** is `3.3`, `3.3-1980` or `3.2`: a 1980 System Master's programs run under `3.3-1980`, and a 13-sector
  (`.d13`) disk's under `3.2`. For a `.bin` you were given, use the DOS you were told, or `3.3`.

From here on, every command uses `original.bin` and the origin, never the disk.

## Step 2: Disassemble

```bash
cd artifacts/disassembly/<Name>
dotnet "$RC" --disassemble original.bin raw.asm --origin '$0800' --machine iiplus --dos 3.3 --case lower
```

(Use your origin, machine and DOS. `--case lower` writes the instructions in lowercase, as the style wants.) It prints whether `raw.asm` assembles to the same bytes, and a list headed
`Bytes left as .byte:`. Each line of that list is a range the disassembler could not show to be code. Copy the list
into `NOTES.md`.

## Step 3: Explain every range

For each range in the list, look at the bytes in `raw.asm` and at the code that refers to that address, then decide
which of these it is.

| What you see | It is | Write in the hints file |
| --- | --- | --- |
| Letters when you subtract or clear bit 7 (`$C1` is `A`, `$A0` is space), or a run of `$00` | Text or a buffer | a `data` range |
| Pairs of bytes that are addresses inside the program, read with `lda Table,x` | A table of addresses: each address is code | the table as `data`, and each address in `entries` |
| Code that pushes two bytes and then does `rts` | A jump through the stack: the address pushed, plus 1, is code | that address in `entries` |
| A `jsr` to a routine that never returns (it ends in `jmp` to the Monitor or reboots) | The bytes after the `jsr` are not code | the routine's address in `noReturn` |
| A `jsr` to a routine that starts with `pla` twice (it takes its return address to read the bytes after the call) | Inline data after each call to it | `inline`, keyed by **the routine's** address, with the count, or `"zero"` for text ending in `$00` |
| Valid-looking instructions that nothing jumps to | Possibly code reached from outside | one attempt as an `entries` address |

Watch for one case the list can't show you: text placed right after a `jsr` is often disassembled as nonsense
instructions (odd branches, `brk`s) running up to the first range in the list. If a routine starts with two `pla`s,
look at the bytes after each `jsr` to it.

`noReturn` and `inline` are keyed by the address of the routine called, never by the `jsr`'s own address.

Write the hints file, `<Name>.hints.json`. Every address is a string with `$`, and a `data` range's `end` is its
last byte, as the disassembler's list gives it:

```json
{
  "entries": ["$0A10"],
  "data": [{ "start": "$09E2", "end": "$0EFE" }],
  "noReturn": ["$0900"],
  "inline": { "$0950": 2 },
  "names": {},
  "comments": {}
}
```

Run the disassembler again with the hints:

```bash
dotnet "$RC" --disassemble original.bin raw.asm --origin '$0800' --machine iiplus --dos 3.3 --case lower --hints <Name>.hints.json
```

- If it prints **"It does not assemble to the same bytes"**, the hint you added last is wrong. Remove it.
- Check that the hint was used. An `entries`, `inline` or `noReturn` hint changes `raw.asm`; a `data` hint on a range
  already written as `.byte` changes only the list, from `not reached` to `data by hint`. If neither changed, the
  disassembler did not use the hint: check its address against the table's "Write in the hints file" column. That
  does not count as an attempt.
- A range you have tried twice without success: leave it. In step 5 you mark it as rule 5 says.
- Stop this step when every range is either explained in the hints or has had its two attempts. Record each range
  and what you decided in `NOTES.md`.

## Step 4: Make the source file

```bash
cp raw.asm <Name>.asm
```

Edit the top of `<Name>.asm`:

1. Make the first line exactly `; retrocore: style=strict`.
2. Under it, write the file comment: a `;;` block that names the program and where it came from, says
   `Assembles byte-identically to that file; check it with --check-disassembly.`, and says in two or three sentences
   what the program does as far as you know yet.
3. Replace the disassembler's equates with the SDK's. Delete **every** equate line under the comments that start
   `; From` (such as `; From Monitor.asm.`), and put these two includes in their place:

   ```asm
   .include <Roms/Dos/Equates.asm>
   .include <Roms/System/FirmwareEquates.asm>
   ```

   Run the check (below). Its `BYTES` line lists the names that are now undefined, as
   `Unresolved expression 'GetLine'`: the includes don't give those. Copy each one's equate line back from `raw.asm`,
   directly under the includes; step 7 says how to document them. Leave the equates under
   `; Not named by the sources.` where they are: you name them in step 5.

Now run the check for the first time. Here and in every later step, use your own origin from `NOTES.md` where the
commands say `$0800`:

```bash
dotnet "$RC" --check-disassembly <Name>.asm original.bin --origin '$0800'
```

`BYTES: PASS` must hold from now on. Many `LINT` problems are expected at this point; the next steps remove them.
Before each later step, save a copy: `cp <Name>.asm backups/<step>.asm`. If an edit makes `BYTES` fail, go back to
the copy instead of trying to repair it.

## Step 5: Routines and labels

Work through the program **one routine at a time**, from the top. A routine starts at an address something calls
with `jsr` (or the program's first byte) and ends at its last `rts` or `jmp` before the next routine. For each:

1. **Read it.** Work out what it does from its instructions and from what it calls. The SDK names in calls
   (`jsr CharacterOut`, `jsr FileManagerJump`) tell you most of it.
2. **Name it** for what it does, in PascalCase words: `PrintMessage`, `ReadImage`, `WaitForReturnOrEscape`.
   Never a name that is only an address (`L_08E3`).
3. **Wrap it** in `.proc Name` ... `.endproc`, at column 0. Inside, the labels move in to line up with the
   instructions, four spaces in, as in [the worked example](#a-worked-example).
4. **Rename its labels** for what happens there (`Next`, `Done`, `NotFound`), and replace the old label everywhere
   it is used. Code outside the routine reaches a label inside as `Name::Label`.
5. **Replace every use** of the routine's old label with its new name.
6. **Run the check.** `BYTES` must pass. Fix any new `LINT` problem in this routine before going on.

If one routine falls into the next without `rts` or `jmp`, end the first with the comment `; Falls into Next.`,
using the next routine's name.

Then the data, the same way: name each table and message for what it holds (`MessagePointers`, `TitleText`), and
each equate the disassembler left as `D_00F0` for what this program keeps there (`Pointer`). Page-zero addresses
the SDK names for BASIC or DOS are often reused by programs for something else: name them for what *this* program
keeps in them.

Write text as text. `.byte "HELLO"` for plain characters, `.hiascii "HELLO"` for characters with bit 7 set, and
keep any byte that is not a printable character as a number or a named constant after the text:
`.byte "FILE NAME:", $8D`. Every change here must keep `BYTES: PASS`; if it fails, a character is wrong.

A range you could not explain in step 3 stays as `.byte`, under its own label and `;;` block (rule 5):

```asm
;; Not reached by any code found; purpose unknown. Tried: an entry point at $0821 (assembled differently), and
;; treating it as text (not printable).
UnknownBytes0821:
    .byte $EA, $EA, $EA, $EA
```

## Step 6: Numbers that mean something

Give each number that stands for something a constant and use it. **First look for the SDK's**: the includes
already define many, such as `KEY_ESCAPE` ($9B) and `KEY_RETURN` ($8D), and defining one again gives
`Duplicate symbol`. The keys are listed by:

```bash
grep -n "^KEY_" src/Retrocore.Machines.Apple2/Roms/System/IIeEquates.asm
```

Define a constant only where the SDK has none, at the top under the includes, with a `;;` comment. For example:

- a key the SDK does not name, written as the character it is: `KEY_QUIT = 'Q' | $80` (a value you can read as a
  character is a fact, not an inference: `'1' | $80` is $B1);
- codes passed to a routine, such as message numbers: `TEXT_TITLE = 0`;
- screen rows and columns, counts, sizes, masks, opcodes the program checks for: `JMP_OPCODE = $4C`.

Leave plain arithmetic as numbers: `0` to clear, `1` to step, shift counts. Run the check after each group.

Write a table of addresses with `.word`, not as byte pairs: `.word ChooseBeep-1, ChooseClear-1` for one pushed
and entered with `rts`, `.word Name` otherwise.

## Step 7: Document

Put a `;;` block directly above every definition: each `.proc`, label, table, constant and equate. Run the check: its
`undocumented` lines list any you missed. For a routine, the block is:

```asm
;; Prints a message, including its last character, which has bit 7 set.
;; In: A = the TEXT_ code
.proc PrintMessage
```

- **The first line** is one sentence: what the routine does.
- **`In:`** lists what it needs in registers or memory, as `name = meaning`; **`Out:`** what it gives back.
  Flags are words: `carry = set on an error`, never `C` or `Z`. Leave either line out when there is nothing.
- **`Keeps:`** only as rule 3 says: write it, run the check, and delete it if the `KEEPS` line names the routine.
- **Links:** when a comment names another documented definition, write it in angle brackets, `<PrintMessage>`.
  The check's `unlinked-name` lines tell you where.
- **Explain the machine** for a reader who has never used an Apple II: what a soft switch does, why a loop waits.
- **Guesses** use rule 4's wording: `Inferred from its only caller, which passes a row number: A is the row.`
  What the code itself shows, and what the SDK's documentation says about a routine or value it names, are facts,
  not guesses: write them plainly.
- **Bugs in the original** are described, never fixed.

For each equate you copied back in step 4 (a ROM or DOS name the includes don't give), don't write your own
comment. Point at the SDK's definition with `Inherit:`, which takes its documentation, and copy its `Also:` line,
if it has one, exactly:

```asm
;; Inherit: <Monitor:PrintHexByte>
;; Also: PRBYTE (A2RM78, A2RM79, IIEROM82, IIETRM85)
PrintHexByte = $FDDA

;; Inherit: <Dos33:DosWarmStartJump>
DosWarmStartJump = $03D0
```

The part before the colon is the SDK source the name is defined in: `Monitor` for the Monitor, `Firmware` for the
IIe's firmware, and for DOS the one in `NOTES.md`: `Dos33` for DOS 3.3 (either year), `Dos32` for DOS 3.2. Write it
the same way when an equate file in the SDK already says `Inherit:` for the name: copy that file's two lines. Find the definition and its `Also:` line with
`grep -rn -B4 "^PrintHexByte\|PrintHexByte:\|\.proc PrintHexByte" src/Retrocore.Machines.Apple2/Roms`: a routine's
definition is its `.proc` line, under its `;;` block. If the SDK definition has no `Also:` line, write none. The check's `ALSO` line fails if a
single character of the `Also:` line differs.

## Step 8: Review and finish

Run the check one last time:

```bash
dotnet "$RC" --check-disassembly <Name>.asm original.bin --origin '$0800'
```

It must end with `RESULT: PASS`. Then answer each question in `NOTES.md`, under a heading `Review`, with yes or no
and a line of evidence:

1. Does every routine's name say what it does, and would a newcomer guess it from the name alone?
2. Is every routine a `.proc`, with no label left that is only an address?
3. Does every number that stands for something have a named constant?
4. Is all text written as text?
5. Does every `In:` and `Out:` hold on every path through its routine?
6. Is every claim you did not confirm written as `Inferred from ...`?
7. Does the file comment say what the program does from start to finish?

Copy the `INFERRED` and `UNKNOWN` lists the check printed into `NOTES.md`, so the reviewer reads them first. Finish
`NOTES.md` with one line: `Finished`, or `Correct but unfinished:` and what is left.

## When you are stuck

- **`BYTES` fails** after an edit: restore the last copy in `backups/` and make the edit again, smaller.
- **The same `LINT` line survives three attempts:** write it in `NOTES.md` under `Open problems` and go on.
- **You do not know what a routine does:** name it for what it visibly does (`CopyPageToBuffer`), and write what
  you do not know in its comment, as rule 4 says.
- **Never** change a byte, delete a check's complaint without fixing it, or write a `Keeps:` or `Also:` the check
  rejects.

## A worked example

MASTER CREATE, from the 1980 System Master, finished: `src/Retrocore.Machines.Apple2/Software/MasterCreate.asm`.
The disassembler gave this, at `$08E3`:

```text
L_08E3:
    ASL A
    TAX
    LDA D_09E2,X
    STA D_00F0
    LDA D_09E3,X
    STA D_00F1
L_08EF:
    LDY #$00
    LDA (D_00F0),Y
    PHA
    ORA #$80
    JSR CharacterOut
    PLA
    BMI L_0904
    INC D_00F0
    BNE L_08EF
    INC D_00F1
    BNE L_08EF
L_0904:
    RTS
```

Reading it: A is doubled and used as an index into a table at `$09E2` of two-byte addresses; the address goes to
`$F0`-`$F1`; then each byte there is printed with bit 7 set, until a byte that already had bit 7 set. So it prints
message number A. The finished routine:

```asm
;; Prints a message, including its last character, which has bit 7 set.
;; In: A = the TEXT_ code
.proc PrintMessage
    asl a
    tax
    lda MessagePointers,x
    sta Pointer
    lda MessagePointers+1,x
    sta Pointer+1

    Next:
    ldy #0
    lda (Pointer),y
    pha
    ora #$80                        ; the Monitor expects characters with bit 7 set
    jsr CharacterOut
    pla
    bmi Done                        ; bit 7 in the stored character marks the end
    inc Pointer
    bne Next
    inc Pointer+1
    bne Next

    Done:
    rts
.endproc
```

What changed: the routine is a `.proc` named for what it does; its labels are `Next` and `Done`; `D_00F0` became
`Pointer`, defined once at the top with a `;;` comment; `D_09E2` became the table `MessagePointers`; the mnemonics
are lowercase (with `--case lower` the disassembler writes them so); and the two lines a newcomer would ask about
have trailing comments. The bytes are the same.
