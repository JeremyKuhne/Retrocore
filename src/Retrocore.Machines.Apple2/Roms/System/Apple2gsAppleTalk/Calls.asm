; retrocore: style=strict
;; The calls of the network, and its start ($1C72-$1E32).

;; Makes one of the network's calls, as <CallTable> has them. It keeps the part of page zero that the call uses, and
;; waits for the end of a call that is not to go on alone.
;; In: X = the list's address, Y = its bank
;; Out: A = 0 or <NETWORK_ERROR> in both bytes, carry = set for an error
;; The data bank stays as it was.
;; Keeps: D
.proc CallNetwork
    phd
    lda #0
    tcd
    phb
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    sep #%00100000
    .a8
    lda a:StateRegister
    pha

    ; Two reads, so that the RAM can be written.
.if ROM_VERSION = 3
    and #~(READ_AUXILIARY | WRITE_AUXILIARY) & $FF
    sta a:StateRegister
.endif
    lda a:RamBank2
    lda a:RamBank2
    lda a:SpeedRegister
    pha
    ora #SPEED_FAST
    sta a:SpeedRegister
    rep #%00110000
    .a16
    phy
    phx
    ldx #CallList
    lda #8
    jsr PushZeroBytes
    plx
    ply
    sty CallList + 2
    stx CallList
    ldy #ListCall
    lda [CallList],y

    ; Each call has 4 bytes in <CallVectors>.
    and #$00FF
    asl a
    asl a
    tax
    lda CallVectors,x
    sta NetworkRoutine
    lda CallVectors + 2,x
    tax
    and #$00FF
    sta NetworkRoutine + 2
    ora NetworkRoutine
    beq ReportUnknownCall
    txa
    xba
    and #$00FF
    pha
    ldx #PreviousEntry
    jsr PushZeroBytes
    clc
    pei (CallList + 2)
    pei (CallList)
    phb
.if ROM_VERSION = 3
    jsl IncrementBusyVector
    jsr EnterNetworkStack
    jsl l:FIRMWARE_BANK + RunCall
    rep #%00110000
    jsr LeaveNetworkStack
    jsl DecrementBusyVector
.else
    jsl l:FIRMWARE_BANK + RunCall
.endif
    plb
    rep #%00110001
    pla
    sta CallList
    pla
    sta CallList + 2
    pla

    ;; Puts page zero back. A is the count of bytes less the first 8.
    Finish:
    adc #8
    tax
    sep #%00110001
    .a8
    .i8
    ldy #ListResult
    lda [CallList]

    ; A call that goes on alone is over here.
    bmi Ended

    ;; The call is busy: waits for the interrupts to end it.
    Wait:
    lda [CallList],y
    bmi Wait

    ;; Looks at the result.
    Ended:
    ; Zero or below 0 is not an error: the low byte is $FF while the call is busy.
    lda [CallList],y
    beq Good
    bpl Bad

    ;; No error so far.
    Good:
    clc
    pea 0
    bra Restore

    ;; The result has the error.
    Bad:
    pea NETWORK_ERROR << 8 | NETWORK_ERROR

    ;; Puts page zero, the switches and the registers back.
    Restore:
    rep #%00110000
    .a16
    .i16
    php
    txa
    ldy #CallList
    jsr PullZeroBytes
    plp
    pla
    sep #%00110000
    .a8
    .i8
    plx
    stx a:SpeedRegister
    plx
    stx a:StateRegister
    rep #%00110000
    .a16
    .i16
    plb
    pld
    rts
.endproc

;; Ends a call that the table does not have.
.proc ReportUnknownCall
    ; Nothing kept more of page zero.
    ldy #ListResult
    lda #ERROR_UNKNOWN_CALL
    sta [CallList],y
    clc
    lda #0
    bra CallNetwork::Finish
.endproc

;; Goes to the call's routine, which returns with an rtl.
.proc RunCall
    jml [NetworkRoutine]
.endproc

;; <CallNetwork> for the jump at <NetworkCallVector>.
;; In: X = the list's address, Y = its bank
;; Out: A = 0 or <NETWORK_ERROR> in both bytes, carry = set for an error
.proc CallNetworkFar
    jsr CallNetwork
    rtl
.endproc

;; <PushZeroBytes> for bytes of bank $E1.
;; In: A = the count of bytes, X = the first
.proc PushSlowBytes
    sep #%01000001
    bra PushZeroBytes::PushBytes
.endproc

