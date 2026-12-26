; retrocore: style=strict

;; The rows and the cursor on the screen, in the part that <EditorWindow> has. IX points to that while the editor works.

;; The <EditWindow> of the upper screen, after its count.
UpperWindow:
    .byte .sizeof(EditWindow)
    .byte 0, 0, 20                      ; the first and last lines
    .byte 0, 0, 0
    .byte CURSOR_COLORS, 0

;; The same for the lower screen.
LowerWindow:
    .byte .sizeof(EditWindow)
    .byte 0, 22, 1
    .byte 0, 0, 0
    .byte CURSOR_COLORS, 0

;; Sets <EditorWindow> for the upper screen, and IX to it.
.proc SetUpperWindow
    LD IX,EditorWindow
    LD HL,UpperWindow
    JR SetLowerWindow::Set
.endproc

;; Sets <EditorWindow> for the lower screen.
.proc SetLowerWindow
    LD HL,LowerWindow
    Set:
    LD DE,EditorWindow
    JP CopyCounted
.endproc

;; Prints two characters. It isn't used.
;; In: A = the first one; D = the second
;; Out: carry = set
.proc PrintTwo
    RST $10
    LD A,D
    RST $10
    SCF
    RET
.endproc

;; Sets the cursor's colors.
;; In: A = the ink and the paper
;; Out: carry = set
.proc SetCursorColors
    AND INK_BITS|PAPER_BITS
    LD [IX+EditWindow::CURSOR_COLORS],A
    SCF
    RET
.endproc

;; Shows the cursor: gives a character its colors, and turns its BRIGHT and FLASH around.
;; In: B = the row; C = the column
;; Out: carry = set
.proc DrawCursor
    LD A,[IX+EditWindow::TOP]
    ADD A,B
    LD B,A
    CALL GetColorsAt
    LD A,[HL]
    LD [IX+EditWindow::COLORS_UNDER],A
    CPL
    AND BRIGHT_BIT|FLASH_BIT
    OR [IX+EditWindow::CURSOR_COLORS]
    LD [HL],A
    SCF
    RET
.endproc

;; Gives a character its own colors again.
;; In: B = the row; C = the column
.proc EraseCursor
    LD A,[IX+EditWindow::TOP]
    ADD A,B
    LD B,A
    CALL GetColorsAt
    LD A,[IX+EditWindow::COLORS_UNDER]
    LD [HL],A
    RET
.endproc

;; Scrolls rows up by one, and prints another at the bottom.
;; In: B = the first one; E = the last one; HL = the other row
.proc ScrollRowsUp
    PUSH HL
    LD H,0
    LD A,E
    SUB B
    JR ScrollRowsDown::Scroll
.endproc

;; Scrolls rows down by one, and prints another at the top.
;; In: B = the first one; E = the last one; HL = the other row
.proc ScrollRowsDown
    PUSH HL
    LD A,E
    LD E,B
    LD B,A
    SUB E
    LD H,$FF
    Scroll:
    LD C,A
    LD A,B                              ; B = the row that gets the other; E = the one at the far end
    CP E
    JR Z,PrintOther
    PUSH DE
    CALL GetScreenPlace::LineOnly
    NextRow:
    PUSH BC
    LD C,H
    CallBasic Basic48::GetLineAddress
    EX DE,HL
    XOR A
    OR C
    JR Z,RowAbove
    INC B
    JR HaveOther
    RowAbove:
    DEC B
    HaveOther:
    PUSH DE
    CallBasic Basic48::GetLineAddress
    POP DE
    LD A,C
    LD C,COLUMNS
    LD B,8
    NextDots:
    PUSH BC
    PUSH HL
    PUSH DE
    LD B,0
    LDIR
    POP DE
    POP HL
    POP BC
    INC H
    INC D
    DJNZ NextDots
    PUSH AF
    PUSH DE
    CallBasic Basic48::GetLineColors
    EX DE,HL
    EX [SP],HL
    CallBasic Basic48::GetLineColors
    EX DE,HL
    EX [SP],HL
    POP DE
    LD BC,COLUMNS
    LDIR
    POP AF
    POP BC
    AND A
    JR Z,GoUp
    INC B
    JR RowDone
    GoUp:
    DEC B
    RowDone:
    DEC C
    LD H,A
    JR NZ,NextRow
    POP DE
    LD B,E
    ;; Prints the other row.
    PrintOther:
    POP HL
