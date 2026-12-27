; retrocore: style=strict

;; PRINTING ON THE KANJI SCREEN ($4737-$4CD5)
;;
;; The screen is a picture, so the driver also keeps the characters themselves, below the picture in video RAM
;; (<GetTextAddress>): that is how it reads a line back and knows which half of a kanji is under the cursor. Kanji are
;; in shift JIS, whose first byte is $81 to $9F or $E0 to $FC (<IsSingleByte>), and take two columns. <LineEnds> says
;; for each line whether it goes on in the next, as with the BIOS.
;;
;; It does the same control characters and escape sequences as the BIOS.

;; Prints a character on the kanji screen.
;; In:    A = the character, IX = the driver's work
;; Keeps: AF, BC, DE, HL
.proc PrintCharacter
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL PrintWithCursor
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; What <HookCharacterOut> calls: prints a character on the kanji screen, after setting that if need be.
;; In:    A = the character
.proc CharacterOutHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL GetDriverWork
    CALL SetScreen
    LD C,A
    LD DE,$0D0C                         ; $0D0C of the BIOS restores all registers and returns
    CALL ReturnTo
    LD A,C
.endproc

;; Prints a character with the cursor taken away meanwhile, and sets <ScreenColumn>.
;; In:    A = the character, IX = the driver's work
.proc PrintWithCursor
    PUSH AF
    CALL HideCursor
    POP AF
    CALL PutCharacter
    CALL ShowCursor
    LD A,[CursorColumn]
    DEC A
    LD [ScreenColumn],A
    RET
.endproc

;; Puts a character on the screen, or does what a control character or an escape sequence says. The first byte of a
;; kanji waits in the driver's work for the second.
;; In:    A = the character, IX = the driver's work
.proc PutCharacter
    LD C,A
    LD HL,EscapeState
    LD A,[HL]
    AND A
    JP NZ,ContinueEscape
    LD A,C
    CP $20
    JR C,Control
    LD HL,[CursorRow]

    ; The second byte of a kanji is no control character, whatever it is, except below a space and $7F.
    CP CHAR_RUBOUT
    JP Z,Rubout
    BIT 7,[IX + DRIVER_LEAD_BYTE]
    JR NZ,SecondHalf
    CALL IsSingleByte
    JR C,PutAndMove

    ; The first byte of a kanji. If only one column is left, it gets $FF, which stands for nothing, and the kanji
    ; goes to the next line.
    LD A,[LineLength]
    CP H
    PUSH BC
    LD A,$FF
    CALL Z,PutCharacter
    POP BC

    ; The cursor doesn't move until the second byte comes.
    JP DrawCharacter
    SecondHalf:
    CALL MoveRight
    PutAndMove:
    CALL DrawCharacter
    CALL MoveRight
    RET NZ

    ; The line is full, so it goes on in the next.
    XOR A
    CALL PutLineEnd
    LD H,1
    LineFeed:
    CALL MoveDown
    RET NZ
    CALL SetCursor

    ; At the bottom the screen moves up.
    LD L,1
    JP CloseLine
    Control:
    LD [IX + DRIVER_LEAD_BYTE],0
    LD HL,ControlTable - 2
    LD C,$0C
.endproc

;; Looks a character up in a table and runs its routine, with HL = the cursor's row and column.
;; In:    A = the character, C = the number of entries, HL = the table less 2. An entry is a character and its routine's
;;   address.
;; Out:   A = 0 if it was found or as it was if not, zero = set if it was found, carry = clear
.proc RunKeyed
    INC HL
    INC HL
    AND A
    DEC C
    RET M
    CP [HL]
    INC HL
    JR NZ,RunKeyed
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,[CursorRow]
    CALL JumpToBc
    XOR A
    RET
.endproc

;; Goes to a routine.
;; In:    BC = the routine's address
.proc JumpToBc
    PUSH BC
    RET
.endproc

