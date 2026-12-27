; retrocore: style=strict

;; GET, PUT and LOCATE, the statements for events' traps, and KEY.

;; The PUT statement: writes a record to a file, or with SPRITE, shows a sprite.
;; In: HL = the text after PUT, A = its character
.proc PutStatement
    LD B,$80
    .byte $11                           ; LD DE,nn: skips the next two bytes
.endproc

;; The GET statement: reads a record from a file.
;; In: HL = the text after GET, A = its character
.proc GetStatement
    LD B,0
    CP TOKEN_SPRITE
    .if MODEL < MODEL_NMS8250
    JP Z,PutSpriteStatement
    LD A,B
    .else
    JP GetOrPut
    Record:
    LD A,B
    .endif
    JP GetOrPutRecord
.endproc

;; The LOCATE statement: moves the cursor, and shows or hides it.
;;
;; In: HL = the text after LOCATE, A = its character
;; Errors: Syntax error, Illegal function call
.proc LocateStatement
    LD DE,[CursorRow]                   ; D = the column, E = the row
    PUSH DE
    CP ','
    JR Z,ReadRow
    CALL EvaluateByte
    INC A
    POP DE
    LD D,A
    PUSH DE
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,Move
    ReadRow:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','
    JR Z,ReadSwitch
    CALL EvaluateByte
    INC A
    POP DE
    LD E,A
    PUSH DE
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,Move
    ReadSwitch:
    RST $08                             ; CheckNextCharacter
    .byte ','

    ; ESC `y` `5` shows the cursor, and ESC `x` `5` hides it.
    CALL EvaluateByte
    AND A
    LD A,'y'
    JR NZ,SendSequence
    DEC A
    SendSequence:
    PUSH AF
    LD A,CHAR_ESCAPE
    RST $18                             ; PrintCharacter
    POP AF
    RST $18                             ; PrintCharacter
    LD A,'5'
    RST $18                             ; PrintCharacter
    Move:
    EX [SP],HL
    CALL Bios::MoveCursor
    POP HL
    RET
.endproc

;; STOP ON, STOP OFF and STOP STOP.
;; In: HL = the text, A = the token of ON, OFF or STOP
.proc StopTrapStatement
    PUSH HL
    LD HL,StopTrap
    JR TriggerStatement::SetAndGoOn
.endproc

;; SPRITE ON, SPRITE OFF and SPRITE STOP.
;; In: HL = the text, A = the token of ON, OFF or STOP
.proc SpriteTrapStatement
    PUSH HL
    LD HL,SpriteTrap
    JR TriggerStatement::SetAndGoOn
.endproc

;; INTERVAL ON, INTERVAL OFF and INTERVAL STOP, after the token of INT.
;; In: HL = the text
.proc IntervalStatement
    RST $08                             ; CheckNextCharacter
    .byte 'E'
    RST $08                             ; CheckNextCharacter
    .byte 'R'
    RST $08                             ; CheckNextCharacter
    .byte $FF                           ; VAL's token, two bytes
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_NEW                     ; which is this one
    PUSH HL
    LD HL,IntervalTrap
    JR TriggerStatement::SetAndGoOn
.endproc

;; STRIG(n) ON, STRIG(n) OFF and STRIG(n) STOP, after the token of STRIG.
;;
;; In: HL = the text
;; Entry: SetAndGoOn = for the other traps, with the trap in HL, the token of ON, OFF or STOP in A and the text on the
;;   stack
;; Errors: Illegal function call for a trigger over 4
.proc TriggerStatement
    LD A,4
    CALL ReadNumberInParentheses        ; E = the trigger
    DEC HL
    RST $10                             ; GetNextCharacter
    PUSH HL
    LD D,0
    LD HL,TriggerTraps
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE
    SetAndGoOn:
    CALL SetTrap
    JR KeyTrapStatement::GoOn           ; go on, past the trap checks
.endproc

;; KEY(n) ON, KEY(n) OFF and KEY(n) STOP.
;;
;; In: HL = the text, at the "("
;; Entry: GoOn = goes on with the next statement, for all of the traps, with the text on the stack
;; Errors: Illegal function call for a key other than 1 to 10
.proc KeyTrapStatement
    CALL EvaluateByte                   ; (n), with HL left at the token
    DEC A
    CP 10
    JP NC,IllegalFunctionCall
    LD A,[HL]                           ; the token of ON, OFF or STOP
    PUSH HL
    CALL SetKeyTrap                     ; key E's trap

    ; The token stays for the end, and an event doesn't come between: drop the return address.
    GoOn:
    POP HL
    POP AF
    RST $10                             ; GetNextCharacter
    JP NextStatement::AfterEvents
.endproc

;; Turns a function key's trap on or off or stops it, and sets the key's flag in <FunctionKeyTraps>.
;;
;; In: E = the key, 1 to 10, A = the token of ON, OFF or STOP
;; Errors: Syntax error
.proc SetKeyTrap
    LD D,0
    LD HL,FunctionKeyTraps-1
    ADD HL,DE
    PUSH HL
    LD HL,KeyTraps-3
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE
    CALL SetTrap                        ; on, off or stopped
    LD A,[HL]
    AND $01                             ; bit 0: on
    POP HL
    LD [HL],A                           ; the key's ON flag
    RET
.endproc

