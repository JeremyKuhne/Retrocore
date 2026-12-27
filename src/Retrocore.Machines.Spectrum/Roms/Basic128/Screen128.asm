; retrocore: style=strict

;; What the editor does to the screen itself, from the keys to the menus.

;; Prints a row, unless <NOTHING_SHOWN> is set.
;; In: HL = the row; C = its number
;; Keeps: BC, DE, HL
.proc PrintRow
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH HL
    LD HL,ListingFlags
    BIT NOTHING_SHOWN,[HL]
    POP HL
    JR NZ,Done
    LD B,C
    CALL PrintEditorRow
    Done:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Scrolls rows of the screen up, and prints another at the bottom, unless <NOTHING_SHOWN> is set.
;; In: B = the first one; C = the last one; HL = the other row
;; Keeps: BC, DE, HL
.proc ScrollScreenUp
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH HL
    LD HL,ListingFlags
    BIT NOTHING_SHOWN,[HL]
    POP HL
    JR NZ,Done
    LD E,C
    CALL ScrollRowsUp
    Done:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Scrolls rows of the screen down, and prints another at the top, unless <NOTHING_SHOWN> is set.
;; In: B = the first one; C = the last one; HL = the other row
;; Keeps: BC, DE, HL
.proc ScrollScreenDown
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH HL
    LD HL,ListingFlags
    BIT NOTHING_SHOWN,[HL]
    POP HL
    JR NZ,Done
    LD E,C
    CALL ScrollRowsDown
    Done:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Shows the cursor.
;; In: C = the row; B = the column
;; Keeps: AF, BC, DE, HL
.proc ShowCursor
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,B
    LD B,C
    LD C,A
    CALL DrawCursor
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Takes the cursor off the screen.
;; In: C = the row; B = the column
;; Keeps: AF, BC, DE, HL
.proc HideCursor
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,B
    LD B,C
    LD C,A
    CALL EraseCursor
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Sets the keyboard for the editor: no extended mode, quick repeats, and what <SetKeyModes> does.
.proc ResetKeys
    LD A,0
    LD [KeyboardMode],A
    LD A,2
    LD [RepeatInterval],A
    .if MODEL = MODEL_PLUS3
    CALL SetKeyModes
    RET
    .endif
.endproc

.if MODEL = MODEL_PLUS3
.include "../Plus3/HiddenText.asm"
.endif

;; Sets L mode, and what the keypad gives.
.proc SetKeyModes
    LD HL,Flags
    LD A,[HL]
    OR 1<<KEY_L_MODE|1<<PRINT_L_MODE
    LD [HL],A
    LD HL,EditorFlags
    BIT DIGITS_WANTED,[HL]
    LD HL,MachineFlags
    JR NZ,Digits
    RES KEYPAD_DIGITS,[HL]
    RET
    Digits:
    SET KEYPAD_DIGITS,[HL]
    RET
.endproc

;; Waits for a key.
;; Out: A = the key
;; Keeps: HL
.proc GetKey
    PUSH HL
    Again:
    LD HL,Flags
    Wait:
    BIT NEW_KEY,[HL]
    JR Z,Wait
    RES NEW_KEY,[HL]
    LD A,[LastKey]
    LD HL,KeyboardMode
    RES EXTENDED_MODE,[HL]
    CP ' '
    JR NC,Done
    CP Control::INK                     ; colors aren't for the editor
    JR NC,Again
    CP Key::CAPS_LOCK
    JR C,Again
    CALL DoModeKey
    JR NC,Again                         ; it has changed the mode
    Done:
    POP HL
    RET
.endproc

;; Does the keys for CAPS LOCK and the modes.
;; In: A = the key; zero = set if it is <Key::CAPS_LOCK>
;; Out: carry = set for another key
.proc DoModeKey
    CallBasic Basic48::ReadKeyCapsLockOrMode
    RET
.endproc

;; Shows a menu, with its first item marked, and keeps what was there.
;; In: HL = the menu
.proc DrawMenu
    PUSH HL
    CALL SaveMenuArea
    LD HL,ScreenFlags
    RES LOWER_SCREEN,[HL]
    POP HL
    LD E,[HL]
    INC HL
    PUSH HL
    LD HL,TitleStart
    CALL PrintUntilEnd
    POP HL
    CALL PrintUntilEnd
    PUSH HL
    CALL PrintStripes
    LD HL,TitleEnd
    CALL PrintUntilEnd
    POP HL
    PUSH DE
    LD BC,8<<8|7
    CALL MoveTo
    NextItem:
    PUSH BC
    LD B,12
    LD A,' '
    RST $10
    NextCharacter:
    LD A,[HL]
    INC HL
    CP LAST_CHARACTER
    JR NC,LastOne
    RST $10
    DJNZ NextCharacter
    LastOne:
    AND ~LAST_CHARACTER & $FF
    RST $10
    Pad:
    LD A,' '
    RST $10
    DJNZ Pad
    POP BC
    INC B
    CALL MoveTo
    DEC E
    JR NZ,NextItem

    ; A line around it: down the left side, along the bottom, and up the right side.
    LD HL,111<<8|56
    POP DE
    SLA E                               ; 8 dots for each line
    SLA E
    SLA E
    LD D,E
    DEC D
    LD E,111
    LD BC,-1 & $FF<<8
    LD A,D
    CALL DrawDots
    LD BC,1
    LD A,E
    CALL DrawDots
    LD BC,1<<8
    LD A,D
    INC A
    CALL DrawDots
    XOR A
    CALL ChangeMark
    RET
