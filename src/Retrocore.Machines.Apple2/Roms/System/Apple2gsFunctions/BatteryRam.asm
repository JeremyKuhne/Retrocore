; retrocore: style=strict
;; The clock chip: its battery-powered memory with the Control Panel's settings, and the time.
;;
;; A byte goes to or from the chip through <ClockData>, once <ClockControl> starts it. The firmware works with a copy of
;; the chip's 256 bytes, from <Settings> up.

;; What <PrepareClock> sends as a command first. Apple's documents of the chip, for the Macintosh, give the
;; write-protect register the command $35.
CLOCK_COMMAND_PROTECT = $37

;; What <PrepareClock> writes with <CLOCK_COMMAND_PROTECT>. In the write-protect register, bit 7 clear lets the chip be
;; written.
CLOCK_UNPROTECTED = $55

;; The command that writes the chip's test register.
CLOCK_COMMAND_TEST = $31

;; Writes $55 with the command $37 to the clock chip, and 0 to its test register, at power-up.
.proc PrepareClock
    lda #CLOCK_COMMAND_PROTECT
    ldy #CLOCK_UNPROTECTED
    jsr WriteClock
    lda #CLOCK_COMMAND_TEST
    ldy #0
    jsr WriteClock
    rtl
.endproc

;; Gives the Control Panel's settings their standard values, from <SettingDefaults>, and the rest of the copy $FF; then
;; writes it all to the chip, with its checksum. ROM 03 leaves the bytes from `KEPT_SETTINGS` to `KEPT_SETTINGS_END` as
;; they are when bit 7 of <MegaInterruptFlags> is set.
.proc ResetSettings
    php
    sei
.if ROM_VERSION = 3
    phb
    jsr SetFirmwareDataBank
    ldx #0

    ;; Copies a standard value.
    CopyDefault:
    lda l:FIRMWARE_BANK + SettingDefaults,x
    sta a:Settings,x
.else
    ldx #0

    ;; Copies a standard value.
    CopyDefault:
    lda l:FIRMWARE_BANK + SettingDefaults,x
    sta l:Settings,x
.endif
    inx
    cpx #SETTING_COUNT
    bcc CopyDefault
    lda #$FF

    ;; Fills the rest.
    Fill:
.if ROM_VERSION = 3
    cpx #KEPT_SETTINGS
    bne Store
    ldy MegaInterruptFlags
    bpl Store
    ldx #KEPT_SETTINGS_END

    ;; Stores it.
    Store:
    sta a:Settings,x
    inx
    bne Fill
    plb
.else
    sta l:Settings,x
    inx
    bne Fill
.endif
    plp
    ; Falls into WriteSettings.
.endproc

;; Writes the copy of the battery-powered memory to the chip, with its checksum: <FirmwareVectors> comes here.
.proc WriteSettings
    php
    sei
    phb
    jsr SetFirmwareDataBank
    jsr GetChecksum
    stx a:SettingsChecksum
    sta a:SettingsChecksumCheck
    sep #%00110000
    ldx #0
    txy

    ;; Writes a byte. Overflow clear asks <TransferSetting> to write.
    NextByte:
    clv
    lda a:Settings,x
    jsr TransferSetting
    inx
    iny
    bne NextByte
    plb
    plp
    rtl
.endproc

;; Reads the chip's battery-powered memory into the copy, and checks it: the vector at $E10084 comes here.
;;
;; When a setting is out of its range or the checksum is wrong, it gives every setting its standard value, in the chip
;; too (<ResetSettings>). The settings that hold the RAM disk's sizes, <SETTING_RAM_DISK_MINIMUM> and
;; <SETTING_RAM_DISK_MAXIMUM>, may have any value.
;; Out: carry = clear when the memory was good, set when it had to be reset
;; Also: TOREADBR (IIGSFR87)
.proc ReadSettings
    phb
    php
    sei
    jsr SetFirmwareDataBank
    ldx #0
    txy

    ;; Reads a byte. Overflow set asks <TransferSetting> to read.
    NextByte:
    sep #%01000000
    jsr TransferSetting
    sta a:Settings,x
    cpx #SETTING_LANGUAGE
    beq CheckLanguage
    cpx #SETTING_KEYBOARD_LAYOUT
    beq CheckLayout
    cpx #SETTING_RAM_DISK_MINIMUM
    beq Good
    cpx #SETTING_RAM_DISK_MAXIMUM
    beq Good
    cpx #SETTING_LANGUAGE_COUNT
    bcs CheckLists
    cmp l:FIRMWARE_BANK + SettingLimits,x
    bra Test

    ;; The count of the display languages, and what follows it.
    CheckLists:
    bne CheckListEntry
    cmp #MAXIMUM_LANGUAGES + 1
    bra Test

    ;; The display language.
    CheckLanguage:
    cmp #MAXIMUM_LANGUAGES
    bra Test

    ;; The keyboard layout. This lets 16 through, though the 16 layouts have the numbers 0-15.
    CheckLayout:
    cmp #MAXIMUM_LAYOUTS + 1
    bra Test

    ;; The numbers of the languages and layouts that the machine has. The memory after them may have any value.
    CheckListEntry:
