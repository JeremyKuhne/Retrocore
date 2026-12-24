; retrocore: style=strict
;; TOS: THE TEXT SCREEN
;;
;; The characters that the BIOS writes to the screen, with the VT52's control characters and escape sequences, and the
;; VDI's escape functions for the same. A4 has the address of <TextFlags> in all of it, and the variables around it are
;; reached from there. Rows and columns count from 0. Tos.asm describes the system as a whole.

;; The VDI's function 5: the text screen, by the number in <ControlArray::SUBFUNCTION>. The functions 0 to 19 are in
;; <EscapeRoutines>, $65 is here, $66 is <SetTextFontOf>, and all others do nothing.
.proc Escape
    lea [TextFlags],a4
    movea.l [CallControl - TextFlags,a4],a0
    move.w [ControlArray::SUBFUNCTION,a0],d0
    cmp.w #19,d0
    bhi EscapeByNumber
    add.w d0,d0
    move.w [EscapeRoutines,pc,d0.w],d0
    jmp [EscapeRoutines,pc,d0.w]
.endproc

;; The routines of the escape functions 0 to 19, as distances from here.
EscapeRoutines:
    .dbyt GetTextSize::Return - EscapeRoutines
    .dbyt GetTextSize - EscapeRoutines
    .dbyt EndText - EscapeRoutines
    .dbyt StartText - EscapeRoutines
    .dbyt MoveUp - EscapeRoutines
    .dbyt MoveDown - EscapeRoutines
    .dbyt MoveRight - EscapeRoutines
    .dbyt MoveLeft - EscapeRoutines
    .dbyt MoveHome - EscapeRoutines
    .dbyt ClearToEnd - EscapeRoutines
    .dbyt ClearRowToEnd - EscapeRoutines
    .dbyt MoveTo - EscapeRoutines
    .dbyt WriteWords - EscapeRoutines
    .dbyt SetReverse - EscapeRoutines
    .dbyt ClearReverse - EscapeRoutines
    .dbyt GetCursorPlace - EscapeRoutines
    .dbyt HasMouse - EscapeRoutines
    .dbyt CopyScreen - EscapeRoutines
    .dbyt ShowPointerNow - EscapeRoutines
    .dbyt HidePointerToo - EscapeRoutines

;; The escape functions from 20 on: $65 sets the text screen's first line, $66 its font.
;; In: d0 = the function's number
.proc EscapeByNumber
    cmp.w #ESCAPE_SET_OFFSET,d0
    beq SetOffset
    cmp.w #ESCAPE_SET_FONT,d0
    beq.w SetTextFontOf
    rts

    ; The text screen moves down by the lines in the first word. The cursor's place changes only when it is next set,
    ; and the routines that scroll and clear, and the way to the next row after the last column, go from the screen's
    ; start all the same.
    SetOffset:
    bsr.w HideCursor
    movea.l [IntegerInput - TextFlags,a4],a0
    move.w [a0],d0
    mulu [FormBytes - TextFlags,a4],d0
    move.w d0,[TextOffset - TextFlags,a4]
    bra.w ShowCursorAgain
.endproc

;; The BIOS's device 5: writes a character to the screen. A control character is drawn like any other.
;; In: a7 = the stack, with the return address, the device's number and the character, words
.proc WriteScreenRaw
    move.w [6,a7],d1
    and.w #$FF,d1
    bra.w DrawScreenCharacter
.endproc

;; The BIOS's device 2: writes a character to the screen, and acts on control characters and escape sequences.
;; In: a7 = the stack, with the return address, the device's number and the character, words
.proc WriteScreenCharacter
    move.w [6,a7],d1
    ; It goes on in <WriteWithSequences>.
.endproc

;; Writes a character to the screen, and acts on control characters and escape sequences: what a character does depends
;; on the routine in <ConsoleState>.
;; In: d1 = the character, whose high byte doesn't count
.proc WriteWithSequences
    lea [TextFlags],a4
    and.w #$FF,d1
    movea.l [ConsoleState],a0
    jmp [a0]
.endproc

;; <ConsoleState> between two sequences: a character from the blank on is drawn, a control character acts.
;; In: d1 = the character; a4 = <TextFlags>
.proc TakeAnyCharacter
    cmp.w #' ',d1
    bge.w DrawScreenCharacter
    cmp.b #ESCAPE,d1
    bne TestControl
    lea [TakeEscape,pc],a0
    bra TakeEscape::SetState
    TestControl:
    subq.w #BELL,d1
    bmi TakeEscape::Return
    cmp.w #6,d1
    bgt TakeEscape::Return
    add.w d1,d1
    move.w [ControlRoutines,pc,d1.w],d1
    jmp [ControlRoutines,pc,d1.w]
.endproc

;; The routines of the control characters 7 to 13, as distances from here.
ControlRoutines:
    .dbyt RingScreenBell - ControlRoutines
    .dbyt MoveLeft - ControlRoutines
    .dbyt GoToTab - ControlRoutines
    .dbyt GoToNextRow - ControlRoutines
    .dbyt GoToNextRow - ControlRoutines
    .dbyt GoToNextRow - ControlRoutines
    .dbyt GoToRowStart - ControlRoutines

;; Sounds the bell: Control-G.
.proc RingScreenBell
    bra.w RingBell
.endproc

;; Moves the cursor to the next column that divides by 8. In the last eight columns that is the last one.
.proc GoToTab
    move.w [CursorColumn - TextFlags,a4],d0
    andi.w #~7 & $FFFF,d0
    addq.w #8,d0
    move.w [CursorRow - TextFlags,a4],d1
    bra.w PlaceCursor
.endproc

