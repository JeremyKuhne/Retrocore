; retrocore: style=strict
;; The tests of the battery RAM and of the keyboard's microcontroller ($7B0B-$7C85).

;; Test 8: the battery RAM, with each byte's own address and then with six patterns. Its contents come back when it
;; passes, and stay lost when it does not.
;; Out: TestCode = 1 for the addresses or 2 for a pattern, TestDetail = the value, TestDetail2 = the byte's number, from
;;   1
.proc BatteryTest
    rep #%00110000
    .a16
    .i16
    lda #SavedBattery
    sta BatteryPointer
    stz BatteryPointer + 2
    jsr ReadBattery
    .a8
    .i8

    ; Each byte is its own number, from 1.
    ldy #$FF

    ;; The next byte, from the last.
    NextAddress:
    tya
    sta BatteryPattern - 1,y
    dey
    bne NextAddress
    jsr CheckBattery
    bcs BadAddress
    ldx #PATTERN_COUNT - 1
    stx PatternsLeft

    ;; The next pattern, from the last.
    NextPattern:
    ldx PatternsLeft
    lda l:FIRMWARE_BANK + BatteryPatterns,x
    ldy #$FF

    ;; The next byte.
    FillNext:
    sta BatteryPattern - 1,y
    dey
    bne FillNext
    jsr CheckBattery
    bcs BadPattern
    dec PatternsLeft
    bpl NextPattern
    bra PutBack

    ;; A pattern failed: the code is 2.
    BadPattern:
    inc TestCode

    ;; The addresses failed: the code is 1.
    BadAddress:
    inc TestCode
    sta TestDetail
    sty TestDetail2
    sec
    rtl

    ;; Writes the old contents.
    PutBack:
    rep #%00110000
    .a16
    .i16
    ldx #SavedBattery
    jsr WriteBattery
    clc
    rtl
.endproc
.a8
.i8

;; Writes <BatteryPattern> to the battery RAM, reads it back, and compares all but the checksum's four bytes.
;; Out: carry = set for an error, with A = the value, Y = the byte's number, from 1
;; Out: A, X, Y = 8 bits wide
.proc CheckBattery
    rep #%00110000
    .a16
    .i16
    ldx #BatteryPattern
    jsr WriteBattery
    lda #BatteryRead
    sta BatteryPointer
    jsr ReadBattery
    .a8
    .i8
    ldy #BATTERY_TESTED

    ;; The next byte, from the last.
    CompareNext:
    lda BatteryPattern - 1,y
    cmp BatteryRead - 1,y
    bne Bad
    dey
    bne CompareNext
    clc
    rts

    ;; The byte is another.
    Bad:
    sec
    rts
.endproc

;; The battery RAM's patterns, from the last.
BatteryPatterns:
    .byte $AA, $55, $00, $FF, $CC, $33

;; The count of <BatteryPatterns>.
PATTERN_COUNT = * - BatteryPatterns

;; Writes 256 bytes to the battery RAM as the settings, which gives them a new checksum.
;; In: X = their address in bank 0, A, X, Y = 16 bits wide
;; Out: DBR = 0
.proc WriteBattery
    .a16
    .i16
    ldy #.loword(Settings)
    lda #$00FF
    mvn 0, .bankbyte(Settings)
    sep #%00110000
    .a8
    .i8
    jsl WriteSettingsVector
    jsr SetBank0
    rep #%00110000
    .a16
    .i16
    rts
.endproc
.a8
.i8

;; Reads the battery RAM's 256 bytes from the clock chip, without the firmware's own code for that.
;; In: BatteryPointer = where they go
;; Out: A, X, Y = 8 bits wide
.proc ReadBattery
    sep #%00110000
    phb
    php
    sei
    ldx #0
    txy

    ;; The next byte.
    NextByte:
    sep #%01000000
    jsr TransferBatteryByte
    phy
    txy
    sta [BatteryPointer],y
    ply
    inx
    iny
    bne NextByte
    plp
    clc
    sep #%00110000
    plb
    rts
.endproc