;; The control characters, and what they do.
ControlTable:
    .byte CHAR_BELL
    .word Bios::Beep
    .byte CHAR_BACKSPACE
    .word MoveLeft
    .byte CHAR_TAB
    .word Tab
    .byte CHAR_LINE_FEED
    .word PutCharacter::LineFeed
    .byte CHAR_HOME
    .word Home
    .byte CHAR_CLEAR_SCREEN
    .word ClearKanjiScreen
    .byte CHAR_RETURN
    .word MoveToStart
    .byte CHAR_ESCAPE
    .word StartEscape + 9
    .byte CHAR_RIGHT
    .word MoveRightOrNext
    .byte CHAR_LEFT
    .word MoveLeft
    .byte CHAR_UP
    .word MoveUp
    .byte CHAR_DOWN
    .word MoveDown

;; The letters after an escape character, and what they do.
EscapeTable:
    .byte 'j'
    .word ClearKanjiScreen
    .byte 'E'
    .word ClearKanjiScreen
    .byte 'K'
    .word EraseToEnd
    .byte 'J'
    .word EraseBelow
    .byte 'l'
    .word EraseLine
    .byte 'L'
    .word InsertLine
    .byte 'M'
    .word DeleteLine
    .byte 'Y'
    .word StartEscape + 6
    .byte 'A'
    .word MoveUp
    .byte 'B'
    .word MoveDown
    .byte 'C'
    .word MoveRight
    .byte 'D'
    .word MoveLeftInLine
    .byte 'H'
    .word Home
    .byte 'x'
    .word StartEscape
    .byte 'y'
    .word StartEscape + 3

;; Says in <EscapeState> what the next character is.
;;
;; Entry: `StartEscape` after ESC x; three bytes on after ESC y, six after ESC Y and nine after ESC. Each `LD A` but the
;;   first is the operand of an `LD BC`, which passes over it.
.proc StartEscape
    LD A,ESCAPE_RESET
    .byte $01                           ; `LD BC,nn`: skips the next instruction
    LD A,ESCAPE_SET
    .byte $01
    LD A,ESCAPE_ROW
    .byte $01
    LD A,ESCAPE_STARTED
    LD [EscapeState],A
    RET
.endproc

;; Goes on with an escape sequence.
;; In:    A = <EscapeState>, with the sign flag set for it, C = the character, HL = the address of <EscapeState>
.proc ContinueEscape
    JP P,Parameter

    ; The letter after the escape.
    LD [HL],0
    LD A,C
    LD HL,EscapeTable - 2
    LD C,$0F
    JP RunKeyed
    Parameter:
    DEC A
    JR Z,Reset
    DEC A
    JR Z,Set

    ; The row of ESC Y, and then the column, each $20 more than it is from 0. <ESCAPE_COLUMN> gives 0 here, the end.
    DEC A
    LD [HL],A
    LD A,[LineLength]
    LD DE,CursorColumn
    JR Z,PutPlace
    LD [HL],ESCAPE_COLUMN
    CALL GetRows
    DEC DE                              ; <CursorRow>
    PutPlace:
    LD B,A
    LD A,C
    SUB $20
    CP B
    INC A
    LD [DE],A
    RET C
    LD A,B
    LD [DE],A                           ; no more than the last
    RET

    ; ESC x 4 makes the cursor a block, and ESC x 5 takes it away.
    Reset:
    LD [HL],A
    LD A,C
    SUB $34
    JR Z,PutStyle
    DEC A
    JR Z,PutShown
    RET

    ; ESC y 4 makes the cursor a line at the bottom, and ESC y 5 brings it back.
    Set:
    LD [HL],A
    LD A,C
    SUB $34
    JR NZ,NotStyle
    INC A
    PutStyle:
    LD [CursorStyle],A
    RET
    NotStyle:
    DEC A
    RET NZ
    INC A
    PutShown:
    LD [CursorShown],A
    RET
.endproc

;; Shows the cursor while a key is waited for, if it isn't shown all the time.
;; In:    IX = the driver's work
.proc ShowForInput
    LD A,[CursorShown]
    AND A
    RET NZ
    JR ToggleCursor
.endproc

;; Shows the cursor, if it is to be shown all the time (<CursorShown>).
;; In:    IX = the driver's work
.proc ShowCursor
    LD A,[CursorShown]
    AND A
    RET Z
    JR ToggleCursor
.endproc

;; What <HookShowCursor> calls.
.proc ShowCursorHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL ReturnPastBios
    CALL GetDriverWork
    JR ToggleCursor
.endproc

