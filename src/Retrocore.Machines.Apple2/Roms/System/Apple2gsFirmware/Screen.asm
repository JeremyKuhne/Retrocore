; retrocore: style=strict
;; The Apple IIgs's 80-column firmware, $CDAD-$CEFB: uppercase, reading and writing the screen at a column through
;; 80STORE, the escape cursor, Pascal's cursor and setup, the Monitor copied into the language card, and the cursor
;; shown.

; The masks <InverseMask> holds for the 80-column firmware.

;; <InverseMask> for normal text: the 80-column firmware stores characters as they are.
MASK_NORMAL = $FF

;; <InverseMask> for inverse text: the 80-column firmware stores characters with bit 7 clear.
MASK_INVERSE = $7F

; Screen characters.

;; The mask that turns a lowercase letter into uppercase: it clears bit 5.
UPPERCASE_MASK = %11011111

;; The end of $00-$1F, the codes where the alternate character set shows inverse capitals.
INVERSE_CAPITALS_END = $20

;; What MouseText off moves an inverse capital by with the alternate character set: from $40-$5F, where that set
;; shows MouseText, to $00-$1F, where it shows inverse capitals; reading the screen moves it back.
MOUSETEXT_OFFSET = $40

; Memory.

;; The page the Monitor's ROM starts at, $F800.
MONITOR_ROM_PAGE = $F8

;; The byte the IIe's and the Apple IIgs's Monitors have at <ModelId>.
MODEL_ID_IIE = $06

;; The page zero byte that <CopyMonitorToRam> uses in place of <ModelId>.
ModelIdStandIn = $06

;; Turns a lowercase letter into uppercase, and leaves every other character as it is.
;; In: A = the character
;; Out: A = the character, uppercase
;; Keeps: X, Y
;; Also: B_FIXCHR (IIEROM82), UPSHFT (IIETRM85)
.proc Upshift
    cmp #'a'
    bcc Done
    cmp #'z' + 1
    bcs Done
    and #UPPERCASE_MASK

    ;; Also: UPSHFT2 (IIETRM85)
    Done:
    rts
.endproc

;; The firmware's access to the text screen: reading and writing the character at a column of the line at <TextBase>,
;; and the cursor drawn over the character under it.
;;
;; In 80 columns an even column is in auxiliary memory, which <Page2On> switches in while 80STORE is on, and an odd
;; one in main memory. The routines work in 40 columns too. With MouseText off, the writes put inverse capitals where
;; the alternate character set shows them, and the reads undo it.
.scope Screen

;; Reads the character at the cursor, after <SyncColumn>.
;; Out: A = the character
;; Keeps: X, Y
.proc ReadAtCursor
    phy
    jsr SyncColumn
    ; The opcode of lda with a page zero address, which is ReadCharacter's phy.
    .byte $A5
    ; Falls into ReadCharacter, after its phy.
.endproc

;; Reads the character at window column Y of the line at <TextBase>.
;;
;; In 80 columns an even column on the screen is in auxiliary memory, which <Page2On> switches in with 80STORE on,
;; and an odd one in main memory. With the alternate character set, a code below $20, an inverse capital, comes back
;; as $40-$5F, as <WriteCharacter> was given it.
;; In: Y = the column
;; Out: A = the character
;; Keeps: X, Y
;; Also: PICK (IIEROM82, IIETRM85)
.proc ReadCharacter
    phy
    lda (TextBase),y
    bit Columns80State
    bpl MouseText

    ; 80 columns: the byte at Y/2 of its half, with the window's left edge, as <Fill80> works it out.
    sta Store80On
    tya
    eor WindowLeft
    ror a
    bcs Read80
    lda Page2On
    iny

    ;; Reads the byte in the half switched in, then main memory back.
    ;; Also: PICK2 (IIETRM85)
    Read80:
    tya
    lsr a
    tay
    lda (TextBase),y
    bit Page2Off

    ;; With the alternate character set, an inverse capital back to $40-$5F.
    ;; Also: PICK3 (IIETRM85)
    MouseText:
    bit AlternateCharactersState
    bpl Done
    cmp #INVERSE_CAPITALS_END
    bcs Done
    ora #MOUSETEXT_OFFSET

    ;; Also: PICK4 (IIETRM85)
    Done:
    ply
    rts
.endproc

;; Stores a character at the cursor (<WriteAtCursor>), with bit 7 cleared when <InverseMask> says inverse.
;; In: A = the character
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
;; Also: STORCHAR (IIEROM82, IIETRM85)
.proc StoreCharacter
    pha
    jsr Store
    pla
    rts

    ;; Clears bit 7 for inverse text, then goes on in <WriteAtCursor>.
    Store:
    bit InverseMask
    bmi WriteAtCursor
    and #NORMAL_BIT ^ $FF
    ; Falls into WriteAtCursor.