.endproc

;; Plots dots in a straight line.
;; In: H, L = the first one's y and x; B, C = what to add for the next one; A = how many
;; Out: H, L = after the last one
.proc DrawDots
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    LD B,H
    LD C,L
    CallBasic Basic48::PlotStatementPlotUnrecorded
    POP BC
    POP DE
    POP HL
    POP AF
    ADD HL,BC
    DEC A
    JR NZ,DrawDots
    RET
.endproc

;; Sets the PRINT position.
;; In: B = the line; C = the column
.proc MoveTo
    LD A,Control::AT
    RST $10
    LD A,B
    RST $10
    LD A,C
    RST $10
    RET
.endproc

;; Prints characters up to <TEXT_END>. In the +2A's and +3's ROM, `+3` is printed as `+2A` if there is no disk drive.
;; In: HL = the characters
;; Out: HL = after the end
.proc PrintUntilEnd
    LD A,[HL]
    INC HL
    CP TEXT_END
    RET Z
    .if MODEL = MODEL_PLUS3
    CP '+'
    JR Z,Plus
    Print:
    .endif
    RST $10
    JR PrintUntilEnd
    .if MODEL = MODEL_PLUS3
    Plus:
    LD A,[HL]
    CP '3'
    LD A,'+'
    JR NZ,Print
    PUSH HL
    LD HL,MachineFlags
    BIT HAS_DISK,[HL]
    POP HL
    JR NZ,Print
    INC HL
    INC HL                              ; the character after it, too: it is a space
    LD A,'+'
    RST $10
    LD A,'2'
    RST $10
    LD A,'A'
    JR Print
    .endif
.endproc

;; Keeps what is where the menu goes.
.proc SaveMenuArea
    SCF
    JR RestoreMenuArea::Exchange
.endproc

;; Puts back what was where the menu is.
.proc RestoreMenuArea
    AND A
    ;; Copies the menu's part of the screen and the variables of the PRINT position to <UnderMenu>, or back.
    ;; In: carry = set to keep them
    Exchange:
    LD DE,UnderMenu
    LD HL,ScreenFlags
    JR C,FlagsWay
    EX DE,HL
    FlagsWay:
    LDI
    JR C,FlagsDone
    EX DE,HL
    FlagsDone:
    LD HL,PlotPosition
    JR C,VariablesWay
    EX DE,HL
    VariablesWay:
    LD BC,20
    LDIR
    JR C,VariablesDone
    EX DE,HL
    VariablesDone:
    EX AF,AF'
    LD BC,7<<8|7
    CALL GetScreenPlace
    LD A,[IX+EditWindow::TOP]
    ADD A,B
    LD B,A
    LD A,12
    NextLine:
    PUSH BC
    PUSH AF
    PUSH DE
    CallBasic Basic48::GetLineAddress
    LD BC,7
    ADD HL,BC
    POP DE
    CALL CopyMenuLine
    POP AF
    POP BC
    DEC B
    DEC A
    JR NZ,NextLine
    RET
.endproc

;; Copies 14 characters of a line, with their colors. The other carry has the way: set to keep them.
;; In: HL = the screen's address; DE = that in <UnderMenu>
;; Out: DE = after them
.proc CopyMenuLine
    LD BC,8<<8|14
    NextDots:
    PUSH BC
    LD B,0
    PUSH HL
    EX AF,AF'
    JR C,DotsWay
    EX DE,HL
    DotsWay:
    LDIR
    JR C,DotsDone
    EX DE,HL
    DotsDone:
    EX AF,AF'
    POP HL
    INC H
    POP BC
    DJNZ NextDots
    PUSH BC
    PUSH DE
    CallBasic Basic48::GetLineColors
    EX DE,HL
    POP DE
    POP BC
    EX AF,AF'
    JR C,ColorsWay
    EX DE,HL
    ColorsWay:
    LDIR
    JR C,ColorsDone
    EX DE,HL
    ColorsDone:
    EX AF,AF'
    RET
.endproc

