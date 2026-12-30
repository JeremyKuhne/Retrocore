; retrocore: style=strict
;; The solos environment: a Sol-20 or Sol-10 program on a 1200-baud CUTS WAV tape, which SOLOS's XEQ command loads
;;
;; A project includes it as <environment.inc>. The build writes the program as a 1200-baud CUTS `.wav` tape
;; holding one executable SOLOS block (type 0) under the project's name in uppercase ASCII letters and digits cut
;; to five characters, with its load and entry addresses. XEQ loads the block and jumps to its entry with HL set
;; to $C000 (the start of SOLOS's entry table) and SP near $CBFF. A `ret` or a jump to ReturnToCommands ($C004)
;; returns to SOLOS's `>` prompt. On the Sol-20, programs load at $0100 in S-100 RAM; on the Sol-10, at $CAB4 in
;; SOLOS's onboard user RAM area.

.ifndef RC_ENVIRONMENT_INC

;; Set once a build has included the target's environment header, so its body is assembled once, however many sources
;; include it.
RC_ENVIRONMENT_INC = 1

.assert .defined(RC_ENV_SOLOS), "environment.inc for solos is for targets whose environment is solos."

.endif