;; <ConsoleState> after ESC: the letter says what to do. The sequences are over with it but for ESC Y, b and c. Letters
;; without a meaning do nothing.
;; In: d1 = the letter; a4 = <TextFlags>
.proc TakeEscape
    lea [TakeAnyCharacter,pc],a0
    bsr SetState
    sub.w #'A',d1
    bmi Return
    cmp.w #'M' - 'A',d1
    .if TOS_VERSION < $104
    ble ActOnLetter
    .else
    ble.w ActOnLetter
    .endif
    cmp.w #'Y' - 'A',d1
    bne TakeSmallLetter
    lea [TakeRow,pc],a0
    SetState:
    move.l a0,[ConsoleState]
    Return:
    rts
.endproc

;; <ConsoleState> after ESC Y: the row and a blank's code. A row past the last is the last, up to TOS 1.02 by
;; <PlaceCursor>.
;; In: d1 = the character; a4 = <TextFlags>
.proc TakeRow
    sub.w #' ',d1
    .if TOS_VERSION >= $104
    cmp.w [LastRow - TextFlags,a4],d1
    bls SetRow
    move.w [LastRow - TextFlags,a4],d1
    .endif
    SetRow:
    move.w d1,[AskedRow]
    lea [TakeColumn,pc],a0
    bra TakeEscape::SetState
.endproc

;; <ConsoleState> after ESC Y and the row: the column and a blank's code. A column past the last is the last, up to TOS
;; 1.02 by <PlaceCursor>.
;; In: d1 = the character; a4 = <TextFlags>
.proc TakeColumn
    sub.w #' ',d1
    .if TOS_VERSION >= $104
    cmp.w [LastColumn - TextFlags,a4],d1
    bls SetColumn
    move.w [LastColumn - TextFlags,a4],d1
    .endif
    SetColumn:
    move.w d1,d0
    move.w [AskedRow],d1
    bsr.w PlaceCursor
    lea [TakeAnyCharacter,pc],a0
    bra TakeEscape::SetState
.endproc

;; ESC b: the next character has the color.
.proc AskTextColor
    lea [TakeTextColor,pc],a0
    bra TakeEscape::SetState
.endproc

;; <ConsoleState> after ESC b: the color of the characters from here on, and a blank's code. Bits that the screen has no
;; planes for don't count.
;; In: d1 = the character; a4 = <TextFlags>
.proc TakeTextColor
    sub.w #' ',d1
    move.w d1,[TextColor - TextFlags,a4]
    lea [TakeAnyCharacter,pc],a0
    bra TakeEscape::SetState
.endproc

;; ESC c: the next character has the background's color.
.proc AskBackColor
    lea [TakeBackColor,pc],a0
    bra TakeEscape::SetState
.endproc

;; <ConsoleState> after ESC c: the color of the background from here on, and a blank's code.
;; In: d1 = the character; a4 = <TextFlags>
.proc TakeBackColor
    sub.w #' ',d1
    move.w d1,[TextBackColor - TextFlags,a4]
    lea [TakeAnyCharacter,pc],a0
    bra TakeEscape::SetState
.endproc

;; ESC and what comes after `M`: the small letters `b` to `w`.
;; In: d1 = the letter, counted from `A`; a0 = <TakeAnyCharacter>
.proc TakeSmallLetter
    sub.w #'b' - 'A',d1
    bmi TakeEscape::SetState
    cmp.w #'w' - 'b',d1
    ble ActOnSmallLetter
    rts
.endproc

;; ESC and a letter from `A` to `M`.
;; In: d1 = the letter, counted from `A`
.proc ActOnLetter
    add.w d1,d1
    move.w [LetterRoutines,pc,d1.w],d1
    jmp [LetterRoutines,pc,d1.w]
.endproc

;; ESC and a letter from `b` to `w`.
;; In: d1 = the letter, counted from `b`
.proc ActOnSmallLetter
    add.w d1,d1
    move.w [SmallLetterRoutines,pc,d1.w],d1
    jmp [SmallLetterRoutines,pc,d1.w]
.endproc

;; What ESC and `A` to `M` do, as distances from here.
LetterRoutines:
    .dbyt MoveUp - LetterRoutines
    .dbyt MoveDown - LetterRoutines
    .dbyt MoveRight - LetterRoutines
    .dbyt MoveLeft - LetterRoutines
    .dbyt ClearScreen - LetterRoutines
    .dbyt TakeEscape::Return - LetterRoutines & $FFFF
    .dbyt TakeEscape::Return - LetterRoutines & $FFFF
    .dbyt MoveHome - LetterRoutines
    .dbyt MoveUpOrScroll - LetterRoutines
    .dbyt ClearToEnd - LetterRoutines
    .dbyt ClearRowToEnd - LetterRoutines
    .dbyt InsertRow - LetterRoutines
    .dbyt DeleteRow - LetterRoutines

;; What ESC and `b` to `w` do, as distances from here.
SmallLetterRoutines:
    .dbyt AskTextColor - SmallLetterRoutines & $FFFF
    .dbyt AskBackColor - SmallLetterRoutines & $FFFF
    .dbyt ClearToCursor - SmallLetterRoutines
    .dbyt ShowCursorNow - SmallLetterRoutines
    .dbyt HideCursorNow - SmallLetterRoutines
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt SaveCursor - SmallLetterRoutines
    .dbyt RestoreCursor - SmallLetterRoutines
    .dbyt ClearRow - SmallLetterRoutines
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt ClearRowToCursor - SmallLetterRoutines
    .dbyt SetReverse - SmallLetterRoutines
    .dbyt ClearReverse - SmallLetterRoutines
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt TakeEscape::Return - SmallLetterRoutines & $FFFF
    .dbyt SetWrap - SmallLetterRoutines
    .dbyt ClearWrap - SmallLetterRoutines

