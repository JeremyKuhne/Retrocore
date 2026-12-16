; retrocore: style=strict
;; LISA FLOPPY DISK CONTROLLER ROM: THE PROGRAM BOTH BUILDS SHARE
;;
;; Shared by FloppyRom.asm (Apple's 341-0290-B) and SunFloppyRom.asm (Sun Remarketing's 341-8003-B), which set
;; <SUN_800K> and include this file.
;;
;; The I/O board's floppy disk controller is a 6504, a 6502 with 13 address lines, which sees this 4K ROM at
;; $1000-$1FFF, the 1K of RAM it shares with the 68000 at $0000-$03FF and the board's latches at $0400-$041F. It waits
;; for the 68000 to put a command in the shared RAM's I/O block, reads and writes the Sony drive through the latches and
;; the disk state machine (FloppyStateProm.asm), and leaves the results in the I/O block. Between commands it turns the
;; drive's motor off and watches for a disk being inserted.
;;
;; The Lisa Hardware Reference Manual (LHRM83), section 6.3 and figures 6-6a to 6-9, describes the commands, the I/O
;; block and the error codes, for the Lisa 1's controller; the Lisa 2's keeps them, except that it swaps error codes 3
;; and 4 (here 3 is an invalid side and 4 an invalid sector). The names are this source's own, as no listing of the ROM
;; is at hand; the manual's names for the commands and the I/O block name what they describe, and most other labels are
;; still the addresses the disassembler gave them.

.assert SUN_800K = 0 || SUN_800K = 1, "SUN_800K is 0 or 1."

.include "FloppyRom.Equates.asm"
.include "FloppyRom.Code.asm"
