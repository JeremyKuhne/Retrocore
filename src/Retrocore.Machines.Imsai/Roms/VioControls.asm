; retrocore: style=strict
;; What the VIOROM's control codes and escape sequences do, for Viorom.asm.

; The routines that move the cursor and change the screen. A control code's starts with DE = CursorColumn.
.scope Controls continued

;; Moves the cursor up a line, or not at all from the first.
;; In: DE = <CursorColumn>
;; Also: UPLINE (VIOFM77)
.proc Up
    dcx d
    ; Falls into Back.
.endproc

;; Moves the cursor back a column, or not at all from the first.
;; In: DE = <CursorColumn>, or <CursorLine> to move up
;; Also: BCKLNE (VIOFM77)
.proc Back
    ldax d
    ora a
    rz
    dcr a

    ;; Stores the column or line in A.
    ;; Also: BCKL1 (VIOFM77)
    Store:
    stax d
    ret
.endproc

;; Moves the cursor to the start of the line, and stops inserting.
;; In: DE = <CursorColumn>
;; Also: CRET (VIOFM77)
.proc Return
    xra a
    sta Inserting
    jmp Back::Store
.endproc

;; Turns the protection of reversed characters on or off.
;; Also: PRTECT (VIOFM77)
.proc ToggleProtection
    lxi h,Protecting
    jmp ToggleInserting::Toggle
.endproc

;; Turns inserting on or off.
;; Also: INSMDE (VIOFM77)
.proc ToggleInserting
    lxi h,Inserting

    ; Turns the variable at HL on or off.
    Toggle:
    mov a,m
    cma
    mov m,a
    ret
.endproc

;; Blanks the screen, but for protected characters, and puts the cursor at the top left.
;; Also: BLNKS (VIOFM77)
.proc EraseScreen
    lhld ScreenLength
    xchg
    lxi h,Screen

    ;; Blanks a character.
    ;; Also: BLNKS1 (VIOFM77)
    NextCharacter:
    lda Protecting
    ani REVERSED
    ana m
    jm Skip
    mvi m,' '

    ;; Goes on to the next.
    ;; Also: BLNKS2 (VIOFM77)
    Skip:
    inx h
    dcx d
    mov a,d
    ora e
    jnz NextCharacter
    ; Falls into Home.
.endproc

;; Puts the cursor at the top left.
;; Also: HOME (VIOFM77)
.proc Home
    lxi h,0
    shld CursorLine
    ret
.endproc

;; Blanks from the cursor to the end of the line, or to the next protected character.
;; Also: BLANKL (VIOFM77)
.proc EraseField
    call FieldLength

    ;; Blanks a character, unless it is protected.
    ;; Also: BLANKL3 (VIOFM77)
    NextCharacter:
    lda Protecting
    ora a
    jz Blank
    mov a,m
    ora a
    jm Skip

    ;; Blanks it.
    ;; Also: BLANKL1 (VIOFM77)
    Blank:
    mvi a,' '
    mov m,a
    Skip:
    inx h
    dcr c
    jnz NextCharacter
    ret
.endproc

;; Has the characters that follow shown reversed, or no longer.
;; Also: PROTC (VIOFM77)
.proc ToggleReversing
    lxi h,Reversing
    jmp ToggleInserting::Toggle
.endproc

;; Deletes the character at the cursor, and moves the rest of the field left.
;; Also: DELETE (VIOFM77)
.proc DeleteCharacter
    call FieldLength
    lhld CursorAddress
    mov d,h
    mov e,l
    inx h
    call Memory::Copy

    ; Blanks the last, which got the character after the field.
    mvi a,' '
    dcx d
    stax d
    ret
.endproc