;; The escape function 1: answers with the numbers of rows and columns.
.proc GetTextSize
    movea.l [CallControl - TextFlags,a4],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput - TextFlags,a4],a0
    move.w [LastColumn - TextFlags,a4],d0
    addq.w #1,d0
    move.w d0,[2,a0]
    move.w [LastRow - TextFlags,a4],d0
    addq.w #1,d0
    move.w d0,[a0]
    Return:
    rts
.endproc

;; The escape function 17: prints the screen, with the XBIOS's `Scrdmp`.
.proc CopyScreen
    move.w #SCREEN_DUMP_CALL,-[a7]
    trap #14
    addq.l #2,a7
    rts
.endproc

;; The escape function 3: clears the screen and shows the cursor, however often it was hidden.
.proc StartText
    bsr ClearScreen
    bra.w ShowCursorNow
.endproc

;; The escape function 2: hides the cursor and clears the screen.
.proc EndText
    bsr.w HideCursor
    ; It goes on in <ClearScreen>.
.endproc

;; ESC E: clears the screen, with the cursor in the first row and column.
.proc ClearScreen
    bsr MoveHome
    bra ClearToEnd
.endproc

;; The escape function 4 and ESC A: moves the cursor up. In the first row it stays.
.proc MoveUp
    move.w [CursorRow - TextFlags,a4],d1
    beq GetTextSize::Return
    Move:
    subq.w #1,d1
    move.w [CursorColumn - TextFlags,a4],d0
    bra.w PlaceCursor
.endproc

;; The escape function 5 and ESC B: moves the cursor down. In the last row it stays.
.proc MoveDown
    move.w [CursorRow - TextFlags,a4],d1
    cmp.w [LastRow - TextFlags,a4],d1
    beq GetTextSize::Return
    Move:
    addq.w #1,d1
    move.w [CursorColumn - TextFlags,a4],d0
    bra.w PlaceCursor
.endproc

;; The escape function 6 and ESC C: moves the cursor to the right. In the last column it stays.
.proc MoveRight
    move.w [CursorColumn - TextFlags,a4],d0
    cmp.w [LastColumn - TextFlags,a4],d0
    beq GetTextSize::Return
    addq.w #1,d0
    move.w [CursorRow - TextFlags,a4],d1
    bra.w PlaceCursor
.endproc

;; The escape function 7, ESC D and Control-H: moves the cursor to the left. In the first column it stays.
.proc MoveLeft
    move.w [CursorColumn - TextFlags,a4],d0
    beq GetTextSize::Return
    subq.w #1,d0
    move.w [CursorRow - TextFlags,a4],d1
    bra.w PlaceCursor
.endproc

;; The escape function 8 and ESC H: moves the cursor to the first row and column.
.proc MoveHome
    clr.w d0
    clr.w d1
    bra.w PlaceCursor
.endproc

;; The escape function 9 and ESC J: clears from the cursor to the end of the screen.
.proc ClearToEnd
    bsr ClearRowToEnd
    move.w [LastRow - TextFlags,a4],d3
    cmp.w d3,d1
    beq GetTextSize::Return
    clr.w d0
    addq.w #1,d1
    bra.w ClearCells
.endproc

;; The escape function 10 and ESC K: clears from the cursor to the end of its row.
;; Out: d1 = the cursor's row; d2 = the last column
.proc ClearRowToEnd
    move.w [CursorColumn - TextFlags,a4],d0
    move.w [CursorRow - TextFlags,a4],d1
    move.w [LastColumn - TextFlags,a4],d2
    move.w d1,d3
    bra.w ClearCells
.endproc

;; The escape function 11: moves the cursor to a row and a column, which count from 1 here.
.proc MoveTo
    movea.l [IntegerInput - TextFlags,a4],a0
    move.w [a0],d1
    subq.w #1,d1
    move.w [2,a0],d0
    subq.w #1,d0
    bra.w PlaceCursor
.endproc

;; The escape function 12: writes characters, which are words, with <WriteWithSequences>.
.proc WriteWords
    movea.l [CallControl - TextFlags,a4],a0
    move.w [ControlArray::INPUT_WORDS,a0],d0
    movea.l [IntegerInput - TextFlags,a4],a0
    bra Count
    RepeatDoWriteWithSequences:
    move.w [a0]+,d1
    movem.l d0/a0,-[a7]
    bsr.w WriteWithSequences
    movem.l [a7]+,d0/a0
    Count:
    dbf d0,RepeatDoWriteWithSequences
    rts
.endproc

;; The escape function 13 and ESC p: draws characters with the color and the background exchanged from here on.
.proc SetReverse
    bset #TextFlag::IS_REVERSED,[a4]
    rts
.endproc

;; The escape function 14 and ESC q: draws characters as usual again.
.proc ClearReverse
    bclr #TextFlag::IS_REVERSED,[a4]
    rts
.endproc

;; The escape function 15: answers with the cursor's row and column, which count from 1 here.
.proc GetCursorPlace
    movea.l [CallControl - TextFlags,a4],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput - TextFlags,a4],a0
    move.w [CursorRow - TextFlags,a4],d0
    addq.w #1,d0
    move.w d0,[a0]+
    move.w [CursorColumn - TextFlags,a4],d0
    addq.w #1,d0
    move.w d0,[a0]
    rts
.endproc

;; The escape function 16: answers that there is a mouse.
.proc HasMouse
    moveq #1,d0
    movea.l [CallControl - TextFlags,a4],a0
    move.w d0,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput - TextFlags,a4],a0
    move.w d0,[a0]
    rts
