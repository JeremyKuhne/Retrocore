; retrocore: style=strict
;; The portable macros: a console and an ending that every target's program can use
;;
;; A project includes it as <rc.inc>, in as many of its sources as call the macros. It includes the target's
;; <machine.inc> and <environment.inc>, and, the first time a build includes it, assembles the routines the macros call
;; into the program's CODE, RODATA and BSS sections, a few hundred bytes at most. Each target's routines use its ROM's
;; or its system's own console, so what a program writes shows where the machine's own output shows, and what it reads
;; is edited as the machine edits a line.
;;
;; Characters are ASCII. <RC_NEWLINE> ends a line, as the machine ends one. A machine that shows no lowercase letters
;; shows them as capitals, and a machine whose keyboard gives capitals alone gives capitals. Only letters are
;; converted: on the Commodores, the Apple-1 and the Apple II Plus, some of ASCII's other characters from `\`
;; up show as the machine's own characters for those codes.
;;
;; | Macro | What it does |
;; | --- | --- |
;; | `rc_putchar` | Writes the character in A. |
;; | `rc_getkey` | Waits for a key and gives its character in A, without showing it. |
;; | `rc_getline buffer, size` | Reads an edited line into `buffer`: up to `size` - 1 characters, then 0. A = length. |
;; | `rc_cls` | Clears the screen and puts the cursor at its top left (the Apple-1's at its bottom left). |
;; | `rc_exit` | Ends the program as its environment ends one. It never comes back to the program. |
;;
;; Each keeps every register but A (and on the 6809 B, as D) and the flags.

.ifndef RC_INC

;; Set once a build has included this file, so its routines are assembled once.
RC_INC = 1

.include <machine.inc>
.include <environment.inc>

;; The character that ends a line: ASCII's carriage return.
RC_NEWLINE = $0D

.if .defined(RC_CPU_6502)
.include <rc/6502.inc>
.else
.error "The SDK's portable macros are not yet built for this target's CPU."
.endif

.endif
