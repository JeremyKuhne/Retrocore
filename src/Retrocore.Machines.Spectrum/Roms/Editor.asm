; retrocore: style=strict

;; The editor: a line in the lower part of the screen, for BASIC and for `INPUT`, and the keyboard's channel.

;; Lets a line be typed or changed, until ENTER.
;;
;; For BASIC the line is at <EditLine>; for `INPUT`, with <INPUT_MODE> set, it is in the workspace. Each key's routine
;; returns to the loop here.
;;
;; It returns with <ErrorNumber> at $FF, and otherwise goes on to report the error.
;; Also: EDITOR (SPECROM)
.proc EditText
    LD HL,[ErrorStack]
    PUSH HL
    ;; Also: ED_AGAIN (SPECROM)
    StartAgain:
    LD HL,HandleEditError
    PUSH HL
    LD [ErrorStack],SP
    ;; Also: ED_LOOP (SPECROM)
    NextKey:
    CALL WaitForKey
    PUSH AF
    LD D,0
    LD E,[IY+KeyClickLength-ErrorNumber]
    LD HL,200                           ; high, and as long as KeyClickLength says
    CALL Beep
    POP AF
    LD HL,NextKey
    PUSH HL
    CP Control::TAB+1
    JR NC,InsertCharacter
    CP Key::EDIT
    JR C,InsertCharacter
    CP Control::INK
    JR C,HandleEditKey

    ; A color code, with its operand: two bytes. AT and TAB have three, and only INPUT LINE takes them.
    LD BC,2
    LD D,A                              ; D = the code
    CP Control::AT
    JR C,InsertCode
    INC BC
    BIT INPUT_LINE,[IY+AssignmentFlags-ErrorNumber]
    JP Z,DropTwo
    CALL WaitForKey
    LD E,A                              ; E = the first operand
    ;; Also: ED_CONTR (SPECROM)
    InsertCode:
    CALL WaitForKey                     ; the last operand
    PUSH DE
    LD HL,[Cursor]
    RES EXTENDED_MODE,[IY+KeyboardMode-ErrorNumber]
    CALL MakeRoom
    POP BC                              ; B = the code, C = the operand between
    INC HL
    LD [HL],B
    INC HL
    LD [HL],C
    JR InsertCharacter::Store
.endproc

;; Puts a character in the line at the cursor. It is also the output routine of the channel `R`, which writes in the
;; workspace.
;; In: A = the character
;; Also: ADD_CHAR (SPECROM)
.proc InsertCharacter
    RES EXTENDED_MODE,[IY+KeyboardMode-ErrorNumber]
    ;; 128 BASIC, in the other ROM, starts here.
    WithMode:
    LD HL,[Cursor]
    CALL MakeOneSpace
    ;; Also: ADD_CH_1 (SPECROM)
    Store:
    LD [DE],A
    INC DE
    LD [Cursor],DE
    RET
.endproc

;; Goes to the routine of an editing key.
;; In: A = the key, from <Key::EDIT> to <Key::GRAPHICS>
;; Also: ED_KEYS (SPECROM)
.proc HandleEditKey
    LD E,A
    LD D,0
    LD HL,EditKeyOffsets-Key::EDIT
    ADD HL,DE
    LD E,[HL]
    ADD HL,DE
    PUSH HL
    LD HL,[Cursor]                      ; the cursor, for the routine
    RET                                 ; goes to it
.endproc

;; The editing keys' routines, each as the distance to it from here.
EditKeyOffsets:
    .byte EditCurrentLine - *           ; Key::EDIT
    .byte CursorLeft - *                ; Key::LEFT
    .byte CursorRight - *               ; Key::RIGHT
    .byte LineDown - *                  ; Key::DOWN
    .byte LineUp - *                    ; Key::UP
    .byte DeleteBeforeCursor - *        ; Key::DELETE
    .byte EndEditing - *                ; Key::ENTER
    .byte ModeKey - *                   ; Key::EXTENDED
    .byte GraphicsKey - *               ; Key::GRAPHICS