.endproc

;; The escape function 18: shows the mouse's pointer, however often it was hidden. The place that the call gives doesn't
;; count.
.proc ShowPointerNow
    movea.l [IntegerInput - TextFlags,a4],a0
    clr.w [a0]
    jmp [ShowPointerCall]
.endproc

;; The escape function 19: hides the mouse's pointer.
.proc HidePointerToo
    jmp [HidePointerCall]
.endproc

;; ESC I: moves the cursor up. In the first row, the screen scrolls down instead.
.proc MoveUpOrScroll
    move.w [CursorRow - TextFlags,a4],d1
    bne.w MoveUp::Move
    bsr.w HideCursor
    bsr.w ScrollDown
    bra ShowCursorAgain
.endproc

;; ESC L: moves the cursor's row and those below it down, and clears it. The cursor goes to its first column.
.proc InsertRow
    bsr HideCursor
    move.w [CursorRow - TextFlags,a4],d1
    bsr.w ScrollDown
    GoToStart:
    clr.w d0
    move.w [CursorRow - TextFlags,a4],d1
    bsr.w PlaceCursor
    bra ShowCursorAgain
.endproc

;; ESC M: moves the rows below the cursor's up over it, and clears the last. The cursor goes to the first column.
.proc DeleteRow
    bsr HideCursor
    move.w [CursorRow - TextFlags,a4],d1
    bsr.w ScrollUp
    bra InsertRow::GoToStart
.endproc

;; ESC d: clears from the start of the screen up to the cursor, whose cell is cleared as well.
.proc ClearToCursor
    move.w [CursorRow - TextFlags,a4],d3
    beq.w ClearRowToCursor
    clr.w d0
    clr.w d1
    move.w [LastColumn - TextFlags,a4],d2
    subq.w #1,d3
    bsr.w ClearCells
    bra.w ClearRowToCursor
.endproc

;; Undoes one <HideCursor>: the cursor is back when nothing else hides it.
;; In: a4 = <TextFlags>
.proc ShowCursorAgain
    move.w [CursorHides - TextFlags,a4],d0
    beq Return
    subq.w #1,d0
    beq ShowCursorNow::Show
    move.w d0,[CursorHides - TextFlags,a4]
    Return:
    rts
.endproc

;; ESC e and `Cursconf`'s function 1: shows the cursor, however often it was hidden.
.proc ShowCursorNow
    lea [TextFlags],a4
    tst.w [CursorHides - TextFlags,a4]
    beq SaveCursor::Return
    Show:
    move.w #1,[CursorHides - TextFlags,a4]
    movea.l [CursorPlace - TextFlags,a4],a1
    bra.w DrawScreenCharacter::ShowAgain
.endproc

;; ESC f and `Cursconf`'s function 0: hides the cursor.
.proc HideCursorNow
    lea [TextFlags],a4
    ; It goes on in <HideCursor>.
.endproc

;; Hides the cursor once more: it takes as many calls of <ShowCursorAgain> to have it back.
;; In: a4 = <TextFlags>
.proc HideCursor
    addq.w #1,[CursorHides - TextFlags,a4]
    bclr #TextFlag::IS_DRAWN,[a4]
    beq SaveCursor::Return
    movea.l [CursorPlace - TextFlags,a4],a1
    bra.w InvertCell
.endproc

;; ESC j: keeps the cursor's place for ESC k.
.proc SaveCursor
    bset #TextFlag::HAS_SAVED,[a4]
    move.l [CursorColumn - TextFlags,a4],[SavedColumn - TextFlags,a4]
    Return:
    rts
.endproc

;; ESC k: moves the cursor to the place that ESC j has kept, once, and without one to the first row and column.
.proc RestoreCursor
    bclr #TextFlag::HAS_SAVED,[a4]
    beq.w MoveHome
    move.w [SavedColumn - TextFlags,a4],d0
    move.w [SavedRow - TextFlags,a4],d1
    bra.w PlaceCursor
.endproc

;; ESC l: clears the cursor's row, and moves the cursor to its start. A hidden cursor goes to a wrong column: the number
;; of times that it is hidden.
.proc ClearRow
    clr.w d0
    move.w [CursorRow - TextFlags,a4],d1
    move.w [LastColumn - TextFlags,a4],d2
    move.w d1,d3
    bsr ClearCells
    bra.w PlaceCursor
.endproc

;; ESC o: clears from the start of the cursor's row to the cursor, whose cell is cleared as well.
.proc ClearRowToCursor
    clr.w d0
    move.w [CursorRow - TextFlags,a4],d1
    move.w [CursorColumn - TextFlags,a4],d2
    move.w d1,d3
    ; It goes on in <ClearCells>.
.endproc

;; Clears a rectangle of the text screen to the background's color, with the cursor hidden meanwhile.
;; In: d0 = its first column; d1 = its first row; d2 = its last column; d3 = its last row; a4 = <TextFlags>
.proc ClearCells
    bsr HideCursor
    bsr.w ClearCellsBetween
    bra.w ShowCursorAgain
.endproc

;; ESC v: a character after the last column goes to the next row from here on.
.proc SetWrap
    bset #TextFlag::WRAPS,[a4]
    rts
.endproc

;; ESC w: a character after the last column takes the place of the last one from here on.
.proc ClearWrap
    bclr #TextFlag::WRAPS,[a4]
    rts
.endproc

;; Control-M: moves the cursor to the first column.
.proc GoToRowStart
    clr.w d0
    move.w [CursorRow - TextFlags,a4],d1
    bra.w PlaceCursor
.endproc

