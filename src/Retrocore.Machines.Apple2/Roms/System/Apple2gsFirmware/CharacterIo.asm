; retrocore: style=strict
;; The Apple IIgs's 80-column firmware, $C800-$CA7B: Pascal 1.0's hooks at $C800, $C84D and $C9AA, starting the
;; firmware for BASIC, the keyboard wait, BASIC's character input and output through slot 3 (printing, reading keys
;; with escape mode), the cursor's column, Pascal's init, read, write and GOTOXY, and a text row's base address.

; Pascal.

;; What <Pascal::Read> returns in X for Pascal 1.0, slot 3's page, where Pascal 1.1 gets 0.
PASCAL10_READ_X = $C3

;; What Pascal's GOTOXY adds to its column and line: they arrive as characters from the space up.
GOTOXY_BIAS = ' ' & ASCII_BITS

;; <EightyColumns::GotoXYColumn> while <Pascal::GotoXY> waits for a GOTOXY's column.
GOTOXY_WAITING = $FF

; The text screen's layout.

;; A text line's bits 1 and 2, once bit 0 is shifted out: which page of the screen's four the line is in.
TEXT_LINE_PAGE_BITS = %00000011

;; A text line's bits 3 and 4: which third of the screen the line is in, each third $28 bytes on from the last.
TEXT_LINE_THIRD_BITS = %00011000

;; What an odd text line adds to its base address: it is in the second half of its page.
TEXT_ODD_LINE = $80

; The macro that builds the escape-mode tables.

;; One escape-mode key and the control code it performs, for <CharacterIo::EscapeKeys> and
;; <CharacterIo::EscapeCodes>.
;; Parameters:
;;   key = the key, as typed: its high bit is cleared
;;   code = the control code, with <CharacterIo::ESCAPE_STAY> to stay in escape mode after it
.macro EscapeEntry key, code
    .ident(.sprintf("ESCAPE_KEY_%d", ESCAPE_ENTRIES)) = (key) & ASCII_BITS
    .ident(.sprintf("ESCAPE_CODE_%d", ESCAPE_ENTRIES)) = code
    .set ESCAPE_ENTRIES, ESCAPE_ENTRIES + 1
.endmacro

; Pascal: Pascal 1.0's init hook, at the start of the $C800 ROM.
.scope Pascal continued

;; Pascal 1.0's init hook: goes to <Pascal::Init10>.
;;
;; At $C800. Apple's listing says the three hooks at $C800, $C84D and $C9AA are only used by Pascal 1.0.
.proc Init10Entry
    .assert * = $C800, "Pascal::Init10Entry must stay at $C800."
    jmp Init10
.endproc

.endscope

; CharacterIo: starting the firmware for BASIC.
.scope CharacterIo continued

;; Starts the firmware for BASIC, for `PR#3`: the Monitor in the language card made the ROM's, the hooks, the
;; firmware's own cursor and mode, and 80 columns with the alternate characters. Then the window is homed and cleared,
;; and the character printed.
;;
;; <CharacterIo::Enter> jumps here, with the caller's Y and X on the stack.
;; In: EightyColumns::CurrentCharacter = the character to print once started
;; Also: BASICINIT (IIEROM82, IIETRM85)
.proc Initialize
    jsr CopyMonitorToRam
    jsr SetSlot3Hooks
    jsr Control::Window40
    lda #0
    sta CursorCharacter
    lda #MODE_MOUSETEXT_OFF
    sta EightyColumns::Mode

    ; The window twice as wide, 80STORE and 80VID on.
    asl WindowWidth
    sta Store80On
    sta Columns80On
    sta AlternateCharactersOn
    jsr Control::HomeAndClear
    ldy EightyColumns::CursorColumn
    bra Print
.endproc

.endscope