;; Takes away the cursor that <ShowForInput> showed.
;; In:    IX = the driver's work
.proc HideAfterInput
    LD A,[CursorShown]
    AND A
    RET NZ
    JR ToggleCursor
.endproc

;; Takes the cursor away, if <ShowCursor> showed it.
;; In:    IX = the driver's work
.proc HideCursor
    LD A,[CursorShown]
    AND A
    RET Z
    JR ToggleCursor
.endproc

;; What <HookHideCursor> calls.
.proc HideCursorHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL ReturnPastBios
    CALL GetDriverWork
.endproc

;; Inverts the dots of the cursor's place, so that the cursor comes or goes: all of the character, or the bottom of it
;; if <CursorStyle> isn't 0, and both columns of a kanji. It does nothing on a screen without a cursor (<HasCursor>).
;; In:    IX = the driver's work
.proc ToggleCursor
    CALL HasCursor
    RET NC
    LD A,[CursorStyle]
    AND A
    LD E,0
    JR Z,HasStyle
    LD E,1
    HasStyle:
    PUSH DE
    CALL GetHalfAtCursor

    ; From the second half of a kanji, only that half.
    CP 1
    JR NZ,Draw
    XOR A
    Draw:
    POP DE
    OR E
    LD E,A
    LD HL,[CursorRow]
    JP InvertCursor
.endproc

;; Asks whether the screen has a cursor: a text screen does, and one of graphics if bit 7 of <KanjiFlags> is set.
;; Out:   carry = set if it does
.proc HasCursor
    LD A,[ScreenMode]
    CP 2
    RET C
    LD A,[KanjiFlags]
    BIT 7,A
    RET Z
    SCF
    RET
.endproc

;; <GetHalf> of the character at the cursor.
.proc GetHalfAtCursor
    LD HL,[CursorRow]
.endproc

;; Finds out if a place on the screen has half of a kanji. It reads the line from its start, as the bytes of a kanji
;; can't be told apart on their own.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   A = 0 for a character of one byte, 1 for the second half of a kanji, 2 for the first
;; Keeps: DE
.proc GetHalf
    PUSH HL
    LD H,1
    CALL ReadCharacter
    POP AF

    ; L is the column to look for, and H the one that is read.
    LD L,A
    NextColumn:
    LD A,L
    CP H
    JR Z,Found
    LD A,1
    RET C                               ; it is the half that was passed over
    LD A,C

    ; Past the character, or both halves of the kanji.
    CALL IsSingleByte
    LD A,[Bios::VdpReadPort]
    LD C,A
    IN C,[C]
    INC H
    JR C,NextColumn
    LD C,A
    IN C,[C]
    INC H
    JR NextColumn
    Found:
    LD A,C
    CALL IsSingleByte
    LD A,2
    RET NC
    XOR A
    RET
.endproc

;; Asks whether a byte is a character of its own, or the first byte of a kanji in shift JIS: $81 to $9F, or $E0 to $FC.
;; In:    A = the byte
;; Out:   carry = set if it isn't the first byte of a kanji
;; Keeps: A, BC, DE, HL
.proc IsSingleByte
    CP $81
    RET C
    CP $A0
    CCF
    RET NC
    CP $E0
    RET C
    CP $FD
    CCF
    RET
.endproc

; retrocore: ignore=keeps:A -- `AND A` leaves A as it was
;; Asks whether a byte can't be the second byte of a kanji: that is $40 to $7E, or $80 to $FC.
;; In:    A = the byte
;; Out:   carry = set if it can't be
;; Keeps: A, BC, DE, HL
.proc IsNotSecondByte
    CP $40
    RET C
    CP $FD
    CCF
    RET C
    CP $7F
    SCF
    RET Z
    AND A
    RET
.endproc

;; Moves the cursor one column right, unless it is in the last.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, zero = set if it didn't move
.proc MoveRight
    LD A,[LineLength]
    CP H
    RET Z
    INC H
    JR SetCursor
.endproc

;; Moves the cursor one column left, or to the end of the line above.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   HL = the new place, zero = set if it was at the top left, and didn't move, and HL is changed
.proc MoveLeft
    CALL MoveLeftInLine
    RET NZ
    LD A,[LineLength]
    LD H,A
    DEC L
    RET Z

    ; Before a $FF at the end of the line, which stands for nothing.
    CALL ReadCharacter
    INC A
    JR NZ,SetCursor
    DEC H
    JR SetCursor
