; retrocore: style=strict
;; TOS 1.00: THE TEXT SCREEN
;;
;; What TOS 1.00 writes characters to the screen with: the VT52's control characters and escape sequences, and the VDI's
;; escape functions for the same. Rows and columns count from 0. Tos.Screen.asm has the routines of the later versions,
;; which use the blitter as well.

;; The VDI's function 5: the text screen, by the number in <ControlArray::SUBFUNCTION>. The functions 0 to 19 are in
;; <EscapeRoutines>, $65 is the screen's offset, $66 is <SetTextFontOf>, and all others do nothing.
.proc Escape
    movea.l [CallControl],a0
    move.w [ControlArray::SUBFUNCTION,a0],d0
    cmp.w #19,d0
    bhi EscapeByNumber
    asl.w #1,d0
    movea.w [EscapeRoutines,pc,d0.w],a0
    adda.l #NoEscape,a0
    jmp [a0]
.endproc

;; The routines of the escape functions 0 to 19, as distances from <NoEscape>.
EscapeRoutines:
    .dbyt NoEscape - NoEscape
    .dbyt GetTextSize - NoEscape & $FFFF
    .dbyt EndText - NoEscape
    .dbyt StartText - NoEscape
    .dbyt MoveUp - NoEscape
    .dbyt MoveDown - NoEscape
    .dbyt MoveRight - NoEscape
    .dbyt MoveLeft - NoEscape
    .dbyt MoveHome - NoEscape
    .dbyt ClearToEnd - NoEscape
    .dbyt ClearRowToEnd - NoEscape
    .dbyt MoveTo - NoEscape
    .dbyt WriteWords - NoEscape
    .dbyt SetReverse - NoEscape
    .dbyt ClearReverse - NoEscape
    .dbyt GetCursorPlace - NoEscape
    .dbyt HasMouse - NoEscape
    .dbyt CopyScreen - NoEscape
    .dbyt ShowPointerNow - NoEscape
    .dbyt HidePointerToo - NoEscape

;; The escape functions from 20 on: $65 sets the text screen's first line, $66 its font.
;; In: d0 = the function's number
.proc EscapeByNumber
    cmp.w #ESCAPE_SET_OFFSET,d0
    beq SetOffset
    cmp.w #ESCAPE_SET_FONT,d0
    beq.w SetTextFontOf
    rts

    ; The text screen moves down by the lines in the first word.
    SetOffset:
    bsr.w HideCursor
    movea.l [IntegerInput],a0
    move.w [a0],d0
    mulu [FormBytes],d0
    move.w d0,[TextOffset]
    bra.w ShowCursorAgain
.endproc

;; The BIOS's device 5: writes a character to the screen. A control character is drawn like any other.
;; In: a7 = the stack, with the return address, the device's number and the character, words
.proc WriteScreenRaw
    move.w [6,a7],d1
    andi.w #$FF,d1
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
    andi.w #$FF,d1
    movea.l [ConsoleState],a0
    jmp [a0]
.endproc

;; <ConsoleState> between two sequences: a character from the blank on is drawn, a control character acts.
;; In: d1 = the character
.proc TakeAnyCharacter
    cmp.w #' ',d1
    bge.w DrawScreenCharacter
    cmp.b #ESCAPE,d1
    bne TestControl
    move.l #TakeEscape,[ConsoleState]
    rts
    TestControl:
    subq.w #BELL,d1
    bmi NoLetter
    cmp.w #6,d1
    bgt NoLetter
    lsl.w #1,d1
    movea.w [ControlRoutines,pc,d1.w],a0
    adda.l #RingScreenBell,a0
    jmp [a0]
.endproc

;; The routines of the control characters 7 to 13, as distances from <RingScreenBell>.
ControlRoutines:
    .dbyt RingScreenBell - RingScreenBell
    .dbyt MoveLeft - RingScreenBell
    .dbyt GoToTab - RingScreenBell
    .dbyt GoToNextRow - RingScreenBell
    .dbyt GoToNextRow - RingScreenBell
    .dbyt GoToNextRow - RingScreenBell
    .dbyt GoToRowStart - RingScreenBell

NoLetter:
    rts

;; Sounds the bell: Control-G.
.proc RingScreenBell
    bra.w RingBell
.endproc

;; Moves the cursor to the next column that divides by 8. In the last eight columns that is the last one.
.proc GoToTab
    move.w [CursorColumn],d0
    andi.w #~7 & $FFFF,d0
    addq.w #8,d0
    move.w [CursorRow],d1
    bra.w PlaceCursor
.endproc

