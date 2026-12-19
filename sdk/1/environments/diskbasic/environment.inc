; retrocore: style=strict
;; The diskbasic environment: a Color Computer program on an RS-DOS disk, loaded by `LOADM`
;;
;; A project includes it as <environment.inc>. The build writes the program as a machine-language file, .BIN, under
;; the project's name in capitals cut to eight, on a disk with the target's files: one block of its bytes from its load
;; address, $2700, and its entry as the address <EXEC> starts. `LOADM` loads it above Disk BASIC's workspace, Extended
;; BASIC's graphics pages, which Disk BASIC moves up to $0E00-$25FF, and BASIC's empty program at $2601; <EXEC> jumps to
;; its entry with BASIC's stack below its string space at the top of RAM, its return to BASIC on top. The program has
;; Color BASIC's calls, which the Color Computer's <machine.inc> names, and goes back to BASIC's OK prompt with RTS.
;; BASIC's variables start just below the program, at $2603, and grow up over it once it has gone back. With basic
;; sources, the disk holds them as .BAS files, and the program loads at least 256 bytes above the entry's end, where
;; its variables start: `RUN` loads the entry from $2601, below the program, and it loads the program with `LOADM`
;; and calls it with `EXEC`, which jumps to the program's first byte.

.ifndef RC_ENVIRONMENT_INC

;; Set once a build has included the target's environment header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_ENVIRONMENT_INC = 1

.assert .defined(RC_ENV_DISKBASIC), "environment.inc for diskbasic is for targets whose environment is diskbasic."

.endif