;; Control-J, K and L: moves the cursor down. In the last row, the screen scrolls up instead.
.proc GoToNextRow
    move.w [CursorRow - TextFlags,a4],d1
    cmp.w [LastRow - TextFlags,a4],d1
    bne.w MoveDown::Move
    bsr HideCursor
    clr.w d1
    bsr.w ScrollUp
    bra.w ShowCursorAgain
.endproc

;; Runs at each vertical blanking, and changes the cursor when its time has come. A cursor that doesn't blink is only
;; drawn if it isn't.
.proc BlinkCursor
    lea [TextFlags],a4
    tst.w [CursorHides - TextFlags,a4]
    bne Return
    subq.b #1,[BlinkCount - TextFlags,a4]
    bne Return
    move.b [BlinkPeriod - TextFlags,a4],[BlinkCount - TextFlags,a4]
    btst #TextFlag::BLINKS,[a4]
    beq DrawIfGone

    ; It blinks: it is there now if it wasn't, and gone if it was.
    bchg #TextFlag::IS_DRAWN,[a4]
    Invert:
    movea.l [CursorPlace - TextFlags,a4],a1
    bra.w InvertCell
    DrawIfGone:
    bset #TextFlag::IS_DRAWN,[a4]
    beq Invert
    Return:
    rts
.endproc

;; The XBIOS call `Cursconf`: hides and shows the text cursor, and sets how it blinks. A function above 7 does nothing.
;; In: a7 = the stack, with the return address, the function's number and its value, words
;; Out: d0 = what the functions 5 and 7 answer
.proc SetCursor
    .enum Frame
        FUNCTION = 4
    .endenum
    lea [TextFlags],a4
    move.w [Frame::FUNCTION,a7],d0
    cmp.w #7,d0
    bhi BlinkCursor::Return
    add.w d0,d0
    move.w [CursorRoutines,pc,d0.w],d0
    jmp [CursorRoutines,pc,d0.w]
.endproc

;; `Cursconf`'s functions 0 to 7, as distances from here.
CursorRoutines:
    .dbyt HideCursorNow - CursorRoutines & $FFFF
    .dbyt ShowCursorNow - CursorRoutines & $FFFF
    .dbyt StartBlinking - CursorRoutines
    .dbyt StopBlinking - CursorRoutines
    .dbyt SetBlinkPeriod - CursorRoutines
    .dbyt GetBlinkPeriod - CursorRoutines
    .dbyt SetCursorDelay - CursorRoutines
    .dbyt GetCursorDelay - CursorRoutines

;; `Cursconf`'s function 2: the cursor blinks from here on.
.proc StartBlinking
    bset #TextFlag::BLINKS,[a4]
    rts
.endproc

;; `Cursconf`'s function 3: the cursor stays from here on.
.proc StopBlinking
    bclr #TextFlag::BLINKS,[a4]
    rts
.endproc

;; `Cursconf`'s function 4: sets how many vertical blankings lie between two changes of the cursor.
.proc SetBlinkPeriod
    .enum Frame
        VALUE = 6
    .endenum
    move.b [Frame::VALUE + 1,a7],[BlinkPeriod - TextFlags,a4]
    rts
.endproc

;; `Cursconf`'s function 5: answers what function 4 sets.
;; Out: d0 = the vertical blankings between two changes of the cursor
.proc GetBlinkPeriod
    moveq #0,d0
    move.b [BlinkPeriod - TextFlags,a4],d0
    rts
.endproc

;; `Cursconf`'s function 6: sets <CursorDelay>.
.proc SetCursorDelay
    .enum Frame
        VALUE = 6
    .endenum
    move.b [Frame::VALUE + 1,a7],d0
    move.b d0,[CursorDelay - TextFlags,a4]
    rts
.endproc

;; `Cursconf`'s function 7: answers what function 6 sets.
;; Out: d0 = <CursorDelay>
.proc GetCursorDelay
    moveq #0,d0
    move.b [CursorDelay - TextFlags,a4],d0
    rts
.endproc