;; <ConsoleState> after ESC: the letter says what to do. The sequences are over with it but for ESC Y, b and c. Letters
;; without a meaning do nothing.
;; In: d1 = the letter
.proc TakeEscape
    move.l #TakeAnyCharacter,[ConsoleState]
    sub.w #'A',d1
    bmi NoLetter
    cmp.w #'M' - 'A',d1
    ble ActOnLetter
    cmp.w #'Y' - 'A',d1
    bne TakeSmallLetter
    move.l #TakeRow,[ConsoleState]
    Return:
    rts
.endproc

;; <ConsoleState> after ESC Y: the row and a blank's code.
;; In: d1 = the character
.proc TakeRow
    sub.w #' ',d1
    move.w d1,[AskedRow]
    move.l #TakeColumn,[ConsoleState]
    rts
.endproc

;; <ConsoleState> after ESC Y and the row: the column and a blank's code.
;; In: d1 = the character
.proc TakeColumn
    sub.w #' ',d1
    move.w d1,d0
    move.w [AskedRow],d1
    move.l #TakeAnyCharacter,[ConsoleState]
    bra.w PlaceCursor
.endproc

;; ESC and what comes after `M`: the small letters `b` to `w`.
;; In: d1 = the letter, counted from `A`
.proc TakeSmallLetter
    sub.w #'b' - 'A',d1
    bmi NoLetter
    cmp.w #'w' - 'b',d1
    ble ActOnSmallLetter
    rts
.endproc

;; ESC and a letter from `A` to `M`.
;; In: d1 = the letter, counted from `A`
.proc ActOnLetter
    lsl.w #1,d1
    movea.w [LetterRoutines,pc,d1.w],a0
    adda.l #NoLetter,a0
    jmp [a0]
.endproc

;; ESC and a letter from `b` to `w`.
;; In: d1 = the letter, counted from `b`
.proc ActOnSmallLetter
    lsl.w #1,d1
    movea.w [SmallLetterRoutines,pc,d1.w],a0
    adda.l #NoLetter,a0
    jmp [a0]
.endproc

;; ESC b: the next character has the color.
.proc AskTextColor
    move.l #TakeTextColor,[ConsoleState]
    rts
.endproc

;; <ConsoleState> after ESC b: the color of the characters from here on, and a blank's code.
;; In: d1 = the character
.proc TakeTextColor
    move.l #TakeAnyCharacter,[ConsoleState]
    sub.w #' ',d1
    move.w d1,d0
    bra.w SetEscapeColor
.endproc

;; ESC c: the next character has the background's color.
.proc AskBackColor
    move.l #TakeBackColor,[ConsoleState]
    rts
.endproc

;; <ConsoleState> after ESC c: the color of the background from here on, and a blank's code.
;; In: d1 = the character
.proc TakeBackColor
    move.l #TakeAnyCharacter,[ConsoleState]
    sub.w #' ',d1
    move.w d1,d0
    bra.w SetEscapeBackColor
.endproc

;; What ESC and `A` to `M` do, as distances from <NoLetter>.
LetterRoutines:
    .dbyt MoveUp - NoLetter
    .dbyt MoveDown - NoLetter
    .dbyt MoveRight - NoLetter
    .dbyt MoveLeft - NoLetter
    .dbyt ClearScreen - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt MoveHome - NoLetter
    .dbyt MoveUpOrScroll - NoLetter
    .dbyt ClearToEnd - NoLetter
    .dbyt ClearRowToEnd - NoLetter
    .dbyt InsertRow - NoLetter
    .dbyt DeleteRow - NoLetter

;; What ESC and `b` to `w` do, as distances from <NoLetter>.
SmallLetterRoutines:
    .dbyt AskTextColor - NoLetter
    .dbyt AskBackColor - NoLetter
    .dbyt ClearToCursor - NoLetter
    .dbyt ShowCursorNow - NoLetter
    .dbyt HideCursor - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt SaveCursor - NoLetter
    .dbyt RestoreCursor - NoLetter
    .dbyt ClearRow - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt ClearRowToCursor - NoLetter
    .dbyt SetReverse - NoLetter
    .dbyt ClearReverse - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt NoLetter - NoLetter
    .dbyt SetWrap - NoLetter
    .dbyt ClearWrap - NoLetter

;; The escape function 1: answers with the numbers of rows and columns.
.proc GetTextSize
    movea.l [CallControl],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput],a0
    move.w [LastColumn],d0
    addq.w #1,d0
    move.w d0,[2,a0]
    move.w [LastRow],d0
    addq.w #1,d0
    move.w d0,[a0]
    ; It goes on in <NoEscape>.
.endproc

