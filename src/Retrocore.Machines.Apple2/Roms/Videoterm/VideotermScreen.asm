; retrocore: style=strict
;; The screen, the keyboard and the control characters, at $C800-$CAFF

;; Sets the card up if it is not, and has the monitor show it.
;;
;; <State> says whether it is set up: turning the Apple on leaves something else there.
;; Also: SETUP (VTERM82)
.proc SetUp
    lda State
    and #STATE_SETUP
    cmp #STATE_READY
    beq ShowCard

    ;; Sets the card up whatever it was: clears the screen, with its defaults.
    ;; Also: RESTART (VTERM82)
    Restart:
    lda #STATE_READY
    sta State
    sta Flags                       ; None of the flags that this version reads.
    lda #0
    sta ScreenStart
    jsr ClearScreen

    ; Give the 6845 its registers.
    ldx #0

    ;; Also: LOOP (VTERM82)
    NextRegister:
    txa
    sta CrtcAddress
    lda CrtcTable,x
    sta CrtcData
    inx
    cpx #CRTC_REGISTERS
    bne NextRegister

    ;; Also: SETEXIT (VTERM82)
    ShowCard:
    sta Annunciator0On              ; Videx's Soft Video Switch shows the card's screen.
    rts
.endproc

;; Returns to BASIC, from every call of it. It first goes back to the Apple's own screen if Control-Z 1 asked for it.
;; Also: EXIT (VTERM82)
.proc ReturnToBasic
    lda Flags
    and #FLAG_LEAVING
    beq RestoreRegisters
    jsr SetScreen
    jsr VerticalTab
    jsr SetKeyboard

    ;; Also: NORMOUT (VTERM82)
    RestoreRegisters:
    pla
    tay
    pla
    tax
    pla
    rts
.endproc

;; Waits for a key, with the cursor where the next character goes.
;; Out: A = the key, with bit 7 set
;; Also: RDKEY (VTERM82)
.proc ReadKey
    jsr PlaceCursor

    ;; Waits for a key, counting <RandomSeed> up as the Monitor's KEYIN does. Videx's listing has that name here too.
    Wait:
    inc RandomSeed
    bne Poll
    inc RandomSeedHigh

    ;; Also: KEYIN2 (VTERM82)
    Poll:
    .assert * = $C84D, "Pascal 1.0 reads a key at $C84D."
    lda Keyboard
    bpl Wait
    jsr TranslateKey
    bcc Wait

    ;; Takes the key from the keyboard.
    ;; Out: carry = clear
    ;; Also: NOKEY (VTERM82)
    TakeKey:
    bit KeyboardStrobe
    clc
    rts
.endproc

;; Turns a key of the Apple's keyboard, which has no lowercase, into the character it stands for.
;;
;; Control-K is a left bracket, and Control-A turns lowercase on and off. While it is on, Control-K is a left brace, and
;; letters are lowercase unless a shift key is down, which <ShiftKey> shows if the keyboard has the shift wire. With
;; shift, the keys M, N and P give a right bracket, a caret and an at sign, which are made letters again, and 0 is made
;; a right brace.
;; In: A = the key, with bit 7 set
;; Out: A = the character, with bit 7 set, carry = clear for a Control-A, which is no character
;; Keeps: X, Y
;; Also: KEYSTAT (VTERM82)
.proc TranslateKey
    cmp #BRACKET_KEY
    bne CheckCaseKey
    lda #'[' | HIGH_BIT

    ;; Also: NOTK (VTERM82)
    CheckCaseKey:
    cmp #CASE_KEY
    bne CheckCase
    lda Flags
    eor #FLAG_LOWERCASE
    sta Flags
    bcs ReadKey::TakeKey            ; Always, from the compare.

    ;; Also: NTSHFT (VTERM82)
    CheckCase:
    pha
    lda Flags
    asl a
    asl a                           ; The carry is now FLAG_LOWERCASE.
    pla
    bcc Done
    cmp #'0' | HIGH_BIT
    bcc Done

    bit ShiftKey
    bmi MakeLowercase
    cmp #'0' | HIGH_BIT
    beq ShiftedZero
    cmp #'@' | HIGH_BIT
    bne NotShiftedP
    lda #'P' | HIGH_BIT

    ;; Videx's listing calls this NOT@.
    NotShiftedP:
    cmp #'[' | HIGH_BIT
    bcc Done
    and #.lobyte(~$30)              ; A right bracket to M, a caret to N.
    bne Done                        ; Always.

    ;; Also: ZERO (VTERM82)
    ShiftedZero:
    lda #']' | HIGH_BIT

    ;; Also: NOSHIFT (VTERM82)
    MakeLowercase:
    ora #LOWERCASE_BIT

    ;; Also: INDONE (VTERM82)
    Done:
    pha
    and #.lobyte(~HIGH_BIT)
    sta Character                   ; For Pascal.
    pla
    sec
    rts