;; Points the output hook at <BasicOutput> and the input hook at <BasicInput>.
;; Keeps: X, Y
;; Entry:
;;   Input = points only the input hook; the function behind the Monitor's <Apple2gsMonitor:SetHook> goes here
;; Also: C3HOOKS (IIETRM85)
.proc SetSlot3Hooks
    lda #<BasicOutput
    sta OutputHook
    lda #>BasicOutput
    sta OutputHookHigh

    ;; Points the input hook at <BasicInput>.
    ;; Also: C3IN (IIETRM85)
    Input:
    lda #<BasicInput
    sta InputHook
    lda #>BasicInput
    sta InputHookHigh
    rts
.endproc

;; Waits for a key, counting <RandomSeed>/<RandomSeedHigh> up meanwhile, and takes it.
;; Out: A = the key, with its high bit set
;; Keeps: X, Y
;; Also: GETKEY (IIEROM82, IIETRM85)
.proc WaitForKey
    inc RandomSeed
    bne Poll
    inc RandomSeedHigh

    ;; Takes a key when there is one.
    ;; Also: GETK2 (IIEROM82, IIETRM85)
    Poll:
    jsr TakeKey
    bpl WaitForKey
    rts
.endproc

;; The initials of the firmware's author, which nothing reads.
AuthorInitials:
    .byte "FJB"

    ; Unused, up to Pascal 1.0's read hook.
    .byte $00, $00, $00

; Pascal: Pascal 1.0's read hook.
.scope Pascal continued

;; Pascal 1.0's read hook: goes to <Pascal::ReadEntry>.
;;
;; At $C84D.
.proc Read10Entry
    .assert * = $C84D, "Pascal::Read10Entry must stay at $C84D."
    jmp ReadEntry
.endproc

.endscope

; CharacterIo: BASIC's input and output.
.scope CharacterIo continued

;; The output function in 80 columns: prints the character in A, with Y back from
;; <SavedOutputY>, then goes on as <CharacterIo::InputKey> does.
;; In: A = the character
;; Out: A = the character
;; Also: BOUT (IIEROM82, IIETRM85)
.proc Output
    ldy SavedOutputY
    clc
    ; A bcs, never taken: it skips InputKey's sec.
    .byte $B0
    ; Falls into InputKey.
.endproc

;; The function behind the Monitor's <KeyboardIn>, in 80 columns: saves the character, Y and X, then
;; <CharacterIo::InputOrOutput> with the carry set.
;; In: A = the character under the cursor
;; Out: A = the key
;; Also: BIN (IIETRM85)
.proc InputKey
    sec
    sta EightyColumns::CurrentCharacter
    phy
    phx
    ; Falls into InputOrOutput.
.endproc

;; The shared path of the hooks and the functions: <CharacterIo::Input> with the carry set, else
;; <CharacterIo::Print>.
;;
;; <CharacterIo::Enter> jumps here, with the caller's Y and X on the stack.
;; Also: C8BASIC (IIEROM82, IIETRM85)
.proc InputOrOutput
    bcs Input
    ; Falls into Print.
.endproc

;; Prints <EightyColumns::CurrentCharacter>: makes it the cursor after Control-^, performs a control character, unless
;; they are off, or displays any other.
;;
;; A return while Control-S waits in the keyboard pauses until another key; a Control-C is left in the keyboard
;; for BASIC to find. <CharacterIo::Initialize> branches here.
;; Also: BPRINT (IIEROM82, IIETRM85)
.proc Print
    jsr SyncCursor

    ; A return with Control-S typed: wait for the next key.
    lda EightyColumns::CurrentCharacter
    cmp #KEY_RETURN
    bne NoWait
    ldx Keyboard
    bpl NoWait
    cpx #KEY_CONTROL_S
    bne NoWait
    bit KeyboardStrobe

    ;; Waits for the key after Control-S, and clears it unless it is Control-C.
    ;; Also: KBDWAIT (IIEROM82, IIETRM85)
    WaitForResume:
    ldx Keyboard
    bpl WaitForResume
    cpx #KEY_CONTROL_C
    beq NoWait
    bit KeyboardStrobe

    ;; Makes it the cursor, performs a control character, below the space, or displays any other.
    ;; Also: NOWAIT (IIEROM82, IIETRM85)
    NoWait:
    xba
    lda OutputState
    bpl NotCursor

    ; The character after Control-^ is the cursor from now on.
    xba
    sta CursorCharacter
    lda #CURSOR_TAKEN
    sta OutputState
    clc
    bra EndOutput

    ;; Control-^ was not the last character.
    NotCursor:
    xba
    and #ASCII_BITS
    cmp #' ' & ASCII_BITS
    bcs Display
    jsr Control::PerformUnlessDisabled
    bra EndOutput