;; Counts the characters from the cursor to the end of its field: the line's end, or the next protected character.
;; Out: HL = the cursor's address, BC = the characters, the cursor's included
;; Also: CHARLN (VIOFM77)
.proc FieldLength
    lda Protecting
    ani REVERSED
    mov d,a
    lhld CursorAddress
    push h
    lda CursorColumn
    mov e,a
    lxi b,0

    ;; Counts a character.
    ;; Also: CHARLN1 (VIOFM77)
    NextCharacter:
    lda LineLength
    sub e
    inr e
    inx h
    inr c
    dcr a
    jz Done
    mov a,m
    ana d
    jp NextCharacter

    ;; Gets the cursor's address back.
    ;; Also: CHARLN2 (VIOFM77)
    Done:
    pop h
    ret
.endproc

.endscope

;; The tables that find a routine by a code, and their search. A code of 0 ends each, and a program's own tables have
;; the same form.
.scope Tables

;; Looks for a code in a table of <Entry>s, which a code of 0 ends.
;; In: A = the code, HL = the table
;; Out: zero = set if it is not there, HL = its routine if it is, B = the code
;; Keeps: C
;; Also: LOOKUP (VIOFM77)
.proc Find
    mov b,a
    NextEntry:
    mov a,m
    lxi d,CursorLine
    ora a
    rz
    cmp b
    jnz Skip
    inx h
    mov e,m
    inx h
    mov d,m
    xchg
    ora a
    ret

    ;; Goes on to the next entry.
    ;; Also: TBLUP1 (VIOFM77)
    Skip:
    inx h
    inx h
    inx h
    jmp NextEntry
.endproc

.endscope

; More of the routines: lines, tabs and the cursor.
.scope Controls continued

;; Deletes the cursor's line: moves those after it up, and blanks the last. The cursor goes to the start of the line.
;; In: DE = <CursorColumn>
;; Also: DLINE (VIOFM77)
.proc DeleteLine
    call LinesBelow
    push h
    dad d
    call Memory::Copy

    ;; Blanks the line at DE, whose length is on the stack.
    ;; Also: DLINE1 (VIOFM77)
    BlankLine:
    pop b
    xchg
    jmp InsertLine::NextCharacter
.endproc

;; Puts a blank line at the cursor's: moves it and those after it down, and the last is lost. The cursor goes to the
;; start of the line.
;; In: DE = <CursorColumn>
;; Also: ENLINE (VIOFM77)
.proc InsertLine
    call LinesBelow
    push h
    dad d
    dad b
    xchg
    dad b
    dcx h
    dcx d
    call CopyDown
    pop b
    inx h

    ;; Blanks a character.
    ;; Also: EN1 (VIOFM77)
    NextCharacter:
    mvi m,' '
    inx h
    dcr c
    jnz NextCharacter
    ret
.endproc

;; Moves the cursor to the start of its line, and counts what is on the lines after it.
;; In: DE = <CursorColumn>
;; Out: DE = the line's address, HL = the length of a line, BC = the characters on the lines after it
;; Also: NMCHM (VIOFM77)
.proc LinesBelow
    xra a
    stax d
    call CharactersLeft
    xchg
    lhld LineLength
    mov a,l
    NextCharacter:
    dcx b
    dcr a
    jnz NextCharacter
    ret
.endproc

;; Counts the characters from the cursor to the end of the screen.
;; Out: HL = the cursor's address, BC = the characters, the cursor's included
;; Also: CHARSN (VIOFM77)
.proc CharactersLeft
    call Address
    push h
    xchg
    lhld ScreenEnd
    mov a,d
    cma
    mov d,a
    mov a,e
    cma
    mov e,a
    inx d
    dad d
    push h
    pop b
    pop h
    ret
.endproc

;; Shows the graphics of characters $80-$FF for text.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: HIGH128 (VIOFM77)
.proc ExtendedText
    ani ~MODE_BITS & $FF
    ori UPPER_HALF
    xchg
    pchl
.endproc

;; Shows all 256 characters.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: GRAPHIC (VIOFM77)
.proc Graphics
    ori ALL_CHARACTERS
    xchg
    pchl
.endproc