;; Reads or writes a byte of the battery RAM: sends the two bytes of the command, and gets or sends the byte.
;; In: Y = the byte's address, overflow = set to read, A = the byte to write
;; Out: A = the byte that was read
.proc TransferBatteryByte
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
    bvc SetCommand
    ora #CLOCK_COMMAND_READ

    ;; The second byte has the address's low five bits.
    SetCommand:
    xba
    pla
    and #%00011111
    asl a
    asl a
    xba
    php
    jsr TransferClockByte
    xba
    jsr TransferClockByte
    plp
    pla
    jsr TransferClockByte::Either
    pha
    lda ClockControl
    and #<(~CLOCK_HOLD)
    sta ClockControl
    pla
    rts
.endproc

;; Sends a byte to the clock chip, or gets one, and waits for the end of it.
;; In: A = the byte
;; Out: A = the byte that came
;; Entry:
;;   Either = sends or gets the byte, as the overflow flag says
.proc TransferClockByte
    clv

    ;; Sends or gets the byte, as the overflow flag says.
    Either:
    sta ClockData
    lda ClockControl
    and #%00111111
    bvs SetRead
    ora #CLOCK_START | CLOCK_HOLD
    bra Start

    ;; Reads.
    SetRead:
    ora #CLOCK_START | CLOCK_READ | CLOCK_HOLD

    ;; Starts the transfer.
    Start:
    sta ClockControl

    ;; Waits until it is done.
    Wait:
    lda ClockControl
    bmi Wait
    lda ClockData
    rts
.endproc

;; Test 9: the ROM of the microcontroller that runs the keyboard and the mouse, which has one of two sums.
;; Out: TestCode, TestDetail = the sum, or 1 with TestDetail2 = 1 when it does not answer. ROM 00 runs into a brk then
.proc AdbTest
.if ROM_VERSION = 3
    sep #%00110000
    jsr ReadMicroVersion
    bcs NoAnswer
    rep #%00110000
    .a16
    .i16
    and #$00FF
    cmp #MICRO_VERSION_1_MB
    bcs LargeRom
    lda #MICRO_ROM
    bra SetAddress

    ;; The 1 MB logic board's microcontroller has 4 KB.
    LargeRom:
    lda #MICRO_ROM_4_KB

    ;; Starts there.
    SetAddress:
.else
    rep #%00110000
    .a16
    .i16
    lda #MICRO_ROM
.endif
    sta MicroAddress
    lda #MicroRom
    sta MicroPointer

    ;; The next byte.
    NextByte:
    sep #%00110000
    .a8
    .i8
.if ROM_VERSION = 3
    jsr ReadMicroByte::Read
.else
    jsr ReadMicroByte
.endif
    bcs NoAnswer
    sta (MicroPointer)
    rep #%00110000
    .a16
    .i16
    inc MicroPointer
    inc MicroAddress
    lda MicroAddress
    cmp #MICRO_ROM_END
    bmi NextByte
    lda #MicroRom
    sta SumPointer
.if ROM_VERSION = 3
    lda MicroVersion
    and #$00FF
    cmp #MICRO_VERSION_1_MB
    bcs SumLarge
    ldy #MICRO_ROM_END - MICRO_ROM - 1
    bra Sum

    ;; The 4 KB.
    SumLarge:
    ldy #MICRO_ROM_END - MICRO_ROM_4_KB - 1

    ;; Adds them up.
    Sum:
.else
    ldy #MICRO_ROM_END - MICRO_ROM - 1
.endif
    jsr SumWords
    cmp #MICRO_ROM_SUM
    beq Good

    ; The microcontroller's two versions.
    cmp #MICRO_ROM_SUM_2
.if ROM_VERSION = 0
    beq Good

    ; The sum's bytes are the codes.
    sta TestCode
    sec
    rtl
.else
    bne Bad
.endif

    ;; The sum is right.
    Good:
    clc
    rtl

    ;; The microcontroller did not answer.
    NoAnswer:
    .a8
    .i8
.if ROM_VERSION = 0

    ; A is 8 bits wide here, so the operand's second byte is a brk.
    .a16
    lda #1
    .a8
.else
    lda #1
.endif
    sta TestDetail2

    ;; Gives the code, or the sum.
    Bad:
    sta TestCode
    sec
    rtl
