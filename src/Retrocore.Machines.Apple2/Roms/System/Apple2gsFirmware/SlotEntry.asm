; retrocore: style=strict
;; Slot 3's page of the Apple IIgs's built-in firmware, $C300-$C3FF: the entries for `PR#3` and the BASIC hooks, the
;; Pascal 1.1 table and its four entries, the 128K routines AUXMOVE and XFER, and the blink's length.

; The Pascal 1.1 firmware protocol.

;; The protocol's generic signature byte, at $C30B: the card follows the Pascal 1.1 firmware protocol.
PASCAL_GENERIC_SIGNATURE = $01

;; The device signature byte, at $C30C: $8x is an 80-column card.
PASCAL_DEVICE_SIGNATURE = $88

;; The error <Pascal::StatusEntry> returns in X for a request other than 0 and 1.
PASCAL_BAD_REQUEST = 3

; Slot 3.

;; The high byte of slot 3's ROM page, which <ExpansionRomSlot> holds while the firmware's $C800 ROM is in.
SLOT3_ROM_PAGE = $C3

; The 128K routines.

;; The address <AuxTransfer> jumps to.
;; See: <TransferAddressHigh>
TransferAddress = $03ED

;; The high byte of <TransferAddress>.
TransferAddressHigh = $03EE

;; `PR#3`'s entry: sets V, which makes the common entry initialize the 80-column firmware before printing A.
;;
;; At $C300.
;; In: A = the character to print
;; Also: BASICINT (IIEROM82, IIETRM85), CN00 (IIEROM82, IIETRM85)
.proc BasicInitialize
    .assert * = $C300, "BasicInitialize must stay at $C300."
    sep #%01000000
    bvs CharacterIo::Enter

    ; Unused.
    nop
.endproc

;; The input hook's entry, which the Monitor's input hook reaches after `IN#3` or `PR#3`: carry set, V clear.
;;
;; At $C305. Its sec ($38), and the clc ($18) of <BasicOutput> at $C307, are two of the bytes a Pascal 1.1 card is
;; recognized by.
;; In: A = the character under the cursor
;; Out: A = the key
;; Also: BASICIN (IIEROM82, IIETRM85)
.proc BasicInput
    .assert * = $C305, "BasicInput must stay at $C305."
    sec
    ; The opcode of bcc, which is not taken: its displacement is BasicOutput's clc.
    .byte $90
    ; Falls into BasicOutput, after its clc.
.endproc

;; The output hook's entry, which the Monitor's output hook reaches after `PR#3`: carry clear, V clear.
;;
;; At $C307.
;; In: A = the character to print
;; Also: BASICOUT (IIEROM82, IIETRM85)
.proc BasicOutput
    .assert * = $C307, "BasicOutput must stay at $C307."
    clc
    clv
    bvc CharacterIo::Enter
.endproc

;; The Pascal 1.1 firmware protocol's signature: the generic byte, then the device's.
;;
;; At $C30B. With the $38 at $C305 and the $18 at $C307, it tells Pascal that slot 3 holds an 80-column card.
PascalSignature:
.assert * = $C30B, "PascalSignature must stay at $C30B."
    .byte PASCAL_GENERIC_SIGNATURE, PASCAL_DEVICE_SIGNATURE

;; The Pascal 1.1 protocol's entries, as offsets in page $C3: init, read, write and status.
;;
;; At $C30D.
PascalOffsets:
.assert * = $C30D, "PascalOffsets must stay at $C30D."
    .byte <Pascal::InitEntry, <Pascal::ReadEntry, <Pascal::WriteEntry, <Pascal::StatusEntry

;; Copies memory between main and auxiliary RAM (<CopyMainAux>).
;;
;; At $C311.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: AUXMOVE (IIETRM85, IIGSFR87)
.proc AuxMove
    .assert * = $C311, "AuxMove must stay at $C311."
    jmp CopyMainAux
.endproc