;; Draws a character at the cursor's place, and moves the cursor on. After the last column it stays there, or with
;; <TextFlag::WRAPS> goes to the next row, for which the screen scrolls up at its end. A character that the font hasn't
;; got does nothing.
;; In: d1 = the character, a word
.proc DrawScreenCharacter
    ; D0: the column. D1: the row. A1: the address on the screen.
    lea [TextFlags],a4
    cmp.w [TextFontFirst - TextFlags,a4],d1
    bcs.w Return
    cmp.w [TextFontLast - TextFlags,a4],d1
    bhi.w Return
    movea.l [TextFontPlaces - TextFlags,a4],a0
    add.w d1,d1
    move.w [0,a0,d1.w],d1
    lsr.w #3,d1
    movea.l [TextFontData - TextFlags,a4],a0
    adda.w d1,a0
    movea.l [CursorPlace - TextFlags,a4],a1
    move.w [TextColor - TextFlags,a4],d6
    move.w [TextBackColor - TextFlags,a4],d7
    btst #TextFlag::IS_REVERSED,[a4]
    beq Draw
    exg d6,d7

    ; The cursor is gone for the character, and doesn't blink while it is drawn.
    Draw:
    addq.w #1,[CursorHides - TextFlags,a4]
    bclr #TextFlag::IS_DRAWN,[a4]
    movea.l [DrawCharacterRoutine - TextFlags,a4],a5
    jsr [a5]

    ; The cursor's next place.
    move.w [CursorColumn - TextFlags,a4],d0
    move.w [CursorRow - TextFlags,a4],d1
    cmp.w [LastColumn - TextFlags,a4],d0
    blt NextColumn
    btst #TextFlag::WRAPS,[a4]
    beq ShowAgain
    clr.w d0
    move.w [RowBytes - TextFlags,a4],d2
    movea.l [_v_bas_ad],a1
    cmp.w [LastRow - TextFlags,a4],d1
    blt NextRow

    ; The last row is full: the screen scrolls, and the cursor goes to the start of the last row.
    move.w d1,[CursorRow - TextFlags,a4]
    mulu d2,d1
    adda.l d1,a1
    clr.w d1
    pea [SetColumn,pc]
    bra.w ScrollUp

    ; The start of the next row, which would be further on with an offset in <TextOffset>.
    NextRow:
    addq.w #1,d1
    mulu d1,d2
    adda.l d2,a1
    bra SetRow

    ; The next column is the next byte in the same word, or the first of the word after all planes.
    NextColumn:
    addq.w #1,a1
    addq.w #1,d0
    btst #0,d0
    bne SetRow
    move.w [ScreenPlanes - TextFlags,a4],d2
    add.w d2,d2
    lea [-2,a1,d2.w],a1
    SetRow:
    move.w d1,[CursorRow - TextFlags,a4]
    SetColumn:
    move.w d0,[CursorColumn - TextFlags,a4]
    move.l a1,[CursorPlace - TextFlags,a4]

    ; With <CursorDelay> it comes back only then, and otherwise now, if nothing else hides it.
    ShowAgain:
    move.b [CursorDelay - TextFlags,a4],d6
    bne SetCount
    move.w [CursorHides - TextFlags,a4],d7
    subq.w #1,d7
    bne CountDown
    bsr.w InvertCell
    bset #TextFlag::IS_DRAWN,[a4]
    move.b [BlinkPeriod - TextFlags,a4],d6
    SetCount:
    move.b d6,[BlinkCount - TextFlags,a4]
    CountDown:
    subq.w #1,[CursorHides - TextFlags,a4]
    Return:
    rts
.endproc

;; Draws a character of the text screen with the blitter: byte by byte in each plane, as the font has a byte for each
;; line. The blitter moves the byte to the right half of its word or to the left one.
;; In: d6 = the character's color; d7 = the background's color; a0 = the character's first byte; a1 = its address on the
;;   screen; a4 = <TextFlags>
.proc BlitCharacter
    ; D0: which halves of their words the two bytes are in: bit 1 for the source and bit 0 for the target, and then
    ; twice that.
    lea [BlitterControl & BUS_LINES],a5
    movea.l a1,a2
    moveq #1,d2
    move.w d2,[BlitterColumns - BlitterControl,a5]
    move.w a0,d0
    move.w a1,d1
    and.w d2,d0
    lsr.w #1,d1
    addx.w d0,d0
    add.w d0,d0
    move.w [CharacterMasks,pc,d0.w],[BlitterFirstMask - BlitterControl,a5]
    move.w [CharacterSteps,pc,d0.w],[BlitterSourceStep - BlitterControl,a5]
    move.w [CharacterSkews,pc,d0.w],d0
    move.w [TextFontWidth - TextFlags,a4],[BlitterSourceSkip - BlitterControl,a5]
    move.w [FormBytes - TextFlags,a4],[BlitterTargetSkip - BlitterControl,a5]
    move.w [CellHeight - TextFlags,a4],d1
    move.w [ScreenPlanes - TextFlags,a4],d2
    subq.w #1,d2
    moveq #7,d4
    NextPlane:
    move.l a0,[BlitterSource - BlitterControl,a5]
    move.l a2,[BlitterTarget - BlitterControl,a5]
    move.w d1,[BlitterLines - BlitterControl,a5]
    clr.w d3
    lsr.w #1,d6
    addx.w d3,d3
    lsr.w #1,d7
    addx.w d3,d3
    add.w d3,d3
    move.w [CharacterRules,pc,d3.w],[BlitterInput - BlitterControl,a5]
    move.w d0,[a5]
    addq.l #2,a2
    Wait:
    tst.w [a5]
    bmi Wait
    dbf d2,NextPlane
    rts
.endproc

;; For the place of the source's byte and of the target's, right halves being 1, the bits to write.
CharacterMasks:
    .dbyt $FF00, $00FF, $FF00, $00FF

;; For the same, <BlitterSourceStep>. Each line has one word, so it isn't used but for its sign.
CharacterSteps:
    .dbyt 0, 0, $FFFF, 0

;; For the same, the value for <BlitterControl> and <BlitterSkew>: the blitter keeps the bus, and moves the source by 8
;; bits when the halves differ.
CharacterSkews:
    .dbyt BLITTER_GO | BLITTER_KEEPS_BUS, BLITTER_GO | BLITTER_KEEPS_BUS | 8
    .dbyt BLITTER_GO | BLITTER_KEEPS_BUS | 8, BLITTER_GO | BLITTER_KEEPS_BUS

;; For the plane's bits of the color and of the background, the value for <BlitterInput> and <BlitterRule>.
CharacterRules:
    .dbyt BLITTER_SOURCE << 8 | LogicRules::CLEAR, BLITTER_SOURCE << 8 | LogicRules::COPY_INVERTED
    .dbyt BLITTER_SOURCE << 8 | LogicRules::COPY, BLITTER_SOURCE << 8 | LogicRules::SET

;; Moves the rows of the text screen from the one after a row on up by one, and clears the last.
;; In: d1 = the row that goes away; a4 = <TextFlags>
.proc ScrollUp
    movea.l [ScrollUpRoutine - TextFlags,a4],a5
    jmp [a5]
.endproc