NoEscape:
    rts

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
    move.w [CursorRow],d1
    beq NoEscape
    Move:
    subq.w #1,d1
    move.w [CursorColumn],d0
    bra.w PlaceCursor
.endproc

;; The escape function 5 and ESC B: moves the cursor down. In the last row it stays.
.proc MoveDown
    move.w [CursorRow],d1
    cmp.w [LastRow],d1
    Move:
    beq NoEscape
    addq.w #1,d1
    move.w [CursorColumn],d0
    bra.w PlaceCursor
.endproc

;; The escape function 6 and ESC C: moves the cursor to the right. In the last column it stays.
.proc MoveRight
    move.w [CursorColumn],d0
    cmp.w [LastColumn],d0
    beq NoEscape
    addq.w #1,d0
    move.w [CursorRow],d1
    bra.w PlaceCursor
.endproc

;; The escape function 7, ESC D and Control-H: moves the cursor to the left. In the first column it stays.
.proc MoveLeft
    move.w [CursorColumn],d0
    beq NoEscape
    subq.w #1,d0
    move.w [CursorRow],d1
    bra.w PlaceCursor
.endproc

;; The escape function 8 and ESC H: moves the cursor to the first row and column.
.proc MoveHome
    moveq #0,d0
    move.w d0,d1
    bra.w PlaceCursor
.endproc

;; The escape function 9 and ESC J: clears from the cursor to the end of the screen.
.proc ClearToEnd
    bsr ClearRowToEnd
    move.w [CursorRow],d1
    cmp.w [LastRow],d1
    beq.w NoEscape
    addq.w #1,d1
    swap d1
    move.w #0,d1
    move.w [LastRow],d2
    swap d2
    move.w [LastColumn],d2
    bra.w ClearCells
.endproc

;; The escape function 10 and ESC K: clears from the cursor to the end of its row. A character has the plane's byte in
;; one half of a word, and <ClearCells> clears whole words. So an odd column is cleared with a blank before the rest.
.proc ClearRowToEnd
    ; The blank must not go to the next row.
    bclr #TextFlag::WRAPS,[TextFlags]
    move sr,-[a7]
    bsr.w HideCursor
    bsr.w SaveCursor
    move.w [CursorColumn],d1
    btst #0,d1
    beq ClearRest
    cmp.w [LastColumn],d1
    beq LastOne
    move.w #' ',d1
    bsr.w DrawScreenCharacter
    move.w [CursorColumn],d1
    ClearRest:
    swap d1
    move.w [CursorRow],d1
    move.w d1,d2
    swap d1
    swap d2
    move.w [LastColumn],d2
    bsr.w ClearCells
    RestoreWrap:
    move [a7]+,ccr
    beq ShowIt
    bset #TextFlag::WRAPS,[TextFlags]
    ShowIt:
    bsr.w RestoreCursor
    bra.w ShowCursorAgain

    ; The odd column is the last one.
    LastOne:
    move.w #' ',d1
    bsr.w DrawScreenCharacter
    bra RestoreWrap
.endproc

;; The escape function 11: moves the cursor to a row and a column, which count from 1 here.
.proc MoveTo
    movea.l [IntegerInput],a0
    move.w [a0],d1
    subq.w #1,d1
    move.w [2,a0],d0
    subq.w #1,d0
    bra.w PlaceCursor
.endproc

;; The escape function 12: writes characters, which are words, with <WriteWithSequences>.
.proc WriteWords
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_WORDS,a0],d0
    movea.l [IntegerInput],a0
    bra Count
    NextWord:
    move.w [a0]+,d1
    movem.l d0/a0,-[a7]
    bsr.w WriteWithSequences
    movem.l [a7]+,d0/a0
    Count:
    dbf d0,NextWord
    rts
.endproc

;; The escape function 13 and ESC p: draws characters with the color and the background exchanged from here on.
.proc SetReverse
    bset #TextFlag::IS_REVERSED,[TextFlags]
    rts
.endproc

;; The escape function 14 and ESC q: draws characters as usual again.
.proc ClearReverse
    bclr #TextFlag::IS_REVERSED,[TextFlags]
    rts
.endproc

;; The escape function 15: answers with the cursor's row and column, which count from 1 here.
.proc GetCursorPlace
    movea.l [CallControl],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput],a0
    move.w [CursorRow],d0
    addq.w #1,d0
    move.w d0,[a0]
    move.w [CursorColumn],d0
    addq.w #1,d0
    move.w d0,[2,a0]
    rts
.endproc

;; The escape function 16: answers that there is a mouse.
.proc HasMouse
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput],a0
    move.w #1,[a0]
    rts
