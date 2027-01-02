; retrocore: style=strict
;; The card's own page, $C300
;;
;; Programs and Pascal know the card by the bytes at $C305, $C307, $C30B and $C30C.

;; Where `PR#3` and `IN#3` go. The overflow flag, set, says so.
.proc BasicInitialize
    bit KnownReturn
    bvs StartCall                   ; Always.
.endproc

.assert .lobyte(*) = $05, "The card is known by the SEC at $C305."

;; Sends a character for BASIC, at $C307: the carry, clear, says so.
;; In: A = the character
;; Keeps: A, X, Y
.proc BasicOutput
    ;; Where a card's input starts, by Apple's rule. This card's hook goes to <ReadHook> instead.
    ;; Also: INFAKE (VTERM82)
    InputEntry:
    sec
    .byte OPCODE_BCC                ; Never taken: it hides the CLC.

    ;; Also: OUTENTR (VTERM82)
    Entry:
    .assert .lobyte(*) = $07, "The card is known by the CLC at $C307."
    clc
    clv
    bvc StartCall                   ; Always, over Pascal's table.
.endproc

.assert .lobyte(*) = $0B, "Pascal 1.1 finds its table at $C30B."

;; What Pascal 1.1 knows a card by: that it follows its firmware protocol, what it is, and its routines' offsets.
PascalTable:
    .byte PASCAL_GENERIC
    .byte DEVICE_80_COLUMNS
    .lobytes PascalInitialize, PascalRead, PascalWrite, PascalStatus

;; Sets the card up for Pascal 1.1. Videx's listing calls it INIT, as Apple does a routine of the Monitor.
;; Out: X = <CRTC_REGISTERS> if the card was not set up, where an error would be
.proc PascalInitialize
    jmp SetUp
.endproc

;; Reads a key for Pascal 1.1.
;; Out: A = the character, X = 0, no error
;; Also: READ (VTERM82)
.proc PascalRead
    jsr ReadKey
    and #.lobyte(~HIGH_BIT)
    ldx #0
    rts
.endproc

;; Shows a character for Pascal 1.1.
;; In: A = the character
;; Out: X = 0, no error
;; Also: WRITE (VTERM82)
.proc PascalWrite
    jsr PascalOutput
    ldx #0
    rts
.endproc

;; Says whether the card can show a character, which it always can, or has a key, for Pascal 1.1. Videx's listing calls
;; it STATUS.
;; In: A = 0 to ask whether it can show one, 1 whether it has a key
;; Out: carry = yes, X = 0, no error
.proc PascalStatus
    cmp #0
    beq Exit                        ; The compare set the carry.
    lda Keyboard
    asl a
    bcc Exit
    jsr TranslateKey

    ;; Also: STEXIT (VTERM82)
    Exit:
    ldx #0
    rts
.endproc

;; Reads a key for BASIC: the input hook comes here.
;; In: A = the character under the Monitor's cursor, X = the place in <InputBuffer>, Y = the Monitor's column
;; Out: A = the key, with bit 7 set
;; Keeps: X, Y
;; Also: INENTR (VTERM82)
.proc ReadHook
    sta (TextBase),y                ; Take the Monitor's flashing cursor off its screen.
    sec
    clv
    ; Falls into StartCall.
.endproc

;; Starts every BASIC call: takes the shared pages, saves the registers and goes to the input or the output.
;; In: A = the character, overflow = from <BasicInitialize>, carry = input
;; Also: ENTR (VTERM82)
.proc StartCall
    ;; The caller's X: on input, where the next character goes in <InputBuffer>.
    BufferIndex = Work

    sta ExpansionRomOff

    ;; Also: WHERE (VTERM82)
    SaveRegisters:
    pha
    sta Work
    txa
    pha
    tya
    pha
    lda Work
    stx BufferIndex
    ldx #CARD_PAGE
    stx WrapsAtOnce
    pha
    bvc ChooseRoutine

    ;; Points both hooks at the card, whichever of <BasicInitialize>'s commands it was.
    SetHooks:
    lda #.lobyte(ReadHook)
    sta InputHook
    stx InputHookHigh
    lda #.lobyte(BasicOutput::Entry)
    sta OutputHook
    stx OutputHookHigh
    jsr SetUp
    clc

    ;; Also: IO (VTERM82)
    ChooseRoutine:
    bcc WriteForBasic
    ; Falls into ReadForBasic.
.endproc