;; The EDIT key: brings the program's current line down to be changed. In `INPUT` it clears the line.
;; Also: ED_EDIT (SPECROM)
.proc EditCurrentLine
    LD HL,[EditedLine]
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JP NZ,ClearInput
    CALL FindLine
    CALL GetLineNumber
    LD A,D
    OR E
    JP Z,ClearInput                     ; there is no program
    PUSH HL
    INC HL
    LD C,[HL]                           ; the line's length
    INC HL
    LD B,[HL]
    LD HL,10                            ; for its number, and some more
    ADD HL,BC
    LD B,H
    LD C,L
    CALL TestRoom
    CALL ClearInput
    LD HL,[CurrentChannel]
    EX [SP],HL
    PUSH HL
    LD A,WORKSPACE_STREAM
    CALL OpenChannel
    POP HL
    DEC HL
    DEC [IY+EditedLine-ErrorNumber]     ; so that no > is shown in it
    CALL ListLine                       ; lists the line into the edit area
    INC [IY+EditedLine-ErrorNumber]
    LD HL,[EditLine]                    ; the cursor goes after the number, which has four places
    INC HL
    INC HL
    INC HL
    INC HL
    LD [Cursor],HL
    POP HL
    CALL OpenChannel::SetChannel
    RET
.endproc

;; The down key: goes to the program's next line. In `INPUT` it stops the program.
;; Also: ED_DOWN (SPECROM)
.proc LineDown
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,StopInput
    LD HL,EditedLine
    CALL GetNextLineNumber
    JR LineUp::List
    ;; Also: ED_STOP (SPECROM)
    StopInput:
    LD [IY],ErrorCode::STOP_IN_INPUT
    JR EndEditing
.endproc

;; The left key.
;; In: HL = the cursor
;; Also: ED_LEFT (SPECROM)
.proc CursorLeft
    CALL FindCharacterBefore
    JR CursorRight::Store
.endproc

;; The right key.
;; In: HL = the cursor
;; Also: ED_RIGHT (SPECROM)
.proc CursorRight
    LD A,[HL]
    CP Control::ENTER
    RET Z                               ; it is at the end
    INC HL
    ;; Also: ED_CUR (SPECROM)
    Store:
    LD [Cursor],HL
    RET
.endproc

;; The DELETE key: takes out the character before the cursor.
;; In: HL = the cursor
;; Also: ED_DELETE (SPECROM)
.proc DeleteBeforeCursor
    CALL FindCharacterBefore
    One:
    LD BC,1
    JP Reclaim
.endproc

;; Takes two characters, the operands of a code that isn't wanted, and ends the editing.
;; Also: ED_IGNORE (SPECROM)
.proc DropTwo
    CALL WaitForKey
    CALL WaitForKey
.endproc

;; The ENTER key: ends the editing.
;; Also: ED_ENTER (SPECROM)
.proc EndEditing
    POP HL                              ; the return to the loop
    POP HL                              ; the errors' routine
    ;; Also: ED_END (SPECROM)
    End:
    POP HL
    LD [ErrorStack],HL
    BIT NO_ERROR,[IY]
    RET NZ                              ; no error: back to what called the editor
    LD SP,HL                            ; an error goes on to its report
    RET
.endproc

;; Finds the character before the cursor, or a color code with its operands.
;;
;; At the line's start it returns to the editor's loop.
;; In: HL = the cursor
;; Out: HL = the character
;; Also: ED_EDGE (SPECROM)
.proc FindCharacterBefore
    SCF
    CALL GetInputStart
    SBC HL,DE                           ; the carry makes it one less
    ADD HL,DE
    INC HL
    POP BC
    RET C                               ; the cursor is at the start
    PUSH BC
    LD B,H
    LD C,L

    ; Steps from the start of the line, as an operand can't be told from a character going backwards.
    ;; Also: ED_EDGE_1 (SPECROM)
    NextCharacter:
    LD H,D
    LD L,E
    INC HL
    LD A,[DE]
    AND $F0
    CP Control::INK
    JR NZ,Compare
    INC HL
    LD A,[DE]
    SUB Control::TAB
    ADC A,0                             ; 0 for AT and TAB, which have two operands
    JR NZ,Compare
    INC HL
    ;; Also: ED_EDGE_2 (SPECROM)
    Compare:
    AND A
    SBC HL,BC
    ADD HL,BC
    EX DE,HL                            ; HL = this character, DE = the next
    JR C,NextCharacter
    RET
