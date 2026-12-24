; retrocore: style=strict
;; The super high-resolution screen: its switch, its control bytes and its colors ($1135-$12E3).

;; GrafOn: turns the super high-resolution screen on.
;; Out: A = 0, carry = clear
.proc GrafOn
    sep #%00110000
    .a8
    .i8
    lda #VIDEO_SUPER_HI_RES
    ora BANK_E0 + VideoMode
    sta BANK_E0 + VideoMode
    rep #%00110000
    .a16
    .i16
    jmp Return0
.endproc

;; GrafOff: turns the super high-resolution screen off.
;; Out: A = 0, carry = clear
.proc GrafOff
    sep #%00110000
    .a8
    .i8
    lda #$FF - VIDEO_SUPER_HI_RES
    and BANK_E0 + VideoMode
    sta BANK_E0 + VideoMode
    rep #%00110000
    .a16
    .i16
    jmp Return0
.endproc

;; GetStandardSCB: gives the control byte for 320 pixels a line, color table 0 and no interrupt, which is 0.
;; Out: A = 0, carry = clear
.proc GetStandardSCB
    ;; The mode.
    Result = $07

    lda #0
    sta Result,s
    jmp Return0
.endproc

;; InitColorTable: writes the standard colors for the screen's mode to the caller's table.
;; Out: A = 0, carry = clear
.proc InitColorTable
    ;; The address of the caller's table.
    Table = $09

.if ROM_VERSION = 0
    phd
    tcd
.else
    jsr StartCall
.endif
    lda Table,s
    sta Work
    lda Table + 1,s
    sta Work + 1
    bit MasterScb - 1
    bmi Wide
    ldy #COLOR_TABLE_SIZE - 2

    ;; Copies a color of <Colors320>.
    Next320:
    tyx
    lda l:FIRMWARE_BANK + Colors320,x
    sta [Work],y
    dey
    dey
    bpl Next320
    bra Done

    ;; The screen has 640 pixels a line.
    Wide:
    ldy #COLOR_TABLE_SIZE - 2

    ;; Copies a color of <Colors640>.
    Next640:
    tyx
    lda l:FIRMWARE_BANK + Colors640,x
    sta [Work],y
    dey
    dey
    bpl Next640

    ;; Ends the call.
    Done:
.if ROM_VERSION = 0
    jmp Return4::PullPage
.else
    jmp ReturnBusy4::PullPage
.endif
.endproc

;; SetColorTable: copies the caller's table to one of the screen's sixteen.
;; Out: A = 0 or the error, carry = set for an error
.proc SetColorTable
    ;; The address of the caller's table.
    Table = $09

    ;; The number of the screen's table.
    Number = $0D

    phd
    tsc
    tcd
    lda #COLOR_TABLE_SIZE - 2
    ldx Number
    beq HavePlace
    cpx #16
    bcs BadTable

    ;; Skips a table.
    NextTable:
    clc
    adc #COLOR_TABLE_SIZE
    dex
    bne NextTable

    ;; X is the offset of the table's last color.
    HavePlace:
    tax
    ldy #COLOR_TABLE_SIZE - 2

    ;; Copies a color.
    NextColor:
    lda [Table],y
    sta ColorTables,x
    dex
    dex
    dey
    dey
    bpl NextColor
    jmp Return6::PullPage

    ;; There is no such table.
    BadTable:
    ldx #ERROR_BAD_TABLE
    jmp Return6::PullPageWithError
.endproc

;; GetColorTable: copies one of the screen's sixteen color tables to the caller's.
;; Out: A = 0 or the error, carry = set for an error
.proc GetColorTable
    ;; The address of the caller's table.
    Table = $09

    ;; The number of the screen's table.
    Number = $0D

    phd
    tsc
    tcd
    lda #COLOR_TABLE_SIZE - 2
    ldx Number
    beq HavePlace
    cpx #16
    bcs BadTable

    ;; Skips a table.
    NextTable:
    clc
    adc #COLOR_TABLE_SIZE
    dex
    bne NextTable

    ;; X is the offset of the table's last color.
    HavePlace:
    tax
    ldy #COLOR_TABLE_SIZE - 2

    ;; Copies a color.
    NextColor:
    lda ColorTables,x
    sta [Table],y
    dex
    dex
    dey
    dey
    bpl NextColor
    jmp Return6::PullPage

    ;; There is no such table.
    BadTable:
    ldx #ERROR_BAD_TABLE
    jmp Return6::PullPageWithError
.endproc

;; SetColorEntry: sets a color of one of the screen's tables.
;; Out: A = 0 or the error, carry = set for an error
.proc SetColorEntry
    ;; The color.
    NewColor = $07

    ;; The number of the color.
    Entry = $09

    ;; The number of the table.
    Number = $0B

    lda Number,s
    cmp #16
    bcs BadTable
    tay
    beq HaveTable
    lda #0
    clc

    ;; Skips a table.
    NextTable:
    adc #COLOR_TABLE_SIZE
    dey
    bne NextTable

    ;; Adds twice the color's number.
    HaveTable:
    tax
    lda Entry,s
    cmp #16
    bcs BadColor
    txa
    adc Entry,s
    adc Entry,s
    tax
    lda NewColor,s
    sta ColorTables,x
    jmp Return6

    ;; There is no such table.
    BadTable:
    ldx #ERROR_BAD_TABLE
    jmp Return6::WithError

    ;; There is no such color.
    BadColor:
    ldx #ERROR_BAD_COLOR
    jmp Return6::WithError
