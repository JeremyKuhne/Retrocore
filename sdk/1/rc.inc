; retrocore: style=strict
;; The portable macros: a console and an ending that every target's program can use
;;
;; A project includes it as <rc.inc>, in as many of its sources as call the macros. It includes the target's
;; <environment.inc>, and its `machine.inc` where the machine's routines use it, each assembled once a build however
;; many sources include it, and, the first time a build includes it, assembles the routines the macros call into the
;; program's code and data sections, a kilobyte or so at most. Each target's routines use its ROM's or its system's own
;; console, so what a program writes shows where the machine's own output shows, and what it reads is edited as the
;; machine edits a line. Where the environment starts the program at its first byte, as `cpm`, `msdos` and `sos` do,
;; the program puts its jump to its entry in STARTUP, which comes before CODE.
;;
;; Characters are ASCII. <RC_NEWLINE> ends a line, as the machine ends one. A machine that shows no lowercase letters
;; shows them as capitals, and a machine whose keyboard gives capitals alone gives capitals. Only letters are
;; converted: on the Commodores, the Apple-1, the Apple II Plus and the Color Computer, some of ASCII's other
;; characters from `\` up show as the machine's own characters for those codes.
;;
;; | Macro | What it does |
;; | --- | --- |
;; | `rc_putchar` | Writes the character in A. |
;; | `rc_getkey` | Waits for a key and gives its character in A, without showing it. |
;; | `rc_getline buffer, size` | Reads a line into `buffer`: up to `size` - 1 characters, then 0. Gives its length. |
;; | `rc_cls` | Clears the screen, the cursor at its top left (on the Apple-1 and some CP/M machines, bottom left). |
;; | `rc_exit` | Ends the program as its environment ends one. It never comes back to the program. |
;;
;; Each keeps every register but A and the flags: X and Y on the 6502, BC, DE, HL, IX and IY on the Z80, and B, X, Y
;; and U on the 6809. On the 8088 the character is in AL and a line's length is AX, and the registers but AX and the
;; flags are kept. The TMS 9900 has no A: the character is in the high byte of R0, where `MOVB` puts one, and a line's
;; length is the word in R0. Its other registers and its status are kept.

.ifndef RC_INC

;; Set once a build has included this file, so its routines are assembled once.
RC_INC = 1

.include <environment.inc>

;; The character that ends a line: ASCII's carriage return.
RC_NEWLINE = $0D

.if .defined(RC_CPU_6502)
.include <rc/6502.inc>
.elseif .defined(RC_CPU_Z80)
.include <rc/z80.inc>
.elseif .defined(RC_CPU_6809)
.include <rc/6809.inc>
.elseif .defined(RC_CPU_TMS9900)
.include <rc/tms9900.inc>
.elseif .defined(RC_CPU_8088)
.include <rc/8088.inc>
.else
.error "The SDK's portable macros are not yet built for this target's CPU."
.endif

.endif