.endproc

;; Prints a row.
;; In: HL = its characters; B = its number
;; Out: carry = set
.proc PrintEditorRow
    CALL SwapColors
    EX DE,HL
    LD A,[ScreenFlags]
    PUSH AF
    LD HL,EditorFlags
    BIT EDIT_LOWER,[HL]
    RES LOWER_SCREEN,A
    JR Z,HaveScreen
    SET LOWER_SCREEN,A
    HaveScreen:
    LD [ScreenFlags],A
    LD C,0
    CALL MoveTo
    EX DE,HL
    LD B,COLUMNS
    Next:
    LD A,[HL]
    AND A
    JR NZ,NotEmpty
    LD A,' '
    NotEmpty:
    CP FIRST_USER_CHARACTER
    JR NC,UserCharacter
    CallBasic Basic48::Restart10
    Printed:
    INC HL
    DJNZ Next
    POP AF
    LD [ScreenFlags],A
    CALL SwapColors
    SCF
    RET
    ;; Its dots, or the word, need page 0 at $C000.
    UserCharacter:
    CALL UseBasicStack
    RST $10
    CALL UseEditorStack
    JR Printed
.endproc

;; Clears rows of the screen.
;; In: B = the first one; D = the last one
;; Out: carry = set
.proc ClearLines
    CALL SwapColors
    LD A,D
    SUB B
    INC A
    LD C,A
    CALL GetScreenPlace::LineOnly
    NextLine:
    PUSH BC
    CallBasic Basic48::GetLineAddress
    LD C,8
    NextDots:
    PUSH HL
    LD B,COLUMNS
    XOR A
    Dots:
    LD [HL],A
    INC HL
    DJNZ Dots
    POP HL
    INC H
    DEC C
    JR NZ,NextDots
    LD B,COLUMNS
    PUSH BC
    CallBasic Basic48::GetLineColors
    EX DE,HL
    POP BC
    LD A,[PermanentColors]
    Color:
    LD [HL],A
    INC HL
    DJNZ Color
    POP BC
    DEC B
    DEC C
    JR NZ,NextLine
    CALL SwapColors
    SCF
    RET
.endproc

;; Gets a place as the other ROM counts them: columns from 33 down, and lines from 24 down.
;; In: B = the row; C = the column
;; Out: B = the line; C = the column
.proc GetScreenPlace
    LD A,33
    SUB C
    LD C,A
    ;; The same for only the line.
    LineOnly:
    LD A,24
    SUB B
    SUB [IX+EditWindow::TOP]
    LD B,A
    RET
.endproc

;; Finds the colors of a character on the screen.
;; In: B = the line, from the top; C = the column
;; Out: HL = the address
;; Keeps: BC
.proc GetColorsAt
    PUSH BC
    XOR A
    LD D,B
    LD E,A                              ; DE = B times 32
    RR D
    RR E
    RR D
    RR E
    RR D
    RR E
    LD HL,Colors
    LD B,A
    ADD HL,BC
    ADD HL,DE
    POP BC
    RET
.endproc

;; Exchanges the colors of the program and those of the editor.
;; Keeps: AF, BC, DE, HL
.proc SwapColors
    PUSH AF
    PUSH HL
    PUSH DE
    LD HL,[PermanentColors]
    LD DE,[TemporaryColors]
    EXX
    LD HL,[OtherPermanentColors]
    LD DE,[OtherTemporaryColors]
    LD [PermanentColors],HL
    LD [TemporaryColors],DE
    EXX
    LD [OtherPermanentColors],HL
    LD [OtherTemporaryColors],DE
    LD HL,OtherPrintFlags
    LD A,[PrintFlags]
    LD D,[HL]
    LD [HL],A
    LD A,D
    LD [PrintFlags],A
    POP DE
    POP HL
    POP AF
    RET
.endproc