;; Turns a trap on or off or stops it.
;;
;; In: HL = the trap, A = the token of ON, OFF or STOP
;; Errors: Syntax error
.proc SetTrap
    CP TOKEN_ON
    JP Z,TrapOn
    CP TOKEN_OFF
    JP Z,TrapOff
    CP TOKEN_STOP
    JP Z,TrapStop
    JP SyntaxError
.endproc

;; Reads the name of an event after ON, for <OnStatement>.
;;
;; In: HL = the text, A = its character
;; Out: carry = set if it isn't an event's, HL = the text of its last token, B = the event's first trap, C = how many it
;;   has
;; Errors: Syntax error, Illegal function call for an interval of 0
.proc ReadEventName
    CALL HookOnEvent
    LD BC,10                            ; the first ten traps are the function keys'
    CP TOKEN_KEY
    RET Z
    LD BC,TRAP_STOP << 8 | 1
    CP TOKEN_STOP
    RET Z
    INC B
    CP TOKEN_SPRITE
    RET Z
    CP $FF
    RET C
    PUSH HL
    RST $10                             ; GetNextCharacter
    CP FUNCTION_STRIG
    JR Z,Trigger
    CP FUNCTION_INT
    JR Z,Interval
    NotEvent:
    POP HL
    SCF
    RET
    Trigger:
    POP BC
    LD BC,TRAP_TRIGGER << 8 | 5
    RET
    Interval:
    RST $10                             ; GetNextCharacter
    CP 'E'
    JR NZ,NotEvent
    POP BC
    RST $10                             ; GetNextCharacter
    RST $08                             ; CheckNextCharacter
    .byte 'R'
    RST $08                             ; CheckNextCharacter
    .byte $FF                           ; VAL's token, two bytes
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_NEW                     ; which is this one
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    CALL EvaluateAddress
    LD A,D
    OR E
    JP Z,IllegalFunctionCall
    EX DE,HL
    LD [IntervalLength],HL
    LD [IntervalCount],HL
    EX DE,HL
    LD BC,TRAP_INTERVAL << 8 | 1
    DEC HL
    RET
.endproc

;; Sets the line that a trap runs.
;;
;; In: A = the trap, DE = the line's address, or 0
;; Keeps: DE, HL
.proc SetTrapLine
    PUSH HL
    LD B,A
    ADD A,A                             ; A times 3
    ADD A,B
    LD L,A
    LD H,0
    LD BC,KeyTraps+1                    ; past the state
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    RET
.endproc

;; The KEY statement: sets what a function key types, lists or shows the keys, or sets a key's trap.
;;
;; In: HL = the text after KEY, A = its character
;; Errors: Syntax error, Type mismatch, Illegal function call
.proc KeyStatement
    CP TOKEN_LIST
    JR NZ,NotList
    RST $10                             ; GetNextCharacter
    PUSH HL
    LD HL,FunctionKeys
    LD C,10
    NextKey:
    LD B,16
    NextCharacter:
    LD A,[HL]
    INC HL
    CALL Bios::ConvertCharacter
    JR C,Convert
    DEC B
    JR Z,EndKey
    LD A,[HL]
    INC HL
    LD E,A
    CALL Bios::ConvertCharacter
    JR Z,Convert
    LD A,CHAR_GRAPHIC_HEADER
    RST $18                             ; PrintCharacter
    LD A,E
    JR ShowCharacter
    Convert:
    CP $7F
    JR Z,ShowSpace
    CP ' '
    JR NC,ShowCharacter
    ShowSpace:
    LD A,' '
    ShowCharacter:
    RST $18                             ; PrintCharacter
    DJNZ NextCharacter
    EndKey:
    CALL PrintNewLine
    DEC C
    JR NZ,NextKey
    POP HL
    RET
    ShowKeys:
    RST $10                             ; GetNextCharacter
    JP Bios::ShowFunctionKeys
    HideKeys:
    RST $10                             ; GetNextCharacter
    JP Bios::HideFunctionKeys
    NotList:
    CP '('
    JP Z,KeyTrapStatement
    CP TOKEN_ON
    JR Z,ShowKeys
    CP TOKEN_OFF
    JR Z,HideKeys
    CALL EvaluateByte
    DEC A
    CP 10
    JP NC,IllegalFunctionCall
    EX DE,HL
    LD L,A
    LD H,0
    ADD HL,HL                           ; times 16
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD BC,FunctionKeys
    ADD HL,BC
    PUSH HL
    EX DE,HL
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateExpression             ; the text
    PUSH HL
    CALL FreeStringOperand
    LD B,[HL]                           ; B = its length
    INC HL
    LD E,[HL]                           ; DE = its characters
    INC HL
    LD D,[HL]
    POP HL
    EX [SP],HL
    LD C,15                             ; at most 15
    LD A,B
    AND A
    JR Z,PadText
    CopyCharacter:
    LD A,[DE]
    AND A
    JP Z,IllegalFunctionCall            ; a zero can't be in it
    LD [HL],A
    INC DE
    INC HL
    DEC C
    JR Z,Finish
    DJNZ CopyCharacter
    PadText:
    LD [HL],B                           ; pad with zeros
    INC HL
    DEC C
    JR NZ,PadText
    Finish:
    LD [HL],C                           ; the zero after it
    CALL Bios::RefreshFunctionKeys      ; show the keys' line
    POP HL
    RET
.endproc