.endproc

;; <MoveLeft>, without a look at what is at the end of the line above.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, zero = set if it was at the top left, and didn't move, and HL is changed
.proc MoveLeftOnly
    CALL MoveLeftInLine
    RET NZ
    LD A,[LineLength]
    LD H,A
    JR MoveUp
.endproc

;; Moves the cursor one column left, unless it is in the first.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, with H = 0 if it didn't move, and then zero = set
.proc MoveLeftInLine
    DEC H
    .byte $3E                           ; `LD A,n`: skips the next instruction
.endproc

;; Moves the cursor one row up, unless it is in the first.
;; In:    H = the column, L = the row
.proc MoveUp
    DEC L
    RET Z
    JR SetCursor
.endproc

;; Moves the cursor one column right, or to the start of the next line.
;; In:    H = the column, L = the row
.proc MoveRightOrNext
    CALL MoveRight
    RET NZ
    LD H,1
.endproc

;; Moves the cursor one row down, unless it is in the last. From below that, where the keys' texts are, it goes up.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, zero = set if it didn't go down
.proc MoveDown
    CALL GetRows
    CP L
    RET Z
    JR C,SetCursor::Below
    INC L
.endproc

;; Sets the cursor's place.
;; In:    H = the column, L = the row
;; Keeps: AF, BC, DE, HL
.proc SetCursor
    LD [CursorRow],HL
    RET
    Below:
    DEC L
    XOR A
    JR SetCursor
.endproc

;; Prints spaces up to the next column where one of 8 columns starts.
;; In:    IX = the driver's work
.proc Tab
    LD A,$20
    CALL PutCharacter
    LD A,[CursorColumn]
    DEC A
    AND 7
    JR NZ,Tab
    RET
.endproc

;; Moves the cursor to the top left.
.proc Home
    LD L,1
.endproc

;; Moves the cursor to the start of a line.
;; In:    L = the row
.proc MoveToStart
    LD H,1
    JR SetCursor
.endproc

;; Moves the cursor to the start of a line, and takes that line away.
;; In:    L = the row, IX = the driver's work
.proc DeleteLine
    CALL MoveToStart
.endproc

;; Takes a line away: those below it move up, and the last is empty.
;; In:    L = the row, IX = the driver's work
.proc CloseLine
    CALL GetRows
    SUB L
    RET C
    JP Z,EraseLine

    ; What <LineEnds> says of them moves too, and with the lines the one where the input starts.
    PUSH HL
    PUSH AF
    LD C,A
    LD B,0
    CALL GetLineEnd
    LD L,E
    LD H,D
    INC HL
    LDIR
    LD HL,InputStart
    DEC [HL]

    ; The picture.
    POP AF
    POP HL
    CALL ScrollUp

    ; The characters, a line at a time in halves of up to 40.
    NextLine:
    PUSH AF
    INC L
    CALL ReadFirstHalf
    DEC L
    CALL WriteFirstHalf
    INC L
    CALL ReadSecondHalf
    DEC L
    CALL WriteSecondHalf
    INC L
    POP AF
    DEC A
    JR NZ,NextLine
    JP EraseLine
.endproc

;; Moves the cursor to the start of a line, and puts an empty line there.
;; In:    L = the row, IX = the driver's work
.proc InsertLine
    CALL MoveToStart
.endproc

;; Puts an empty line in: this one and those below it move down.
;; In:    L = the row, IX = the driver's work
.proc OpenLine
    CALL GetRows
    LD H,A
    SUB L
    RET C
    JP Z,EraseLine
    LD L,H
    PUSH HL
    PUSH AF
    LD C,A
    LD B,0
    CALL GetLineEnd
    LD L,E
    LD H,D
    PUSH HL
    DEC HL
    LDDR
    POP HL
    LD [HL],H                           ; anything but 0: the last line ends there
    POP AF
    POP HL
    CALL ScrollDown
    NextLine:
    PUSH AF
    DEC L
    CALL ReadFirstHalf
    INC L
    CALL WriteFirstHalf
    DEC L
    CALL ReadSecondHalf
    INC L
    CALL WriteSecondHalf
    DEC L
    POP AF
    DEC A
    JR NZ,NextLine
    JR EraseLine