.endproc

;; GetColorEntry: gives a color of one of the screen's tables.
;; Out: A = 0 or the error, carry = set for an error
.proc GetColorEntry
    ;; The number of the color.
    Entry = $07

    ;; The number of the table.
    Number = $09

    ;; The color.
    Result = $0B

    lda Number,s
    cmp #16
    bcs BadTable
    tay
    beq HaveTable
    lda #0
    clc

    ;; Skips a table.
    NextTable:
    adc #COLOR_TABLE_SIZE
    dey
    bne NextTable

    ;; Adds twice the color's number.
    HaveTable:
    tax
    lda Entry,s
    cmp #16
    bcs BadColor
    txa
    adc Entry,s
    adc Entry,s
    tax
    lda ColorTables,x
    sta Result,s
    jmp Return4

    ;; There is no such table.
    BadTable:
    ldx #ERROR_BAD_TABLE
    jmp Return4::WithError

    ;; There is no such color.
    BadColor:
    ldx #ERROR_BAD_COLOR
    jmp Return4::WithError
.endproc

;; SetSCB: sets the control byte of a line of the screen.
;; Out: A = 0 or the error, carry = set for an error
.proc SetSCB
    ;; The mode.
    NewMode = $07

    ;; The line.
    ScanLine = $09

    lda ScanLine,s
    cmp #SCREEN_LINES
    bcs BadLine
    lda #0
    sep #%00100000
    .a8
    lda ScanLine,s
    tax
    lda NewMode,s
    sta ScreenControlBytes,x
    rep #%00100000
    .a16
    jmp Return4

    ;; There is no such line.
    BadLine:
    ldx #ERROR_BAD_SCAN_LINE
    jmp Return4::WithError
.endproc

;; GetSCB: gives the control byte of a line of the screen.
;; Out: A = 0 or the error, carry = set for an error
.proc GetSCB
    ;; The line.
    ScanLine = $07

    ;; The mode.
    Result = $09

    lda ScanLine,s
    cmp #SCREEN_LINES
    bcs BadLine
    lda #0
    sep #%00100000
    .a8
    lda ScanLine,s
    tax
    lda ScreenControlBytes,x
    sta Result,s
    rep #%00100000
    .a16
    jmp Return2

    ;; There is no such line.
    BadLine:
    ldx #ERROR_BAD_SCAN_LINE
    jmp Return2::WithError
.endproc

;; SetAllSCBs: sets the control bytes of all the lines.
;; Out: A = 0, carry = clear
.proc SetAllSCBs
    ;; The mode.
    NewMode = $07

    sep #%00100000
    .a8
    lda NewMode,s
    ldx #SCREEN_LINES

    ;; Sets a line's byte.
    NextLine:
    sta ScreenControlBytes - 1,x
    dex
    bne NextLine
    rep #%00110000
    .a16
    jmp Return2
.endproc

;; ClearScreen: fills the screen with a word, without the cursor.
;; Out: A = 0, carry = clear
.proc ClearScreen
    ;; The word for all of the image.
    NewWord = $09

    StartQuickDrawCall 2
    jsl FIRMWARE_BANK + HideCursor
.if ROM_VERSION = 3
    phb

    ; With the screen's copy in bank $01, it clears that.
    lda ShadowRegister
    and #SHADOW_NO_SUPER_HI_RES
    bne NoShadow
    pea (SHADOWED_BANK << 8) | SHADOWED_BANK
    bra HaveBank

    ;; Clears the screen's own memory.
    NoShadow:
.else
    lda NewWord,s
    phb
.endif
    pea (SCREEN_BANK << 8) | SCREEN_BANK
.if ROM_VERSION = 3

    ;; Has the bank.
    HaveBank:
.endif
    plb
    plb
.if ROM_VERSION = 3
    lda NewWord + 1,s
.endif
    ldx #SCREEN_IMAGE_SIZE - 2

    ;; Sets a word.
    NextWord:
    sta a:Screen & $FFFF,x
    dex
    dex
    bpl NextWord
    plb
    tdc
    jsl FIRMWARE_BANK + ShowCursor
    jmp ReturnBusy2::PullPage
.endproc

;; SetMasterSCB: sets the mode that new ports and colors are for. The screen does not change.
;; Out: A = 0, carry = clear
.proc SetMasterSCB
    ;; The mode.
    NewMode = $09

    StartQuickDrawCall 2
    lda NewMode,s
    sta MasterScb
    jmp ReturnBusy2::PullPage
.endproc

;; GetMasterSCB: gives the mode that new ports and colors are for.
;; Out: A = 0, carry = clear
.proc GetMasterSCB
    ;; The mode.
    Result = $09

    StartQuickDrawCall 0
    lda MasterScb
    sta Result,s
    jmp ReturnBusy0::PullPage
.endproc