.endproc

;; What the 6845's registers 0 to 15 are set to, for 80 columns by 24 rows of characters 9 dots wide and 9 lines tall.
;;
;; The 50 Hz version of the ROM differs here alone.
;; Also: TABLE (VTERM82)
CrtcTable:
    .byte 124 - 1                   ; Characters in a line, with the blanking: 15.6 kHz at 1.94 million a second.
    .byte COLUMNS
    .byte 94                        ; Where the horizontal sync starts.
    .byte $2F                       ; The syncs' widths: 15 characters, and 2 lines.
    .byte 28 - 1                    ; Rows in a picture, with the blanking.
    .byte 8                         ; More lines: 260 in all, 60 times a second.
    .byte ROWS
    .byte 25                        ; The row where the vertical sync starts.
    .byte 0                         ; Not interlaced.
    .byte 9 - 1                     ; Lines in a row.
    .byte $E0                       ; The cursor: from line 0, blinking every 32 pictures.
    .byte 8                         ; To line 8: a block.
    .byte 0, 0                      ; The screen's start.
    .byte 0, 0                      ; The cursor's address.

;; Shows a character for BASIC, at BASIC's cursor if it has moved that to another row or to the right.
;; In: A = the character
;; Also: BASOUT1 (VTERM82)
.proc ShowForBasic
    sta Character

    ; VTAB changes the cursor's row, and HTAB and TAB its column.
    lda CursorRowOfMonitor
    cmp CursorRow
    beq CheckColumn
    sta CursorRow
    jsr MoveToRow

    ;; Also: CVOK (VTERM82)
    CheckColumn:
    lda CursorColumn
    cmp Column
    bcc ShowCharacter               ; What is to the left is taken for SetCursorColumn's.
    sta Column
    ; Falls into ShowCharacter.
.endproc

;; Shows <Character>, and puts the 6845's cursor after it.
;; In: Character = the character
;; Also: PSCLOUT (VTERM82)
.proc ShowCharacter
    lda Character
    jsr TakeCharacter
    ; Falls into PlaceCursor.
.endproc

;; Puts the 6845's cursor at <Column> in the cursor's row. In column 80, after a full line, it stays where it was.
;; Keeps: X, Y
;; Also: CSRMOV (VTERM82)
.proc PlaceCursor
    lda #CRTC_CURSOR_LOW
    sta CrtcAddress
    lda Column
    cmp #COLUMNS
    bcs Exit
    adc RowBase
    sta CrtcData
    lda #CRTC_CURSOR_HIGH
    sta CrtcAddress
    lda #0
    adc RowBaseHigh
    sta CrtcData

    ;; Also: RTS6 (VTERM82)
    Exit:
    rts
.endproc

;; Does what a key after ESC asks for, if it is an at sign or A to G.
;; In: A = the key, with bit 7 set
;; Also: ESC1 (VTERM82)
.proc RunEscape
    eor #'@' | HIGH_BIT
    cmp #ESCAPE_KEYS
    bcs SetState::Exit
    tay
    lda #ROUTINE_PAGE
    pha
    lda EscapeTable + SHARED_COPY,y
    pha
    rts                             ; To the routine.
.endproc

    nop

;; Clears from the cursor to the end of its row. In column 80, after a full line for Pascal, it clears the first column
;; of the next one.
;; Out: Y = <COLUMNS>, or one more from column 80, carry = set
;; Also: CLREOL (VTERM82)
.proc ClearToEndOfLine
    ldy Column

    ;; Clears the row that <RowBase> has from a column on.
    ;; In: Y = the column
    ;; Out: Y = <COLUMNS>, or one more from column 80, carry = set
    ;; Also: CLEOLZ (VTERM82)
    FromColumn:
    lda #SPACE

    ;; Also: CLEOL2 (VTERM82)
    NextColumn:
    jsr PutCharacter
    iny
    cpy #COLUMNS
    bcc NextColumn
    rts