;; <ScrollUp> with the blitter: each row of text is one of its lines.
;; In: d1 = the row that goes away; a4 = <TextFlags>
.proc BlitRowsUp
    lea [BlitterSourceStep & BUS_LINES],a5
    moveq #2,d6

    ; <BlitterSourceStep> and <BlitterSourceSkip>, both to the next word.
    move.w d6,[a5]+
    move.w d6,[a5]+
    move.w [RowBytes - TextFlags,a4],d5
    move.w d5,d4
    mulu d1,d4
    movea.l [_v_bas_ad],a2
    adda.l d4,a2
    lea [0,a2,d5.w],a3

    ; <BlitterSource>, the three masks, <BlitterTargetStep>, <BlitterTargetSkip> and <BlitterTarget>.
    move.l a3,[a5]+
    moveq #-1,d7
    move.l d7,[a5]+
    move.w d7,[a5]+
    move.w d6,[a5]+
    move.w d6,[a5]+
    move.l a2,[a5]+

    ; <BlitterColumns> and <BlitterLines>. In the last row there is nothing to move.
    asr.w #1,d5
    move.w [LastRow - TextFlags,a4],d3
    move.w d3,d2
    sub.w d1,d2
    ble ClearLast
    move.w d5,[a5]+
    movea.l a5,a3
    move.w d2,[a5]+
    move.w #BLITTER_SOURCE << 8 | LogicRules::COPY,[a5]+ ; <BlitterInput> and <BlitterRule>
    move.w #BLITTER_GO,d2
    move.w d2,[a5]

    ; The blitter gives the bus back every 64 cycles, and is started again at once.
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d4
    Wait:
    bset d4,[a5]
    nop
    bne Wait
    .else
    Wait:
    tas [a5]
    nop
    bmi Wait
    .endif
    ClearLast:
    clr.w d0
    move.w [LastColumn - TextFlags,a4],d2
    move.w d3,d1
    bra.w ClearCellsBetween
.endproc

;; Moves the rows of the text screen from a row on down by one, and clears that row.
;; In: d1 = the row to clear; a4 = <TextFlags>
.proc ScrollDown
    movea.l [ScrollDownRoutine - TextFlags,a4],a5
    jmp [a5]
.endproc

;; <ScrollDown> with the blitter, which goes from the end of the screen to its start.
;; In: d1 = the row to clear; a4 = <TextFlags>
.proc BlitRowsDown
    lea [BlitterSourceStep & BUS_LINES],a5
    moveq #-2,d6

    ; <BlitterSourceStep> is a word back, and <BlitterSourceSkip> 0, as each line reads one word more.
    move.w d6,[a5]+
    clr.w [a5]+
    move.w [RowBytes - TextFlags,a4],d5
    move.w d5,d4
    move.w [LastRow - TextFlags,a4],d3
    mulu d3,d4
    movea.l [_v_bas_ad],a3

    ; <BlitterSource>, the three masks, <BlitterTargetStep>, <BlitterTargetSkip> and <BlitterTarget>.
    lea [-2,a3,d4.l],a3
    move.l a3,[a5]+
    moveq #-1,d7
    move.l d7,[a5]+
    move.w d7,[a5]+
    move.w d6,[a5]+
    move.w d6,[a5]+
    lea [0,a3,d5.w],a2
    move.l a2,[a5]+

    ; <BlitterColumns> and <BlitterLines>.
    asr.w #1,d5
    sub.w d1,d3
    ble ClearFirst
    move.w d5,[a5]+
    movea.l a5,a3
    move.w d3,[a5]+
    move.w #BLITTER_SOURCE << 8 | LogicRules::COPY,[a5]+ ; <BlitterInput> and <BlitterRule>

    ; Going back, the blitter writes the word that it read before the last one, so it must read one ahead.
    move.w #BLITTER_GO | BLITTER_READ_AHEAD,[a5]
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d2
    Wait:
    bset d2,[a5]
    nop
    bne Wait
    .else
    Wait:
    tas [a5]
    nop
    bmi Wait
    .endif
    ClearFirst:
    clr.w d0
    move.w [LastColumn - TextFlags,a4],d2
    move.w d1,d3
    bra ClearCellsBetween
.endproc

;; For a rectangle of characters, the bits to write: those of the last word in the high word, and those of the first in
;; the low word. The number of a mask has 4 for an odd first column, 2 for an odd last one, and 1 for more than one
;; word.
CellMasks:
    Long $0000FF00
    Long $FF00FFFF
    Long $0000FFFF
    Long $FFFFFFFF
    Long $00000000
    Long $FF0000FF
    Long $000000FF
    Long $FFFF00FF

;; Clears a rectangle of the text screen to the background's color.
;; In: d0 = its first column; d1 = its first row; d2 = its last column; d3 = its last row; a4 = <TextFlags>
.proc ClearCellsBetween
    movea.l [ClearCellsRoutine - TextFlags,a4],a5
    jmp [a5]
.endproc

