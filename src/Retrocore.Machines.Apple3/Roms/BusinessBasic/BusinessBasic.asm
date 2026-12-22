; retrocore: style=strict
; Apple Business BASIC: the SOS.INTERP file of Apple's Business BASIC 1.23 disk, or of 1.0's, 1.1's, 1.2's
; or 1.3's.
;
; The file starts with SOS's interpreter header, loads at LoadAddress and starts at ColdStart. Its files follow Apple's
; Business BASIC 1.3 source, in Apple's order and with Apple's file names; the routines the versions before 1.23 have in
; another order are in files of their own. Every name is the SDK's, and the name Apple's listing gives each definition
; is kept in its `Also:` section with the key BB13 (docs/Bibliography.md), so a name from the listing still assembles,
; links and resolves in the debugger. docs/conversions/BusinessBasic.md logs the conversion and has the rename table.
;
; VERSION picks the release:
;
; - 123 (the default) builds 1.23 byte for byte. It lacks 1.3's program selector support: the StartedBySelector,
;   ProgramPath and SosPrefix buffers, the prefix routines (ProgramPrefix), `PROGPREFIX$` and the calls to them.
;   Storage the source reserves holds whatever was in memory when Apple built the file, and the file runs 21 bytes past
;   the length its header gives.
; - 110 builds 1.1 byte for byte. Its files come in another order, and it lacks `BYE`, `!` for `REM` and the CATALOG
;   names of the later file types; the RESET key stops its programs, and its program files hold the program's length
;   (SaveLoad11.asm). Storage the source reserves and the end of the file's last block hold whatever was in memory.
; - 100 builds 1.0 byte for byte, in 1.1's order. It also lacks `OUTREC`, `INDENT`, `BUTTON` and nested `EXFN.`; its
;   `RND` is Microsoft's older one, `LIST` doesn't wrap, and it has many faults that 1.1 corrects
;   (docs/BusinessBasic.md lists what a user can see). The end of the file's last block holds whatever was in memory.
; - 120 builds 1.2 byte for byte, in 1.1's order. It has `BYE`, `!` for `REM`, two more names of file types and most of
;   1.23's corrections; its program files, its `BREAK` and its CATALOG headings are 1.1's. Storage the source reserves
;   and the end of the file's last block hold whatever was in memory.
; - 130 builds 1.3 byte for byte. Storage the source reserves holds whatever was in memory, and the listing's source has
;   one call more, in CommandLoop.
;
; With VERSION = 130, DEBUG = 1 and RUNTIME = 1 build Apple's debugger and run-time variants of the listing as printed
; (its BASIC.D and BASIC.RT). No binary of either is known, so they are unchecked. The digest tests in
; BusinessBasicSourceTests pin all seven builds.

    .cpu Mos6502

.ifndef VERSION
VERSION = 123
.endif
.ifndef DEBUG
DEBUG = 0
.endif
.ifndef RUNTIME
RUNTIME = 0
.endif

; Only the seven builds the digest tests check (BusinessBasicSourceTests): 1.0, 1.1, 1.2, 1.23, and 1.3 with its
; debugger and run-time variants.
.assert VERSION = 100 || VERSION = 110 || VERSION = 120 || VERSION = 123 || VERSION = 130, "Not a known VERSION."
.assert DEBUG = 0 || DEBUG = 1, "DEBUG is 1 for Apple's debugger build or 0."
.assert RUNTIME = 0 || RUNTIME = 1, "RUNTIME is 1 for Apple's run-time build or 0."
.assert DEBUG + RUNTIME <= 1, "DEBUG and RUNTIME are separate builds: set one at most."
.assert DEBUG + RUNTIME = 0 || VERSION = 130, "The debugger and run-time builds are of the 1.3 listing: VERSION = 130."

;; Places text with bit 7 set on its last character, as EDASM's DCI directive does: how BASIC's keyword and message
;; tables mark where each entry ends.
;; Parameters:
;;   text = the text
.macro TextEndingHigh text
    .repeat .strlen(text) - 1, index
        .byte .strat(text, index)
    .endrepeat
    .byte .strat(text, .strlen(text) - 1) | $80
.endmacro

    .include "B3Invok.asm"                  ; SOS call numbers and errors, file types, file control blocks
    .include "ZpgEqus.asm"                  ; Zero page, X-bytes, page $1E, the header, buffers, dispatch tables
    .include "B3Resvb.asm"                  ; Keywords and tokens, operators, error messages
    .include "Initial.asm"                  ; Values several files share
    .include "Directory.asm"                ; A directory's blocks and entries
