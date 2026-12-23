; retrocore: style=strict
;; SOLOS's display driver, pseudo port 0's output, for Solos.asm.
;;
;; The screen is 16 rows of 64 characters in <ScreenMemory>. The hardware shows the rows from any one of them on,
;; wrapping around, so the driver scrolls by moving <TopRow> and blanking one row. The cursor is bit 7 of the character
;; under it, which the driver clears before it moves and sets after.
;;
;; The control characters it acts on are in <Display::Controls>. ESC starts a sequence of two or three characters: ESC,
;; a code, and for most codes a value.
;;
;; | Code | Value | What it does |
;; | --- | --- | --- |
;; | 1, 9 | column | moves the cursor to the column |
;; | 2 | row | moves the cursor to the row |
;; | 3 | | returns the cursor's column in B and row in C |
;; | 4 | | returns the cursor's address in <ScreenMemory> in BC |
;; | 5, 6, 7 | character | puts the character on the screen as it is, even a control character |
;; | 8 | speed | sets <DisplaySpeed> |
;;
;; A code from 10 to 254 takes a value and does nothing, 0 ends the sequence, and after 255 the next character is a code
;; again.

.scope Display

;; Prints a character on the display, or does what a control character or escape sequence says.
;;
;; B and C are kept but for escape sequences 3 and 4, which return a value in them.
;; In: B = the character
;; Keeps: D, E, H, L
;; Entry:
;;   ShowCursor = puts the cursor back, waits and returns, for <ContinueEscape>
;; Also: VDMOT (SOLSM78)
.proc Print
    push h
    push d
    push b

    lda EscapeState
    ora a
    jnz ContinueEscape

    ;; Removes the character's parity. A null does nothing.
    ;; Also: CHPCK (SOLSM78)
    RemoveParity:
    mov a,b
    ani CHARACTER_MASK
    mov b,a
    jz Exit

    lxi h,Controls
    call FindControl

    ;; Sets the cursor's bit in the character now under it.
    ;; Also: GOBACK (SOLSM78)
    ShowCursor:
    call CursorAddress
    mov a,m
    ori CURSOR
    mov m,a

    ; Waits as long as DisplaySpeed says: 256 passes of 19 cycles, and 5 wait states, for each step after the first.
    ; H is the speed and L the top row plus 1, so the wait ends at once when the speed is 0, and nearly so when it is 1.
    .assert DisplaySpeed = TopRow + 1, "One load takes both."
    lhld TopRow
    inr l
    xra a

    ;; Counts HL down until H is 0.
    ;; Also: TIMER (SOLSM78)
    Wait:
    dcx h
    cmp h
    jnz Wait

    ;; Returns to the caller.
    ;; Also: GOBK (SOLSM78)
    Exit:
    pop b
    pop d
    pop h
    ret
.endproc

;; Goes on to the next entry of a table for <FindControl>, past the address of the last one.
;; Also: NEXT (SOLSM78)
.proc NextControl
    inx h
    inx h
    ; Falls into FindControl.
.endproc

;; Finds a character in <Controls> and runs its routine, with the cursor hidden, HL the cursor's address and carry
;; clear. One that isn't there goes to <PutCharacter>.
;; In: B = the character, HL = the table
;; Also: TSRCH (SOLSM78)
.proc FindControl
    mov a,m
    ora a
    jz PutCharacter
    cmp b
    inx h
    jnz NextControl

    ; Found. HideCursor leaves the cursor's address in HL, which is exchanged for the entry's.
    push h
    call HideCursor
    xthl
    jmp Commands::JumpThrough
.endproc

;; Puts a character on the screen at the cursor and moves the cursor on. A delete is ignored.
;; In: B = the character
;; Also: CHAR (SOLSM78)
.proc PutCharacter
    mov a,b
    cpi Ascii::DEL
    rz
    ; Falls into PutAnyCharacter.
.endproc

;; Puts any byte on the screen at the cursor and moves the cursor on, scrolling after the last column of the last row.
;; In: B = the character
;; Also: OCHAR (SOLSM78)
.proc PutAnyCharacter
    call CursorAddress
    mov m,b                         ; replaces the cursor too

    ; Only the bottom right corner scrolls.
    lda CursorColumn
    cpi SCREEN_COLUMNS - 1
    jc MoveOn
    lda CursorRow
    cpi SCREEN_ROWS - 1
    jnz MoveOn

    ;; Moves the cursor to the first column, and scrolls.
    ;; Also: SCROLL (SOLSM78)
    StartRow:
    xra a
    sta CursorColumn
    ; Falls into ScrollUp.
.endproc