.endproc

;; Prints $7F: moves the cursor left, and puts a space there.
;; In:    IX = the driver's work, HL = the cursor's place
.proc Rubout
    LD [IX + DRIVER_LEAD_BYTE],0
    CALL MoveLeft
    RET Z
    LD C,$20
    JP DrawCharacter
.endproc

;; Erases a line.
;; In:    L = the row, IX = the driver's work
.proc EraseLine
    LD H,1
.endproc

;; Erases a line from a column on.
;; In:    H = the column, L = the row, IX = the driver's work
;; Keeps: HL
.proc EraseToEnd
    CALL EraseCharacters
    PUSH HL
    CALL EraseToEdge
    POP HL
    RET
.endproc

;; Puts spaces in the characters kept for a line, from a column on, and makes the line end there.
;; In:    H = the column, L = the row, IX = the driver's work
;; Keeps: HL
.proc EraseCharacters
    CALL MarkLineEnd
    PUSH HL
    CALL GetTextAddress
    POP DE
    PUSH DE
    LD A,[LineLength]
    SUB D
    INC A
    LD C,A
    LD B,0
    LD A,[Bios::Version + 2]
    AND A
    LD A,$20
    PUSH AF
    CALL Z,Bios::FillVram               ; an MSX
    POP AF
    CALL NZ,FillText
    POP HL
    RET
.endproc

;; Fills video RAM with a byte, for <EraseCharacters>, in two parts if it goes over a boundary of 256.
;; In:    HL = the address in video RAM, A = the byte, C = how many, not 0, IX = the driver's work
.proc FillText
    LD E,A
    LD A,L
    NEG
    JR Z,FillPart
    CP C
    JR NC,FillPart
    PUSH HL
    PUSH BC
    LD C,A
    CALL FillPart
    POP BC
    POP HL
    CALL NextTextPart
.endproc

;; Fills video RAM with a byte.
;; In:    HL = the address in video RAM, E = the byte, C = how many
.proc FillPart
    PUSH BC
    CALL StartVramWrite
    POP HL
    LD B,L
    NextByte:
    OUT [C],E
    DJNZ NextByte
    RET
.endproc

;; Goes on at the next 256 bytes of video RAM. The characters kept go around at the end of the page, as the picture
;; does.
;; In:    HL = the address in video RAM of the first part, C = the bytes in all, IX = the driver's work
;; Out:   HL = the address, C = the bytes left
.proc NextTextPart
    LD A,C
    ADD A,L                             ; less the 256 - L of the first part
    LD C,A
    LD L,0
    INC H
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 6
    RET NC
    RES 7,H
    RET
.endproc

;; Erases the screen from the cursor on.
;; In:    H = the column, L = the row, IX = the driver's work
.proc EraseBelow
    PUSH HL
    CALL EraseToEnd
    POP HL
    CALL GetRows
    CP L
    RET C
    RET Z
    LD H,1
    INC L
    JR EraseBelow
.endproc

;; Moves the cursor to the top left, and puts spaces in the characters kept of all lines.
;; In:    IX = the driver's work
.proc HomeAndEraseCharacters
    LD HL,$0101
    LD [CursorRow],HL
    NextLine:
    CALL EraseCharacters
    CALL GetRows
    CP L
    RET C
    RET Z
    LD H,1
    INC L
    JR NextLine
.endproc

;; What <HookHideFunctionKeys> calls: takes the texts of the function keys off the last line.
;; Keeps: HL
.proc HideKeysHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL ReturnPastBios
    CALL GetDriverWork
    XOR A
    LD [FunctionKeysShown],A
    PUSH HL
    LD HL,[ScreenLines]
    CALL EraseLine
    POP HL
    RET
.endproc

;; Clears the kanji screen, and shows the line of the converter and the function keys' texts again.
;; In:    IX = the driver's work
.proc ClearKanjiScreen
    CALL ClearPicture
    CALL RedrawConverterLine
    CALL HomeAndEraseCharacters
.endproc

