; retrocore: style=strict
;; The dos33 environment: an Apple II program as a B file on a DOS 3.3 disk, started by the disk's HELLO
;;
;; A project includes it as <environment.inc>. The build writes a DOS 3.3 disk with HELLO, the program as a B file
;; named for the project, and the target's files; HELLO BRUNs the program, or BLOADs it and CALLs its entry. The
;; program has the Monitor routines from the Apple II's <machine.inc at doc:../../machines/apple2/machine.inc> and
;; DOS 3.3 through the vectors at $03D0. DOS watches what <Monitor:CharacterOut> writes: a line that starts with
;; <DOS_COMMAND> (Ctrl-D) is a command, such as BLOAD, which DOS carries out before the output call returns. DOS
;; is in the output hook only until the program sets its own, as <Monitor:SetScreen> does. Give DOS its commands
;; before that, or put DOS back in the hooks with <HookDosJump>.

.ifndef RC_ENVIRONMENT_INC

;; Set once a build has included the target's environment header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_ENVIRONMENT_INC = 1

.assert .defined(RC_ENV_DOS33), "environment.inc for dos33 is for targets whose environment is dos33."
.include <ascii.inc>

;; The character that starts a DOS command line: Ctrl-D with its high bit set, as <Monitor:CharacterOut> expects.
DOS_COMMAND = Ascii::EOT | $80

; DOS's vector in page 3.

;; Inherit: <Dos33:DosWarmStartJump>
DosWarmStartJump = $03D0

;; Inherit: <Dos33:DosColdStartJump>
DosColdStartJump = $03D3

;; Inherit: <Dos33:FileManagerJump>
FileManagerJump = $03D6

;; Inherit: <Dos33:RwtsJump>
RwtsJump = $03D9

;; Inherit: <Dos33:LocateParameterListJump>
LocateParameterListJump = $03DC

;; Inherit: <Dos33:LocateIobJump>
LocateIobJump = $03E3

;; Inherit: <Dos33:HookDosJump>
HookDosJump = $03EA

.endif