.endproc

;; Displays <EightyColumns::CurrentCharacter> at the cursor, in the current video, and moves the cursor right,
;; starting a new line (<Control::CarriageReturn>) at the window's right edge.
;; Also: BPNCTL (IIEROM82, IIETRM85)
.proc Display
    lda EightyColumns::CurrentCharacter
    jsr Screen::StoreCharacter
    iny
    sty EightyColumns::CursorColumn
    cpy WindowWidth
    bcc EndOutput
    jsr Control::CarriageReturn
    ; Falls into EndOutput.
.endproc

;; Ends an output: clears <MODE_ESCAPES>.
;; Also: CTLON (IIETRM85)
.proc EndOutput
    lda #MODE_ESCAPES
    trb EightyColumns::Mode
    ; Falls into Finish.
.endproc

;; The common exit of BASIC's input and output: the Monitor's <CursorColumn> and the firmware's last from the
;; firmware's column, or 0 in 80 columns; the caller's X and Y back, and A = <EightyColumns::CurrentCharacter>.
;; Out: A = the character or key, X and Y = the caller's
;; Also: BIORET (IIEROM82, IIETRM85)
.proc Finish
    lda EightyColumns::CursorColumn
    bit Columns80State
    bpl StoreColumn
    lda #0

    ;; Stores the column in <CursorColumn> and <EightyColumns::LastCursorColumn>, then returns.
    ;; Also: SETALL (IIETRM85)
    StoreColumn:
    sta CursorColumn
    sta EightyColumns::LastCursorColumn
    plx
    ply
    lda EightyColumns::CurrentCharacter
    rts
.endproc

;; BASIC's input: puts back the character the Monitor's cursor replaced, then reads a key with the cursor shown.
;;
;; Without <MODE_ESCAPES> the key is returned as it is. With it, a return clears the bit, the right arrow
;; (Control-U) returns the character under the cursor, and the escape key enters <CharacterIo::EscapeMode>.
;; In: EightyColumns::CurrentCharacter = the character under the Monitor's cursor
;; Entry:
;;   NextKey = reads the next key; <CharacterIo::EscapeMode> returns here
;; Also: BINPUT (IIEROM82, IIETRM85)
.proc Input
    ldy CursorColumn
    lda EightyColumns::CurrentCharacter
    sta (TextBase),y
    jsr SyncCursor

    ;; Reads a key, with the cursor shown while it waits.
    ;; Also: B_INPUT (IIEROM82, IIETRM85)
    NextKey:
    jsr Screen::ShowCursor

    ;; Looks for a key, blinking the cursor.
    Poll:
    jsr WaitWithCursor
    bpl Poll
    sta EightyColumns::CurrentCharacter
    tay
    lda EightyColumns::Mode
    and #MODE_ESCAPES
    beq Finish
    cpy #KEY_RETURN
    bne NotReturn
    lda #MODE_ESCAPES
    trb EightyColumns::Mode

    ;; The escape key enters escape mode; the right arrow takes the character under the cursor.
    ;; Also: NOTACR (IIETRM85)
    NotReturn:
    cpy #KEY_ESCAPE
    beq EscapeMode
    cpy #KEY_RIGHT_ARROW
    bne Finish
    jsr Screen::ReadAtCursor
    ora #NORMAL_BIT
    sta EightyColumns::CurrentCharacter
    ; Always: the high bit is set.
    bne Finish