;; <ClearCellsBetween> with the blitter.
;; In: d0 = the first column; d1 = the first row; d2 = the last column; d3 = the last row; a4 = <TextFlags>
.proc BlitClearCells
    ; The masks, by the halves of their words that the rectangle starts and ends in and whether these are two words.
    lea [BlitterFirstMask & BUS_LINES],a5
    move.w d0,d4
    move.w d2,d5
    clr.w d6
    lsr.w #1,d4
    addx.w d6,d6
    lsr.w #1,d5
    addx.w d6,d6
    sub.w d4,d5
    sne d7
    add.b d7,d7
    roxl.w #3,d6
    move.l [CellMasks,pc,d6.w],d7
    move.w d7,[a5]+

    ; <BlitterMiddleMask>, and the other two. <BlitterTargetStep>, <BlitterTargetSkip> and <BlitterTarget> follow.
    ; <TextOffset> isn't added.
    move.w #$FFFF,[a5]+
    swap d7
    move.w d7,[a5]+
    move.w [RowBytes - TextFlags,a4],d7
    mulu d1,d7
    movea.l [_v_bas_ad],a2
    adda.l d7,a2
    move.w [ScreenPlanes - TextFlags,a4],d6
    move.w d6,d7
    add.w d7,d7
    move.w d7,[a5]+
    mulu d7,d4
    adda.w d4,a2
    move.w d5,d4
    mulu d7,d4
    neg.w d4
    add.w [FormBytes - TextFlags,a4],d4
    move.w d4,[a5]+
    move.l a2,[a5]+

    ; <BlitterColumns>. A3 is left at <BlitterLines>, and A5 at <BlitterControl>.
    addq.w #1,d5
    move.w d5,[a5]+
    movea.l a5,a3
    addq.l #4,a5
    move.w d3,d4
    sub.w d1,d4
    addq.w #1,d4
    mulu [CellHeight - TextFlags,a4],d4

    ; One plane after the other. The rule is 0 or 15 by the plane's bit of the color, whatever the source is.
    move.w #BLITTER_GO,d3
    subq.w #1,d6
    move.w [TextBackColor - TextFlags,a4],d7
    NextPlane:
    move.l a2,[BlitterTarget - BlitterControl,a5]
    move.w d4,[a3]
    lsr.w #1,d7
    scs [BlitterRule - BlitterControl,a5]
    move.w d3,[a5]
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d5
    Wait:
    bset d5,[a5]
    nop
    bne Wait
    .else
    Wait:
    tas [a5]
    nop
    bmi Wait
    .endif
    addq.l #2,a2
    dbf d6,NextPlane
    rts
.endproc

;; The address of a character's cell on the screen.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way; a4 = <TextFlags>
;; Out: d0 = the column; d1 = the row; a1 = the address
.proc GetCellAddress
    move.w [LastColumn - TextFlags,a4],d2
    cmp.w d0,d2
    bpl LimitRow
    move.w d2,d0
    LimitRow:
    move.w [LastRow - TextFlags,a4],d2
    cmp.w d1,d2
    bpl GetAddress
    move.w d2,d1
    GetAddress:
    move.w d1,d3
    mulu [RowBytes - TextFlags,a4],d3

    ; The columns come in pairs, which share the words of the planes. An odd one is in the words' right halves.
    move.w d0,d2
    bclr #0,d2
    sne d4
    mulu [ScreenPlanes - TextFlags,a4],d2
    add.b d4,d4
    addx.l d3,d2
    movea.l [_v_bas_ad],a1
    adda.w [TextOffset - TextFlags,a4],a1
    adda.l d2,a1
    rts
.endproc

;; Moves the cursor.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way; a4 = <TextFlags>
.proc PlaceCursor
    addq.w #1,[CursorHides - TextFlags,a4]
    bclr #TextFlag::IS_DRAWN,[a4]
    beq SetPlace
    movea.l [CursorPlace - TextFlags,a4],a1
    bsr InvertCell
    SetPlace:
    bsr GetCellAddress
    move.w d0,[CursorColumn - TextFlags,a4]
    move.w d1,[CursorRow - TextFlags,a4]
    move.l a1,[CursorPlace - TextFlags,a4]
    bra.w DrawScreenCharacter::ShowAgain
.endproc

;; Inverts a character's cell on the screen, which draws the cursor or takes it away.
;; In: a1 = the cell's address; a4 = <TextFlags>
.proc InvertCell
    move.w [FormBytes - TextFlags,a4],d4
    move.w [CellHeight - TextFlags,a4],d5
    subq.w #1,d5
    move.w [ScreenPlanes - TextFlags,a4],d7
    subq.w #1,d7
    NextPlane:
    movea.l a1,a2
    move.w d5,d6
    NextLine:
    not.b [a2]
    adda.w d4,a2
    dbf d6,NextLine
    addq.w #2,a1
    dbf d7,NextPlane
    rts
.endproc

;; The escape function $66: takes another font for the text screen. The first long of the call's words is its header's
;; address.
.proc SetTextFontOf
    movea.l [IntegerInput - TextFlags,a4],a0
    movea.l [a0],a0
    ; It goes on in <SetTextFont>.
.endproc

;; Has the text screen use a font, and counts the rows and columns that it then has. The characters must be 8 pixels
;; wide.
;; In: a0 = the font's header
.proc SetTextFont
    lea [TextFlags],a4
    move.w [FontHeader::HEIGHT,a0],d0
    move.w d0,[CellHeight - TextFlags,a4]
    move.w [FormBytes - TextFlags,a4],d1
    mulu d0,d1
    move.w d1,[RowBytes - TextFlags,a4]
    moveq #0,d1
    move.w [ScreenHeight - TextFlags,a4],d1
    divu d0,d1
    subq.w #1,d1
    move.w d1,[LastRow - TextFlags,a4]
    moveq #0,d1
    move.w [ScreenWidth - TextFlags,a4],d1
    divu [FontHeader::WIDEST_CELL,a0],d1
    subq.w #1,d1
    move.w d1,[LastColumn - TextFlags,a4]
    move.w [FontHeader::LINE_BYTES,a0],[TextFontWidth - TextFlags,a4]
    move.w [FontHeader::FIRST,a0],[TextFontFirst - TextFlags,a4]
    move.w [FontHeader::LAST,a0],[TextFontLast - TextFlags,a4]
    move.l [FontHeader::DATA,a0],[TextFontData - TextFlags,a4]
    move.l [FontHeader::PLACES,a0],[TextFontPlaces - TextFlags,a4]
    rts
.endproc