.endproc

;; The up key: goes to the program's line before.
;; Also: ED_UP (SPECROM)
.proc LineUp
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    RET NZ
    LD HL,[EditedLine]
    CALL FindLine
    EX DE,HL
    CALL GetLineNumber
    LD HL,EditedLine+1
    CALL GetNextLineNumber::Store
    ;; Also: ED_LIST (SPECROM)
    List:
    CALL ListForEditor
    LD A,KEYBOARD_STREAM
    JP OpenChannel
.endproc

;; The code of the extended mode's key, which the keyboard's channel doesn't give: it ends the editing but in
;; `INPUT LINE`, where it goes in the line.
;; Also: ED_SYMBOL (SPECROM)
.proc ModeKey
    BIT INPUT_LINE,[IY+AssignmentFlags-ErrorNumber]
    JR Z,EndEditing
.endproc

;; The code of the GRAPHICS key, which the keyboard's channel doesn't give either: it goes in the line.
;; Also: ED_GRAPH (SPECROM)
.proc GraphicsKey
    JP InsertCharacter
.endproc

;; Where an error while a line is edited comes: from the keyboard's channel a sound, and the editing goes on.
;; Also: ED_ERROR (SPECROM)
.proc HandleEditError
    BIT USING_K_CHANNEL,[IY+MoreFlags-ErrorNumber]
    JR Z,EndEditing::End
    LD [IY],ErrorCode::OK
    LD D,0
    LD E,[IY+RaspLength-ErrorNumber]
    LD HL,RASP_PITCH
    CALL Beep
    JP EditText::StartAgain
.endproc

;; Clears the line that is being edited, or the input's.
;; Keeps: HL
;; Also: CLEAR_SP (SPECROM)
.proc ClearInput
    PUSH HL
    CALL GetInputEnd
    DEC HL
    CALL ReclaimUpTo
    LD [Cursor],HL
    LD [IY+KeyboardMode-ErrorNumber],0
    POP HL
    RET
.endproc

;; The input routine of the keyboard's channel: gives a new key, if there is one.
;;
;; It shows the line and the cursor again first, if the mode has changed. It keeps the keys that change the mode or the
;; case to itself, and makes a color's key into two characters.
;; Out: carry = set if A is a key; zero = set with carry clear if there is nothing
;; Also: KEY_INPUT (SPECROM)
.proc ReadKey
    BIT MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]
    CALL NZ,ShowInput
    AND A
    BIT NEW_KEY,[IY+Flags-ErrorNumber]
    RET Z
    LD A,[LastKey]
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    PUSH AF
    BIT CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    CALL NZ,ClearLowerScreen
    POP AF
    CP ' '
    JR NC,Done
    CP $10
    JR NC,Color
    CP Key::CAPS_LOCK
    JR NC,CapsLockOrMode

    ; From 0 to 5, FLASH, BRIGHT and INVERSE, off and on.
    LD B,A
    AND 1
    LD C,A
    LD A,B
    RRA
    ADD A,Control::FLASH
    JR GiveOperandNext
    ;; Also: KEY_M_CL (SPECROM)
    CapsLockOrMode:
    JR NZ,Mode
    LD HL,MoreFlags
    LD A,1<<CAPS_LOCK
    XOR [HL]
    LD [HL],A
    JR Changed
    ;; Also: KEY_MODE (SPECROM)
    Mode:
    CP Key::EXTENDED
    RET C                               ; an editing key
    SUB Key::EXTENDED-1                 ; 1 is the extended mode, 2 graphics
    LD HL,KeyboardMode
    CP [HL]
    LD [HL],A
    JR NZ,Changed                       ; the same key again ends the mode
    LD [HL],0
    ;; Also: KEY_FLAG (SPECROM)
    Changed:
    SET MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]
    CP A                                ; carry = clear, zero = set: no key
    RET

    ; $10 to $17 is a paper's key, $18 to $1F an ink's.
    ;; Also: KEY_CONTR (SPECROM)
    Color:
    LD B,A
    AND 7
    LD C,A
    LD A,Control::INK
    BIT 3,B
    JR NZ,GiveOperandNext
    INC A
    ;; Also: KEY_DATA (SPECROM)
    GiveOperandNext:
    LD [IY+ColorItem-ErrorNumber],C
    LD DE,GiveOperand
    JR SetRoutine
    ;; Gives the operand of the code before: the input routine for one key.
    ;; Also: KEY_NEXT (SPECROM)
    GiveOperand:
    LD A,[ColorItem]
    LD DE,ReadKey
    ;; Also: KEY_CHAN (SPECROM)
    SetRoutine:
    LD HL,[ChannelsStart]
    INC HL
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    Done:
    SCF
    RET