;; Keeps bytes of page zero, or of what is at that address in bank 0, at <NetworkStack>.
;; In: A = the count of bytes, X = the first
;; Entry:
;;   PushBytes = overflow is set for bytes of bank $E1
;; Out: A = 16 bits wide, X = 16 bits wide
.proc PushZeroBytes
    clv

    ;; The entry with overflow for the bank.
    PushBytes:
    rep #%00110001
    ora #0
    beq Done
    phb
    pha
    php
    ldy NetworkStack

    ; Carry is clear from the rep. The flags stay for the copy.
    adc NetworkStack
    sta NetworkStack
    plp
    pla
    dec a
    bvs FromSlowBank
    mvn 0, .bankbyte(NETWORK_BANK)
    plb
    rts

    ;; Takes the bytes from bank $E1.
    FromSlowBank:
    mvn .bankbyte(NETWORK_BANK), .bankbyte(NETWORK_BANK)
    plb

    ;; Returns.
    Done:
    rts
.endproc

;; <PullZeroBytes> for bytes of bank $E1.
;; In: A = the count of bytes, Y = the first
.proc PullSlowBytes
    sep #%01000000
    bra PullZeroBytes::PullBytes
.endproc

;; Puts back bytes that <PushZeroBytes> kept.
;; In: A = the count of bytes, Y = the first
;; Entry:
;;   PullBytes = overflow is set for bytes of bank $E1
;; Out: A = 16 bits wide, X = 16 bits wide
.proc PullZeroBytes
    clv

    ;; The entry with overflow for the bank.
    PullBytes:
    rep #%00110001
    dec a
    bmi PushZeroBytes::Done
    phb
    pha
    php
    lda NetworkStack
    sbc 2,s
    plp
    tax
    pla
    phx
    bvs ToSlowBank
    mvn .bankbyte(NETWORK_BANK), 0
    bra SetStack

    ;; Puts the bytes in bank $E1.
    ToSlowBank:
    mvn .bankbyte(NETWORK_BANK), .bankbyte(NETWORK_BANK)

    ;; Sets <NetworkStack> to where the bytes were.
    SetStack:
    pla
    plb
    sta NetworkStack
    rts
.endproc

;; Makes the network's memory ready for its first call: <NetworkStack>, <CallVectors>, <StartList> and the jumps at
;; $E11000. The network itself starts with call 1. It is far in ROM 03 alone, where a jsl gets to it.
;; The data bank and the widths of the registers stay as they were.
.proc PrepareNetwork
    php
    phb
    jsr EnterNetworkMemory
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda #NETWORK_STACK_START
    sta NetworkStack
.if ROM_VERSION = 3
    stz ProtocolsStarted
.endif
    lda #0
    sta CallVectors
    ldx #CallVectors
    ldy #CallVectors + 1
    lda #4 * CALL_COUNT - 2
    mvn .bankbyte(NETWORK_BANK), .bankbyte(NETWORK_BANK)
    ldx #CallTable
    ldy #CallVectors
    lda #CALL_TABLE_SIZE - 1
.if ROM_VERSION = 3
    mvn .bankbyte(FIRMWARE_BANK), .bankbyte(NETWORK_BANK)
    ldx #CancelCalls
    ldy #CallVectors + 4 * CALL_CANCEL_TIMER
    lda #CANCEL_CALLS_SIZE - 1
    mvn .bankbyte(FIRMWARE_BANK), .bankbyte(NETWORK_BANK)

    ; The jumps to the page of the slot that has the network.
    lda l:NetworkPort
    and #$00FF
    ora #SLOT_PAGES
    sta NetworkCallRoutine + 2
    sta NetworkCallNative + 2
    sta NetworkPascalVector + 2
    lda #JML_OPCODE
    ora #SLOT_CALL_ROUTINE << 8
    sta NetworkCallRoutine
    lda #JML_OPCODE
    ora #SLOT_CALL_NATIVE << 8
    sta NetworkCallNative
    lda #JML_OPCODE
    ora #SLOT_NO_PASCAL << 8
    sta NetworkPascalVector
    lda #RTL_OPCODE
    sta QuarterSecondHook
    lda #0
    sta QuarterSecondHook + 2
    ldx #StartLists
.else
    mvn .bankbyte(FIRMWARE_BANK), .bankbyte(NETWORK_BANK)
    ldx #StartLists
