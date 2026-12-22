; retrocore: style=strict
;; Macros for SOS calls, and for the dispatch tables, so each entry says what it is and is checked to be in its place.

;; Calls SOS, which takes a BRK followed by the call's number and the address of its parameter list. SOS leaves the
;; error in A, 0 for none, with the zero flag to match, and keeps X and Y.
;; Parameters:
;;   number = the call, from <SOS_REQUEST_SEGMENT> or the constants beside it
;;   parameters = the parameter list, which starts with the number of parameters
.macro SosCall number, parameters
    brk
    .byte number
    .word parameters
.endmacro

;; Records a floating point exception in <SyscomRecord::REAL_EXCEPTIONS>, and finds whether it is trapped: the zero flag
;; is clear when it is an execution error too. It uses A and Y.
;; Parameters:
;;   exception = the exception's bit, <EXCEPTION_INVALID> or another
.macro RaiseException exception
    ldy #SyscomRecord::REAL_EXCEPTIONS
    lda (SyscomPointer),y
    ora #exception
    sta (SyscomPointer),y
    ldy #SyscomRecord::REAL_TRAPS
    lda (SyscomPointer),y
    and #exception
.endmacro

;; One entry of <OpcodeTable>: the routine that runs an opcode.
;; Parameters:
;;   number = the opcode, from <FIRST_TABLE_OPCODE> up; the entries go in opcode order
;;   routine = the routine that runs it
.macro Opcode number, routine
    .assert * = OpcodeTable + 2 * (number - FIRST_TABLE_OPCODE), "OpcodeTable's entries are in opcode order."
    .word routine
.endmacro

;; Entries of <OpcodeTable> for a run of opcodes that one routine runs.
;; Parameters:
;;   first = the run's first opcode
;;   last = its last opcode
;;   routine = the routine that runs them all
.macro Opcodes first, last, routine
    .assert * = OpcodeTable + 2 * (first - FIRST_TABLE_OPCODE), "OpcodeTable's entries are in opcode order."
    .repeat last - first + 1
        .word routine
    .endrepeat
.endmacro

;; One entry of <CspTable>: the routine that runs a standard procedure, which <CSP at Pcodes::CallStandardProcedure>
;; calls by number.
;; Parameters:
;;   number = the standard procedure's number, as Pcode.asm's `CSP` scope names it; the entries go in order
;;   routine = the routine that runs it
.macro StandardProcedure number, routine
    .assert * = CspTable + 2 * number, "CspTable's entries are in standard procedure order."
    .word routine
.endmacro

;; Entries of <CspTable> for standard procedure numbers that the interpreter has no routine for: each is 0.
;; Parameters:
;;   first = the first number with no routine
;;   last = the last
.macro NoStandardProcedures first, last
    .assert * = CspTable + 2 * first, "CspTable's entries are in standard procedure order."
    .repeat last - first + 1
        .word 0
    .endrepeat
.endmacro