.if ROM_VERSION = 3
    cpx #SETTING_SLOT_1 + 1
    bcs Good
    cpx #SETTING_SLOT_1
    bcc CheckList
    cmp #SLOT_VALUES
    bra Test

    ;; A number of a language or a layout, or how many layouts there are.
    CheckList:
.else
    cpx #SETTING_COUNT
    bcs Good
.endif
    cmp #LIST_ENTRY_LIMIT

    ;; Carry set: the value is too high.
    Test:
    bcs Bad

    ;; Goes on to the next byte.
    Good:
    inx
    iny
    bne NextByte
    jsr GetChecksum
    .a16
    .i16
    cpx a:SettingsChecksum
    bne Bad
    cmp a:SettingsChecksumCheck
    bne Bad
    plp
    clc
    sep #%00110000
    plb
    rtl

    ;; Gives the settings their standard values.
    Bad:
    sep #%00110000
    .a8
    .i8
    jsl FIRMWARE_BANK + ResetSettings
    plp
    sec
    plb
    rtl
.endproc

;; Reads the time from the clock chip into <ClockTime>: the vector at $E1008C comes here.
;;
;; It reads the four bytes twice, and starts over while the two readings differ, 255 readings at most.
;; Out: carry = clear, or set when they still differed
;; Entry:
;;   PullStatus = pulls the flags, and returns with the carry set
;; Also: TOREADTIME (IIGSFR87)
.proc ReadTime
    php
    sei
    phb
    jsr SetFirmwareDataBank
    stz a:ClockReadings

    ;; Takes the next reading as the first of two.
    Restart:
    ldy #0

    ;; Reads the four bytes: Y is 0 for the first reading, which is kept, and 1 for the one compared with it.
    NextReading:
    inc a:ClockReadings
    beq Failed
    ldx #0
    lda #<(CLOCK_COMMAND_SECONDS - CLOCK_NEXT_SECONDS)

    ;; Reads one. A is the command before it, without the bit that reads.
    NextByte:
    clc
    adc #CLOCK_NEXT_SECONDS
    pha
    ora #CLOCK_COMMAND_READ
    sep #%01000000
    jsr TransferClock
    cpy #0
    bne Compare
    sta a:ClockTime,x
    bra Advance

    ;; Compares it with the reading before.
    Compare:
    cmp a:ClockTime,x
    beq Advance
    pla
    bra Restart

    ;; Goes on to the next byte.
    Advance:
    pla
    inx
    cpx #CLOCK_TIME_SIZE
    bcc NextByte
    tyx
    bne ReturnClear
    iny
    bra NextReading

    ;; Returns with the carry set.
    Failed:
    plb

    ;; Pulls the flags, then returns with the carry set.
    PullStatus:
    plp
    ; Falls into DefaultVector.
.endproc

;; What the vectors in bank $E1 that no one has taken jump to: it returns with the carry set, which says that nothing
;; was done.
;; Out: carry = set
;; Keeps: A, X, Y
.proc DefaultVector
    sec
    rtl
.endproc

;; The end of <ReadTime> when it has the time: pulls the data bank and the flags, and returns with the carry clear.
;; Entry:
;;   PullStatus = pulls the flags alone
.proc ReturnClear
    plb

    ;; Pulls the flags, and returns with the carry clear.
    PullStatus:
    plp
    clc
    rtl
.endproc

