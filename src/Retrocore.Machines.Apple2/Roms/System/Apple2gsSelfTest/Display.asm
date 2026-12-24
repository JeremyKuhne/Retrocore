; retrocore: style=strict
;; The screen, the burn-in's record and the printer ($737B-$74AB).

;; Shows text page 1 in 40 columns, and fills it with spaces, with one more at $0800.
;; Out: A = 8 bits, X, Y = 16 bits wide
.proc ClearTextPage
    rep #%00010000
    .i16
    sep #%00100000
    stz Store80Off
    stz Columns80Off
    stz TextOn
    stz Page2Off
    lda #VIDEO_BANK_LATCH
    sta VideoMode
    ldy #TEXT_PAGE_SIZE
    lda #' ' | TEXT_NORMAL

    ;; The next space, from $0800 down.
    NextSpace:
    sta TextPage1,y
    dey
    bpl NextSpace
    rts
.endproc
.i8

;; Shows a character on the last line, at <ShowColumn>, which goes up by one. After a failure the character goes on the
;; first three lines too, each time one column further right, and to the printer when <PrintToo> is set.
;;
;; Bad RAM can spoil a character on one line: the others have it at other addresses.
;; In: A = the character
.proc ShowCharacter
    sep #%00110000
    ldx ShowColumn
    sta LastLine,x
    ldx TestFailed

    ; The first three lines.
    cpx #0
    beq Done
    ldx ShowColumn
    sta StaggeredLine1,x
    sta StaggeredLine2,x
    sta StaggeredLine3,x
    ldx PrintToo
    cpx #0
    beq Done
    jsr PrintCharacter

    ; Native mode again, which the port's firmware may have left.
    clc
    xce

    ;; The next column.
    Done:
    ldx ShowColumn
    inc ShowColumn
    rts
.endproc

;; Shows a byte as two hexadecimal digits. The second one ends in <ShowCharacter>.
;; In: A = the byte
.proc ShowHexByte
    pha
    ror a
    ror a
    ror a
    ror a
    jsr Digit
    pla

    ;; Shows the digit in A's low half.
    Digit:
    and #%00001111
    cmp #10
    bcc Show
    adc #'A' - '9' - 2

    ;; Adds "0" with bit 7 set.
    Show:
    adc #'0' | TEXT_NORMAL
    bra ShowCharacter
.endproc

;; Shows the test's number and its three codes, from column 15 of the last line.
;; In: TestNumber, TestCode, TestDetail, TestDetail2 = the four bytes
.proc ShowTestNumber
    lda #15
    sta ShowColumn
    ldy #0
    phy

    ;; The next of the four bytes.
    NextByte:
    lda TestNumber,y
    jsr ShowHexByte
    ply
    iny
    phy
    cpy #4
    bne NextByte
    ply
    rts
.endproc

;; Reads the battery RAM, and copies the burn-in's record from it.
;; Out: BurnInRecord = the record, A, X, Y = 16 bits wide, DBR = 0
.proc ReadBurnInRecord
    sep #%00110000
    jsl ReadSettingsVector
    rep #%00110000
    .a16
    .i16
    ldx #.loword(BurnInSettings)
    ldy #BurnInRecord
    lda #BURN_IN_RECORD_SIZE - 1
    mvn .bankbyte(Settings), 0
    rts
.endproc
.a8
.i8

;; Puts the burn-in's record in the settings, and writes them to the battery RAM unless Open Apple is down.
;; In: A, X, Y = 16 bits wide
;; Out: DBR = $E1
.proc SaveBurnInRecord
    .a16
    .i16
    ldx #BurnInRecord
    ldy #.loword(BurnInSettings)
    lda #BURN_IN_RECORD_SIZE - 1
    mvn 0, .bankbyte(Settings)
    sep #%00110000
    .a8
    .i8
    lda Button0
    bmi Done
    jsl WriteSettingsVector

    ;; 8-bit registers.
    Done:
    sep #%00110000
    rts
.endproc

;; Makes the data bank 0.
;; Keeps: A, X, Y
.proc SetBank0
    pea 0
    plb
    plb
    rts
.endproc

.if ROM_VERSION = 0
;; Makes the data bank the ROM's.
;; Keeps: A, X, Y
.proc SetRomBank
    pea FIRMWARE_BANK >> 16 << 8 | FIRMWARE_BANK >> 16
    plb
    plb
    rts
.endproc
.endif

;; A fatal error of the system comes here while the self-test runs: it counts as the test's failure, with <TestDetail2>
;; = 1.
.proc FailOnSystemDeath
    clc
    xce
    rep #%00110000
    .a16
    .i16
    ldx #$01FF
    txs
    jsr SetBank0
    lda #0
    tcd
    inc a
    sta l:TestDetail2
    brl NextTest::Failed
.endproc
.a8
.i8

;; Sets the printer up in slot 1's built-in port, for the failure's codes, and prints a "*".
;;
;; The port's firmware is called through the Pascal 1.1 protocol's offsets, by <PrinterCalls> in bank 0.
.proc StartPrinter
    ; The language card shows its RAM's second bank.
    lda #STATE_LANGUAGE_CARD_BANK
    sta StateRegister
    ldx #PRINTER_SETTINGS_SIZE

    ;; The next byte.
    NextSetting:
    lda l:FIRMWARE_BANK + PrinterSettings,x
    sta Settings,x
    dex
    bpl NextSetting

    ; The slot's expansion ROM is the port's own.
    lda #SLOT_1_PAGE
    sta ExpansionRomSlot
    lda ExpansionRomOff

    ; The addresses of the port's first routine and of its output routine.
    lda Slot1Pascal
    sta PortInitialize
    lda #SLOT_1_PAGE
    sta PortInitialize + 1
    lda Slot1Pascal + 2
    sta PortWrite
    lda #SLOT_1_PAGE
    sta PortWrite + 1
    lda #PRINTER_CALLS_SIZE
    tax

    ;; The next byte of <PrinterCalls>.
    NextByte:
    lda l:FIRMWARE_BANK + PrinterCalls,x
    sta PrinterCode,x
    dex
    bpl NextByte
    ldx #SLOT_1_PAGE
    ldy #SLOT_1_TIMES_16
    jsl l:PrinterCode
    lda #'*' | TEXT_NORMAL

    ; A first character, for the port's buffer.
    jsr PrintCharacter
    rts
.endproc

;; Sends a character to the printer.
;; In: A = the character
.proc PrintCharacter
    ldx #SLOT_1_PAGE
    ldy #SLOT_1_TIMES_16
    jsl l:PrinterCode + PrinterCalls::Print - PrinterCalls
    rts
.endproc

;; The settings that slot 1's port gets for the printer: 12 bytes, but <StartPrinter> takes one more.
PrinterSettings:
    .byte 0, 0, 0, 1, 0, 0, 7, 6, 2, 1, 1, 0

;; The bytes of <PrinterSettings>.
PRINTER_SETTINGS_SIZE = * - PrinterSettings

;; Calls the port's firmware. <StartPrinter> copies this to <PrinterCode>, since the port's routines end with RTS and
;; run in bank 0.
.proc PrinterCalls
    jsr PrinterCode + Initialize - PrinterCalls
    rtl

    ;; Goes to the port's first routine.
    Initialize:
    jmp (PortInitialize)

    ;; Sends a character.
    Print:
    jsr PrinterCode + Write - PrinterCalls
    rtl

    ;; Goes to the port's output routine.
    Write:
    jmp (PortWrite)
.endproc

;; The bytes of <PrinterCalls>.
PRINTER_CALLS_SIZE = * - PrinterCalls
