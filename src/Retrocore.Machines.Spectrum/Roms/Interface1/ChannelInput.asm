; retrocore: style=strict

;; Input from a channel of this ROM's.

;; Gets a character for INKEY$, or a line for INPUT.
;;
;; INPUT calls the Spectrum's ROM's editor, which has <MainRom::HandleEditError> where <ErrorStack> points to. This puts
;; the channel's characters in the editor's line up to an ENTER, and then ends the editor.
;; In: HL = the routine that gets a character: carry = set if there is one, zero = set if there is none yet, and both
;; clear at the end of the file
;; Out: A = the character; carry = set if there is one
;; Errors: End of file
.proc ReadFromChannel
    RES MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]
    PUSH HL
    LD HL,[ErrorStack]
    LD E,[HL]
    INC HL
    LD D,[HL]
    AND A
    LD HL,MainRom::HandleEditError
    SBC HL,DE
    JR NZ,NotEditor

    ; It is INPUT. The editor's error address goes from the stack, and the old <ErrorStack> below it is put back.
    POP HL
    LD SP,[ErrorStack]
    POP DE
    POP DE
    LD [ErrorStack],DE
    NextCharacter:
    PUSH HL
    LD DE,GotCharacter
    PUSH DE
    JP [HL]                             ; its return is the next instruction
    GotCharacter:
    JR C,IsCharacter
    JR Z,Nothing
    EndOfFile:
    LD [IY],ErrorCode::END_OF_FILE
    RST $28
    Nothing:
    POP HL
    JR NextCharacter
    IsCharacter:
    CP Control::ENTER
    JR Z,EndOfLine
    CallMain MainRom::InsertCharacterWithMode
    POP HL
    JR NextCharacter
    EndOfLine:
    POP HL
    JP LeaveRom
    NotEditor:
    POP HL
    LD DE,GotForProgram
    PUSH DE
    JP [HL]
    GotForProgram:
    RET C
    RET Z
    BIT LOADING,[IY+InterfaceFlags-ErrorNumber]
    JR Z,EndOfFile                      ; the end of a file is an error for INKEY$
    OR 1                                ; MOVE and LOAD get both flags clear
    RET
.endproc
