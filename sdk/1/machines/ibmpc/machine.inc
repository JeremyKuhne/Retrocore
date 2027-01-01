; retrocore: style=strict
;; The IBM PC's BIOS services, its data and its chips
;;
;; A project includes it as <machine.inc> on the IBM PC, the PC XT and the PC AT. Everything in it is from the header it
;; includes, which they share with their compatibles.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_IBMPC), "machine.inc for the IBM PC is for targets that are an IBM PC, PC XT or PC AT."

.include <machines/ibmpc/bios.inc>

.endif