.endproc

.if ROM_VERSION = 3
;; Reads a byte of the microcontroller's memory, without the Toolbox.
;; In: MicroAddress = the byte's address
;; Out: A = the byte, carry = set when the microcontroller does not answer
;; Entry:
;;   Read = with registers of 8 bits. The caller comes here.
.proc ReadMicroByte
    sep #%00110000

    Read:
    lda #ADB_COMMAND_READ_MEMORY
    jsr SendMicroByte
    bcs MicroFailed
    lda MicroAddress
    jsr SendMicroByte
    bcs MicroFailed
    lda MicroAddress + 1
    jsr SendMicroByte
    bcs MicroFailed
    jsr GetMicroByte
    bcs MicroFailed
    rts
.endproc

;; Sends a byte to the microcontroller, and waits until it has taken it.
;; In: A = the byte
;; Out: carry = set when it does not take it, or has not taken the byte before
;; Out: X, Y = 8 bits wide
;; Entry:
;;   Failed = ends <GetMicroByte> too, with the status on the stack
.proc SendMicroByte
    rep #%00010000
    .i16
    php
    sei
    tax
    lda KeyboardMouseStatus
    ror a
    txa
    bcs Failed
    sta AdbData
    ldx #MICRO_LOOKS

    ;; Waits for the bit that was moved to the carry, the full command register.
    Wait:
    dex
    beq Failed
    lda KeyboardMouseStatus
    ror a
    bcs Wait
    plp
    sep #%00010000
    clc
    rts

    Failed:
    plp
    sep #%00010000
    ; Falls into MicroFailed.
.endproc
.i8

;; The end of a transfer that failed.
;; Out: carry = set
.proc MicroFailed
    sec
    rts
.endproc

;; Waits for a byte from the microcontroller.
;; Out: A = the byte, carry = set when none comes
;; Out: X, Y = 8 bits wide
.proc GetMicroByte
    rep #%00010000
    .i16
    php
    sei
    ldx #MICRO_LOOKS

    ;; Waits for the byte.
    Wait:
    dex
    beq SendMicroByte::Failed
    lda KeyboardMouseStatus
    and #ADB_DATA_FULL
    beq Wait
    lda AdbData
    plp
    sep #%00010000
    clc
    rts
.endproc
.i8

;; Reads the version of the microcontroller's ROM, which says which logic board the machine has.
;; Out: A, MicroVersion = the version, carry = set when the microcontroller does not answer
.proc ReadMicroVersion
    lda #ADB_COMMAND_READ_VERSION
    jsr SendMicroByte
    bcs MicroFailed
    jsr GetMicroByte
    bcs MicroFailed
    sta MicroVersion
    rts
.endproc
.else
;; Reads a byte of the microcontroller's memory with the Toolbox's `ReadKeyMicroMem`, called without its dispatcher: the
;; stack gets three bytes for the program's return address, and the return address here for the dispatcher's.
;; In: MicroAddress = the byte's address
;; Out: A = the byte, carry = set for an error
;; Out: A, X, Y = 8 bits wide
.proc ReadMicroByte
    rep #%00100000
    .a16

    ; The Toolbox's own state for the keyboard and the mouse.
    lda #0
    sta AdbState
    sta AdbDevices
    sta AdbDevices + 2

    ; The Toolbox's arguments: where the byte goes, its address, and the command.
    pea 0
    pea MicroByte
    pea 0
    pea MicroAddress
    pea ADB_READ_MICRO_MEMORY

    ; The program's return address, and the one that the function goes to.
    pha
    phb
    ldx #FIRMWARE_BANK >> 16
    phx
    pea Called - 1

    ; The function's address, from the table that the Toolbox uses.
    lda AdbFunctions + 4 * READ_MICRO_MEMORY + 2
    tax
    phx
    lda AdbFunctions + 4 * READ_MICRO_MEMORY
    pha
    rep #%00110000
    .i16
    rtl

    ;; The function comes back here.
    Called:
    sep #%00110000
    .a8
    .i8
    pla
    pla
    pla
    lda MicroByte
    rts
.endproc
.endif