;; Shows ASCII text.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: LOW128 (VIOFM77)
.proc AsciiText
    ani ~MODE_BITS & $FF
    ori LOWER_HALF
    xchg
    pchl
.endproc

;; Has the screen scroll, or go back to the top.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: SCRL (VIOFM77)
.proc ToggleScroll
    xri WRAP_AROUND
    xchg
    pchl
.endproc

;; Has lowercase letters shown as they are, or as capitals.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: UPLOW (VIOFM77)
.proc ToggleLowercase
    xri LOWERCASE
    xchg
    pchl
.endproc

;; Reverses the whole screen.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: VIDIO (VIOFM77)
.proc ToggleScreen
    xri REVERSE_SCREEN
    xchg
    pchl
.endproc

;; Shows 24 lines or 12.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: LINES (VIOFM77)
.proc ToggleLines
    xri TWELVE_LINES
    xchg
    pchl
.endproc

;; Shows 80 columns or 40.
;; In: A = the command byte, DE = <Terminal::SetCommand>
;; Also: COLS (VIOFM77)
.proc ToggleColumns
    xri FORTY_COLUMNS
    xchg
    pchl
.endproc

;; Shows the cursor: the character there reversed, or <CURSOR_BLOCK> with all 256 characters. One already reversed
;; looks no different.
;; Also: INSCURS (VIOFM77)
.proc ShowCursor
    lhld CursorAddress
    mov a,m
    sta Covered
    ori REVERSED
    mov m,a
    lda TextMode
    ora a
    rnz
    mvi m,CURSOR_BLOCK
    ret
.endproc

;; Clears every tab stop.
;; Also: CLRTBS (VIOFM77)
.proc ClearTabs
    lxi h,TabStops
    mvi b,TAB_BYTES
    xra a

    ;; Clears a byte of them.
    ;; Also: CLRT1 (VIOFM77)
    NextByte:
    mov m,a
    inx h
    dcr b
    jnz NextByte
    jmp Terminal::EndEscape
.endproc

;; Sets a tab stop at the cursor's column, or clears the one there.
;; Also: SETTAB (VIOFM77)
.proc ToggleTab
    call FindTab
    xri $80

    ;; Turns the byte back.
    ;; Also: SETD2 (VIOFM77)
    TurnBack:
    rrc
    dcr b
    jnz TurnBack
    stax d
    jmp Terminal::EndEscape
.endproc

;; Gets the tab stop of the cursor's column.
;; Out: A = the byte of <TabStops> that has it, turned so that it is in bit 7, B = the turns, DE = the byte's address
;; Also: FNDTB (VIOFM77)
.proc FindTab
    lda CursorColumn
    mov h,a
    inr h
    lxi d,TabStops

    ;; Starts on a byte.
    ;; Also: FNDTB1 (VIOFM77)
    NextByte:
    mvi c,8
    NextBit:
    dcr h
    jz Found
    dcr c
    jnz NextBit
    inx d
    jmp NextByte

    ;; Turns the byte until the bit is the first. Column 0's byte turns all the way round.
    ;; Also: FNDTDN (VIOFM77)
    Found:
    ldax d
    mov b,c

    ;; Turns it by a bit.
    ;; Also: FNDTB2 (VIOFM77)
    Turn:
    rlc
    dcr c
    jnz Turn
    ret
.endproc

;; Moves the cursor to the next tab stop outside a protected field, or to the first character after a protected field,
;; or to the top left if there is neither.
;; Also: TABB (VIOFM77)
.proc Tab
    xra a
    sta PassedProtected

    ;; Moves on a column.
    ;; Also: TAB3 (VIOFM77)
    NextColumn:
    call Advance
    jnz TestCharacter
    inr m
    cmp m
    jm Scroll::ToTop

    ;; Tests for a protected character.
    ;; Also: TAB1 (VIOFM77)
    TestCharacter:
    lda Protecting
    xchg
    ana m
    mov a,m
    lxi d,PassedProtected
    jp TestStop
    stax d
    jmp NextColumn

    ;; Tests for the end of a protected field, or a tab stop.
    ;; Also: TAB2 (VIOFM77)
    TestStop:
    ldax d
    ora a
    rm
    call FindTab
    ora a
    rm
    jmp NextColumn
