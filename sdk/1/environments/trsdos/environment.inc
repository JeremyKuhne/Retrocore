; retrocore: style=strict
;; The trsdos environment: a TRS-80 program as a /CMD load module, which the DOS runs when its name is typed
;;
;; A project includes it as <environment.inc>. The build writes the program as a load module, the project's name in
;; capitals cut to eight, and puts it on a copy of the machine's DOS disk: LDOS 5.1.3 on the Model III, TRSDOS 6 or
;; LS-DOS 6.3 on the Model 4 and 4P. A launch boots the disk, gives the DOS its date and time, and types the name at the
;; DOS's prompt. The DOS loads the program at its addresses and jumps to its entry, on the DOS's own stack.
;;
;; On the Model III under LDOS 5, the ROM calls from <machine.inc at doc:../../machines/trs80/machine.inc> and
;; the DOS calls are at fixed addresses. The program goes back by jumping to LDOS's exit. On the Model 4
;; and 4P under TRSDOS 6, the 64K are all RAM and the ROM is gone: the program calls the DOS
;; through its SVCs, the SVC's number in A and then RST $28, which the macro below makes, its arguments in the other
;; registers, and goes back with the exit SVC. An SVC sets the zero flag when it succeeds. The DOSes' manuals write
;; their routines' and SVCs' names with an @ before them, as @DSPLY, which their historical names here leave out.

.ifndef RC_ENVIRONMENT_INC

;; Set once a build has included the target's environment header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_ENVIRONMENT_INC = 1

.assert .defined(RC_ENV_TRSDOS), "environment.inc for trsdos is for targets whose environment is trsdos."
.include <ascii.inc>

;; 1 when the DOS is TRSDOS 6 or LS-DOS 6.3, on the Model 4 and 4P, whose programs call it through its SVCs; 0 under
;; LDOS 5 on the Model III, whose programs call its routines and the ROM's at their addresses.
TRSDOS6 = .defined(RC_MODEL_TRS80_MODEL4) | .defined(RC_MODEL_TRS80_MODEL4P)

.if TRSDOS6

;; Makes a TRSDOS 6 SVC: its number, such as <DISPLAY_SVC>, in A, then RST $28, which the DOS's SVC table dispatches.
;; Out: zero = set when the SVC succeeds; A = its error otherwise
.macro Svc number
    LD A,number
    RST $28
.endmacro

; The SVCs, by their numbers in A.

;; Waits for a key and returns it in A.
;; Also: KEY (TRSDOS6)
KEY_SVC = 1

;; Writes the character in C at the cursor.
;; Also: DSP (TRSDOS6)
DISPLAY_SVC = 2

;; Reads a line, with the DOS's editing, into the buffer at HL, at most B characters, which comes back in B; carry is
;; set when BREAK ends it.
;; Also: KEYIN (TRSDOS6)
KEY_IN_SVC = 9

;; Writes the text at HL, up to and with a Return, or up to an <ETX> without a new line.
;; Also: DSPLY (TRSDOS6)
DISPLAY_LINE_SVC = 10

;; Ends the program with an error, back at the DOS's prompt.
;; Also: ABORT (TRSDOS6)
ABORT_SVC = 21

;; Ends the program, back at the DOS's prompt, with the return code in HL, 0 for none.
;; Also: EXIT (TRSDOS6)
EXIT_SVC = 22

;; With 0 in HL, returns in HL the top of the memory a program may use, HIGH$ with B 0, or the bottom, LOW$, with B
;; 1; with another HL, sets it. The manual's @HIGH$ is its historical name without the $ as well, as an Also: name
;; is an identifier.
;; Also: HIGH (TRSDOS6)
HIGH_SVC = 100

.else

;; LDOS 5's exit: a jump here ends the program, back at the DOS's prompt.
;; Also: EXIT (LDOS51)
DosExit = $402D

;; LDOS 5's abort: a jump here ends the program with an error, back at the DOS's prompt.
;; Also: ABORT (LDOS51)
DosAbort = $4030

;; Writes the text at HL, up to and with a Return, or up to an <ETX> without a new line.
;; Also: DSPLY (LDOS51)
DisplayLine = $4467

.endif

; Characters, with <ascii.inc>'s.

;; The end of a text the DOS writes without a new line.
ETX = Ascii::ETX

.endif