.endproc

;; Escape mode: shows the escape cursor, reads a key, makes it uppercase and performs its code from
;; <CharacterIo::EscapeCodes>, staying in escape mode when the code has <CharacterIo::ESCAPE_STAY>.
;;
;; Of the keys not in <CharacterIo::EscapeKeys>, Control-Q quits the firmware and returns Control-X as the key,
;; Control-E and Control-D turn the control characters on and off (<MODE_CONTROLS_OFF>), and any other ends escape
;; mode.
;; Also: ESCAPING (IIEROM82, IIETRM85)
.proc EscapeMode
    jsr Screen::ShowEscapeCursor
    jsr WaitForKey
    jsr Screen::RestoreCharacter
    jsr Upshift
    and #ASCII_BITS
    ldy #ESCAPE_COUNT - 1

    ;; Compares the key with one entry, from the end.
    ;; Also: ESC2 (IIEROM82, IIETRM85)
    Compare:
    cmp a:EscapeKeys,y
    beq Perform
    dey
    bpl Compare
    bmi Special

    ;; Performs the entry's code, then stays in escape mode or reads the next key.
    ;; Also: ESC3 (IIEROM82, IIETRM85)
    Perform:
    lda a:EscapeCodes,y
    and #ASCII_BITS
    jsr Control::Perform
    lda a:EscapeCodes,y
    bmi EscapeMode
    bpl Input::NextKey

    ;; Control-Q: quits the firmware, and returns Control-X as the key.
    ;; Also: ESCSPEC (IIEROM82, IIETRM85)
    Special:
    tay
    lda EightyColumns::Mode
    cpy #CONTROL_Q
    bne ControlsOn
    jsr Control::Quit
    lda #KEY_CONTROL_X
    sta EightyColumns::CurrentCharacter
    jmp Finish

    ;; Control-E: turns the control characters on.
    ;; Also: ESCSP1 (IIETRM85)
    ControlsOn:
    cpy #CONTROL_E
    bne ControlsOff
    and #<~MODE_CONTROLS_OFF

    ;; Stores the mode.
    ;; Also: ESCSP2 (IIETRM85)
    StoreMode:
    sta EightyColumns::Mode

    ;; Leaves escape mode for the next key.
    ;; Also: ESCNONE (IIEROM82), ESCSP3 (IIETRM85)
    Done:
    bra Input::NextKey

    ;; Control-D: turns the control characters off; any other key just leaves escape mode.
    ;; Also: ESCSP4 (IIETRM85)
    ControlsOff:
    cpy #CONTROL_D
    bne Done
    ora #MODE_CONTROLS_OFF
    ; Always: the mode is not 0 now.
    bne StoreMode
.endproc

; The escape-mode keys and their codes.

;; On a code in <CharacterIo::EscapeCodes>: escape mode goes on after it.
ESCAPE_STAY = $80

;; The escape keys <EscapeEntry> has added so far.
.set ESCAPE_ENTRIES, 0

    EscapeEntry '@', CONTROL_L                                  ; home and clear the window
    EscapeEntry 'A', CONTROL_BACKSLASH                          ; right
    EscapeEntry 'B', CONTROL_H                                  ; left
    EscapeEntry 'C', CONTROL_J                                  ; down
    EscapeEntry 'D', CONTROL_UNDERSCORE                         ; up
    EscapeEntry 'E', CONTROL_RIGHT_BRACKET                      ; clear to the end of the line
    EscapeEntry 'F', CONTROL_K                                  ; clear to the end of the window
    EscapeEntry 'I', CONTROL_UNDERSCORE | ESCAPE_STAY           ; up
    EscapeEntry 'J', CONTROL_H | ESCAPE_STAY                    ; left
    EscapeEntry 'K', CONTROL_BACKSLASH | ESCAPE_STAY            ; right
    EscapeEntry 'M', CONTROL_J | ESCAPE_STAY                    ; down
    EscapeEntry '4', CONTROL_Q                                  ; 40 columns
    EscapeEntry '8', CONTROL_R                                  ; 80 columns
    EscapeEntry KEY_BACKSPACE, CONTROL_H | ESCAPE_STAY          ; the left arrow
    EscapeEntry KEY_LINE_FEED, CONTROL_J | ESCAPE_STAY          ; the down arrow
    EscapeEntry KEY_CONTROL_K, CONTROL_UNDERSCORE | ESCAPE_STAY ; the up arrow
    EscapeEntry KEY_RIGHT_ARROW, CONTROL_BACKSLASH | ESCAPE_STAY ; the right arrow