.endproc

;; Shows the line that is edited or `INPUT`'s, with the cursor, in the lower part of the screen.
;;
;; What was there after its end is cleared with spaces. If it doesn't fit, there is a sound.
;; Also: ED_COPY (SPECROM)
.proc ShowInput
    CALL SetTemporaryColors
    RES MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]
    RES CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    LD HL,[LowerPrintColumn]
    PUSH HL
    LD HL,[ErrorStack]
    PUSH HL
    LD HL,Full
    PUSH HL
    LD [ErrorStack],SP
    LD HL,[EditColumn]                  ; where the line ended before
    PUSH HL
    SCF
    CALL GetInputStart
    EX DE,HL
    CALL ListLine::Text                 ; the line and the cursor
    EX DE,HL
    CALL PrintCursor                    ; the cursor, at the end
    LD HL,[LowerPrintColumn]
    EX [SP],HL                          ; D, E = the place where it was at an end before
    EX DE,HL
    CALL SetTemporaryColors
    ;; Also: ED_BLANK (SPECROM)
    ClearRest:
    LD A,[LowerPrintColumn+1]
    SUB D
    JR C,Done
    JR NZ,PrintSpace
    LD A,E
    SUB [IY+LowerPrintColumn-ErrorNumber]
    JR NC,Done
    ;; Also: ED_SPACES (SPECROM)
    PrintSpace:
    LD A,' '
    PUSH DE
    CALL PrintCharacter
    POP DE
    JR ClearRest
    ;; Also: ED_FULL (SPECROM)
    Full:
    LD D,0
    LD E,[IY+RaspLength-ErrorNumber]
    LD HL,RASP_PITCH
    CALL Beep
    LD [IY],ErrorCode::OK
    LD DE,[LowerPrintColumn]
    JR Restore
    ;; Also: ED_C_DONE (SPECROM)
    Done:
    POP DE
    POP HL
    ;; Also: ED_C_END (SPECROM)
    Restore:
    POP HL
    LD [ErrorStack],HL
    POP BC                              ; the line's start
    PUSH DE
    CALL SetPlace
    POP HL
    LD [EditColumn],HL                  ; where this copy ended
    LD [IY+ErrorPosition+1-ErrorNumber],0 ; no ? is shown any more
    RET
.endproc

;; Gets the limits of the line that is edited, or of `INPUT`'s.
;; Out: DE = its start; HL = its end
;; Also: SET_HL (SPECROM)
.proc GetInputEnd
    LD HL,[WorkspaceStart]
    DEC HL
    AND A
.endproc

;; Gets the start of the line that is edited, or of `INPUT`'s.
;; In: carry = clear to get the end too
;; Out: DE = its start; HL = the end of `INPUT`'s, if carry was clear
;; Keeps: BC
;; Also: SET_DE (SPECROM)
.proc GetInputStart
    LD DE,[EditLine]
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    RET Z
    LD DE,[WorkspaceStart]
    RET C
    LD HL,[CalculatorStack]
    RET
.endproc

;; Takes the numbers' hidden forms out of a line: six bytes from <Control::NUMBER> on.
;; In: HL = the line
;; Also: REMOVE_FP (SPECROM)
.proc RemoveNumbers
    LD A,[HL]
    CP Control::NUMBER
    LD BC,NUMBER_SIZE+1
    CALL Z,Reclaim
    LD A,[HL]
    INC HL
    CP Control::ENTER
    JR NZ,RemoveNumbers
    RET
.endproc