;; Shows the texts of the function keys, if they are to be shown.
.proc ShowKeysAgain
    LD A,[FunctionKeysShown]
    AND A
    RET Z
    JR ShowKeys
.endproc

;; What <HookShowFunctionKeys> calls.
.proc ShowKeysHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL ReturnPastBios
.endproc

;; Shows the texts of five function keys on the last line, unless the converter's line is there. Kanji in them are shown
;; as such.
;; Out:   IX = the driver's work
.proc ShowKeys
    CALL GetDriverWork
    CALL GetConverterWork
    AND A
    BIT 0,[IY + CONVERTER_STATE]
    CALL NZ,HasOwnLine
    RET C
    LD A,$FF
    LD [FunctionKeysShown],A
    PUSH HL

    ; If the cursor is in that line, the screen moves up.
    LD A,[CursorRow]
    LD HL,ScreenLines
    CP [HL]
    LD A,CHAR_LINE_FEED
    CALL Z,PrintCharacter

    ; The second five while SHIFT is down.
    LD A,[NewKeys + 6]
    RRCA
    LD DE,FunctionKeys + 5 * 16
    LD A,0
    JR NC,HaveTexts
    LD DE,FunctionKeys
    INC A
    HaveTexts:
    LD [FunctionKeysHalf],A
    LD HL,[ScreenLines]
    LD H,1
    JR NC,GetWidth

    ; An MSX-JE that is at work uses the first five, so they aren't shown.
    CALL GetConverterWork
    JR Z,GetWidth
    BIT 0,[IY + CONVERTER_STATE]
    JR NZ,EraseRest

    ; Each text gets a fifth of the line, without the four spaces in between.
    GetWidth:
    LD A,[LineLength]
    SUB 4
    JR C,EraseRest
    LD B,$FF
    Divide:
    SUB 5
    INC B
    JR NC,Divide
    JR Z,EraseRest
    LD C,5
    NextKey:
    PUSH BC
    LD C,$0F
    NextCharacter:
    LD A,[DE]
    AND A
    JR Z,Pad
    CP $21
    JR C,AsSpace
    CALL IsSingleByte
    JR C,Show

    ; A kanji needs two columns, and a proper second byte.
    LD A,B
    DEC A
    JR Z,AsSpace
    INC DE
    LD A,[DE]
    DEC DE
    CALL IsNotSecondByte
    JR C,BadKanji
    LD A,[DE]
    CALL DrawAndMove
    INC DE
    DEC C
    DEC B
    LD A,[DE]
    JR Show
    Pad:
    CALL DrawSpace
    DJNZ Pad
    JR KeyDone
    AsSpace:
    LD A,$20
    Show:
    CALL DrawAndMove
    INC DE
    DEC C
    DJNZ NextCharacter

    ; A space comes after each but the last.
    KeyDone:
    EX [SP],HL
    LD A,L
    EX [SP],HL
    DEC A
    CALL NZ,DrawSpace
    INC DE
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    POP BC
    DEC C
    JR NZ,NextKey
    EraseRest:
    CALL EraseToEdge
    POP HL
    RET
    BadKanji:
    CALL DrawSpace
    INC DE
    DEC C
    DEC B
    JR AsSpace
.endproc

;; Draws a space, and moves on.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   H = the next column
;; Keeps: BC, DE, L
.proc DrawSpace
    LD A,$20
.endproc

;; Draws a character or half of a kanji, without keeping it, and moves on.
;; In:    A = the character, H = the column, L = the row, IX = the driver's work
;; Out:   H = the next column
;; Keeps: BC, DE, L
.proc DrawAndMove
    PUSH BC
    LD C,A
    CALL DrawHalf
    POP BC
    INC H
    RET
.endproc

;; Copies the first 40 characters kept for a line, or fewer if it is shorter, to <LineWork>.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
.proc ReadFirstHalf
    PUSH HL
    LD H,1
    LD A,[LineLength]
    CP $29
    JR C,ReadSecondHalf::Read
    LD A,$28
    JR ReadSecondHalf::Read
.endproc

;; Copies the rest of the characters kept for a line to <LineWork>, if it is longer than 40.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
.proc ReadSecondHalf
    LD A,[LineLength]
    CP $29
    RET C
    PUSH HL
    LD H,$29
    SUB $28
    Read:
    CALL ReadText
    POP HL
    RET