;; How many escape keys there are: the length of <CharacterIo::EscapeKeys> and <CharacterIo::EscapeCodes>.
;; Also: ESCNUM (IIEROM82, IIETRM85)
ESCAPE_COUNT = ESCAPE_ENTRIES

;; The control code each of <CharacterIo::EscapeKeys> performs, with <CharacterIo::ESCAPE_STAY>.
;; Also: ESCCHAR (IIEROM82, IIETRM85)
EscapeCodes:
.repeat ESCAPE_ENTRIES, index
    .byte .ident(.sprintf("ESCAPE_CODE_%d", index))
.endrepeat

;; The escape-mode keys, with their high bits clear, which <CharacterIo::EscapeMode> looks up.
;; Also: ESCTAB (IIEROM82, IIETRM85)
EscapeKeys:
.repeat ESCAPE_ENTRIES, index
    .byte .ident(.sprintf("ESCAPE_KEY_%d", index))
.endrepeat

.endscope

;; Brings the firmware's cursor up to date with the Monitor's: the line from <Apple2gsMonitor:CV>, then the column
;; (<SyncColumn>).
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
;; Also: CSETUP (IIETRM85)
.proc SyncCursor
    ldy CV
    sty EightyColumns::CursorLine
    ; Falls into SyncColumn.
.endproc

;; Brings the firmware's column up to date with the Monitor's: <CursorColumn> unless it is the one the firmware stored
;; last, and 0 when it is not inside the window.
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
.proc SyncColumn
    ldy CursorColumn
    cpy EightyColumns::LastCursorColumn
    bne CheckColumn
    ldy EightyColumns::CursorColumn

    ;; The column 0 unless it is inside the window.
    ;; Also: CS2 (IIETRM85)
    CheckColumn:
    cpy WindowWidth
    bcc StoreColumn
    ldy #0
    ; Falls into StoreColumn.
.endproc

;; Moves the cursor to column Y, for the firmware and the Monitor, whose <CursorColumn> is 0 in 80 columns.
;; In: Y = the column
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
.proc StoreColumn
    sty EightyColumns::CursorColumn
    bit Columns80State
    bpl Store
    ldy #0

    ;; The Monitor's column, and the firmware's note of it.
    Store:
    sty CursorColumn
    sty EightyColumns::LastCursorColumn
    ldy EightyColumns::CursorColumn
    rts
.endproc

;; The function that moves the cursor left, for the Monitor's <Apple2gsMonitor:Backspace>.
;; Out: A = the column, negative when the cursor was in the first one and is now at column 255, Y = A
;; Keeps: X
;; Entry:
;;   Store = moves the cursor to column Y
.proc CursorLeft
    jsr SyncColumn
    dey

    ;; Moves the cursor to column Y.
    Store:
    jsr StoreColumn
    tya
    rts
.endproc

;; The function that moves the cursor to the window's last column, for the Monitor's <Apple2gsMonitor:Backspace>.
;; In: A = the window's width
;; Out: A = the column, Y = A
;; Keeps: X
.proc CursorToLineEnd
    dec a
    tay
    bra CursorLeft::Store

    ; Unused, up to Pascal 1.0's write hook.
    .byte $00, $00