.endproc

;; The escape function 18: shows the mouse's pointer, however often it was hidden. The place that the call gives doesn't
;; count.
.proc ShowPointerNow
    movea.l [IntegerInput],a0
    move.w #0,[a0]
    jmp [ShowPointerCall]
.endproc

;; The escape function 19: hides the mouse's pointer.
.proc HidePointerToo
    jmp [HidePointerCall]
.endproc

;; ESC I: moves the cursor up. In the first row, the screen scrolls down instead.
.proc MoveUpOrScroll
    move.w [CursorRow],d1
    bne.w MoveUp::Move
    move.w [CursorColumn],-[a7]
    bsr InsertRow
    move.w [a7]+,d0
    moveq #0,d1
    bra.w PlaceCursor
.endproc

;; ESC L: moves the cursor's row and those below it down, and clears it. The cursor goes to its first column.
.proc InsertRow
    bsr.w HideCursor
    move.w [CursorRow],d1
    bsr.w ScrollDown
    GoToStart:
    clr.w d0
    move.w [CursorRow],d1
    bsr.w PlaceCursor
    bra ShowCursorAgain
.endproc

;; ESC M: moves the rows below the cursor's up over it, and clears the last. The cursor goes to the first column.
.proc DeleteRow
    bsr.w HideCursor
    move.w [CursorRow],d1
    bsr.w ScrollUp
    bra InsertRow::GoToStart
.endproc

;; Sets the color of the characters from here on.
;; In: d0 = the color, of which the low 4 bits count
.proc SetEscapeColor
    and.w #$F,d0
    move.w d0,[TextColor]
    rts
.endproc

;; Sets the color of the background from here on.
;; In: d0 = the color, of which the low 4 bits count
.proc SetEscapeBackColor
    and.w #$F,d0
    move.w d0,[TextBackColor]
    Return:
    rts
.endproc

;; ESC d: clears from the start of the screen up to the cursor, whose cell is cleared as well.
.proc ClearToCursor
    bsr.w ClearRowToCursor
    move.w [CursorRow],d2
    beq SetEscapeBackColor::Return
    subq.w #1,d2
    swap d2
    move.w [LastColumn],d2
    moveq #0,d1
    bra.w ClearCells
.endproc

;; ESC e and `Cursconf`'s function 1: shows the cursor, however often it was hidden.
.proc ShowCursorNow
    tst.w [CursorHides]
    beq SetEscapeBackColor::Return
    clr.w [CursorHides]
    Show:
    lea [TextFlags],a0
    btst #TextFlag::BLINKS,[a0]
    bne ItBlinks
    bset #TextFlag::IS_SHOWN,[a0]

    ; A cursor that doesn't blink is drawn.
    Invert:
    movea.l [CursorPlace],a1
    bra.w InvertCell
    ItBlinks:
    bsr Invert
    bset #TextFlag::IS_DRAWN,[a0]
    bset #TextFlag::IS_SHOWN,[a0]
    rts
.endproc

;; Undoes one <HideCursor>: the cursor is back when nothing else hides it.
.proc ShowCursorAgain
    tst.w [CursorHides]
    beq SetEscapeBackColor::Return
    subq.w #1,[CursorHides]
    beq ShowCursorNow::Show
    rts
.endproc

;; ESC f and `Cursconf`'s function 0: hides the cursor once more. It takes as many calls of <ShowCursorAgain> to have it
;; back.
;; Uses: d4-d6, a0-a2, a4
.proc HideCursor
    addq.w #1,[CursorHides]
    lea [TextFlags],a0
    bclr #TextFlag::IS_SHOWN,[a0]
    beq SetEscapeBackColor::Return
    btst #TextFlag::BLINKS,[a0]

    ; A cursor that blinks is taken away only if it is drawn at the moment.
    beq ShowCursorNow::Invert
    bclr #TextFlag::IS_DRAWN,[a0]
    bne ShowCursorNow::Invert
    rts
.endproc

;; ESC j: keeps the cursor's place for ESC k. By a fault ESC d, E, J, K and o keep their own place here, so that ESC k
;; then has none.
.proc SaveCursor
    bset #TextFlag::HAS_SAVED,[TextFlags]
    lea [SavedColumn],a0
    move.w [CursorColumn],[a0]+
    move.w [CursorRow],[a0]
    rts
.endproc

;; ESC k: moves the cursor to the place that ESC j has kept, once, and without one to the first row and column.
.proc RestoreCursor
    bclr #TextFlag::HAS_SAVED,[TextFlags]
    beq.w MoveHome
    lea [SavedColumn],a0
    move.w [a0]+,d0
    move.w [a0],d1
    bra.w PlaceCursor