.endif
    ldy #StartList
    lda #START_LISTS_SIZE - 1
    mvn .bankbyte(FIRMWARE_BANK), .bankbyte(NETWORK_BANK)
    ldx #NetworkVectors
    ldy #.loword(NetworkControlVector)
    lda #NETWORK_VECTORS_SIZE - 1
.if ROM_VERSION = 3
    mvn .bankbyte(FIRMWARE_BANK), .bankbyte(NETWORK_BANK)
    lda l:FIRMWARE_BANK + PacketJump
    sta NetworkPacketVector
    lda l:FIRMWARE_BANK + PacketJump + 2
    sta NetworkPacketVector + 2
    jsr EmptyPacketQueue
.else
    mvn .bankbyte(FIRMWARE_BANK), .bankbyte(NETWORK_BANK)
    lda #JML_OPCODE | <GivePackets << 8
    sta NetworkPacketVector
    lda #>GivePackets | .bankbyte(FIRMWARE_BANK) << 8
    sta NetworkPacketVector + 2
.endif
    jsr LeaveNetworkMemory
    .a8
    .i8
    plb
    plp
    .a16
    .i16
.if ROM_VERSION = 3
    rtl
.else
    rts
.endif
.endproc

.if ROM_VERSION = 3
;; The jump that <PrepareNetwork> puts at <NetworkPacketVector>.
PacketJump:
    jml FIRMWARE_BANK + GivePacketsFar

.endif
;; The first of the jumps at $E11000. The first two return until AppleShare's software puts its code there.
NetworkVectors:
    ; <NetworkControlVector>, and the one for BASIC.
    .byte RTL_OPCODE, 0, 0, 0
    .byte RTL_OPCODE, 0, 0, 0
.if ROM_VERSION = 3
    ; <NetworkPascalVector>, which <PrepareNetwork> has set. It returns at once now.
    .byte RTL_OPCODE, 0, 0, 0
.else
    ; The one for Pascal, whose bank is 0.
    .byte JML_OPCODE
    .word NetworkNoPascal
    .byte 0
.endif
    ; Runs a program's routine.
    .byte JML_OPCODE
    .word RunRoutine
    .byte .bankbyte(FIRMWARE_BANK)
    ; <NetworkResetVector>.
    .byte JML_OPCODE
    .word ResetNetwork::Return
    .byte .bankbyte(FIRMWARE_BANK)
    ; <NetworkCallVector>.
    .byte JML_OPCODE
    .word CallNetworkFar
    .byte .bankbyte(FIRMWARE_BANK)
    ; <NetworkEnterVector>.
    .byte JML_OPCODE
    .word ForbidNetworkWork
    .byte .bankbyte(FIRMWARE_BANK)
    ; <NetworkLeaveVector>.
    .byte JML_OPCODE
    .word PermitNetworkWork
    .byte .bankbyte(FIRMWARE_BANK)

;; Makes $E1 the data bank, with the fast speed, and bank 2 of its language card RAM to read and write.
;; Out: A = 8 bits wide, X = 8 bits wide
.proc EnterNetworkMemory
    sep #%00110000
    .a8
    .i8
    lda #.bankbyte(NETWORK_BANK)
    pha
    plb
    lda a:StateRegister
.if ROM_VERSION = 0
    sta SavedState
    lda a:RamBank2
    lda a:RamBank2
.else
    bit a:RamBank2
    bit a:RamBank2
    sta SavedState
.endif
    lda a:SpeedRegister
    sta SavedSpeed
    ora #SPEED_FAST
    sta a:SpeedRegister
    rts
.endproc
.a16
.i16

;; Puts the speed and the state back that <EnterNetworkMemory> kept.
;; Out: A = 8 bits wide, X = 8 bits wide
.proc LeaveNetworkMemory
    sep #%00110000
    .a8
    .i8
    lda SavedSpeed
    sta a:SpeedRegister
    lda SavedState
    sta a:StateRegister
    rts
.endproc
.a16
.i16

;; Has the network's protocols start again after Control-Reset, by the jump at <NetworkResetVector>. Far: a jsl calls
;; it.
;; The data bank and the widths of the registers stay as they were.
.proc ResetNetwork
    php
    phb
    jsr EnterNetworkMemory
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    jsl NetworkResetVector
    jsr LeaveNetworkMemory
    .a8
    .i8
    plb
    plp

    ;; Returns. <NetworkResetVector> goes here until <StartNetwork> has the protocols.
    Return:
    .a16
    .i16
    rtl
.endproc