.endproc

;; Starts a command that Control-Z gives, whose digit is next.
;; Also: LEADIN (VTERM82)
.proc StartOption
    lda #STATE_READY | PENDING_OPTION
    ; Falls into SetState.
.endproc

;; Keeps how much of a command is still to come.
;; In: A = the new <State>
;; Keeps: A, X, Y
;; Also: PSAVE (VTERM82)
.proc SetState
    sta State

    ;; Also: RTS3 (VTERM82)
    Exit:
    rts
.endproc

;; Starts a cursor position, which Control-^ gives: a column and a row, each with 32 added.
;; Also: GOXY1 (VTERM82)
.proc StartPosition
    lda #STATE_READY | PENDING_POSITION
    bne SetState                    ; Always.
.endproc

;; Beeps the Apple's speaker.
;; Also: BELL (VTERM82)
.proc Beep
    ldy #192

    ;; Also: BELL1 (VTERM82)
    HalfCycle:
    ldx #128

    ;; Also: BELL2 (VTERM82)
    Delay:
    dex
    bne Delay
    lda Speaker
    dey
    bne HalfCycle
    rts
.endproc

;; Shows a character at the cursor and moves the cursor on, first to the next line if this one is full.
;; In: A = the character
;; Also: STOADV (VTERM82)
.proc ShowAndAdvance
    ldy Column
    cpy #COLUMNS
    bcc HasRoom
    pha
    jsr NewLine
    pla

    ;; Also: NOT81 (VTERM82)
    HasRoom:
    ldy Column
    jsr PutCharacter
    ; Falls into Advance.
.endproc

;; Moves the cursor a column to the right, and for BASIC from the last column to the next line.
;; Also: ADVANCE (VTERM82)
.proc Advance
    inc Column
    bit WrapsAtOnce
    bpl Exit
    lda Column
    cmp #COLUMNS
    bcs NewLine

    ;; Also: RTS8 (VTERM82)
    Exit:
    rts
.endproc

;; Clears from the cursor to the end of the screen.
;; Also: CLREOP (VTERM82)
.proc ClearToEndOfScreen
    ldy Column
    lda CursorRow

    ;; Clears from a column of a row to the end of the screen.
    ;; In: A = the row, Y = the column
    ;; Also: CLEOP1 (VTERM82)
    NextRow:
    pha
    jsr RowAddress::OfRow
    jsr ClearToEndOfLine::FromColumn
    ldy #0
    pla
    adc #0                          ; Clearing left the carry set.
    cmp #ROWS
    bcc NextRow
    bcs MoveToRowFar                ; Always.
.endproc

;; Clears the screen and puts the cursor at its top left.
;; Also: CLSCRN (VTERM82)
.proc ClearScreen
    jsr MoveHome
    tya                             ; MoveHome left Y 0.
    beq ClearToEndOfScreen::NextRow ; Always.
.endproc

;; Puts the cursor at the top left. Videx's listing calls it HOME, as Apple does the Monitor's.
;; Out: Y = 0
.proc MoveHome
    lda #0
    sta Column
    sta CursorRow
    tay
    beq MoveToRowFar                ; Always.
.endproc

;; Moves the cursor a column to the left, and from the first column to the end of the row above.
;; Also: BS (VTERM82)
.proc MoveLeft
    dec Column
    bpl SetState::Exit
    lda #COLUMNS - 1
    sta Column
    ; Falls into MoveUp.
.endproc

;; Moves the cursor up a row, unless it is in the first. Videx's listing calls it UP, as Apple does the Monitor's.
.proc MoveUp
    lda CursorRow
    beq SetState::Exit
    dec CursorRow
    ; Falls into MoveToRowFar.
.endproc

;; <MoveToRow>, for branches that don't reach it.
;; Also: JVTAB (VTERM82)
.proc MoveToRowFar
    jmp MoveToRow
.endproc