.endproc

;; ESC l: clears the cursor's row, and moves the cursor to its start.
.proc ClearRow
    bsr HideCursor
    move.w [CursorRow],d1
    move.w d1,d2
    swap d1
    clr.w d1
    swap d2
    move.w [LastColumn],d2
    bsr.w ClearCells
    bra.w InsertRow::GoToStart
.endproc

;; ESC o: clears from the start of the cursor's row to the cursor, whose cell is cleared as well. A cursor in an even
;; column has a blank drawn there, because <ClearCells> clears whole words.
.proc ClearRowToCursor
    bsr HideCursor
    bsr SaveCursor
    move.w [CursorColumn],d2
    beq FirstColumn
    btst #0,d2
    bne ClearWords
    move.w #' ',d1
    bsr.w DrawScreenCharacter
    move.w [CursorColumn],d2
    subq.w #2,d2
    ClearWords:
    swap d2
    move.w [CursorRow],d2
    move.w d2,d1
    swap d2
    swap d1
    clr.w d1
    bsr.w ClearCells
    RestorePlace:
    bsr RestoreCursor
    bra.w ShowCursorAgain
    FirstColumn:
    move.w #' ',d1
    bsr.w DrawScreenCharacter
    bra RestorePlace
.endproc

;; ESC v: a character after the last column goes to the next row from here on.
.proc SetWrap
    bset #TextFlag::WRAPS,[TextFlags]
    rts
.endproc

;; ESC w: a character after the last column takes the place of the last one from here on.
.proc ClearWrap
    bclr #TextFlag::WRAPS,[TextFlags]
    rts
.endproc

;; Control-M: moves the cursor to the first column.
.proc GoToRowStart
    move.w [CursorRow],d1
    clr.w d0
    bra.w PlaceCursor
.endproc

;; Control-J, K and L: moves the cursor down. In the last row, the screen scrolls up instead.
.proc GoToNextRow
    move.w [CursorRow],d0
    cmp.w [LastRow],d0
    bne.w MoveDown
    bsr.w HideCursor
    clr.w d1
    bsr.w ScrollUp
    bra.w ShowCursorAgain
.endproc

;; Runs at each vertical blanking, and changes a cursor that blinks when its time has come.
.proc BlinkCursor
    lea [TextFlags],a0
    btst #TextFlag::IS_BUSY,[a0]
    bne Return
    btst #TextFlag::IS_SHOWN,[a0]
    beq Return
    btst #TextFlag::BLINKS,[a0]
    beq Return
    lea [BlinkCount],a1
    subq.b #1,[a1]
    bne Return
    move.b [BlinkPeriod],[a1]
    bchg #TextFlag::IS_DRAWN,[a0]
    movea.l [CursorPlace],a1
    bra.w InvertCell
    Return:
    rts
.endproc

;; The XBIOS call `Cursconf`: hides and shows the text cursor, and sets how it blinks. A function above 5 does nothing.
;; In: a7 = the stack, with the return address, the function's number and its value, words
;; Out: d0 = what function 5 answers
.proc SetCursor
    move.w [4,a7],d0
    bmi BlinkCursor::Return
    cmp.w #5,d0
    bgt BlinkCursor::Return
    asl.w #1,d0
    lea [HideCursorNow],a0
    adda.w [CursorRoutines,pc,d0.w],a0
    jmp [a0]
.endproc

;; `Cursconf`'s functions 0 to 5, as distances from <HideCursorNow>.
CursorRoutines:
    .dbyt HideCursorNow - HideCursorNow
    .dbyt CallShowCursorNow - HideCursorNow
    .dbyt StartBlinking - HideCursorNow
    .dbyt StopBlinking - HideCursorNow
    .dbyt SetBlinkPeriod - HideCursorNow
    .dbyt GetBlinkPeriod - HideCursorNow

;; `Cursconf`'s function 0: hides the cursor.
.proc HideCursorNow
    bra.w HideCursor
.endproc

;; `Cursconf`'s function 1: shows the cursor, however often it was hidden.
.proc CallShowCursorNow
    bra.w ShowCursorNow
.endproc

;; `Cursconf`'s function 2: the cursor blinks from here on.
.proc StartBlinking
    bsr.w HideCursor
    bset #TextFlag::BLINKS,[TextFlags,a5]
    bra.w ShowCursorAgain
.endproc

;; `Cursconf`'s function 3: the cursor stays from here on.
.proc StopBlinking
    bsr.w HideCursor
    bclr #TextFlag::BLINKS,[TextFlags,a5]
    bra.w ShowCursorAgain
