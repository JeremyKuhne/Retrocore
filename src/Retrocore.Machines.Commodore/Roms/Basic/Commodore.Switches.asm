; retrocore: style=strict
;; COMMODORE BASIC: THE VIC-20'S AND THE 64'S SWITCHES
;;
;; The switches that select the VIC-20's and the 64's BASIC, their workspace and their code, over the PET's. Each
;; defaults to the PET's value, 0 but for <OUTPUT_SUPPRESSION_FLAG>; a root that wants another predefines it, or
;; defines it before including Commodore.Equates.asm, which includes this file to lay out the workspace. The modules
;; whose code the switches change include this file too, so that one assembled without the workspace, by a test or in
;; the editor, builds the PET's code. Only the first inclusion defines anything, and including it emits no bytes.

;; Set once the switches are defined, so a later inclusion of this file defines nothing.
.ifndef COMMODORE_SWITCHES_DEFINED
COMMODORE_SWITCHES_DEFINED = 1

.ifndef CONVERSION_VECTORS
;; 1 reserves two vectors after the `USR` jump, to the float-to-integer and integer-to-float routines.
CONVERSION_VECTORS = 0
.endif
.ifndef CURSOR_COLUMN_FROM_PLOT
;; 1 reads the cursor's column through the kernal's `KernalPlot`, keeping `TAB`'s copy in a byte of BASIC's own.
CURSOR_COLUMN_FROM_PLOT = 0
.endif
.ifndef OUTPUT_SUPPRESSION_FLAG
;; 1 reserves the Control-O output-suppression flag where the disk-status string does not replace it.
OUTPUT_SUPPRESSION_FLAG = 1
.endif
.ifndef STANDARD_KERNAL
;; 1 for the VIC-20's and the 64's kernal: its jump table, status and clock, its errors returned with carry set, and
;; BASIC's own `LOAD`, `SAVE`, `VERIFY`, `OPEN`, `CLOSE` and `SYS` over it.
STANDARD_KERNAL = 0
.endif
.ifndef BASIC_RAM_VECTORS
;; 1 defines BASIC's six RAM vectors at $0300 and sends errors, the command loop, tokenizing and statements through
;; them; a root passes the listing and operand vectors to `ListTokens` and `OperandEvaluation` itself.
BASIC_RAM_VECTORS = 0
.endif
.ifndef NUMBERED_ERRORS
;; 1 numbers the errors from 1, the kernal's first, and finds each message through a table of addresses.
NUMBERED_ERRORS = 0
.endif
.ifndef USR_JUMP_IN_PAGE_THREE
;; 1 puts the `USR` jump at $0310, after `SYS`'s registers, rather than at $00 (the 64's, whose 6510 has its port at
;; $00 and $01); page zero's workspace starts at $03 either way.
USR_JUMP_IN_PAGE_THREE = 0
.endif
.ifndef READY_THROUGH_ERROR_VECTOR
;; 1 goes to READY through `ErrorVector`, with X = $80, at start-up, at the warm start, at the end of a program and
;; after `LIST`, so that a program's handler there sees READY too, and the vector's default sends errors on and an X
;; with bit 7 set to READY (the 64's).
READY_THROUGH_ERROR_VECTOR = 0
.endif
.ifndef SPACED_ERROR_SUFFIX
;; 1 starts the " ERROR" after an error's name with a space, for the 64's 40 columns, where the VIC-20's starts it with
;; a carriage return; numbered errors only.
SPACED_ERROR_SUFFIX = 0
.endif
.ifndef SHARED_LOAD_ERROR_JUMP
;; 1 has `VERIFY`'s mismatch branch to `LOAD`'s jump to the error, where the VIC-20's has a jump of its own (the 64's).
SHARED_LOAD_ERROR_JUMP = 0
.endif
.ifndef INLINE_LOAD_RELINK
;; 1 relinks a program that `LOAD` read while a program ran in `LOAD` itself, where the VIC-20's jumps to a patch at
;; the end of BASIC (the 64's).
INLINE_LOAD_RELINK = 0
.endif
.ifndef PRINT_CHANNEL_PATCH
;; 1 selects the output channel for `PRINT#` and `CMD` through a patch that keeps A when there is no error (the 64's
;; BASIC in its kernal chips 901227-02 and -03).
PRINT_CHANNEL_PATCH = 0
.endif

.assert CONVERSION_VECTORS = 0 || CONVERSION_VECTORS = 1, "CONVERSION_VECTORS is 0 or 1."
.assert CURSOR_COLUMN_FROM_PLOT = 0 || CURSOR_COLUMN_FROM_PLOT = 1, "CURSOR_COLUMN_FROM_PLOT is 0 or 1."
.assert OUTPUT_SUPPRESSION_FLAG = 0 || OUTPUT_SUPPRESSION_FLAG = 1, "OUTPUT_SUPPRESSION_FLAG is 0 or 1."
.assert STANDARD_KERNAL = 0 || STANDARD_KERNAL = 1, "STANDARD_KERNAL is 0 or 1."
.assert BASIC_RAM_VECTORS = 0 || BASIC_RAM_VECTORS = 1, "BASIC_RAM_VECTORS is 0 or 1."
.assert NUMBERED_ERRORS = 0 || NUMBERED_ERRORS = 1, "NUMBERED_ERRORS is 0 or 1."
.assert USR_JUMP_IN_PAGE_THREE = 0 || USR_JUMP_IN_PAGE_THREE = 1, "USR_JUMP_IN_PAGE_THREE is 0 or 1."
.assert READY_THROUGH_ERROR_VECTOR = 0 || READY_THROUGH_ERROR_VECTOR = 1, "READY_THROUGH_ERROR_VECTOR is 0 or 1."
.assert SPACED_ERROR_SUFFIX = 0 || SPACED_ERROR_SUFFIX = 1, "SPACED_ERROR_SUFFIX is 0 or 1."
.assert SHARED_LOAD_ERROR_JUMP = 0 || SHARED_LOAD_ERROR_JUMP = 1, "SHARED_LOAD_ERROR_JUMP is 0 or 1."
.assert INLINE_LOAD_RELINK = 0 || INLINE_LOAD_RELINK = 1, "INLINE_LOAD_RELINK is 0 or 1."
.assert PRINT_CHANNEL_PATCH = 0 || PRINT_CHANNEL_PATCH = 1, "PRINT_CHANNEL_PATCH is 0 or 1."
.assert STANDARD_KERNAL = 0 || BASIC_RAM_VECTORS = 1, "SYS keeps the registers beside the RAM vectors."
.assert USR_JUMP_IN_PAGE_THREE = 0 || BASIC_RAM_VECTORS = 1, "The USR jump in page three follows SYS's registers."
.assert READY_THROUGH_ERROR_VECTOR = 0 || BASIC_RAM_VECTORS = 1, "READY goes through the RAM error vector."
.endif