;; Scrolls the screen up a row: blanks the top row, and makes the one after it the top.
;; In: A = 0
;; Also: SROL (SOLSM78)
.proc ScrollUp
    mov c,a
    call AddressOf
    xra a
    call ClearFrom

    lda TopRow
    inr a
    ani SCREEN_ROWS - 1
    jmp SetTopRow
.endproc

;; Moves the cursor on one place, to the start of the next row after the last column.
;; Also: OK (SOLSM78)
.proc MoveOn
    lda CursorColumn
    inr a
    ani SCREEN_COLUMNS - 1
    sta CursorColumn
    rnz
    ; Falls into CursorDown.
.endproc

;; Moves the cursor down a row, from the bottom one to the top.
;; Entry:
;;   WrapRow = moves the cursor to row A, of which the low four bits count
;;   StoreRow = moves the cursor to row A, 0 to 15
;; Also: PDOWN (SOLSM78)
.proc CursorDown
    lda CursorRow
    inr a

    ;; Keeps the row on the screen.
    ;; Also: CURSC (SOLSM78)
    WrapRow:
    ani SCREEN_ROWS - 1

    ;; Stores the row.
    ;; Also: CUR (SOLSM78)
    StoreRow:
    sta CursorRow
    ret
.endproc

;; Clears the screen, and moves the cursor and the scrolling back to the start.
;; Also: PERSE (SOLSM78)
.proc Clear
    lxi h,ScreenMemory
    mvi m,Ascii::SP | CURSOR
    inx h

    ;; Blanks a character.
    ;; Also: ERAS1 (SOLSM78)
    NextCharacter:
    mvi m,Ascii::SP
    inx h
    mov a,h
    cpi >(ScreenMemory + SCREEN_ROWS * SCREEN_COLUMNS)
    jc NextCharacter

    stc                             ; has Home reset the scrolling too
    ; Falls into Home.
.endproc

;; Moves the cursor to the top left corner.
;; In: carry = set to reset the scrolling as well
;; Also: PHOME (SOLSM78)
.proc Home
    mvi a,0                         ; keeps carry
    sta CursorRow
    sta CursorColumn
    rnc
    ; Falls into SetTopRow.
.endproc

;; Makes a row of <ScreenMemory> the top of the screen.
;; In: A = the row, 0 to 15
;; Keeps: A, B, C, D, E, H, L
;; Also: ERAS3 (SOLSM78)
.proc SetTopRow
    out DisplayControl
    sta TopRow
    ret
.endproc

;; Clears from the cursor to the end of its row. The cursor's place stays, but not its bit.
;; Out: A = 64, carry = clear
;; Also: CLINE (SOLSM78)
.proc ClearToEnd
    call CursorAddress
    lda CursorColumn
    ; Falls into ClearFrom.
.endproc

;; Clears a row from a column to its end.
;; In: A = the column, HL = its address in <ScreenMemory>
;; Out: A = 64, carry = clear
;; Keeps: B, C, D, E
;; Also: CLIN1 (SOLSM78)
.proc ClearFrom
    cpi SCREEN_COLUMNS
    rnc
    mvi m,Ascii::SP
    inx h
    inr a
    jmp ClearFrom
.endproc

;; Moves the cursor up a row, from the top one to the bottom.
;; Also: PUP (SOLSM78)
.proc CursorUp
    lda CursorRow
    dcr a
    jmp CursorDown::WrapRow
.endproc

;; Moves the cursor left a place, from the first column to the last of the same row.
;; Entry:
;;   StoreColumn = moves the cursor to column A, of which the low six bits count
;; Also: PLEFT (SOLSM78)
.proc CursorLeft
    lda CursorColumn
    dcr a

    ;; Stores the column.
    ;; Also: PCUR (SOLSM78)
    StoreColumn:
    ani SCREEN_COLUMNS - 1
    sta CursorColumn
    ret
.endproc

;; Moves the cursor right a place, from the last column to the first of the same row.
;; Also: PRIT (SOLSM78)
.proc CursorRight
    lda CursorColumn
    inr a
    jmp CursorLeft::StoreColumn
.endproc

;; Finds the cursor's address in <ScreenMemory>.
;; Out: HL = the address, C = the cursor's column
;; Keeps: B, D, E
;; Also: VDADD (SOLSM78)
.proc CursorAddress
    lda CursorColumn
    mov c,a
    ; Falls into CursorRowAddress.
.endproc

;; Finds the address in <ScreenMemory> of a column in the cursor's row.
;; In: C = the column, 0 to 63
;; Out: HL = the address
;; Keeps: B, C, D, E
;; Also: VDAD2 (SOLSM78)
.proc CursorRowAddress
    lda CursorRow
    ; Falls into AddressOf.
.endproc