.endproc

;; `Cursconf`'s function 4: sets how many vertical blankings lie between two changes of the cursor.
.proc SetBlinkPeriod
    move.b [7,a7],[BlinkPeriod,a5]
    rts
.endproc

;; `Cursconf`'s function 5: answers what function 4 sets.
;; Out: d0 = the vertical blankings between two changes of the cursor
.proc GetBlinkPeriod
    moveq #0,d0
    move.b [BlinkPeriod,a5],d0
    rts
.endproc

;; Finds a character's picture in the text screen's font.
;; In: d1 = the character
;; Out: zero = true and d3 = 0 when the font has it, or else false and 1; a0 = the address of the picture's first byte
;; Uses: d1
.proc FindCharacterPicture
    move.w [TextFontFirst],d3
    cmp.w d3,d1
    bcs NotThere
    cmp.w [TextFontLast],d1
    bhi NotThere
    movea.l [TextFontPlaces],a0
    add.w d1,d1
    move.w [0,a0,d1.w],d1
    lsr.w #3,d1
    movea.l [TextFontData],a0
    adda.w d1,a0
    clr.w d3
    rts
    NotThere:
    moveq #1,d3
    rts
.endproc

;; Draws a character at the cursor's place, and moves the cursor on. After the last column it stays there, or with
;; <TextFlag::WRAPS> goes to the next row, for which the screen scrolls up at its end. A character that the font hasn't
;; got does nothing.
;; In: d1 = the character, a word
.proc DrawScreenCharacter
    bsr FindCharacterPicture
    beq ChooseColors
    rts

    ; D7: the color in the low word, and that of the background in the high word.
    ChooseColors:
    movea.l [CursorPlace],a1
    move.w [TextBackColor],d7
    swap d7
    move.w [TextColor],d7
    btst #TextFlag::IS_REVERSED,[TextFlags]
    beq DrawPicture
    swap d7
    DrawPicture:
    bclr #TextFlag::IS_SHOWN,[TextFlags]
    move sr,-[a7]
    bsr.w DrawCharacterPicture
    movea.l [CursorPlace],a1
    move.w [CursorColumn],d0
    move.w [CursorRow],d1
    bsr.w FindNextCell
    beq SetPlace
    move.w [RowBytes],d0
    mulu d1,d0
    movea.l [_v_bas_ad],a1
    adda.l d0,a1
    clr.w d0
    cmp.w [LastRow],d1
    bcc Scroll
    adda.w [RowBytes],a1
    addq.w #1,d1
    bra SetPlace

    ; In the last row the screen scrolls.
    Scroll:
    movem.l d0-d1/a1,-[a7]
    moveq #0,d1
    bsr.w ScrollUp
    movem.l [a7]+,d0-d1/a1
    SetPlace:
    move.l a1,[CursorPlace]
    move.w d0,[CursorColumn]
    move.w d1,[CursorRow]
    move [a7]+,ccr
    beq Return
    bsr.w InvertCell
    bset #TextFlag::IS_DRAWN,[TextFlags]
    bset #TextFlag::IS_SHOWN,[TextFlags]
    Return:
    rts
.endproc

;; Clears a rectangle of the text screen to the background's color. It must start with an even column and end with an
;; odd one or the screen's last.
;; In: d1 = its first row in the high word and its first column in the low one; d2 = its last row and its last column in
;;   the same way
;; Uses: d0-d5, a1-a2
.proc ClearCells
    sub.l d1,d2
    move.w d1,d0
    swap d1
    bsr.w GetCellAddress
    asr.w #1,d2

    ; A1 has the address, and D3 the logarithm of a word's bytes in all planes: 1, 2, and 3 for four planes.
    move.w [ScreenPlanes],d3
    cmpi.w #4,d3
    bne FindRest
    subq.w #1,d3
    FindRest:
    move.w d2,d1
    addq.w #1,d1
    asl.w d3,d1
    movea.w [FormBytes],a2
    suba.w d1,a2
    move.w d2,d1
    swap d2
    addq.w #1,d2
    mulu [CellHeight],d2
    subq.w #1,d2
    clr.l d0
    move.w [TextBackColor],d5
    cmpi.w #2,[ScreenPlanes]
    bmi OnePlane
    beq TwoPlanes
    asr.w #1,d5
    negx.w d0
    swap d0
    asr.w #1,d5
    negx.w d0
    clr.l d3
    asr.w #1,d5
    negx.w d3
    swap d3
    asr.w #1,d5
    negx.w d3
    NextLineOfFour:
    move.w d1,d5
    NextOfFour:
    move.l d0,[a1]+
    move.l d3,[a1]+
    dbf d5,NextOfFour
    adda.l a2,a1
    dbf d2,NextLineOfFour
    rts
    TwoPlanes:
    asr.w #1,d5
    negx.w d0
    swap d0
    asr.w #1,d5
    negx.w d0
    NextLineOfTwo:
    move.w d1,d5
    NextOfTwo:
    move.l d0,[a1]+
    dbf d5,NextOfTwo
    adda.l a2,a1
    dbf d2,NextLineOfTwo
    rts
    OnePlane:
    asr.w #1,d5
    negx.w d0
    NextLineOfOne:
    move.w d1,d5
    NextOfOne:
    move.w d0,[a1]+
    dbf d5,NextOfOne
    adda.l a2,a1
    dbf d2,NextLineOfOne
    rts