.endproc

;; Copies characters kept for the screen to <LineWork>.
;; In:    H = the column, L = the row, A = how many, IX = the driver's work
.proc ReadText
    LD C,A
    CALL GetTextAddress
    LD B,0
    LD DE,LineWork
    LD A,[Bios::Version + 2]
    AND A
    JP Z,Bios::CopyFromVram

    ; Two parts if it goes over a boundary of 256.
    LD A,L
    NEG
    JR Z,ReadPart
    CP C
    JR NC,ReadPart
    PUSH HL
    PUSH BC
    LD C,A
    CALL ReadPart
    POP BC
    POP HL
    CALL NextTextPart
.endproc

;; Copies video RAM to memory.
;; In:    HL = the address in video RAM, DE = the memory, C = how many
;; Out:   DE = the memory after it
.proc ReadPart
    PUSH BC
    CALL StartVramRead
    POP HL
    LD B,L
    EX DE,HL
    NextByte:
    INI
    JP NZ,NextByte
    EX DE,HL
    RET
.endproc

;; Puts what <ReadFirstHalf> read in a line.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
.proc WriteFirstHalf
    PUSH HL
    LD H,1
    LD A,[LineLength]
    CP $29
    JR C,WriteSecondHalf::Write
    LD A,$28
    JR WriteSecondHalf::Write
.endproc

;; Puts what <ReadSecondHalf> read in a line.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
.proc WriteSecondHalf
    LD A,[LineLength]
    CP $29
    RET C
    PUSH HL
    LD H,$29
    SUB $28
    Write:
    CALL WriteText
    POP HL
    RET
.endproc

;; Copies <LineWork> to the characters kept for the screen.
;; In:    H = the column, L = the row, A = how many, IX = the driver's work
.proc WriteText
    LD C,A
    CALL GetTextAddress
    EX DE,HL
    LD B,0
    LD HL,LineWork
    LD A,[Bios::Version + 2]
    AND A
    JP Z,Bios::CopyToVram
    EX DE,HL
    LD A,L
    NEG
    JR Z,WritePart
    CP C
    JR NC,WritePart
    PUSH HL
    PUSH BC
    LD C,A
    CALL WritePart
    POP BC
    POP HL
    CALL NextTextPart
.endproc

;; Copies memory to video RAM.
;; In:    HL = the address in video RAM, DE = the memory, C = how many
;; Out:   DE = the memory after it
.proc WritePart
    PUSH BC
    CALL StartVramWrite
    POP HL
    LD B,L
    EX DE,HL
    NextByte:
    OUTI
    JP NZ,NextByte
    EX DE,HL
    RET
.endproc

;; Gets the address in video RAM where a character of the screen is kept, in lines of 40, or of 80 in SCREEN 6 and 7 and
;; 16 in SCREEN 3. They are after the picture: at $1E20 in SCREEN 2, $0B00 in SCREEN 3, $6A00 in SCREEN 5 and 6, and
;; $D400 in SCREEN 7 and 8. In SCREEN 4 the first three lines are at $1B00, and the others in their place after $1E08.
;;
;; From SCREEN 5 on the picture moves by the video chip's register 23, so they move along.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   HL = the address, DE = the column from 0
;; Keeps: BC
.proc GetTextAddress
    PUSH BC
    LD E,H
    LD D,0
    DEC E
    LD H,D
    DEC L
    LD A,L
    ADD A,A
    ADD A,A
    ADD A,A
    LD L,A
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 2
    LD BC,$0B00
    JR Z,Screen3
    LD C,L
    LD B,H
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    LD BC,$1E20
    DEC A
    JR Z,Add
    SUB 2
    JR Z,Screen4
    DEC A
    LD BC,$6A00
    JR Z,AddPlace
    CP 3
    LD BC,$D400
    JR Z,AddPlace
    ADD HL,HL
    DEC A
    JR NZ,AddPlace
    LD BC,$6A00
    AddPlace:
    ADD HL,DE
    ADD HL,BC
    LD A,[VdpRegister23]

    ; 128 bytes for each line of dots, or 256 in SCREEN 7 and 8.
    LD C,0
    LD B,A
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 6
    JR NC,AddStart
    SRL B
    RR C
    ADD HL,BC
    RES 7,H
    POP BC
    RET
    Screen3:
    ADD HL,HL
    Add:
    ADD HL,DE
    AddStart:
    ADD HL,BC
    POP BC
    RET
    Screen4:
    LD A,H
    AND A
    LD BC,$1E08
    JR NZ,Add
    LD A,L
    CP $78
    JR NC,Add
    LD BC,$1B00
    JR Add
