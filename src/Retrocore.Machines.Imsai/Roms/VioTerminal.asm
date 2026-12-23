; retrocore: style=strict
;; The VIOROM's terminal: setting it up, and what each character written does, for Viorom.asm.

;; The terminal.
.scope Terminal

;; Sets the terminal up, for <Vectors::Initialize>. The flags come back as they were.
;; Keeps: A, B, C, D, E, H, L
;; Also: INIT (VIOFM77)
.proc Initialize
    push h
    push d
    push b
    push psw

    ; Clears the variables that start as 0.
    lxi h,Variables
    mvi b,LineLength - Variables
    xra a

    ;; Clears a variable.
    ;; Also: INIT1 (VIOFM77)
    NextVariable:
    mov m,a
    inx h
    dcr b
    jnz NextVariable

    lxi h,Screen
    shld CursorAddress
    lxi h,MOST_CHARACTERS
    shld ScreenLength
    call Controls::EraseScreen

    ; Sets the command, and returns to where a written character ends.
    mvi a,LOWER_HALF
    lxi d,Write::ShowCursor
    push d
    ; Falls into SetCommand.
.endproc

;; Sets the command byte, and what follows from it: the screen's size and mode. Ends an escape sequence.
;; In: A = the command
;; Also: SETCMD (VIOFM77)
.proc SetCommand
    sta Command
    sta CommandPort

    ; Carry is set for 80 columns, and then for 24 lines.
    cma
    ani FORTY_COLUMNS | TWELVE_LINES
    rrc
    lxi h,40
    jnc StoreLength
    dad h
    StoreLength:
    shld LineLength

    lxi h,LastLine
    mvi m,11
    rar
    jnc StoreLastLine
    mvi m,23
    StoreLastLine:

    ; Doubles the smallest screen for 24 lines. A is not 0 for 80 columns, whose bit RAR left in it.
    lxi h,FEWEST_CHARACTERS
    jnc TestColumns
    dad h
    TestColumns:
    ora a
    jz StoreSize
    dad h
    StoreSize:
    shld ScreenLength
    lxi d,Screen
    dad d
    shld ScreenEnd

    lda Command
    ani MODE_BITS
    xri ALL_CHARACTERS
    sta TextMode
    ; Falls into EndEscape.
.endproc

;; Ends an escape sequence.
;; Out: A = 0
;; Keeps: B, C, D, E, H, L
;; Also: ESCRET (VIOFM77)
.proc EndEscape
    xra a
    sta EscapeCount
    ret
.endproc

;; Writes a character, for <Vectors::Write>. The flags come back as they were.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L
;; Also: CHAROUT (VIOFM77)
.proc Write
    push h
    push d
    push b
    push psw
    sta Character

    ; Takes the cursor off.
    lhld CursorAddress
    lda Covered
    mov m,a

    lxi h,Character
    mov a,m
    cpi ESCAPE_CODE
    jz Escape
    lda EscapeCount
    ora a
    jnz Escape
    mov a,m
    cpi RUBOUT
    jz Control::LookUp

    ; With all 256 characters, every other code is a character.
    lda TextMode
    ora a
    jz Show

    mov a,m
    cpi PADDING
    jz ShowCursor
    ani ~REVERSED & $FF
    mov m,a
    sbi ' '
    jm Control

    ; Makes a letter a capital, unless lowercase is on or the letters are graphics.
    lda Command
    mov b,a
    ani MODE_BITS
    cpi LOWER_HALF
    jnz Show
    mov a,b
    ani LOWERCASE
    jnz Show
    mov a,m
    sbi 'a'
    jm Show
    sbi 'z' + 1 - 'a'
    jp Show
    adi 'z' + 1 - ('a' - 'A')
    mov m,a

    ;; Shows the character and moves on.
    ;; Also: CHAR1 (VIOFM77)
    Show:
    call Controls::Insert
    call Controls::Forward

    ;; Ends by working out the cursor's address and showing it.
    ;; Also: BMP10 (VIOFM77)
    PlaceCursor:
    call Controls::Address

    ;; Ends by showing the cursor.
    ;; Also: BMP1 (VIOFM77)
    ShowCursor:
    call Controls::ShowCursor
    pop psw
    pop b
    pop d
    pop h
    ret
.endproc

.endscope

;; The routines that move the cursor and change the screen, most of them for a control code.
.scope Controls