;; Takes the digit after a Control-Z: 0 sets the card up again, 1 leaves it for the Apple's own screen, 2 chooses the
;; first character set and 3 the second. Any other character is shown. The character is on the stack.
;; Also: NOTGOXY (VTERM82)
.proc TakeOption
    lda #STATE_READY
    sta State
    pla
    ora #HIGH_BIT
    cmp #'1' | HIGH_BIT
    bne CheckReset
    lda #FLAG_LEAVING
    sta Annunciator0Off             ; The Soft Video Switch shows the Apple's own screen.
    bne SetFlags                    ; Always.

    ;; Also: NOT1 (VTERM82)
    CheckFirstSet:
    cmp #'2' | HIGH_BIT
    bne CheckSecondSet

    ;; Chooses the first character set. Control-N does it too.
    ;; Also: LOLITE (VTERM82)
    FirstSet:
    lda #.lobyte(~FLAG_ALTERNATE)

    ;; Turns flags off.
    ;; In: A = the flags to keep
    ;; Keeps: X, Y
    ;; Also: FLGCLR (VTERM82)
    ClearFlags:
    and Flags

    ;; Also: FLGSAV (VTERM82)
    StoreFlags:
    sta Flags
    rts
.endproc

;; Shows a character for Pascal.
;; In: A = the character
;; Also: PSOUT (VTERM82)
.proc PascalOutput
    sta Character

    ;; Shows the character Pascal 1.0 has put in <Character>.
    Show:
    .assert * = $C9AA, "Pascal 1.0 shows a character at $C9AA."
    lsr WrapsAtOnce                 ; Bit 7 is clear now.
    jmp ShowCharacter
.endproc

;; Starts a new line.
;; Also: CRLF (VTERM82)
.proc NewLine
    jsr TakeControl::CarriageReturn
    ; Falls into LineFeed.
.endproc

;; Moves the cursor down a row, scrolling the screen if it is in the last.
;; Also: LF (VTERM82)
.proc LineFeed
    inc CursorRow
    lda CursorRow
    cmp #ROWS
    bcc RowAddress::OfRow
    dec CursorRow

    ; Start the screen a row further on. The carry, set, makes up the row.
    lda ScreenStart
    adc #ROW_SIXTEENTHS - 1
    and #START_MASK
    sta ScreenStart
    jsr RowAddress::OfStart
    lda #CRTC_START_LOW
    sta CrtcAddress
    lda RowBase
    sta CrtcData
    lda #CRTC_START_HIGH
    sta CrtcAddress
    lda RowBaseHigh
    sta CrtcData

    ; Clear the row that came in.
    lda #ROWS - 1
    jsr RowAddress::OfRow
    ldy #0
    jsr ClearToEndOfLine::FromColumn
    bcs MoveToRowFar                ; Always.
.endproc

; The rest of <TakeOption>.

;; Chooses the second character set, for a 3.
;; In: A = the character, with bit 7 set
;; Also: NOT2 (VTERM82)
.proc CheckSecondSet
    cmp #'3' | HIGH_BIT
    bne ShowFar

    ;; Chooses the second character set. Control-O does it too.
    ;; Also: HILITE (VTERM82)
    SecondSet:
    lda #FLAG_ALTERNATE
    ; Falls into SetFlags.
.endproc

; retrocore: ignore=keeps:X|Y -- a flag is on, so the BNE always branches
;; Turns flags on.
;; In: A = the flags, one at least
;; Keeps: X, Y
;; Also: FLGSET (VTERM82)
.proc SetFlags
    ora Flags
    bne TakeOption::StoreFlags      ; Always.
.endproc

;; Sets the card up again, for a 0.
;; In: A = the character, with bit 7 set
;; Also: NOT0 (VTERM82)
.proc CheckReset
    cmp #'0' | HIGH_BIT
    bne TakeOption::CheckFirstSet
    jmp SetUp::Restart
.endproc

;; <ShowAndAdvance>, for branches that don't reach it.
;; Also: JSTOADV (VTERM82)
.proc ShowFar
    jmp ShowAndAdvance
.endproc