.endproc

; Pascal: Pascal 1.0's write hook, init and read.
.scope Pascal continued

;; Pascal 1.0's write hook: writes <EightyColumns::CurrentCharacter> through <Pascal::WriteEntry>.
;;
;; At $C9AA.
.proc Write10Entry
    .assert * = $C9AA, "Pascal::Write10Entry must stay at $C9AA."
    lda EightyColumns::CurrentCharacter
    jmp WriteEntry
.endproc

;; Starts the firmware for Pascal 1.0: as <Pascal::Init>, with <MODE_PASCAL10> too.
;;
;; <Pascal::Init10Entry> jumps here.
;; Out: X = 0
;; Also: PINIT1_0 (IIEROM82, IIETRM85)
.proc Init10
    lda #MODE_PASCAL | MODE_PASCAL10 | MODE_MOUSETEXT_OFF
    ; Always: the mode is not 0.
    bne Init::SetMode
.endproc

;; Starts the firmware for Pascal: the mode, 80 columns, the alternate characters, the firmware's own cursor, Pascal's
;; video and the window cleared, then the cursor shown.
;;
;; <Pascal::InitEntry> jumps here.
;; Out: X = 0
;; Entry:
;;   SetMode = starts with the mode in A; <Pascal::Init10> branches here
;; Also: PINIT (IIEROM82, IIETRM85)
.proc Init
    lda #MODE_PASCAL | MODE_MOUSETEXT_OFF

    ;; Starts with the mode in A.
    ;; Also: PINIT2 (IIEROM82, IIETRM85)
    SetMode:
    sta EightyColumns::Mode
    sta Store80On
    sta Columns80On
    sta AlternateCharactersOn
    lda #0
    sta CursorCharacter
    jsr Setup
    jsr Control::HomeAndClear
    bra Write::SaveBase
.endproc

;; Pascal's read: waits for a key and returns it with its high bit clear.
;;
;; <Pascal::ReadEntry> jumps here.
;; Out: A = <EightyColumns::CurrentCharacter> = the key, with its high bit clear; X = 0, or <PASCAL10_READ_X> for
;;   Pascal 1.0
;; Also: PREAD (IIEROM82, IIETRM85)
.proc Read
    jsr Setup
    jsr WaitForKey
    and #ASCII_BITS
    sta EightyColumns::CurrentCharacter
    ldx #0
    lda EightyColumns::Mode
    and #MODE_PASCAL10
    beq Done
    ldx #PASCAL10_READ_X

    ;; Returns the key.
    ;; Also: PREADRET2 (IIEROM82, IIETRM85)
    Done:
    lda EightyColumns::CurrentCharacter
    rts
.endproc

.endscope

; Pascal: write and GOTOXY.
.scope Pascal continued

;; Pascal's write: takes a GOTOXY's column or line, performs a control character, or displays any other and moves
;; the cursor right, to the next line's start at the window's right edge. Then the line's base is saved and the
;; cursor shown.
;;
;; <Pascal::WriteEntry> jumps here.
;; In: A = the character
;; Out: X = 0
;; Entry:
;;   SaveBase = saves <TextBase>/<TextBaseHigh>, then shows the cursor; <Pascal::GotoXY>, <Pascal::WriteControl> and
;;     <Pascal::Init> go here
;;   ShowCursor = shows the cursor, X = 0; <Pascal::StoreGotoColumn> goes here
;; Also: PWRITE (IIEROM82, IIETRM85)
.proc Write
    and #ASCII_BITS
    tax
    jsr Setup
    lda #MODE_GOTOXY
    bit EightyColumns::Mode
    bne GotoXY

    ; A control character has neither bit 5 nor bit 6, as RangeMask's $60 tests.
    txa
    bit a:RangeMask
    beq WriteControl

    ; Any other character, in Pascal's video.
    ldy EightyColumns::CursorColumn
    bit InverseMask
    bpl Store
    ora #NORMAL_BIT

    ;; Stores the character and moves the cursor right, to the next line's start at the window's right edge.
    ;; Also: PWRI (IIETRM85)
    Store:
    jsr Screen::WriteCharacter
    iny
    sty EightyColumns::CursorColumn
    cpy WindowWidth
    bcc SaveBase
    stz EightyColumns::CursorColumn
    jsr Control::LineFeed

    ;; Saves <TextBase>/<TextBaseHigh> for the next call, then shows the cursor.
    ;; Also: DOBASL (IIETRM85)
    SaveBase:
    lda TextBase
    sta EightyColumns::SavedTextBase
    lda TextBaseHigh
    sta EightyColumns::SavedTextBaseHigh

    ;; Shows the cursor and returns X = 0.
    ;; Also: PWRITERET (IIEROM82, IIETRM85)
    ShowCursor:
    jsr Screen::FlipCursor
    ldx #0

    ;; The return, whose opcode, $60, is the mask the control character test uses.
    ;; Also: PRTS (IIETRM85)
    RangeMask:
    rts
