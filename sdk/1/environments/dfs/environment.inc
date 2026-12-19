; retrocore: style=strict
;; The dfs environment: a BBC Micro program as a *RUN file on an Acorn DFS disk, which the disk's !BOOT runs
;;
;; A project includes it as <environment.inc>. The build writes a DFS disk with the program, named for the project,
;; the target's files, and a !BOOT that *RUNs the program when SHIFT-BREAK boots the disk; the DFS loads it at its
;; load address and starts it at its entry. The BBC's <machine.inc at doc:../../machines/bbc/machine.inc> names
;; the MOS calls. <OSFILE at Mos:OSFILE> loads a whole file, given a control block laid out as these names give,
;; with a file name that ends in Return. With basic sources, the disk holds them too, and !BOOT CHAINs the entry,
;; which loads the program with `*LOAD` and calls it, at least 256 bytes above its end, where its variables start.

.ifndef RC_ENVIRONMENT_INC

;; Set once a build has included the target's environment header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_ENVIRONMENT_INC = 1

.assert .defined(RC_ENV_DFS), "environment.inc for dfs is for targets whose environment is dfs."
.include <ascii.inc>

; OSFILE.

;; The <OSFILE at Mos:OSFILE> call, in A, that loads a file. It uses the block's load address if the low byte of
;; the block's execution address is 0, otherwise the file's own load address.
FILE_LOAD = $FF

;; The <OSFILE at Mos:OSFILE> call, in A, that saves memory as a file, from the block's start to its end address.
FILE_SAVE = $00

;; The offset in an <OSFILE at Mos:OSFILE> control block of the address of the file's name, two bytes.
FILE_BLOCK_NAME = 0

;; The offset of the load address, four bytes.
FILE_BLOCK_LOAD = 2

;; The offset of the execution address, four bytes.
FILE_BLOCK_EXECUTE = 6

;; The offset of the start address to save from, or the file's length once a call returns, four bytes.
FILE_BLOCK_START = 10

;; The offset of the end address to save to, or the file's attributes once a call returns, four bytes.
FILE_BLOCK_END = 14

;; The size of an <OSFILE at Mos:OSFILE> control block, which the call writes the file's details back into.
FILE_BLOCK_SIZE = 18

;; The Return that ends a file name.
NAME_END = Ascii::CR

.endif