.endproc

;; The address of a character's cell on the screen.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way
;; Out: d0 = the column; d1 = the row; a1 = the address
;; Uses: d3, d5
.proc GetCellAddress
    move.w [LastColumn],d3
    cmp.w d0,d3
    bpl TestRow
    move.w d3,d0
    TestRow:
    move.w [LastRow],d3
    cmp.w d1,d3
    bpl FindPlace
    move.w d3,d1
    FindPlace:
    move.w [ScreenPlanes],d3
    move.w d0,d5
    bclr #0,d5

    ; An odd column has the other half of the word.
    mulu d5,d3
    btst #0,d0
    beq FindLine
    addq.l #1,d3
    FindLine:
    move.w [RowBytes],d5
    mulu d1,d5
    movea.l [_v_bas_ad],a1
    adda.l d5,a1
    adda.l d3,a1
    adda.w [TextOffset],a1
    rts
.endproc

;; Draws a character of the text screen, byte by byte in each plane.
;; In: d7 = the background's color in the high word, and the character's in the low one; a0 = the picture's first byte;
;;   a1 = its address on the screen
;; Uses: d3-d7, a1-a5
.proc DrawCharacterPicture
    movea.w [TextFontWidth],a2
    movea.w [FormBytes],a3
    move.w [CellHeight],d4
    subq.w #1,d4
    move.w [ScreenPlanes],d6
    subq.w #1,d6
    NextPlane:
    move.w d4,d5
    movea.l a0,a4
    movea.l a1,a5

    ; The plane's bits of the two colors: the character's goes to the carry, and the background's to bit 15.
    asr.l #1,d7
    btst #$F,d7
    beq BackIsClear
    bcc InvertLine
    moveq #-1,d3
    bra FillLine
    BackIsClear:
    bcs CopyLine

    ; The two are the same.
    moveq #0,d3
    FillLine:
    move.b d3,[a5]
    adda.w a3,a5
    dbf d5,FillLine
    addq.w #2,a1
    dbf d6,NextPlane
    rts
    CopyLine:
    move.b [a4],[a5]
    adda.w a3,a5
    adda.w a2,a4
    dbf d5,CopyLine
    addq.w #2,a1
    dbf d6,NextPlane
    rts

    ; Only the background's is set.
    InvertLine:
    move.b [a4],d3
    not.b d3
    move.b d3,[a5]
    adda.w a3,a5
    adda.w a2,a4
    dbf d5,InvertLine
    addq.w #2,a1
    dbf d6,NextPlane
    rts
.endproc

;; Moves the cursor.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way
;; Uses: d3-d6, a0-a2, a4
.proc PlaceCursor
    cmp.w [LastColumn],d0
    bls TestRow
    move.w [LastColumn],d0
    TestRow:
    cmp.w [LastRow],d1
    bls SetPlace
    move.w [LastRow],d1
    SetPlace:
    move.w d0,[CursorColumn]
    move.w d1,[CursorRow]
    lea [TextFlags],a0
    btst #TextFlag::IS_SHOWN,[a0]
    beq ItIsHidden
    btst #TextFlag::BLINKS,[a0]
    beq MoveIt
    bclr #TextFlag::IS_SHOWN,[a0]
    btst #TextFlag::IS_DRAWN,[a0]
    beq ItIsGone

    ; The cursor is drawn, so it is taken away and drawn again.
    MoveIt:
    movea.l [CursorPlace],a1
    bsr InvertCell
    bsr.w GetCellAddress
    move.l a1,[CursorPlace]
    bsr InvertCell
    bset #TextFlag::IS_SHOWN,[TextFlags]
    rts

    ; The cursor blinks and isn't there at the moment.
    ItIsGone:
    bsr.w GetCellAddress
    move.l a1,[CursorPlace]
    bset #TextFlag::IS_SHOWN,[a0]
    rts
    ItIsHidden:
    bsr.w GetCellAddress
    move.l a1,[CursorPlace]
    rts
