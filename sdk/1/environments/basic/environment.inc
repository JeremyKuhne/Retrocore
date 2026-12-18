; retrocore: style=strict
;; The basic environment: a PET or Commodore 64 program behind a BASIC line that starts it, on a tape or a disk
;;
;; A project includes it as <environment.inc>. The build writes the program as a PRG that loads at <BASIC_START>: a
;; BASIC line, `10 SYS` and the program's entry, then the program from its load address. It goes on a TAP tape and on
;; a disk, the PET's 4040's or the 64's 1541's, which `LOAD` and `RUN` start. The program has the Kernal's and the
;; screen editor's routines, which the machine's <machine.inc> names. It runs with BASIC's zero page and workspace as
;; BASIC left them after the line's `SYS`, and uses them as its memory map says only while it does not return to
;; BASIC.

.assert .defined(RC_ENV_BASIC), "environment.inc for basic is for targets whose environment is basic."

.if .defined(RC_MACHINE_C64)
;; Where BASIC's program starts, where the PRG loads: its BASIC line, then the program. $0401 on every PET, and $0801
;; on the 64, whose first pages hold the VIC-II's screen at $0400.
BASIC_START = $0801
.else
;; Where BASIC's program starts on every PET, where the PRG loads: its BASIC line, then the program.
BASIC_START = $0401
.endif

;; BASIC's token for `SYS`, in BASIC 1, 2 and 4 and the 64's BASIC 2, which the program's BASIC line calls its entry
;; with.
SYS_TOKEN = $9E
