; retrocore: style=strict

;; Cassette BASIC, the IBM Personal Computer's 32K of BASIC in ROM, which Microsoft wrote for IBM in 1981. It starts
;; when the machine has no disk to start from. Disk BASIC and Advanced BASIC, on PC DOS's disks, use its routines.
;;
;; <VERSION> says which of three it is:
;;
;; - 1, C1.00: the first one.
;; - 2, C1.10: the one that followed, and the usual one.
;; - 3, the PCjr's: C1.10 with changes for its display modes and its Cartridge BASIC.
;;
;; The later versions are patched so that nothing else moves: a routine that had to grow jumps to a free corner of the
;; ROM and back. So the three differ only in places, which `.if` blocks show.
;;
;; BASIC runs with CS = $F600, so an offset is an address less <ROM_BASE>. DS, ES and SS are BASIC's own segment, $0060,
;; just above the BIOS's variables and vectors. `BasicData.asm` has the variables there and the constants, and the other
;; modules follow each other as in the ROM.
;;
;; A name marked GWBAS is GW-BASIC's, whose source Microsoft published. It is a later version of the same program.

;; The version: 1, 2 or 3.
.ifndef VERSION
VERSION = 2
.endif

.cpu I8086
.org $F6000

.include "BasicData.asm"
.include "Tables.asm"
.include "Errors.asm"
.include "Tokens.asm"
.include "Interpreter.asm"
.include "Statements.asm"
.include "Input.asm"
.include "Evaluator.asm"
.include "Functions.asm"
.include "List.asm"
.include "Program.asm"
.include "Strings.asm"
.include "Output.asm"
.include "Control.asm"
.include "ScreenEditor.asm"
.include "Variables.asm"
.include "PrintUsing.asm"
.include "Files.asm"
.include "Screen.asm"
.include "Graphics.asm"
.include "Start.asm"
.include "Keyboard.asm"
.include "Events.asm"
.include "Devices.asm"
.include "Cassette.asm"
.include "Transfers.asm"
.include "Numbers.asm"
.include "Math.asm"
.include "Conversion.asm"
.include "FloatFunctions.asm"
.include "Integers.asm"
.include "Initialize.asm"

; retrocore: sdk-image=$F6000, $8000