;; Moves the cursor right, past protected characters, and to the next line at the end of one. After a scroll or a return
;; to the top, it looks for the protection of another byte than the one the cursor is now at.
;; Also: BMPCUR (VIOFM77)
.proc Forward
    call Advance
    cz NextLine
    lda Protecting
    xchg
    ana m
    jm Forward
    ret
.endproc

;; Moves the cursor down a line.
;; Also: LFEED (VIOFM77)
.proc LineFeed
    lxi h,CursorLine
    ; Falls into NextLine.
.endproc

;; Moves the cursor down a line, and scrolls or goes back to the top after the last.
;; In: HL = <CursorLine>
;; Also: BMPCUR1 (VIOFM77)
.proc NextLine
    inr m
    lda LastLine
    cmp m
    rp
    dcr m
    ; Falls into Scroll.
.endproc

;; Scrolls the screen up a line, or takes the cursor to the top: with <WRAP_AROUND>, or with all 256 characters.
;; In: HL = <CursorLine>
;; Also: SCROLL (VIOFM77)
.proc Scroll
    lda Command
    ani WRAP_AROUND | MODE_BITS
    jm ToTop
    cpi ALL_CHARACTERS
    jnz MoveUp

    ;; Puts the cursor at the top left.
    ;; Also: SCROLL3 (VIOFM77)
    ToTop:
    xra a
    mov m,a
    inx h
    mov m,a
    ret

    ;; Moves every line but the first up one. The subtraction needs no borrow for any of the four sizes.
    ;; Also: SCROLL1 (VIOFM77)
    MoveUp:
    lhld LineLength
    push h
    xchg
    lhld ScreenLength
    mov a,l
    sub e
    mov c,a
    mov b,h
    xchg
    lxi d,Screen
    dad d
    call Memory::Copy

    ;; Blanks the last line.
    ;; Also: SCROLL2 (VIOFM77)
    BlankLast:
    jmp DeleteLine::BlankLine
.endproc

.endscope

; The rest of the terminal: control codes and escape sequences.
.scope Terminal continued

;; Does what a control code says, from the program's own table if it has one, or from <Tables::ControlCodes>.
;; In: HL = <Character>
;; Also: CONTROL (VIOFM77)
.proc Control
    xchg
    lhld UserControls
    mov a,h
    ora a
    ldax d
    jz OwnTable
    call Tables::Find
    jnz Run

    ;; Looks in the firmware's table.
    ;; Also: NOUSER (VIOFM77)
    OwnTable:
    lda Character

    ; Looks for the code in A.
    LookUp:
    lxi h,Tables::ControlCodes
    call Tables::Find
    jz Write::ShowCursor

    ;; Runs a routine with DE = <CursorColumn>, and has it return to where a written character ends.
    ;; In: HL = the routine
    ;; Also: FNDCTRL (VIOFM77)
    Run:
    lxi d,Write::PlaceCursor
    push d
    lxi d,CursorColumn
    pchl
.endproc

;; Takes a character of an escape sequence, ESC the first. From the second on, runs the sequence's routine for each,
;; until one ends the sequence.
;;
;; A program's own table is searched for the character just taken, not the sequence's code, so in a sequence of
;; more characters it is looked in again for each.
;; In: HL = <Character>
;; Also: ESCAPE (VIOFM77)
.proc Escape
    lxi d,Write::PlaceCursor
    push d
    xchg
    lxi h,EscapeCount
    mov a,m
    inr m
    ora a
    rz

    ; Keeps the second as the sequence's code.
    dcr a
    inx h
    ldax d
    jnz Search
    mov m,a

    ;; Looks in the program's table.
    ;; Also: ESCAP1 (VIOFM77)
    Search:
    lhld UserEscapes
    mov a,h
    ora a
    ldax d
    jz OwnTable
    call Tables::Find
    jnz Run

    ;; Looks in the firmware's table.
    ;; Also: NUESC (VIOFM77)
    OwnTable:
    lda EscapeCode
    ani CAPITAL_MASK
    lxi h,Tables::EscapeSequences
    call Tables::Find
    jz EndEscape

    ;; Runs a routine with A = the command byte and DE = <SetCommand>, for it to change the one and jump to the other.
    ;; In: HL = the routine
    ;; Also: FNDESC (VIOFM77)
    Run:
    lda Command
    lxi d,SetCommand
    pchl
.endproc

.endscope