.endproc

;; Works out the cursor's address from its line and column.
;; Out: HL = the address, also in <CursorAddress>, B = 0, C = the column, DE = the length of a line
;; Also: CALPOS (VIOFM77)
.proc Address
    lhld LineLength
    xchg
    lhld CursorLine
    mov c,h
    mov b,l
    lxi h,Screen
    inr b

    ;; Adds a line.
    ;; Also: CALPOS1 (VIOFM77)
    NextLine:
    dcr b
    jz AddColumn
    dad d
    jmp NextLine

    ;; Adds the column.
    ;; Also: CALPOS2 (VIOFM77)
    AddColumn:
    dad b
    shld CursorAddress
    ret
.endproc

;; Moves the cursor right a column. At the end of a line it goes to the next line's first, but its line's number is
;; the caller's to change.
;; Out: DE = the cursor's address, zero = set at the end of a line, with A = <LastLine>'s value and HL = <CursorLine>
;; Keeps: B, C
;; Also: BMPC (VIOFM77)
.proc Advance
    lhld CursorAddress
    inx h
    shld CursorAddress
    xchg
    lxi h,CursorColumn
    inr m
    lda LineLength
    sub m
    rnz
    mov m,a
    dcx h
    lda LastLine
    ret
.endproc

;; Places the cursor: takes the line and then the column, each plus <POSITION_BASE>, or the last there is for one past
;; the end. The sign of an 8-bit difference decides, so a code below <POSITION_BASE>, or one far above the last, such as
;; $B8 for the line on a screen of 24 lines, puts the cursor outside the screen. It runs for the sequence's = first, and
;; does nothing.
;; Also: ADDCURS (VIOFM77)
.proc Place
    lxi h,EscapeCount
    lxi d,CursorLine
    lda Character
    sui POSITION_BASE
    mov b,a
    mov a,m
    sui 3
    rm
    jnz TakeColumn
    lda LastLine

    ;; Stores the position in B, or the last, in A, if it is past that.
    ;; Also: XADD3 (VIOFM77)
    Store:
    stax d
    cmp b
    rm
    mov a,b
    stax d
    ret

    ;; Takes the column, and ends the sequence.
    ;; Also: XADD (VIOFM77)
    TakeColumn:
    mvi m,0
    lda LineLength
    inx d
    dcr a
    jmp Store
.endproc

;; Puts <Character> at the cursor, reversed if <Reversing> says so. While <Inserting>, first moves the rest of the
;; field right, whose last character is lost.
;; Also: INSCHR (VIOFM77)
.proc Insert
    lhld CursorAddress
    push h
    lda Inserting
    ora a
    jz Store
    call FieldLength
    dcx b
    dad b
    mov d,h
    mov e,l
    dcx d
    xchg
    call CopyDown

    ;; Stores the character.
    ;; Also: INSC3 (VIOFM77)
    Store:
    pop h
    lda Reversing
    ani REVERSED
    mov b,a
    lda Character
    ora b

    ;; Stores what is in A.
    ;; Also: INSC4 (VIOFM77)
    StoreCode:
    mov m,a
    ret
.endproc

;; Copies bytes from the last to the first, so that they can move up by less than their count.
;; In: HL = the last byte, DE = where it goes, BC = the count, which may be 0
;; Out: HL = the address before the first byte, DE = the one before where it went, BC = 0
;; Also: MVCDN (VIOFM77)
.proc CopyDown
    mov a,c
    ora b
    rz
    mov a,m
    stax d
    dcx h
    dcx d
    dcx b
    jmp CopyDown
.endproc

.endscope
