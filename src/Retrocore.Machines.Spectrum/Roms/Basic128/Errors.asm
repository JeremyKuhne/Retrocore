; retrocore: style=strict

;; Errors and BREAK.

;; Makes an error, whose code follows the call. It doesn't come back there, but goes to the address at <ErrorStack>.
;; Errors: the <ErrorCode> or <EditorError>
.proc RaiseError
    POP HL
    .if MODEL != MODEL_PLUS3
    LD BC,BankPort
    XOR A                               ; page 0, and this ROM
    DI
    LD [BankSwitch],A
    OUT [C],A
    EI
    .endif
    LD SP,[ErrorStack]
    LD A,[HL]
    LD [PassedError],A
    INC A
    CP EditorError::MERGE+2
    JR NC,OnlyHere                      ; the other ROM doesn't have it
    CallBasic Basic48::ErrorRestart     ; doesn't come back
    OnlyHere:
    DEC A
    LD [IY],A
    LD HL,[TextPointer]
    LD [ErrorPosition],HL
    CallBasic Basic48::ClearCalculator  ; it clears the calculator's stack
    RET                                 ; to the address at <ErrorStack>
.endproc

;; Tests for BREAK: SPACE with CAPS SHIFT.
;; Out: carry = set
;; Errors: BREAK into program
.proc TestBreak
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET C
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    RRA
    RET C
    CALL RaiseError
    .byte ErrorCode::BREAK_INTO_PROGRAM
.endproc