.if VERSION < 123
    ; The order of the versions before 1.23; the later versions' list, below, says what each file holds.
    .include "StackAndMoves.asm"
    .include "StackRoom.asm"
    .include "B3MainC.asm"
    .include "MemoryGaps.asm"
    .include "CharacterReader.asm"
    .include "ResetState.asm"
    .include "ColdStart.asm"
    .include "Extras.asm"
    .include "SosStuf.asm"
    .include "B3ListD.asm"
    .include "B3GotoE.asm"
    .include "B3InpuF.asm"
    .include "B3EvalG.asm"
    .include "StrUtils.asm"
    .include "StringFunctions.asm"
    .include "B3MathK.asm"
    .include "B3MathL.asm"
    .include "B3FinpM.asm"
    .include "Swap.asm"
    .include "B3Expon.asm"
    .include "B3FreeR.asm"
    .include "Substrings.asm"
    .include "LongInt.asm"
    .include "B3DmpyT.asm"
    .include "B3DimnH.asm"
    .include "B3UdefI.asm"
    .include "StrngStuf.asm"
    .include "Invoke.asm"
    .include "Prefix.asm"
    .include "SegmentMemory.asm"
    .include "Invoke1.asm"
    .include "B3Pru1.asm"
    .include "B3Pru2.asm"
    .include "DiskStuf1.asm"
    .include "ConsoleStart.asm"
    .include "SaveLoad11.asm"               ; SAVE and LOAD, with the program's length in its file
    .include "FileCommands.asm"
    .include "RecordFiles.asm"
    .include "DiskStuf2.asm"
    .include "DisCmds.asm"
    .include "CatalogSummary.asm"
    .include "Records.asm"
    .include "FileCalls.asm"
    .include "SosErrors.asm"
    .include "FileInformation.asm"
    .include "CreateFile.asm"
    .include "RecordPositions.asm"
    .include "Catalog.asm"
    .include "FileStuf.asm"
    .include "RecordLength.asm"
    .include "ModuleRoutines.asm"
    .include "BasicEnd.asm"
.else
    .include "CharacterReader.asm"          ; The model of the character reader in zero page
    .include "ColdStart.asm"                ; The cold start
    .include "ConsoleStart.asm"             ; Opening the console, and the sign-on
    .include "ResetState.asm"               ; Resetting BASIC's state
    .include "StackAndMoves.asm"            ; Finding a FOR entry on the stack, memory moves
    .include "MemoryGaps.asm"               ; Closing and opening gaps in memory
    .include "StackRoom.asm"                ; Checking for room on the stack and below the strings
    .include "B3MainC.asm"                  ; Errors, the prompt, tokenizing, finding lines, NEW and CLEAR
    .include "Extras.asm"                   ; Business BASIC's added statements, ON ERR, ON KBD, ON EOF#
    .include "SosStuf.asm"                  ; SOS call parameter lists, the console, keys, CONTROL-C
    .include "FileCalls.asm"                ; Making SOS's file calls
    .include "B3ListD.asm"                  ; LIST, FOR, the statement loop, RUN, CONT
    .include "B3GotoE.asm"                  ; GOTO, GOSUB, RETURN, ON, LET, PRINT and its output
    .include "B3InpuF.asm"                  ; INPUT, GET, READ, NEXT, the expression evaluator's first half
    .include "B3EvalG.asm"                  ; The expression evaluator's second half: operands and operators
    .include "StrUtils.asm"                 ; String space and the garbage collector
    .include "B3MathK.asm"                  ; Floating-point addition, subtraction, normalizing
    .include "B3MathL.asm"                  ; LOG, multiplication, division, moves, comparison
    .include "B3FinpM.asm"                  ; INT, reading a number and formatting one
    .include "B3Expon.asm"                  ; EXP, RND, COS, SIN, TAN, ATN
    .include "B3FreeR.asm"                  ; Freeing strings, pointer arithmetic, IF, WINDOW
    .include "LongInt.asm"                  ; Long integers and the CONV functions
    .include "B3DmpyT.asm"                  ; TEN and HEX$
    .include "Swap.asm"                     ; SWAP
    .include "B3DimnH.asm"                  ; DIM and the variable search
    .include "B3UdefI.asm"                  ; Arrays' elements, FRE, POS, VPOS, DEF and FN
    .include "StrngStuf.asm"                ; STR$, string literals and temporaries
    .include "Prefix.asm"                   ; PREFIX$, TIME$, DATE$
    .include "Substrings.asm"               ; INSTR and SUB$
    .include "StringFunctions.asm"          ; CHR$, LEFT$, RIGHT$, MID$, LEN, ASC, VAL, byte and address arguments
    .include "Invoke.asm"                   ; Loading invokable modules, PERFORM, EXFN
    .include "Invoke1.asm"                  ; The INVOKE statement, BASIC's own segment
    .include "SegmentMemory.asm"            ; Shrinking and growing BASIC's segment
    .include "B3Pru1.asm"                   ; PRINT USING, first part
    .include "B3Pru2.asm"                   ; PRINT USING, second part
    .include "DiskStuf1.asm"                ; Console line input and character output
    .include "RecordFiles.asm"              ; TYP, REC, CLOSE, PDL, BUTTON, files' control blocks
    .include "DiskStuf2.asm"                ; OPEN and the open the file commands share
    .include "DisCmds.asm"                  ; READ#, WRITE#, CHAIN, OUTPUT#, EXEC
    .include "FileStuf.asm"                 ; CREATE
    .include "CreateFile.asm"               ; Making a file
    .include "SaveLoad.asm"                 ; SAVE and LOAD
    .include "FileCommands.asm"             ; RENAME, LOCK, UNLOCK, DELETE
    .include "ProgramLength.asm"            ; The program's length
    .include "RecordLength.asm"             ; Reading a record length
    .include "Records.asm"                  ; Writing a record back and reading one
    .include "SosErrors.asm"                ; SOS's errors as BASIC's
    .include "FileInformation.asm"          ; The file information call
    .include "RecordPositions.asm"          ; Records' positions in their files
    .include "Catalog.asm"                  ; CATALOG
    .include "CatalogSummary.asm"           ; CATALOG's numbers and summary
    .include "ModuleRoutines.asm"           ; The table of routines for modules
    .include "BasicEnd.asm"                 ; Calls between BASIC and modules, and the end
.endif
