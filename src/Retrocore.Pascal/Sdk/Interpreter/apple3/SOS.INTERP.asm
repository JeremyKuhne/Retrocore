; retrocore: style=strict
;; Apple III Pascal's p-machine interpreter: the SOS.INTERP file of Apple III Pascal, and of the SOS System Utilities,
;; which are a Pascal program.
;;
;; It starts with SOS's interpreter header, and SOS loads it at <Start>. VERSION picks the release, and
;; SYSTEM_UTILITIES picks the interpreter that comes with later SOS System Utilities, which leaves out what the Compiler
;; and real numbers need. Each build is byte-identical to the file on the disk:
;;
;; - VERSION = 100: Apple III Pascal 1.0. With SYSTEM_UTILITIES = 1, the System Utilities of SOS 1.1.
;; - VERSION = 110 (the default): Apple III Pascal 1.1. With SYSTEM_UTILITIES = 1, the System Utilities of SOS 1.3.
;; - VERSION = 120: Apple III Pascal 1.2.
;; - VERSION = 90: the System Utilities of SOS 1.0, whose interpreter is older than Pascal 1.0's and leaves nothing out.
;;   Apple gives it no number; 90 is this source's. Its BIOS is in the Sos10 folder, and its floating point is Apple
;;   Pascal 1.1's.
;;
;; The file on the disk is a whole number of blocks: what comes after the length its header gives is whatever was in
;; memory when Apple wrote it, and is not part of the source.

.ifndef VERSION
VERSION = 110
.endif
.ifndef SYSTEM_UTILITIES
SYSTEM_UTILITIES = 0
.endif

; Only the six builds the digest tests check (Apple3PascalInterpreterSourceTests).
.assert VERSION = 90 || VERSION = 100 || VERSION = 110 || VERSION = 120, "VERSION is 90, 100, 110 or 120."
.assert SYSTEM_UTILITIES = 0 || SYSTEM_UTILITIES = 1, "SYSTEM_UTILITIES is 1 for SOS 1.1's or 1.3's System Utilities, or 0."
.assert SYSTEM_UTILITIES = 0 || VERSION = 100 || VERSION = 110, "SYSTEM_UTILITIES = 1 is only for VERSION 100 and 110."

    .include <Pascal/Pcode.asm>             ; P-code macros, and the standard procedures' numbers, as CSP::IOC
    .cpu Mos6502

    .include "Macros.asm"                   ; SOS calls, and the dispatch tables' macros
    .include "SosCalls.asm"                 ; SOS's calls, errors and devices
    .include "Constants.asm"                ; Constants the files share
    .include "ZeroPage.asm"                 ; The p-machine's registers and working storage
    .include "Syscom.asm"                   ; SYSCOM
    .include "Memory.asm"                   ; The stack, the segment tables and the hardware

    ; SOS's interpreter header: its label, the length of the optional part, which is not there, then where the file
    ; loads and its length.
    .org LOAD_ADDRESS - FILE_HEADER_SIZE
    .byte "SOS NTRP"
    .word 0
    .word Start
    .word InterpreterEnd - Start

    .include "BiosVectors.asm"              ; The BIOS's vectors
.if VERSION < 100
    .include "Sos10/BiosVariables.asm"      ; The BIOS's variables, and the devices' names
    .include "Sos10/Devices.asm"            ; Finding the SOS devices, and the BIOS's calls for all of them
    .include "Sos10/ReadBlocks.asm"         ; Reading from block devices
    .include "Sos10/Console.asm"            ; The console and the break key
    .include "Sos10/Units.asm"              ; The BIOS's other devices
.else
    .include "BiosVariables.asm"            ; The BIOS's variables, and the devices' names
    .include "Devices.asm"                  ; Finding the SOS devices
    .include "BiosCalls.asm"                ; The BIOS's SOS calls
    .include "Console.asm"                  ; The console and the break key
    .include "Disks.asm"                    ; Block devices
    .include "CharacterUnits.asm"           ; The printer, the remote line and the graphics screen
    .include "AttachedUnits.asm"            ; The SOS devices with no unit of their own
.endif
    .include "OpcodeTables.asm"             ; OpcodeTable and CspTable
    .include "Initialize.asm"               ; Memory, SYSTEM.PASCAL's segments, and the first call
    .include "Core.asm"                     ; Big operands, static links, the heap's directory
    .include "Fetch.asm"                    ; The fetch and dispatch
    .include "Jumps.asm"                    ; FJP and UJP
    .include "Variables.asm"                ; Constants, locals, globals, intermediates, indirect words
    .include "Moves.asm"                    ; Multiple-word constants, loads and stores, bytes, MOV
    .include "Logic.asm"                    ; Logical operations
    .include "Case.asm"                     ; XJP, the case jump
    .include "Heap.asm"                     ; Allocating on the program stack, NEW, MARK and RELEASE
    .include "IntegerMath.asm"              ; Integer arithmetic and CHK
    .include "Strings.asm"                  ; Strings and packed arrays of characters
    .include "Structures.asm"               ; Indirection, records, arrays and packed fields
    .include "Sets.asm"                     ; Sets
    .include "Comparisons.asm"              ; Comparisons
    .include "SetHelpers.asm"               ; The set comparisons' helpers
    .include "SetCompare.asm"               ; Set comparisons
.if VERSION < 100
    .include "../1.1/RealMath.asm"          ; Floating point: Apple Pascal 1.1's
.else
    .include "RealMath.asm"                 ; Floating point
.endif
    .include "StandardProcedures.asm"       ; CSP and the standard procedures not grouped elsewhere
    .include "IdSearch.asm"                 ; The Compiler's identifier search, and its reserved words
    .include "Bytes.asm"                    ; Filling and scanning bytes, and the Compiler's tree search
    .include "Segments.asm"                 ; Reading segments in, relocating, and giving them back
    .include "Calls.asm"                    ; Procedure calls and returns
    .include "Errors.asm"                   ; Execution errors
    .include "UnitIo.asm"                   ; Messages, unit I/O and character I/O
    .include "Leftovers.asm"                ; What the file has after the code

;; The end of the interpreter: the first byte past the length its header gives.
InterpreterEnd:
