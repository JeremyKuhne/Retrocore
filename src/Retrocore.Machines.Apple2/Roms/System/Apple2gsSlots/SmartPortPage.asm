; retrocore: style=strict
;; Slot 5's ROM page ($C500-$C5FF): the entries of SmartPort, the start from its first disk, and some of its tables.
.scope SmartPortSlot

;; Starts from the first disk, for `PR#5` and the start of the machine. Its operands are the signature of a disk and of
;; SmartPort: $20, $00, $03 and $00 at $C501, $C503, $C505 and $C507.
;;
;; At $C500.
.proc Start
    .assert * = $C500, "Start must stay at $C500."
    ldx #$20
    ldx #$00
    ldx #$03
    cmp #$00
    bcs CallSmartPort
.endproc

;; ProDOS's entry: a call with its parameters in page zero.
;;
;; At $C50A.
;; In: $42-$47 = the command, the unit, the buffer's address and the block
;; Out: A = the error, carry = set for one
.proc ProDosEntry
    .assert * = $C50A, "ProDosEntry must stay at $C50A."
    sec
    bcs SmartPortEntry::SetCaller
.endproc

;; SmartPort's entry: a call whose command and list follow the jsr.
;;
;; At $C50D, 3 bytes after ProDOS's.
;; Out: A = the error, carry = set for one
;; Entry:
;;   SetCaller = with the carry set for ProDOS
.proc SmartPortEntry
    clc

    SetCaller:
    ror a
    and #CALL_PRODOS
    sta SmartPortCallKind
    clc
    ; Falls into CallSmartPort.
.endproc

.if ROM_VERSION = 0
;; Runs a call in native mode at the fast speed, and returns to the caller, or starts what was read. The caller can be
;; in native mode with 8-bit registers, too: it gets its mode, D and DBR back.
;;
;; The speed register's copy in <SmartPortSpeed> is what it puts back, so the SmartPort code can change it.
;; In: carry = clear for a call, set to start from the disk
.proc CallSmartPort
    bcc Enter
    lda SmartPortCallKind
    ora #CALL_PRODOS | CALL_START
    sta SmartPortCallKind

    ;; Keeps the caller's status, then goes to native mode and keeps its E, in the carry of a second status.
    Enter:
    lda #SMARTPORT_SLOT_PAGE
    sta l:ExpansionRomSlot
    ldx #SMARTPORT_SLOT_PAGE & 7
    xba
    php
    phb
    phd
    clc
    xce
    php
    sep #%00110000
    lda l:SpeedRegister
    pha
    sta SmartPortSpeed
    and #<~SPEED_SLOT_6_MOTOR
    ora #SPEED_FAST
    sta l:SpeedRegister
    ; The carry of the caller's status, over the speed, the second status, D and DBR.
    lda 6,s
    lsr a
    xba
    jsl SmartPortCall
    xba
    pla
    lda SmartPortSpeed
    sta l:SpeedRegister

    ; The result's carry goes through A while the caller's E comes back.
    rol a
    plp
    php
    xce
    plp
    lsr a
    pld
    plb
    pla
    xba
    php
    pha
    lda SmartPortCallKind
    and #CALL_START
    bne StartProgram
    pla
    plp
    rts

    ;; Runs the boot block in emulation mode, unless there was an error.
    StartProgram:
    lda #0
    pha
    plb
    pea $0000
    pld
    sec
    xce
    stz ShadowRegister
    pla
    plp
    bcs NoDisk
    jmp BootSector + 1

    ;; Goes on to the next slot when the start of the machine looks at one after another: it has page zero's pointer at
    ;; this page then. Otherwise goes to `BASIC`.
    NoDisk:
    ldx SlotPointer
    bne ToBasic
    lda LOC1
    cmp l:ExpansionRomSlot
    bne ToBasic
    jmp StartNextSlot

    ;; It was `PR#5`.
    ToBasic:
    jmp BasicColdStart
.endproc
.else
;; Runs a call in native mode at the fast speed, and returns to the caller, or starts what was read.
;;
;; The speed register's copy in <SmartPortSpeed> is what it puts back, so the SmartPort code can change it.
;; In: carry = clear for a call, set to start from the disk
.proc CallSmartPort
    bcc Enter
    lda #CALL_PRODOS | CALL_START
    sta SmartPortCallKind

    ;; Goes to native mode. The first xce puts the carry in E, and the second gets it back from there, so it is still
    ;; set for a start.
    Enter:
    xce
    clc
    xce
    sep #%00110000
    lda #SMARTPORT_SLOT_PAGE
    sta ExpansionRomSlot
    lda #SMARTPORT_TRIES
    sta SmartPortTries
    php
    phb