.endproc

;; Writes a character at the cursor, after <SyncColumn>.
;; In: A = the character
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
.proc WriteAtCursor
    pha
    jsr SyncColumn
    bra WriteCharacter::Pushed
.endproc

;; Writes a character at window column Y of the line at <TextBase>, as <ReadCharacter> reads it.
;;
;; With <MODE_MOUSETEXT_OFF> and the alternate character set, an inverse capital given as $40-$5F is written as
;; $00-$1F, where that set shows inverse capitals instead of MouseText.
;; In: A = the character, Y = the column
;; Keeps: A, X, Y
;; Entry:
;;   Pushed = writes A, which the caller has pushed too
;; Also: STORIT (IIETRM85)
.proc WriteCharacter
    pha

    ;; Writes A, which the caller has pushed too.
    ;; In: A = the character, Y = the column, with the character on the stack
    ;; Keeps: X, Y
    Pushed:

    ; Normal characters as they are.
    and #$FF
    bmi Write

    ; MouseText off, and the alternate set: $40-$5F to $00-$1F. The bit test tells $40-$5F, once moved, by bits 5 and 6
    ; clear.
    lda EightyColumns::Mode
    ror a
    pla
    pha
    bcc Write
    bit AlternateCharactersState
    bpl Write
    eor #MOUSETEXT_OFFSET
    bit #%01100000
    beq Write
    eor #MOUSETEXT_OFFSET

    ;; Writes by the columns.
    ;; Also: STORE1 (IIETRM85)
    Write:
    bit Columns80State
    bpl Write40

    ; 80 columns: the byte at Y/2 of its half, as <ReadCharacter> works it out.
    sta Store80On
    phy
    pha
    tya
    eor WindowLeft
    lsr a
    bcs Write80
    lda Page2On
    iny

    ;; Writes the byte in the half switched in, then main memory back.
    ;; Also: STORE2 (IIETRM85)
    Write80:
    tya
    lsr a
    tay
    pla
    sta (TextBase),y
    lda Page2Off
    ply
    pla
    rts

    ;; 40 columns: byte Y.
    ;; Also: STOR40 (IIEROM82, IIETRM85)
    Write40:
    sta (TextBase),y
    pla
    rts
.endproc

;; Saves the character at the cursor in <EightyColumns::CurrentCharacter> and shows a "+" there in the opposite
;; video: the escape mode's cursor.
;; Keeps: A, X, Y
;; Entry:
;;   Store = writes A at the cursor, then takes A and Y back from the stack
;;   Done = takes A and Y back from the stack
;;   Return = returns
;; Also: ESCON (IIEROM82, IIETRM85)
.proc ShowEscapeCursor
    phy
    pha
    jsr ReadAtCursor
    sta EightyColumns::CurrentCharacter

    ; The character's bit 7 flips the "+"'s.
    and #NORMAL_BIT
    eor #'+'

    ;; Writes A at the cursor, then takes A and Y back from the stack, where the caller pushed Y, then A.
    ;; In: A = the character
    ;; Also: ESCRET (IIEROM82, IIETRM85)
    Store:
    jsr WriteAtCursor

    ;; Takes A and Y back from the stack, where the caller pushed Y, then A.
    Done:
    pla
    ply

    ;; Returns: <FlipCursor> branches here when the cursor is hidden.
    ;; Also: INVX (IIETRM85)
    Return:
    rts
.endproc

;; Puts the character saved in <EightyColumns::CurrentCharacter> back at the cursor.
;; Keeps: A, X, Y
;; Also: ESCOFF (IIEROM82, IIETRM85)
.proc RestoreCharacter
    phy
    pha
    ldy EightyColumns::CursorColumn
    lda EightyColumns::CurrentCharacter
    bra ShowEscapeCursor::Store
.endproc

;; Pascal's cursor: flips bit 7 of the character at the cursor, which shows or hides it, unless <MODE_CURSOR_OFF> hides
;; the cursor.
;; Keeps: X, Y
;; Also: PASINV (IIETRM85)
.proc FlipCursor
    lda EightyColumns::Mode
    and #MODE_CURSOR_OFF
    bne ShowEscapeCursor::Return
    phy
    pha
    ldy EightyColumns::CursorColumn
    jsr ReadCharacter
    eor #NORMAL_BIT
    jsr WriteCharacter
    bra ShowEscapeCursor::Done
.endproc

.endscope

; Pascal: the setup before each call.
.scope Pascal continued

