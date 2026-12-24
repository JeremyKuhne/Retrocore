; retrocore: style=strict
;; The serial ports' test ($7642-$7796).

;; Test 6: the serial ports' chip.
;; Out: TestCode = 1 for a register, or <TestChannel>'s error
.proc SerialTest
    jsr TestSccRegisters
    bcs Return
    jsr TestLoopback

    ;; The carry is set for an error.
    Return:
    rtl
.endproc

;; Writes the chip's registers that can be read back: 2, 12, 13 and 15.
;; Out: carry = set for an error, with TestCode = 1
.proc TestSccRegisters
    sei
    stz SerialValue
    stz TestCode
    jsr ResetScc

    ; Register 2 is the same in both channels.
    lda #$FF
    sta SccMask
    lda #2
    sta SccRegister
    jsr TestBothChannels::ChannelA
    bmi Bad
    lda #12
    sta SccRegister
    jsr TestBothChannels
    bmi Bad
    inc SccRegister
    jsr TestBothChannels
    bmi Bad

    ; Register 15 has no bits 0 and 2.
    lda #%11111010
    sta SccMask
    lda #15
    sta SccRegister
    jsr TestBothChannels
    bmi Bad
    clc
    rts

    ;; A register is wrong.
    Bad:
    lda #1
    sta TestCode
    sec
    rts
.endproc

;; Tests a register in both channels.
;; In: SccRegister = the register, SccMask = the bits that it has
;; Out: A = 0, or $80 with the N flag set for an error
.proc TestBothChannels
    ldy #SCC_CHANNEL_B
    jsr TestSccRegister
    bmi Return

    ;; Tests the register in channel A only.
    ChannelA:
    ldy #SCC_CHANNEL_A
    jsr TestSccRegister
    bmi Return

    ;; No error.
    Good:
    lda #0

    ;; The N flag is set for an error.
    Return:
    rts
.endproc

;; Writes each value to a register, and reads it back.
;; In: Y = the channel, SccRegister = the register, SccMask = the bits that it has
;; Out: A = 0, or $80 with the N flag set for an error
.proc TestSccRegister
    lda SccRegister
    sta SccCommands,y
    lda SerialValue
    and SccMask
    sta SccExpected
    sta SccCommands,y
    lda SccRegister
    sta SccCommands,y
    lda SccCommands,y
    cmp SccExpected
    bne Bad
    dec SerialValue
    bne TestSccRegister
.if ROM_VERSION = 0
    lda #0
    rts
.else
    beq TestBothChannels::Good
.endif

    ;; The register gave another value.
    Bad:
    lda #$80
    rts
.endproc

;; Sends bytes through both channels, with the chip's own loopback.
;; Out: carry = set for an error, with TestCode = <TestChannel>'s error
.proc TestLoopback
    sei
    jsr ResetScc
    ldy #SCC_CHANNEL_A
    jsr InitializeChannel
    jsr TestChannel
    bne Bad
    ldy #SCC_CHANNEL_B
    jsr InitializeChannel
    jsr TestChannel
    bne Bad
    clc
    rts

    ;; Gives the error in A.
    Bad:
    sta TestCode
    sec
    rts
.endproc

;; Sends each value of a byte through a channel, and waits until it comes back.
;; In: Y = the channel
;; Out: A = 0, or the error: 5 when the transmitter stays full, 6 when the byte is not sent, 7 when none comes, 8 when
;;   it is another, 9 for a receiver's error
.proc TestChannel
    stz SerialValue

    ;; The next value. The waits have 256 tries, or 65,536.
    NextValue:
    stz SerialWaits
    stz SerialWaits + 1

    ;; Waits until the transmitter can take a byte.
    WaitEmpty:
    lda #0
    sta SccCommands,y
    lda SccCommands,y
    and #SCC_TRANSMITTER_EMPTY
    bne Send
    dec SerialWaits
    bne WaitEmpty
    lda #5
    rts

    ;; Sends the byte.
    Send:
    lda SerialValue
    sta SccBytes,y
    stz SerialWaits

    ;; Waits until the byte is out.
    WaitSent:
    lda #1
    sta SccCommands,y
    lda SccCommands,y
    and #SCC_ALL_SENT
    bne Sent
    dec SerialWaits
    bne WaitSent
    dec SerialWaits + 1
    bne WaitSent
    lda #6
    rts

    ;; Waits for the byte to come back.
    Sent:
    stz SerialWaits
    stz SerialWaits + 1

    ;; Waits until the receiver has it.
    WaitReceived:
    lda #0
    sta SccCommands,y
    lda SccCommands,y
    and #SCC_RECEIVED
    bne Received
    dec SerialWaits
    bne WaitReceived
    lda #7
    rts

    ;; Compares it.
    Received:
    lda SccBytes,y
    cmp SerialValue
    beq CheckErrors
    lda #8
    rts

    ;; Looks at the receiver's errors.
    CheckErrors:
    lda #1
    sta SccCommands,y
    lda SccCommands,y
    and #SCC_RECEIVE_ERRORS
    beq CountValue
    lda #9
    rts

    ;; The next value, down to 0.
    CountValue:
    dec SerialValue
    bne NextValue
    lda #0
    rts
.endproc

;; Writes <SccInitialValues> to a channel.
;; In: Y = the channel
.proc InitializeChannel
    ldx #0

    ;; The next register, and its value.
    NextRegister:
    lda l:FIRMWARE_BANK + SccInitialValues,x
    sta SccCommands,y
    inx
    lda l:FIRMWARE_BANK + SccInitialValues,x
    sta SccCommands,y
    inx
    cpx #SCC_INITIAL_VALUES_SIZE
    bne NextRegister
    rts
.endproc

;; Resets the serial ports' chip.
;; Out: Y = <SCC_CHANNEL_A>
.proc ResetScc
    ldy #SCC_CHANNEL_A
    lda #SCC_RESET
    sta SccCommands,y
    lda #SCC_RESET_ALL
    sta SccCommands,y
    rts
.endproc

;; The registers for <TestLoopback> and their values: asynchronous bytes of 8 bits with 2 stop bits, about 1,200 baud
;; from the chip's baud rate generator, and the loopback.
SccInitialValues:
    .byte 9, $00
    .byte 4, $4C
    .byte 11, $D0
    .byte 12, $5E
    .byte 13, $00
    .byte 14, $13
    .byte 3, $C1
    .byte 5, $6A

;; The bytes of <SccInitialValues>.
SCC_INITIAL_VALUES_SIZE = * - SccInitialValues
