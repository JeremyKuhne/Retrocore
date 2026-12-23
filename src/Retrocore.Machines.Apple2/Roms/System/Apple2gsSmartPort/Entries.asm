; retrocore: style=strict
;; SmartPort's entries for the rest of the firmware, and the start of a 5.25-inch disk ($6540-$65B9).

;; Inherit: <InitializeSmartPort>
;; The power-up code comes here.
.proc StartDiskPort
    jmp InitializeSmartPort
.endproc

;; Inherit: <ServeInterrupts>
;; The 3.5-inch disk firmware comes here after each side of a track that it formats.
.proc SmartPortService
    jmp ServeInterrupts
.endproc

.if ROM_VERSION = 3
;; Inherit: <SmartPortCall>
.proc CallSmartPort
    jmp SmartPortCall
.endproc
.else
;; Inherit: <WriteIwmMode>
;; The 3.5-inch disk firmware comes here.
.proc SetIwmMode
    jmp WriteIwmMode
.endproc
.endif

;; Turns drive 1 on in slot 6, moves its head to track 0, waits for a nibble, and makes <ReadTranslate> as the Disk II's
;; ROM does.
;;
;; Slot 6's ROM page calls it in emulation mode, with the data bank 0.
;; In: Y = 0
;; Out: carry = set when no nibble came
;; Out: BootPointer = <BootSector>, BootSectorNumber = 0, BootTrack = 0, Y = $7F
.proc StartDisk525
    lda #IWM_SWITCHES
    tax
    stx SlotTimes16
    sta BootSlotTimes16
    lda ReadMode,x
    lda DataLatch,x
    lda SelectDrive1 + IWM_SWITCHES,y
    lda MotorOn,x
    ldy #80

    ;; Turns the phase before off, and the next one on: the drive steps out 81 times, which reaches track 0 from
    ;; wherever it is.
    NextPhase:
    lda Phase0Off,x
    tya
    and #%00000011
    asl a
    ora SlotTimes16
    tax
    lda Phase0On,x
    lda #$56
    php
    sei
    jsr Delay
    plp
    dey
    bpl NextPhase

    ; What the boot has at its start: A is 0.
    sta BootPointer
    sta BootSectorNumber
    sta BootTrack
    clc
    ldy #50

    ;; Up to 51 looks for a nibble.
    WaitNibble:
    lda DataLatch,x
    bmi MakeTable
    dey
    bpl WaitNibble
    sec

    ;; Makes the table, whose values go by the nibbles that the disk can have.
    MakeTable:
    php
    ldx #3
    ldy #0

    ;; Tries the next byte: a nibble has no more than one pair of zeros, and two ones side by side under bit 7.
    NextNibble:
    stx BootScratch
    txa
    asl a
    bit BootScratch
    beq NotNibble
    ora BootScratch
    eor #$FF
    and #%01111110

    ;; Looks for a second pair of zeros.
    CheckZeros:
    bcs NotNibble
    lsr a
    bne CheckZeros
    tya
    sta l:ReadTranslate + $80,x
    iny

    ;; The next byte.
    NotNibble:
    inx
    bpl NextNibble

    ; Where the boot sector goes.
    lda #>BootSector
    sta BootPointer + 1
    ldy #$7F
    plp
    rtl
.endproc

;; Shows the message "Not a startup disk!" for slot 6's ROM page, as <ShowStartError> does.
;; Out: A = <ERROR_IO>, carry = set
;; Out: DBR = 0 after a message, and otherwise the caller's
.proc ShowNoDisk
    lda #0
    sta DiskError
    jmp ShowStartError
.endproc