;; Sets up a Pascal call: the full 80-column window, <InverseMask> from <MODE_INVERSE>, and <TextBase> and <CV> from
;; <EightyColumns::SavedTextBase> and <EightyColumns::CursorLine>.
;; Keeps: X, Y
;; Also: PSETUP (IIEROM82, IIETRM85), PASRESTORE (UNKN)
.proc Setup
    jsr FullWindow80

    ; Normal video, or inverse with MODE_INVERSE: MASK_NORMAL shifted right is MASK_INVERSE.
    lda #MASK_NORMAL
    sta InverseMask
    lda EightyColumns::Mode
    and #MODE_INVERSE
    beq RestoreBase
    lsr InverseMask

    ;; Also: PSETUPRET (IIEROM82, IIETRM85)
    RestoreBase:
    lda EightyColumns::SavedTextBase
    sta TextBase
    lda EightyColumns::SavedTextBaseHigh
    sta TextBaseHigh
    lda EightyColumns::CursorLine
    sta CV
    rts
.endproc

.endscope

;; Copies the Monitor, $F800-$FFFF, from ROM into the language card's RAM when RAM is being read, then puts back the
;; bank.
;;
;; The IIe's firmware tests and writes <ModelId>, which tells whether the RAM has a Monitor already and whether it can
;; be written. Here the instructions address <ModelIdStandIn> in page zero instead, so they test and change that byte:
;; the copy is left out only when it holds <MODEL_ID_IIE>, it holds that afterward, and the RAM is always left enabled
;; for writing. The copy goes through <OutputHook>, which it leaves at $0000 for its caller to set.
;; Out: ModelIdStandIn = <MODEL_ID_IIE>, when RAM is being read
;; Also: COPYROM (IIEROM82, IIETRM85)
.proc CopyMonitorToRam
    bit LanguageCardRamState
    bpl Done
    lda #MODEL_ID_IIE
    cmp ModelIdStandIn
    beq Done

    ; The switch that puts the bank back, reading and writing RAM.
    ldx #<(LanguageCardBank2ReadWrite - LanguageCardBank2ReadOnly)
    bit LanguageCardBank2State
    bmi CheckWrite
    ldx #<(LanguageCardBank1ReadWrite - LanguageCardBank2ReadOnly)

    ;; Whether RAM can be written: if the byte does not stick, the switch one on, which reads RAM without writing it. In
    ;; page zero it always does.
    ;; Also: BANK2 (IIETRM85)
    CheckWrite:
    sta ModelIdStandIn
    bit LanguageCardBank2ReadOnly
    lda ModelIdStandIn
    cmp #MODEL_ID_IIE
    beq Copy
    inx

    ;; ROM read, RAM written (two reads), and the pointer from $F800.
    ;; Also: WRTENBL (IIETRM85)
    Copy:
    bit LanguageCardRomWriteBank2
    bit LanguageCardRomWriteBank2
    ldy #0
    lda #MONITOR_ROM_PAGE
    sta OutputHookHigh
    sty OutputHook

    ;; Also: COPYROM2 (IIEROM82, IIETRM85)
    CopyByte:
    lda (OutputHook),y
    sta (OutputHook),y
    iny
    bne CopyByte
    inc OutputHookHigh
    bne CopyByte

    ; The bank back (two reads, for writing).
    lda LanguageCardBank2ReadOnly,x
    lda LanguageCardBank2ReadOnly,x

    ;; Also: COPYRET (IIEROM82), ROMOK (IIETRM85)
    Done:
    rts
.endproc

; Screen: the cursor shown.
.scope Screen continued

;; Shows the cursor and gives the character under it.
;;
;; The firmware's own cursor in 80 columns (<CursorCharacter> 0) is the character in the opposite video
;; (<ShowCursor::InvertCursor>). Any other is <CursorCharacter>, in inverse unless the character under it is inverse
;; or the cursor is the <CHECKERBOARD>.
;; Out: A = the character under the cursor, HiddenCharacter = the same, unless the cursor is the firmware's own
;; Keeps: X
;; Entry:
;;   InvertCursor = shows the character in the opposite video, whatever the cursor is
.proc ShowCursor
    pha
    lda CursorCharacter
    tay
    bne OwnCharacter
    pla

    ;; Shows the character at the cursor in the opposite video. The function that shows the cursor in 40 columns, before
    ;; the Monitor reads a key, jumps here.
    ;; Out: A = the character
    ;; Keeps: X, Y
    InvertCursor:
    phy
    jsr ReadAtCursor
    pha
    eor #NORMAL_BIT
    jmp ShowEscapeCursor::Store

    ;; Shows the cursor character, and saves the one under it.
    OwnCharacter:
    pla
    jsr ReadAtCursor
    pha
    sta HiddenCharacter
    tya
    iny
    beq Write

    ; Inverse on a normal character: bit 7 clear, and bit 6 too without the alternate character set.
    ply
    phy
    bmi Write
    lda AlternateCharactersState
    ora #<~NORMAL_BIT
    lsr a
    and CursorCharacter

    ;; Writes the cursor, then gives the character under it.
    Write:
    jsr WriteAtCursor
    pla
    rts
.endproc

.endscope