;; Sets the clock chip's time from <ClockNewTime>: the vector at $E10088 comes here.
;;
;; It writes the four bytes and reads them back, up to 256 times, until they are the same.
;; Out: carry = clear, or set when they never were
;; Also: TOWRITETIME (IIGSFR87)
.proc WriteTime
    php
    sei
    lda #0

    ;; Writes the time.
    ;; In: A = how many tries are left, 0 for 256
    Retry:
    pha
    ldx #0
    lda #<(CLOCK_COMMAND_SECONDS - CLOCK_NEXT_SECONDS)

    ;; Writes a byte. A is the command before it.
    NextByte:
    clc
    adc #CLOCK_NEXT_SECONDS
    pha
    lda l:ClockNewTime,x
    tay
    lda 1,s
    jsr WriteClock
    pla
    inx
    cpx #CLOCK_TIME_SIZE
    bcc NextByte
    jsl FIRMWARE_BANK + ReadTime
    ldx #CLOCK_TIME_SIZE - 1

    ;; Compares a byte.
    CompareByte:
    lda l:ClockTime,x
    cmp l:ClockNewTime,x
    bne Different
    dex
    bpl CompareByte
    pla
    bra ReturnClear::PullStatus

    ;; Tries again.
    Different:
    pla
    dec a
    bne Retry
    bra ReadTime::PullStatus
.endproc

;; Adds up the copy of the battery-powered memory, $00-$FB: from the end down, it turns the sum left a bit and adds the
;; word at each address, so that each byte but the first and the last counts
;; in two words.
;; Out: X = the checksum, A = the checksum with every other bit turned over; both 16 bits, as the registers are then
.proc GetChecksum
    ldx #SettingsChecksum - Settings - 2
    rep #%00100000
    .a16
    clc
    lda #0

    ;; Adds a word. The carry is clear here: cpx clears it for every X below $FF.
    NextWord:
    rol a
    adc a:Settings,x
    dex
    cpx #$FF
    bne NextWord
    rep #%00110000
    .i16
    tax
    eor #CHECKSUM_MASK
    rts
    .a8
    .i8
.endproc

;; Reads or writes a byte of the chip's battery-powered memory.
;;
;; The command is two bytes: the first is %00111 and the address's bits 7-5, with bit 7 set to read, and the second has
;; the address's bits 4-0 from bit 2 up.
;; In: Y = the address, A = the byte to write, overflow = set to read, clear to write
;; Out: A = the byte
;; Keeps: X, Y
.proc TransferSetting
    pha
    tya
    pha
    and #%11100000
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
    ora #CLOCK_COMMAND_MEMORY
    bvc HaveFirst
    ora #CLOCK_COMMAND_READ

    ;; A is the first byte.
    HaveFirst:
    xba
    pla
    and #%00011111
    asl a
    asl a
    xba
    php
    jsr TransferClockByte
    xba

    ;; Sends the command's last byte, then does the transfer that the pushed flags ask for. <WriteClock> comes here.
    ;; In: A = the byte, the flags pushed, and the byte to write pushed before them
    SendLast:
    jsr TransferClockByte
    plp
    pla
    jsr TransferClockByte::Transfer
    pha

    ; The chip lets go.
    lda ClockControl
    and #<~CLOCK_HOLD
    sta ClockControl
    pla
    rts
.endproc

;; Writes a register of the clock chip.
;; In: A = the command, Y = the byte
;; Keeps: X, Y
.proc WriteClock
    clv
    ; Falls into TransferClock.
.endproc

;; Reads or writes a register of the clock chip.
;; In: A = the command, overflow = set to read, clear to write, Y = the byte to write
;; Out: A = the byte
;; Keeps: X, Y
.proc TransferClock
    phy
    php
    bra TransferSetting::SendLast
.endproc

;; Sends a byte to the clock chip, and keeps the chip for more.
;; In: A = the byte
;; Keeps: X, Y, B
;; Entry:
;;   Transfer = sends or takes a byte
.proc TransferClockByte
    clv

    ;; Sends or takes a byte.
    ;; In: A = the byte to send, overflow = set to take one instead
    ;; Out: A = the byte
    ;; Keeps: X, Y, B
    Transfer:
    sta ClockData

    ; The low four bits are the border's color.
    lda ClockControl
    and #%00111111
    bvs Take
    ora #CLOCK_START | CLOCK_HOLD
    bra Start

    ;; Takes one.
    Take:
    ora #CLOCK_START | CLOCK_READ | CLOCK_HOLD

    ;; Starts the transfer.
    Start:
    sta ClockControl

    ;; Waits for its end.
    Wait:
    lda ClockControl
    bmi Wait
    lda ClockData
    rts
.endproc
