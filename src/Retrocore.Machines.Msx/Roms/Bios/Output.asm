; retrocore: style=strict

;; Characters on their way to the screen, the printer or a file.

;; Outputs a character: to the current file if there is one, and else to the printer or the screen, as <PrinterOutput>
;; says.
;; In: A = the character
.proc OutputCharacter
    PUSH AF
    CALL HookOutputCharacter
    CALL IsFileOutput
    JR Z,NotFile
    POP AF
    LD IX,WriteToFile
    JP CallBasic
    NotFile:
    LD A,[PrinterOutput]
    OR A
    JR Z,PrintOnStack::ToScreen
    LD A,[RawPrinter]
    AND A
    JR NZ,PrintOnStack
    POP AF
.endproc

;; Prints a character: tabs as spaces, and on a printer that isn't an MSX one, which <PlainPrinter> says, graphic
;; characters as spaces too.
;; In: A = the character
.proc PrintFormatted
    PUSH AF
    CP CHAR_TAB
    JR NZ,NotTab
    NextSpace:
    LD A,' '
    CALL PrintFormatted
    LD A,[PrinterColumn]
    AND $07
    JR NZ,NextSpace
    POP AF
    RET

    ; Count the column: a return starts it again, and the other control codes don't move it.
    NotTab:
    SUB CHAR_RETURN
    JR Z,StoreColumn
    JR C,CheckPrinter
    CP ' '-CHAR_RETURN
    JR C,CheckPrinter
    LD A,[PrinterColumn]
    INC A
    StoreColumn:
    LD [PrinterColumn],A
    CheckPrinter:
    LD A,[PlainPrinter]
    AND A
    JR Z,PrintOnStack
    POP AF
    CALL ConvertCharacter
    RET NC
    JR NZ,PrintOnStack::AsSpace
    .if MODEL < MODEL_NMS8250
    JP PrintOnStack::Print
    .elseif MODEL < MODEL_FSA1WX
    JR PrintOnStack::Print
    .else

    ; The printer has no hiragana: print the katakana for them.
    AND A
    JP P,PrintOnStack::Print
    CP $86
    JR C,PrintOnStack::AsSpace
    CheckHiragana:
    CP $A0
    JR NC,CheckMore
    ADD A,$20
    JR PrintOnStack::Print
    CheckMore:
    CP $E0
    JR C,PrintOnStack::Print
    SUB $20
    .byte $38                           ; JR C,nn takes the next byte, and never jumps, as A was $E0 or more
    .endif
.endproc

.if MODEL < MODEL_FSA1WX
;; What each key does, for <KeyPressed>: the number after a range's last key, and its routine's low byte.
KeyRoutines:
    .byte FIRST_PLAIN_KEY, <CharacterKey
    .byte $33, <PlainKey                ; SHIFT, CTRL, GRAPH
    .byte $34, <CapsLockKey
    .byte $35, <PlainKey                ; CODE
    .byte $3A, <FunctionKeyPressed
    .byte $3C, <PlainKey                ; ESC, TAB
    .byte $3D, <StopKey
    .byte $41, <PlainKey                ; BS, SELECT, RETURN, the space bar
    .byte $42, <HomeKey
    .byte $FF, <PlainKey                ; INS, DEL, the cursor keys, the keypad

.if MODEL >= MODEL_NMS8250
;; What is left of a Japanese ROM's code.
UnusedOutput:
    .byte $38
.endif
.endif

;; Prints the character on the stack, for <OutputCharacter>.
.proc PrintOnStack
    POP AF

    ;; Prints A. If CTRL+STOP ends the wait for the printer, that is an error of BASIC's.
    Print:
    CALL PrinterOut
    RET NC
    LD IX,DeviceError
    JP CallBasic
    AsSpace:
    LD A,' '
    JR Print
    ToScreen:
    POP AF
    JP CharacterOut
.endproc