;; Works out the address of the cursor's row, after <CursorRow> has changed. Videx's listing calls it VTAB, and the
;; entry that it falls into VTABZ, as Apple does the Monitor's.
;; Out: RowBase, RowBaseHigh = the address
;; Keeps: X, Y
.proc MoveToRow
    lda CursorRow
    ; Falls into RowAddress.
.endproc

;; Works out the address of a row in the card's memory.
.proc RowAddress
    ;; Works out a row's address.
    ;; In: A = the row
    ;; Out: RowBase, RowBaseHigh = the address
    ;; Keeps: X, Y
    OfRow:
    sta Row
    asl a
    asl a
    adc Row                         ; Five sixteens in a row.
    adc ScreenStart

    ;; Turns sixteens into an address.
    ;; In: A = the sixteens
    ;; Out: RowBase, RowBaseHigh = the address
    ;; Keeps: X, Y
    ;; Also: BASCLC1 (VTERM82)
    OfStart:
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    sta RowBaseHigh
    pla
    asl a
    asl a
    asl a
    asl a
    sta RowBase

    ;; Also: RTS2 (VTERM82)
    Exit:
    rts
.endproc

;; Shows a character, or does what a control character asks for.
;; In: A = the character, with bit 7 clear for a carriage return alone
;; Also: VIDOUT (VTERM82)
.proc TakeControl
    cmp #PASCAL_RETURN
    bne CheckControl

    ;; Puts the cursor in the first column.
    ;; Out: A = 0
    ;; Keeps: X, Y
    ;; Also: CR (VTERM82)
    CarriageReturn:
    lda #0
    sta Column
    rts

    ;; Also: VDOUT1 (VTERM82)
    CheckControl:
    ora #HIGH_BIT
    cmp #SPACE
    bcs ShowFar
    cmp #BELL_CHARACTER
    bcc Exit
    tay
    lda #ROUTINE_PAGE
    pha
    lda ControlTable - BELL_CHARACTER,y
    pha

    ;; Also: RTS4 (VTERM82)
    Exit:
    rts                             ; To the routine, if there is one.
.endproc

;; The page that the routines of <ControlTable> and <EscapeTable> start in.
ROUTINE_PAGE = $C9

;; The low byte of a routine's address, less 1, as the RTS that calls it takes it.
;; Parameters:
;;   routine = the routine, in page <ROUTINE_PAGE>
.macro Routine routine
    .assert .hibyte(routine - 1) = ROUTINE_PAGE, "The control characters' routines start in one page."
    .byte .lobyte(routine - 1)
.endmacro

;; What the control characters do, from Control-G to Control-_. <SetState::Exit> is for those that do nothing.
;; Also: CTLTBL (VTERM82)
ControlTable:
    Routine Beep                    ; Control-G
    Routine MoveLeft                ; Control-H
    Routine SetState::Exit          ; Control-I
    Routine LineFeed                ; Control-J
    Routine ClearToEndOfScreen      ; Control-K
    Routine ClearScreen             ; Control-L
    Routine NewLine                 ; Control-M
    Routine TakeOption::FirstSet    ; Control-N
    Routine CheckSecondSet::SecondSet ; Control-O
    Routine SetState::Exit          ; Control-P
    Routine SetState::Exit          ; Control-Q
    Routine SetState::Exit          ; Control-R
    Routine SetState::Exit          ; Control-S
    Routine SetState::Exit          ; Control-T
    Routine SetState::Exit          ; Control-U
    Routine SetState::Exit          ; Control-V
    Routine SetState::Exit          ; Control-W
    Routine SetState::Exit          ; Control-X
    Routine MoveHome                ; Control-Y
    Routine StartOption             ; Control-Z
    Routine SetState::Exit          ; Control-[
    Routine Advance                 ; Control-\
    Routine ClearToEndOfLine        ; Control-]
    Routine StartPosition           ; Control-^
    Routine MoveUp                  ; Control-_

;; Works out where in the card's memory a column of <RowBase>'s row is, and has the card show that part of it.
;; In: Y = the column
;; Out: X = the place in the page, carry = set if the page is <ScreenMemoryHigh> and clear if it is <ScreenMemory>
;; Keeps: Y
;; Also: PSNCALC (VTERM82)
.proc FindCharacter
    clc
    tya
    adc RowBase
    pha
    lda #0
    adc RowBaseHigh
    pha

    ; Bits 10-9 of the address choose the quarter, as bits 3-2 of a port's.
    asl a
    and #$0C
    tax
    lda CrtcAddress,x

    ; Bit 8 chooses the page.
    pla
    lsr a
    pla
    tax
    rts