;; Reads a key for BASIC, from <StartCall>.
;;
;; The Monitor, reading a line, makes each letter uppercase before it prints it and puts it in <InputBuffer>. The card
;; keeps the letter as it was typed, in <LastKey>, for <WriteForBasic> to show, and here puts it in the buffer over the
;; Monitor's. A call whose last key is the one before this in the buffer is taken for such a line, and any other for a
;; program's own, such as a GET.
;; Also: BASINP (VTERM82)
.proc ReadForBasic
    pla
    ldy StartCall::BufferIndex
    beq ReadLine
    dey
    lda LastKey
    cmp #BACKSPACE
    beq ReadLine
    cmp InputBuffer,y
    beq ReadLine
    eor #LOWERCASE_BIT

    ;; Also: SKIP (VTERM82)
    CheckUppercase:
    cmp InputBuffer,y
    bne ReadAlone
    lda LastKey
    sta InputBuffer,y
    bcs ReadLine                    ; Always, from the compare.

    ;; Also: ESC (VTERM82)
    TakeEscape:
    jsr EscapeKey::Read

    ;; Also: GETLN (VTERM82)
    ReadLine:
    lda #FLAG_READING_LINE
    jsr SetFlags
    jsr ReadKey
    cmp #ESCAPE
    beq TakeEscape
    cmp #RETURN
    bne CheckCopy
    pha
    jsr ClearToEndOfLine
    pla

    ;; Also: NOTCR (VTERM82)
    CheckCopy:
    cmp #RIGHT_ARROW
    bne KeepKey

    ;; Takes the character under the cursor.
    ;; Also: CHRGET (VTERM82)
    CopyCharacter:
    ldy Column
    jsr FindCharacter
    bcs HighPage
    lda ScreenMemory,x
    bcc HasCharacter                ; Always.

    ;; Also: READ1 (VTERM82)
    HighPage:
    lda ScreenMemoryHigh,x

    ;; Also: RSKIP (VTERM82)
    HasCharacter:
    ora #HIGH_BIT

    ;; Also: NOTPICK (VTERM82)
    KeepKey:
    sta LastKey
    bne ReturnKey                   ; Always.

    ;; Also: NTGETLN (VTERM82)
    ReadAlone:
    jsr ReadKey
    ldy #0
    sty LastKey

    ;; Puts the key in the A that <StartCall> saved.
    ;; Also: DONE (VTERM82)
    ReturnKey:
    tsx
    inx
    inx
    inx
    sta StackPage,x
    ; Falls into SetCursorColumn.
.endproc

;; Leaves the Monitor's cursor in the first column, and its row as the card's, and returns to BASIC.
;; Also: OUTDONE1 (VTERM82)
.proc SetCursorColumn
    lda #0

    ;; In: A = the Monitor's column
    ;; Also: OUTDONE (VTERM82)
    ToColumn:
    sta CursorColumn
    lda CursorRow
    sta CursorRowOfMonitor
    jmp ReturnToBasic
.endproc

;; Shows a character for BASIC, from <StartCall>.
;;
;; The character is on the stack. If a line is being read, and its last key was a lowercase letter, the character is the
;; Monitor's uppercase of it, and the letter is shown instead.
;; Also: BASOUT (VTERM82)
.proc WriteForBasic
    pla
    ldy Flags
    bpl Show
    ldy LastKey
    cpy #LOWERCASE
    bcc Show
    tya

    ;; Also: BOUT (VTERM82)
    Show:
    jsr ShowForBasic
    jsr CheckPause
    lda #.lobyte(~FLAG_READING_LINE)
    jsr TakeOption::ClearFlags

    ; BASIC ends its lines by the Monitor's column. Tell it of the card's last columns, as if they were the last of 40.
    lda Column
    sbc #COLUMNS - 9
    bcc SetCursorColumn
    adc #31

    ;; Also: FIXCH (VTERM82)
    ReturnColumn:
    clc
    bcc SetCursorColumn::ToColumn   ; Always.
.endproc

;; What the keys after ESC do, from an at sign to G. The first is the opcode of an RTS too.
;; Also: ESCTBL (VTERM82)
EscapeTable:
    Routine ClearScreen             ; The at sign
    Routine Advance                 ; A
    Routine MoveLeft                ; B
    Routine LineFeed                ; C
    Routine MoveUp                  ; D
    Routine ClearToEndOfLine        ; E
    Routine ClearToEndOfScreen      ; F
    Routine MoveHome                ; G

;; The keys that <EscapeTable> has.
ESCAPE_KEYS = * - EscapeTable

;; The keys of <EscapeTable> that move as the keys from I to M do. L is not one of them, and has $FF.
;; Also: XLTBL (VTERM82)
EscapeKeyTable:
    .byte 'D' | HIGH_BIT, 'B' | HIGH_BIT, 'A' | HIGH_BIT, $FF, 'C' | HIGH_BIT

    nop

;; The card's page, $C3 for slot 3. Its bit 7 also sets <WrapsAtOnce>.
CARD_PAGE = $C3

;; The opcode of BCC.
OPCODE_BCC = $90

;; $C30B: a firmware card with the generic Pascal 1.1 signature.
PASCAL_GENERIC = $01

;; $C30C: an 80-column card, type 8, of which this is number 2.
DEVICE_80_COLUMNS = $82