;; Jumps to <TransferAddress> with main or auxiliary memory read and written, and the main or auxiliary zero page and
;; stack.
;;
;; At $C314. The address is pushed and stored again once the memory is switched, so that the bank the jump reads it from
;; holds it. A, X and Y reach the target as they were.
;; In: TransferAddress/TransferAddressHigh = the target, carry = set to run in auxiliary memory, clear for main,
;;     overflow = set for the auxiliary zero page and stack, clear for main's
;; Also: XFER (IIETRM85, IIGSFR87)
.proc AuxTransfer
    .assert * = $C314, "AuxTransfer must stay at $C314."
    xba
    lda TransferAddress
    pha
    lda TransferAddressHigh
    pha

    ; Auxiliary memory, or main when the carry is clear.
    lda #STATE_AUX_READ_WRITE
    tsb StateRegister
    bcs StoreAddress
    trb StateRegister

    ;; Stores the address in this bank, then picks the zero page and stack by V.
    ;; Also: XFERZP (IIETRM85)
    StoreAddress:
    pla
    sta TransferAddressHigh
    pla
    sta TransferAddress
    xba
    sta AuxZeroPageOff
    bvc Jump
    sta AuxZeroPageOn

    ;; Goes to the target.
    ;; Also: JMPDEST (IIETRM85)
    Jump:
    jmp (TransferAddress)
.endproc

;; BASIC's character input and output through slot 3: the common entry of <BasicInitialize>, <BasicInput> and
;; <BasicOutput>, the firmware's initialization, printing with the control characters, and input with the cursor and
;; the escape sequences.
;;
;; Its first piece, <CharacterIo::Enter>, is in slot 3's page at $C33B, where the BASIC entries reach it; the rest is
;; in the $C800 ROM that Enter claims.
.scope CharacterIo

;; The entry <BasicInitialize>, <BasicInput> and <BasicOutput> share: saves the registers and claims the $C800 ROM,
;; then initializes the firmware (V set) or goes on to input (carry set) or output.
;;
;; It saves A in <EightyColumns::CurrentCharacter> and pushes Y and X. When <ExpansionRomSlot>'s bit 7 is clear, which
;; the Monitor's <Apple2gsMonitor:Escape::ReadKeyAllowEscape> does before it reads a key, it sets <MODE_ESCAPES>. Input
;; while <EightyColumns::Mode>'s bit 7 is set, as it is once the firmware has quit (the mode is then $FF) and while
;; Pascal uses it, goes to the Monitor's <KeyboardIn> instead, which becomes the input hook.
;; In: A = the character, carry and overflow = as the entry set them
;; Also: BASICENT (IIEROM82, IIETRM85)
.proc Enter
    sta EightyColumns::CurrentCharacter
    phy
    phx
    php

    ; Escapes allowed when the Monitor asked for them.
    bit ExpansionRomSlot
    bmi ClaimRom
    lda #MODE_ESCAPES
    tsb EightyColumns::Mode

    ;; Claims the $C800 ROM, then goes by V and the carry.
    ;; Also: BASICENT2 (IIEROM82), NOGETLN (IIETRM85)
    ClaimRom:
    jsr ClaimExpansionRom
    plp
    bvs ToInitialize
    bcc ToInputOrOutput
    lda EightyColumns::Mode
    bpl ToInputOrOutput

    ; The firmware is off: input goes to KeyboardIn, with the registers as they were.
    jsr Control::Quit::SetInputHook
    plx
    ply
    lda EightyColumns::CurrentCharacter
    jmp (InputHook)

    ;; Input or output, in the $C800 ROM.
    ;; Also: JC8 (IIETRM85)
    ToInputOrOutput:
    jmp InputOrOutput

    ;; Initializes the firmware, after `PR#3`.
    ;; Also: JBASINIT (IIEROM82, IIETRM85)
    ToInitialize:
    jmp Initialize
.endproc

.endscope

;; The Pascal 1.1 firmware protocol's routines: the four entries <PascalOffsets> points to (init, read, write and
;; status), the routines they run in the $C800 ROM, and Pascal 1.0's hooks at fixed addresses there.
.scope Pascal

;; Pascal's init entry: claims the $C800 ROM, then runs <Init>.
;; Out: X = 0
;; Also: JPINIT (IIEROM82, IIETRM85)
.proc InitEntry
    jsr ClaimExpansionRom
    jmp Init
.endproc

;; Pascal's read entry: claims the $C800 ROM, then runs <Read>.
;; Out: A = the key, with bit 7 clear, X = 0, or <SLOT3_ROM_PAGE> for Pascal 1.0
;; Also: JPREAD (IIEROM82, IIETRM85)
.proc ReadEntry
    jsr ClaimExpansionRom
    jmp Read
.endproc

;; Pascal's write entry: claims the $C800 ROM, then runs <Write>.
;; In: A = the character
;; Out: X = 0
;; Also: JPWRITE (IIEROM82, IIETRM85)
.proc WriteEntry
    jsr ClaimExpansionRom
    jmp Write
.endproc