.endproc

;; Puts a character in a column of <RowBase>'s row, from the character set that <Flags> choose.
;; In: A = the character, Y = the column
;; Out: A = the character, with the set in bit 7
;; Keeps: Y
;; Also: CHRPUT (VTERM82)
.proc PutCharacter
    ; FLAG_ALTERNATE goes in bit 7.
    asl a
    pha
    lda Flags
    lsr a
    pla
    ror a

    pha
    jsr FindCharacter
    pla
    bcs HighPage
    sta ScreenMemory,x
    bcc Exit                        ; Always.

    ;; Also: WRITE1 (VTERM82)
    HighPage:
    sta ScreenMemoryHigh,x

    ;; Also: WSKIP (VTERM82)
    Exit:
    rts
.endproc

;; Takes a character that a program sends: one to show, a control character, or the next of a command.
;; In: A = the character
;; Also: OUTPT1 (VTERM82)
.proc TakeCharacter
    pha
    lda #.lobyte(~FLAG_LEAVING)
    jsr TakeOption::ClearFlags
    sta Annunciator0On
    lda State
    and #STATE_PENDING
    bne InCommand
    pla
    jmp TakeControl

    ;; Also: LEAD (VTERM82)
    InCommand:
    and #PENDING_OPTION
    beq TakePosition
    jmp TakeOption

    ;; Also: GOXY3 (VTERM82)
    TakePosition:
    pla
    sec
    sbc #32

    ;; Also: GOTOXY (VTERM82)
    DropHighBit:
    and #.lobyte(~HIGH_BIT)
    pha
    dec State
    lda State
    and #PENDING_COUNT
    bne KeepColumn

    ; That was the row. One that is off the screen is not used, nor is such a column.
    pla
    cmp #ROWS
    bcs CheckColumn
    sta CursorRow

    ;; Also: BADY (VTERM82)
    CheckColumn:
    lda NewColumn
    cmp #COLUMNS
    bcs Move
    sta Column

    ;; Also: BADX (VTERM82)
    Move:
    jmp MoveToRow

    ;; Also: GOXY2 (VTERM82)
    KeepColumn:
    pla
    sta NewColumn
    rts
.endproc

;; Waits while Control-S stops a listing, until the next key. Control-C stays to be read, and ends the listing.
;; Out: A = the keyboard's last key
;; Keeps: X, Y
;; Also: STPLST (VTERM82)
.proc CheckPause
    lda Keyboard
    cmp #PAUSE_KEY
    bne Exit
    bit KeyboardStrobe

    ;; Also: STPLOOP (VTERM82)
    Wait:
    lda Keyboard
    bpl Wait
    cmp #BREAK_KEY
    beq Exit
    bit KeyboardStrobe

    ;; Also: STPDONE (VTERM82)
    Exit:
    rts
.endproc

;; Takes the key after an ESC that was typed. The keys I, J, K and M move the cursor up, left, right and down, and keep
;; the ESC going for another; the others are <RunEscape>'s.
.proc EscapeKey
    ;; Moves the cursor, for a key from I to M.
    ;; In: A = the key, with bit 7 set
    ;; Also: ESCNOW (VTERM82)
    Move:
    tay
    lda EscapeKeyTable + SHARED_COPY - FIRST_ESCAPE_KEY,y
    jsr RunEscape

    ;; Reads the key.
    ;; Also: ESCNEW (VTERM82)
    Read:
    jsr ReadKey
    cmp #LAST_ESCAPE_KEY + 1
    bcs Last
    cmp #FIRST_ESCAPE_KEY
    bcc Last
    cmp #'L' | HIGH_BIT
    bne Move

    ;; Also: ESC2 (VTERM82)
    Last:
    jmp RunEscape
.endproc

;; The first of the keys of <EscapeKeyTable>.
FIRST_ESCAPE_KEY = 'I' | HIGH_BIT

;; The last of them.
LAST_ESCAPE_KEY = 'M' | HIGH_BIT

    nop