.endproc

;; A GOTOXY's next character, less <GOTOXY_BIAS>: its column first, then its line, which moves the cursor and ends
;; the GOTOXY.
;; In: X = the character
;; Also: GETX (IIETRM85)
.proc GotoXY
    jsr Screen::FlipCursor
    txa
    sec
    sbc #GOTOXY_BIAS
    bit EightyColumns::GotoXYColumn
    bmi StoreGotoColumn

    ; The line (GETY in Apple's listing): the cursor moves to it and the column.
    sta EightyColumns::CursorLine
    sta CV
    jsr RowBase
    lda EightyColumns::GotoXYColumn
    sta EightyColumns::CursorColumn
    lda #<~MODE_GOTOXY
    and EightyColumns::Mode
    sta EightyColumns::Mode
    ; Always: the mode has MODE_PASCAL.
    bne Write::SaveBase
.endproc

;; Pascal's control characters: Control-^ starts a GOTOXY; any other is performed.
;; In: X = the code
;; Also: PCTL (IIETRM85)
.proc WriteControl
    jsr Screen::FlipCursor
    txa
    cmp #CONTROL_CARET
    beq StartGotoXY
    jsr Control::Perform
    bra Write::SaveBase

    ;; Control-^: sets <MODE_GOTOXY>, with the column not yet received.
    ;; Also: STARTXY (IIEROM82, IIETRM85)
    StartGotoXY:
    lda #MODE_GOTOXY
    tsb EightyColumns::Mode
    lda #GOTOXY_WAITING
    ; Falls into StoreGotoColumn.
.endproc

;; Stores A as the GOTOXY's column, then shows the cursor. <Pascal::GotoXY> branches here.
;; Also: PSETX (IIETRM85)
StoreGotoColumn:
    sta EightyColumns::GotoXYColumn
    bra Write::ShowCursor

.endscope

;; Sets <TextBase>/<TextBaseHigh> to a text row's address on page one, without the window.
;; In: A = the row, 0-23
;; Out: A = the address's low byte, carry = clear
;; Keeps: X, Y
;; Also: BASCALC (IIETRM85)
.proc RowBase
    ; The high byte: page one's, plus the row's page.
    pha
    lsr a
    and #TEXT_LINE_PAGE_BITS
    ora #>TextPage1
    sta TextBaseHigh

    ; The low byte: $80 for an odd row (bit 0, now in the carry), plus $28 for each third.
    pla
    and #TEXT_LINE_THIRD_BITS
    bcc StoreLow
    ; The carry is set, so this adds TEXT_ODD_LINE.
    adc #TEXT_ODD_LINE - 1

    ;; Stores the low byte and multiplies its third by five.
    ;; Also: BSCLC2 (IIEROM82, IIETRM85)
    StoreLow:
    sta TextBase
    asl a
    asl a
    ora TextBase
    sta TextBase
    rts
.endproc
