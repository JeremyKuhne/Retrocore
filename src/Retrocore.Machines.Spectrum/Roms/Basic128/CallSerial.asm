; retrocore: style=strict

;; The way from channel P to its routines.

;; Calls a routine for channel P, and goes back to the ROM that wants it, through `SerialDone`, or on the +2A and
;; +3 `BASIC_PRINTER_DONE`.
;;
;; For an INPUT from the channel, which has the other ROM's editor waiting, it reads characters into the line up to
;; ENTER.
;; In: AF' = the character for output; HL = the routine
;; Out: AF = what the routine gives
;; Errors: End of file
.proc CallSerialRoutine
    EI
    EX AF,AF'
    .if MODEL = MODEL_PLUS3
    LD DE,BASIC_PRINTER_DONE
    .else
    LD DE,SerialDone
    .endif
    PUSH DE
    RES MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]
    PUSH HL
    LD HL,[ErrorStack]
    LD E,[HL]
    INC HL
    LD D,[HL]
    AND A
    LD HL,BASIC_EDITOR_ERROR
    SBC HL,DE
    JR NZ,OneCharacter                  ; it isn't from INPUT

    ; The rest of the other ROM's editor is taken off the stack.
    POP HL
    LD SP,[ErrorStack]
    POP DE                              ; <BASIC_EDITOR_ERROR>, and then the <ErrorStack> before
    POP DE
    LD [ErrorStack],DE
    NextCharacter:
    PUSH HL
    LD DE,Received
    PUSH DE
    JP [HL]                             ; with a return to <Received>
    Received:
    JR C,HaveCharacter                  ; there is a character
    JR Z,Wait                           ; not yet
    EndOfFile:
    CALL RaiseError
    .byte ErrorCode::END_OF_FILE
    Wait:
    POP HL
    JR NextCharacter
    HaveCharacter:
    CP Control::ENTER
    JR Z,LineDone
    LD HL,[ReturnAddress]
    PUSH HL
    CallBasic Basic48::InsertCharacterWithMode ; puts it in the line
    POP HL
    LD [ReturnAddress],HL
    POP HL
    JR NextCharacter
    LineDone:
    POP HL

    ; INPUT is in the other ROM. That is right for the 128 and +2 only: on the +2A and +3 the value goes to the port of
    ; `PlusSwitch`, where this bit is the printer's strobe, and ROM 1 stays.
    LD A,[BankSwitch]
    OR ROM_LOW
    PUSH AF
    .if MODEL = MODEL_PLUS3
    JP BASIC_PRINTER_DONE
    .else
    JP SerialDone
    .endif
    OneCharacter:
    POP HL
    LD DE,OneDone
    PUSH DE
    JP [HL]                             ; with a return to <OneDone>
    OneDone:
    RET C
    RET Z
    JR EndOfFile
.endproc