;; Marks the item above.
;; In: A = the item; HL = the menu
;; Out: A = the new one; carry = set
.proc MarkItemAbove
    CALL ChangeMark
    DEC A
    JP P,Mark
    LD A,[HL]                           ; the last one: the count has the empty line too, and the items are from 0
    DEC A
    DEC A
    Mark:
    CALL ChangeMark
    SCF
    RET
.endproc

;; Marks the item below.
;; In: A = the item; HL = the menu
;; Out: A = the new one
;; Keeps: DE
.proc MarkItemBelow
    PUSH DE
    CALL ChangeMark
    INC A
    LD D,A
    LD A,[HL]
    DEC A
    DEC A
    CP D
    LD A,D
    JP P,Mark
    XOR A
    Mark:
    CALL ChangeMark
    POP DE
    RET
.endproc

;; Marks an item, or takes its mark away.
;; In: A = the item
;; Keeps: AF, DE, HL
.proc ChangeMark
    PUSH AF
    PUSH HL
    PUSH DE
    LD HL,Colors+8*COLUMNS+7
    LD DE,COLUMNS
    AND A
    JR Z,HaveLine
    Next:
    ADD HL,DE
    DEC A
    JR NZ,Next
    HaveLine:
    LD A,MENU_COLORS
    CP [HL]
    JR NZ,HaveColors
    LD A,MARKED_COLORS
    HaveColors:
    LD D,14
    Color:
    LD [HL],A
    INC HL
    DEC D
    JR NZ,Color
    POP DE
    POP HL
    POP AF
    RET
.endproc

;; What is printed before a menu's title: its place and colors.
TitleStart:
    .byte Control::AT, 7, 7
    .byte Control::OVER, 0
    .byte Control::INVERSE, 0
    .byte Control::INK, WHITE
    .byte Control::PAPER, 0
    .byte Control::BRIGHT, 1
    .byte TEXT_END

;; What is printed after the title and the stripes.
TitleEnd:
    .byte Control::PAPER, 0
    .byte ' '
    .byte Control::PAPER, WHITE
    .byte Control::INK, 0
    .byte TEXT_END

;; The dots of two characters, for the stripes' edges.
StripeDots:
    .byte %00000001
    .byte %00000011
    .byte %00000111
    .byte %00001111
    .byte %00011111
    .byte %00111111
    .byte %01111111
    .byte %11111111
    .byte %11111110
    .byte %11111100
    .byte %11111000
    .byte %11110000
    .byte %11100000
    .byte %11000000
    .byte %10000000
    .byte %00000000

;; The red, yellow, green and cyan stripes, with a space for the first character of <StripeDots> and `!` for the second.
Stripes:
    .byte Control::INK, RED, ' '
    .byte Control::PAPER, YELLOW, '!'
    .byte Control::INK, GREEN, ' '
    .byte Control::PAPER, CYAN, '!'
    .byte Control::INK, 0, ' '
    .byte TEXT_END

;; Prints the stripes.
;; Keeps: BC, DE, HL
.proc PrintStripes
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,StripeDots
    LD DE,PartBuffer
    LD BC,Stripes - StripeDots
    LDIR
    LD HL,[FontBase]
    PUSH HL
    LD HL,PartBuffer-' '*8
    LD [FontBase],HL
    LD HL,Stripes
    CALL PrintUntilEnd
    POP HL
    LD [FontBase],HL
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Shows the banner of 128 BASIC, or of +3 BASIC on the +2A and +3, below the screen.
.proc ShowBasicBanner
    LD HL,BasicText
    JR ShowBanner
.endproc

;; Shows the calculator's banner.
.proc ShowCalculatorBanner
    LD HL,CalculatorText
    JR ShowBanner
.endproc

;; Shows the tape loader's banner.
.proc ShowTapeLoaderBanner
    LD HL,TapeLoaderText
    .if MODEL = MODEL_128K
    JR ShowBanner
    .endif
.endproc

.if MODEL = MODEL_128K

;; Shows the tape tester's banner.
.proc ShowTapeTesterBanner
    LD HL,TapeTesterText
.endproc

.endif

;; Shows a banner. The routines above go on here.
;; In: HL = its text
.proc ShowBanner
    PUSH HL
    CALL ClearBanner
    LD HL,Colors+21*COLUMNS
    LD B,COLUMNS
    LD A,BRIGHT_BIT
    Color:
    LD [HL],A
    INC HL
    DJNZ Color
    LD HL,TitleStart
    CALL PrintUntilEnd
    LD BC,21<<8
    CALL MoveTo
    POP DE
    CALL PrintText
    LD C,26
    CALL MoveTo
    JP PrintStripes
.endproc

;; Clears the banner and the lower screen.
.proc ClearBanner
    LD B,21
    LD D,23
    JP ClearLines
.endproc