;; Finds the address in <ScreenMemory> of a row and column of the screen.
;; In: A = the row, 0 to 15 from the top, C = the column, 0 to 63
;; Out: HL = the address
;; Keeps: B, C, D, E
;; Also: VDAD (SOLSM78)
.proc AddressOf
    mov l,a
    lda TopRow
    add l                           ; the row in ScreenMemory, once wrapped

    ; Times 64, as two rotations right: the page is in bits 0 and 1, and the rest in bits 6 and 7.
    rrc
    rrc
    mov l,a
    ani >(SCREEN_ROWS * SCREEN_COLUMNS) - 1
    adi >ScreenMemory
    mov h,a

    mov a,l
    ani <-SCREEN_COLUMNS
    add c
    mov l,a
    ret
.endproc

;; Clears the cursor's bit in the character under it.
;; Out: HL = the cursor's address, C = its column, carry = clear
;; Keeps: B, D, E
;; Also: CREM (SOLSM78)
.proc HideCursor
    call CursorAddress
    mov a,m
    ani CHARACTER_MASK
    mov m,a
    ret
.endproc

;; Moves the cursor left a place and blanks the character there. From the first column it goes to the end of the same
;; row.
;; Also: PBACK (SOLSM78)
.proc Backspace
    call CursorLeft
    call CursorAddress
    mvi m,Ascii::SP
    ret
.endproc

;; Clears the rest of the row, and moves the cursor to its start.
;; Also: PCR (SOLSM78)
.proc CarriageReturn
    call ClearToEnd                 ; leaves A = 64, which wraps to column 0
    jmp CursorLeft::StoreColumn
.endproc

;; Moves the cursor down a row, scrolling from the bottom one. The column stays.
;; Also: PLF (SOLSM78)
.proc LineFeed
    lda CursorRow
    inr a
    ani SCREEN_ROWS - 1
    jnz CursorDown::StoreRow
    jmp ScrollUp
.endproc

;; Starts an escape sequence: the next character is its code.
;; Also: PESC (SOLSM78)
.proc StartEscape
    mvi a,ESCAPE_STARTED
    sta EscapeState
    ret
.endproc

;; Takes the next character of an escape sequence, as part of <Print>.
;; In: B = the character
;; Also: ESCS (SOLSM78)
.proc ContinueEscape
    call HideCursor
    call TakeEscape
    jmp Print::ShowCursor
.endproc

;; Does what the next character of an escape sequence says.
;; In: B = the character, HL = the cursor's address
;; Also: ESCSP (SOLSM78)
.proc TakeEscape
    lda EscapeState
    cpi ESCAPE_STARTED
    jz TakeEscapeCode

    ; The character is the value, which ends the sequence. A is the code.
    lxi h,EscapeState
    mvi m,0
    cpi 2
    jc SetColumn
    jz SetRow
    cpi 8
    jz SetSpeed
    cpi 9
    jc PutAnyCharacter
    rnz
    ; Falls into SetColumn for code 9.
.endproc

;; Moves the cursor to a column.
;; In: B = the column, of which the low six bits count
;; Also: SETX (SOLSM78)
.proc SetColumn
    mov a,b
    jmp CursorLeft::StoreColumn
.endproc

;; Moves the cursor to a row.
;; In: B = the row, of which the low four bits count
;; Also: SETY (SOLSM78)
.proc SetRow
    mov a,b
    jmp CursorDown::WrapRow
.endproc

;; Takes the code of an escape sequence: does what codes 3 and 4 say, and keeps the others until their value comes.
;; In: B = the code, HL = the cursor's address
;; Entry:
;;   ReturnPair = returns BC to the program that called <Print>, and ends the sequence
;; Also: SECOND (SOLSM78)
.proc TakeEscapeCode
    mov a,b
    cpi 3
    jz ReturnCursor
    cpi 4
    jnz StoreState

    ;; Returns the cursor's address.
    ;; Also: ARET (SOLSM78)
    ReturnAddress:
    mov b,h
    mov c,l

    ;; Puts BC in place of the BC that <Print> saved, under the return address.
    ;; Also: ARET1 (SOLSM78)
    ReturnPair:
    pop h
    pop d
    push b
    push h
    xra a

    ;; Stores the code, or 0 when the sequence is over.
    ;; Also: ARET2 (SOLSM78)
    StoreState:
    sta EscapeState
    ret
.endproc

;; Returns the cursor's column in B and its row in C, to the program that called <Print>.
;; Also: CURET (SOLSM78)
.proc ReturnCursor
    lxi h,CursorColumn
    mov b,m
    .assert CursorRow = CursorColumn + 1, "The row follows the column."
    inx h
    mov c,m
    jmp TakeEscapeCode::ReturnPair
.endproc

.endscope
