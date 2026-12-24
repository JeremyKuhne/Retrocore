; retrocore: style=strict
;; The tests of the soft switches and of the speeds ($7797-$7873).

;; Test 3: the soft switches and their status, and the state register's bits for seven of them.
;; Out: TestCode = the bit of the state register or 0, TestDetail = the low byte of the status switch
.proc SwitchTest
.if ROM_VERSION = 0
    jsr SetRomBank
.else
    phk
    plb
.endif
    lda #%00000001
    ldy #SWITCH_TABLE_SIZE - 3

    ;; The next row of <SwitchTable>, or its one byte $FF. Turns the switch on: its status must have bit 7 set.
    NextSwitch:
    ldx a:SwitchTable + 1,y
    cpx #$FF
    beq NextBit
    sta l:Store80Off,x
    ldx a:SwitchTable + 2,y
    jsr SetBank0
    asl Store80Off,x
    bcc Bad
    cmp #0
    beq TurnOff

    ; The language card's two bits are not tried this way.
    bit #STATE_ROM
    bne SetState

    ; Turns the switch off by its bit in the state register, and on again.
    jsr SetBank0
    trb StateRegister
    beq Bad
    asl Store80Off,x
    bcs Bad
    tsb StateRegister
    bne Bad
    asl Store80Off,x
    bcc Bad
    bra TurnOff

    ;; Sets the language card's bit.
    SetState:
    tsb StateRegister

    ;; Turns the switch off: its status must have bit 7 clear.
    TurnOff:
.if ROM_VERSION = 0
    jsr SetRomBank
.else
    phk
    plb
.endif
    ldx a:SwitchTable,y
    sta l:Store80Off,x
    ldx a:SwitchTable + 2,y
    jsr SetBank0
    asl Store80Off,x
    bcs Bad
.if ROM_VERSION = 0
    jsr SetRomBank
.else
    phk
    plb
.endif
    dey

    ;; The next bit of the state register. There are none after bit 7.
    NextBit:
    dey
    asl a
    dey
    bpl NextSwitch

.if ROM_VERSION = 0
    ; The state register as the firmware has it. After a good test DBR is the ROM's bank, so that this changes nothing.
    lda #STATE_ROM
    sta StateRegister
    clc
    rtl
.else
    ;; The state register as the firmware has it. After a good test DBR is the ROM's bank, so that this changes nothing.
    Restore:
    lda #STATE_ROM
    sta StateRegister

    ;; No error.
    Good:
    clc
    rtl
.endif

    ;; Gives the bit and the switch.
    Bad:
    sta TestCode
    stx TestDetail
.if ROM_VERSION = 0
    lda #STATE_ROM
    sta StateRegister
.else
    jsl FIRMWARE_BANK + SwitchTest::Restore
.endif
    sec
    rtl
.endproc

;; The soft switches, from the last: the low bytes of the one that turns it off, of the one that turns it on, and of its
;; status. The first eight tried are the state register's bits from 0 up, but the language card's two have each other's
;; bit. The byte $FF stands for bit 1, which has no switch, and the byte after it is not used.
SwitchTable:
    .lobytes SlotC3RomOff, SlotC3RomOn, SlotC3RomState
    .lobytes Store80Off, Store80On, Store80State
    .lobytes TextOff, TextOn, TextState
    .lobytes MixedOff, MixedOn, MixedState
    .lobytes HiResOff, HiResOn, HiResState
    .lobytes AlternateCharactersOff, AlternateCharactersOn, AlternateCharactersState
    .lobytes Columns80Off, Columns80On, Columns80State
    .lobytes AuxZeroPageOff, AuxZeroPageOn, AuxZeroPageState
    .lobytes Page2Off, Page2On, Page2State
    .lobytes AuxReadOff, AuxReadOn, AuxReadState
    .lobytes AuxWriteOff, AuxWriteOn, AuxWriteState
    .lobytes LanguageCardBank1ReadWrite, LanguageCardBank2ReadWrite, LanguageCardBank2State
    .lobytes LanguageCardRomWriteBank2, LanguageCardBank1ReadWrite, LanguageCardRamState
    .byte $FF, $28
    .lobytes InternalCxRomOff, InternalCxRomOn, InternalCxRomState

;; The bytes of <SwitchTable>.
SWITCH_TABLE_SIZE = * - SwitchTable

;; Test 5: the processor's two speeds, by the video's counter.
;; Out: TestCode = 1 for the fast speed or 2 for the slow one, TestDetail = the count
.proc SpeedTest
    lda #SPEED_FAST
.if ROM_VERSION = 0
    sta l:SpeedRegister
.else
    sta SpeedRegister
.endif
    jsr MeasureSpeed
    ldy #1
    cpx #FAST_COUNT
    beq CheckSlow
    cpx #FAST_COUNT + 1
    bne Bad

    ;; The same at the slow speed.
    CheckSlow:
    stz SpeedRegister
    jsr MeasureSpeed
    ldy #2
    cpx #SLOW_COUNT
.if ROM_VERSION = 0
    beq Good
.else
    beq SwitchTest::Good
.endif
    cpx #SLOW_COUNT + 1
.if ROM_VERSION = 0
    bne Bad

    ;; No error.
    Good:
    clc
    rtl
.else
    beq SwitchTest::Good
.endif

    ;; The count is wrong.
    Bad:
    sty TestCode
    stx TestDetail
    sec
    rtl
.endproc

;; Counts loops of the processor while <VerticalCounter> has one value, which is two lines of the screen.
;; Out: X = the count
.proc MeasureSpeed
    ldx #0
    lda l:VerticalCounter

    ;; Waits for the counter's next value.
    WaitChange:
    cmp l:VerticalCounter
    beq WaitChange
    lda l:VerticalCounter

    ;; A loop takes 10 cycles.
    Count:
    inx
    cmp l:VerticalCounter
    beq Count
    rts
.endproc