.endproc

;; Gets what <LineEnds> says of a line.
;; In:    L = the row
;; Out:   zero = set if the line goes on in the next, DE = the address of its byte
;; Keeps: BC, HL
.proc GetLineEnd
    PUSH HL
    LD DE,LineEnds - 1
    LD H,0
    ADD HL,DE
    LD A,[HL]
    EX DE,HL
    POP HL
    AND A
    RET
.endproc

;; Marks in <LineEnds> that a line ends there.
;; In:    L = the row
;; Keeps: BC, HL
.proc MarkLineEnd
    .byte $3E                           ; `LD A,n`: $AF, the next instruction, is what goes in
.endproc

;; Marks in <LineEnds> that a line goes on in the next.
;; In:    L = the row
;; Keeps: BC, HL
.proc MarkLineGoesOn
    XOR A
.endproc

;; Puts a line's byte in <LineEnds>.
;; In:    A = the byte, L = the row
;; Keeps: AF, BC, HL
.proc PutLineEnd
    PUSH AF
    CALL GetLineEnd
    POP AF
    LD [DE],A
    RET
.endproc

;; Gets the number of lines, without the one of the function keys' texts.
;; Out:   A = the lines
;; Keeps: BC, DE, HL
.proc GetRows
    LD A,[FunctionKeysShown]
    PUSH HL
    LD HL,ScreenLines
    ADD A,[HL]                          ; <FunctionKeysShown> is 0, or $FF for one less
    POP HL
    RET
.endproc

;; Reads a character kept for the screen. After it, the video chip is ready to read the next.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   A/C = the character
;; Keeps: DE, HL
.proc ReadCharacter
    PUSH DE
    PUSH HL
    CALL GetTextAddress
    LD A,[Bios::Version + 2]
    AND A
    JR Z,Msx1
    CALL StartVramRead
    IN A,[C]
    LD C,A
    POP HL
    POP DE
    RET
    Msx1:
    CALL Bios::ReadVram
    LD C,A
    POP HL
    POP DE
    RET
.endproc

;; Keeps a character for the screen, and draws it. A kanji is drawn with its second half.
;; In:    C = the character, H = the column, L = the row, IX = the driver's work
;; Keeps: DE, HL
.proc DrawCharacter
    PUSH DE
    PUSH HL
    CALL GetTextAddress
    LD A,[Bios::Version + 2]
    AND A
    JR Z,Msx1
    LD B,C
    CALL StartVramWrite
    OUT [C],B
    LD C,B
    JR Draw
    Msx1:
    LD A,C
    CALL Bios::WriteVram
    Draw:
    POP HL
    CALL DrawHalf
    POP DE
    RET
.endproc

;; Gets the video chip of an MSX2 ready to read video RAM.
;; In:    HL = the address, in the first 64K
;; Out:   C = the port to read at
;; Keeps: B, DE, L
.proc StartVramRead
    LD A,[Bios::VdpReadPort]
    LD C,A
    LD A,H
    RES 6,H
    JR StartVramWrite::PutAddress
.endproc

;; Gets the video chip of an MSX2 ready to write to video RAM.
;; In:    HL = the address, in the first 64K
;; Out:   C = the port to write at
;; Keeps: B, DE, L
.proc StartVramWrite
    LD A,[Bios::VdpReadPort]
    LD C,A
    LD A,H
    SET 6,H

    ; The two high bits go to register 14.
    PutAddress:
    RES 7,H
    RLCA
    RLCA
    AND 3
    INC C
    DI
    OUT [C],A
    LD A,$8E
    OUT [C],A
    OUT [C],L
    .if MODEL = MODEL_FSA1WX
    EI
    OUT [C],H
    .else
    OUT [C],H
    EI
    .endif
    DEC C
    RET
.endproc