.if ROM_VERSION = 3
    lda #0
    pha
    plb
.else
    pea $0000
    plb
    plb
.endif
    lda SpeedRegister
    pha
    sta SmartPortSpeed
    and #<~SPEED_SLOT_6_MOTOR
    ora #SPEED_FAST
    sta SpeedRegister
    ; The carry of the status that was pushed.
    lda 3,s
    lsr a
    jsl SmartPortCall
    xba
    pla
    lda SmartPortSpeed
    sta SpeedRegister
    php
    sec
    xce
    plp
    plb
    pla
    xba
    pha
    lda SmartPortCallKind
    and #CALL_START
    bne StartProgram
    pla
    rts

    ;; Runs the boot block, unless there was an error.
    StartProgram:
.if ROM_VERSION = 3
    lda #0
    pha
    plb
.else
    pea $0000
    plb
    plb
.endif
    lda #SHADOW_NO_SUPER_HI_RES
    sta ShadowRegister
    pla
    bcs NoDisk
    jmp BootSector + 1

    ;; Goes on to the next slot when the start of the machine looks at one after another: it has page zero's pointer at
    ;; this page then. Otherwise goes to `BASIC`.
    NoDisk:
    ldx SlotPointer
    bne ToBasic
    lda LOC1
    cmp ExpansionRomSlot
    bne ToBasic
    jmp StartNextSlot

    ;; It was `PR#5`.
    ToBasic:
    jmp BasicColdStart
.endproc
.endif

;; Clears the text screen and moves the cursor to its row 10, for the message that no disk starts. The SmartPort code
;; calls it far, in emulation mode in bank $00.
.proc ClearForMessage
    jsr SetScreen
    jsr SetKeyboard
    jsr SetText
    jsr Home
    lda #10
    sta CV
    stz CursorColumn
    jsr VerticalTab
    rtl
.endproc

.if ROM_VERSION = 3
;; The count of parameters of each command, from 0 (status) to 12. The last three have no names in Apple's documents.
;; <COMMAND_SENDS> is set for a command that sends data. SmartPort checks the counts for calls to unit 0, itself.
CommandCounts:
    .byte 3, 3, 3 | COMMAND_SENDS, 1, 3 | COMMAND_SENDS, 1, 1, 1, 4, 4 | COMMAND_SENDS
    .byte 3 | COMMAND_SENDS, 3, 4 | COMMAND_SENDS
.else
;; The count of parameters of each command, from 0 (status) to 9 (write). <COMMAND_SENDS> is set for a command that
;; sends data. SmartPort checks the counts only for calls to unit 0, itself.
CommandCounts:
    .byte 3, 3, 3 | COMMAND_SENDS, 1, 3 | COMMAND_SENDS, 1, 1, 1, 3, 3 | COMMAND_SENDS
.endif

;; Makes a table of what gives back bit 7 of one byte of a group of seven.
;;
;; The devices send bytes with bit 7 set, and the byte before each group has the seven bytes' own bits 7. A table is
;; indexed by four of those bits, and has $80, which clears the byte's bit 7, where the bit is 0.
;; Parameters:
;;   indexBit = the bit of the index that is the byte's
.macro TopBitTable indexBit
    .repeat 16, index
        .byte (((index >> indexBit) & 1) ^ 1) << 7
    .endrepeat
.endmacro

;; What clears bit 7 of a group's first byte, by the group's bits.
;; See: <TopBit2>
TopBit1:
    TopBitTable 3

;; What clears bit 7 of a group's second byte, and of the fifth, for which only three bits are left.
TopBit2:
    TopBitTable 2

;; What clears bit 7 of a group's third byte and the sixth.
;; See: <TopBit2>
TopBit3:
    TopBitTable 1

;; What clears bit 7 of a group's fourth byte and the seventh.
;; See: <TopBit2>
TopBit4:
    TopBitTable 0

;; What starts a packet to a device, last byte first: five bytes that let it find where bytes begin, and $C3.
PacketStart:
    .byte $C3, $FF, $FC, $F3, $CF, $3F

    ; Unused.
    .res $C5FB - *, 0

;; What programs and ProDOS look at: that SmartPort takes extended calls (ROM 03 also sets bit 6, which has no meaning
;; in the *Apple IIgs Firmware Reference*), 0 for the size, which a status call gives, ProDOS's status byte, and the
;; entry's offset.
Identification:
    .assert * = $C5FB, "Identification must stay at $C5FB."
.if ROM_VERSION = 3
    .byte SMARTPORT_EXTENDED | %01000000
.else
    .byte SMARTPORT_EXTENDED
.endif
    .word 0
    .byte PRODOS_STATUS, <ProDosEntry

.endscope