.endproc

;; Inverts a character's cell on the screen, which draws the cursor or takes it away.
;; In: a1 = the cell's address
;; Uses: d4-d6, a1-a2, a4
.proc InvertCell
    movea.w [FormBytes],a2
    move.w [CellHeight],d4
    subq.w #1,d4
    move.w [ScreenPlanes],d6
    subq.w #1,d6
    bset #TextFlag::IS_BUSY,[TextFlags]
    NextPlane:
    move.w d4,d5
    movea.l a1,a4
    NextLine:
    not.b [a4]
    adda.w a2,a4
    dbf d5,NextLine
    addq.w #2,a1
    dbf d6,NextPlane
    bclr #TextFlag::IS_BUSY,[TextFlags]
    rts
.endproc

;; Finds the cell behind one of the text screen.
;; In: d0 = the column; a1 = the cell's address
;; Out: d0, a1 = the next column and its address, or the same at the end of the row; zero = true, but false at that end
;;   with <TextFlag::WRAPS>; d3 = 0, or 1 in that case
.proc FindNextCell
    cmp.w [LastColumn],d0
    bne StepOn
    btst #TextFlag::WRAPS,[TextFlags]
    bne AtEnd
    clr.w d3
    rts
    AtEnd:
    moveq #1,d3
    rts
    StepOn:
    addq.w #1,d0
    btst #0,d0
    beq NextWord
    addq.w #1,a1
    clr.w d3
    Return:
    rts

    ; The next word of the plane is behind those of the others.
    NextWord:
    move.w [ScreenPlanes],d3
    asl.w #1,d3
    subq.w #1,d3
    adda.w d3,a1
    clr.w d3
    rts
.endproc

;; Moves the rows of the text screen from the one after a row on up by one, and clears the last.
;; In: d1 = the row that goes away
.proc ScrollUp
    movea.l [_v_bas_ad],a3
    move.w [RowBytes],d3
    mulu d1,d3
    lea [0,a3,d3.w],a3
    neg.w d1
    add.w [LastRow],d1
    move.w [RowBytes],d3
    lea [0,a3,d3.w],a2
    mulu d1,d3
    asr.w #2,d3
    bra Count
    NextLong:
    move.l [a2]+,[a3]+
    Count:
    dbf d3,NextLong
    move.w [LastRow],d1
    ClearRowOf:
    move.w d1,d2
    swap d1
    swap d2
    clr.w d1
    move.w [LastColumn],d2
    bra.w ClearCells
.endproc

;; Moves the rows of the text screen from a row on down by one, and clears that row.
;; In: d1 = the row to clear
.proc ScrollDown
    movea.l [_v_bas_ad],a3
    move.w [LastRow],d3
    mulu [RowBytes],d3
    lea [0,a3,d3.w],a3
    move.w [RowBytes],d3
    lea [0,a3,d3.w],a2
    move.w d1,d0
    neg.w d0
    add.w [LastRow],d0
    mulu d0,d3
    asr.w #2,d3
    bra Count
    NextLong:
    move.l -[a3],-[a2]
    Count:
    dbf d3,NextLong
    bra ScrollUp::ClearRowOf
.endproc

;; The escape function $66: takes another font for the text screen. The first long of the call's words is its header's
;; address.
.proc SetTextFontOf
    movea.l [IntegerInput],a0
    movea.l [a0],a0
.endproc

;; Has the text screen use a font, and counts the rows and columns that it then has. The characters must be 8 pixels
;; wide.
;; In: a0 = the font's header
.proc SetTextFont
    move.w [FontHeader::HEIGHT,a0],d0
    move.w d0,[CellHeight]
    move.w [FormBytes],d1
    mulu d0,d1
    move.w d1,[RowBytes]
    moveq #0,d1
    move.w [ScreenHeight],d1
    divu d0,d1
    subq.w #1,d1
    move.w d1,[LastRow]
    moveq #0,d1
    move.w [ScreenWidth],d1
    divu [FontHeader::WIDEST_CELL,a0],d1
    subq.w #1,d1
    move.w d1,[LastColumn]
    move.w [FontHeader::LINE_BYTES,a0],[TextFontWidth]
    move.w [FontHeader::FIRST,a0],[TextFontFirst]
    move.w [FontHeader::LAST,a0],[TextFontLast]
    move.l [FontHeader::DATA,a0],[TextFontData]
    move.l [FontHeader::PLACES,a0],[TextFontPlaces]
    rts
.endproc