;; Pascal's status entry: request 0 asks whether output is ready, which it always is, and request 1 whether a key is
;; waiting.
;; In: A = the request
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another request, carry = set when ready, clear when not or for another
;;     request
;; Keeps: Y
;; Also: JPSTAT (IIEROM82, IIETRM85)
.proc StatusEntry
    jsr ClaimExpansionRom
    tax
    beq Ready

    ; Request 1: a key waiting.
    dex
    bne BadRequest
    jsr CheckKey
    bpl NotReady

    ;; Also: PIORDY (IIETRM85)
    Ready:
    sec
    rts

    ;; Also: PSTERR (IIETRM85)
    BadRequest:
    ldx #PASCAL_BAD_REQUEST

    ;; Also: PNOTRDY (IIETRM85)
    NotReady:
    clc
    rts
.endproc

.endscope

;; Records in <ExpansionRomSlot> that the built-in $C800 ROM is in, then reads <ExpansionRomOff> to release every slot's
;; $C800 ROM, so that the next fetch from page $C3 selects the built-in one.
;; Out: X = the byte read
;; Keeps: A, Y
;; Also: SETC8 (IIEROM82, IIETRM85)
.proc ClaimExpansionRom
    ldx #SLOT3_ROM_PAGE
    stx ExpansionRomSlot
    ldx ExpansionRomOff
    rts
.endproc

;; Copies the bytes from A1 to A2 to A4, from main memory (bank $00) to auxiliary memory (bank $01) or back, for
;; <AuxMove>, with a block move at the fast speed.
;;
;; The state register's main memory is selected for the move, so that bank $00 is main memory, and is put back after it.
;; Apple's listing of the IIe calls it MOVE, as the Monitor's <Apple2gsMonitor:MoveMemory> is called in the Monitor's
;; own listing.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVE (IIEROM82, IIETRM85)
.proc CopyMainAux
    phb
    pha
    phy
    phx
    lda StateRegister
    pha
    and #<~STATE_AUX_READ_WRITE
    sta StateRegister
    lda SpeedRegister
    pha
    ora #SPEED_FAST
    sta SpeedRegister

    ; The caller's carry, twice so that it can be read as a word.
    php
    php
    clc
    xce
    rep #%00110000
    .a16
    .i16

    ; The end, and the count less one.
    sec
    lda Address2
    pha
    sbc Address1
    pha

    ; The caller's carry back: it is bit 0 of the status.
    lda 5,s
    ror a
    lda 1,s
    ldx Address1
    ldy Address4
    bcc AuxToMain
    mvn 0, 1
    bra Done

    ;; Carry clear: reads auxiliary, writes main.
    ;; Also: MOVEC2M (IIEROM82, IIETRM85)
    AuxToMain:
    mvn 1, 0

    ;; A4 moves past the copy and A1 past A2, then everything goes back.
    ;; Also: MOVERET (IIEROM82, IIETRM85)
    Done:
    pla
    sec
    adc Address4
    sta Address4
    pla
    inc a
    sta Address1
    pla
    sep #%00110000
    .a8
    .i8
    pla
    sta SpeedRegister
    pla
    sta StateRegister
    sec
    xce
    plx
    ply
    pla
    plb
    rts
.endproc

; The rates <SettingCursorFlash> may have, and what <StartBlink> makes of them.

;; The rate that <StartBlink> takes the setting from, by turning its bits over: 7 less the setting.
FLASH_RATE_BITS = %00000111

;; What <StartBlink> takes from the result: the fastest rate, 4, becomes 0.
FLASH_FASTEST = 3

;; Starts counting to the cursor's next blink, by the Control Panel's setting: 9 for the slowest rate down to 1 for the
;; fastest.
;;
;; <WaitWithCursor> counts one for each 256 times it looks for a key.
;; Out: BlinkCount = the count, A = the count
;; Keeps: X, Y
.proc StartBlink
    lda SettingCursorFlash
    eor #FLASH_RATE_BITS
    sec
    sbc #FLASH_FASTEST
    asl a
    inc a
    sta BlinkCount
    rts
.endproc

;; The arrow keys, left, right, down and up, which the firmware function of <Apple2gsMonitor:Escape::ReadEscapeKey>
;; turns into the escape-mode letters J, K, M and I.
;; Also: ESCIN (IIEROM82, IIETRM85)
ArrowKeys:
    .byte KEY_BACKSPACE, KEY_RIGHT_ARROW, KEY_LINE_FEED, KEY_CONTROL_K

    ; Unused.
    .byte $86, $82
.assert * = $C400, "Slot 3's page must end at $C400."
