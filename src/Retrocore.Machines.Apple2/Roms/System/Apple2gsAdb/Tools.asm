; retrocore: style=strict
;; The tool set's table, and its small functions ($8000-$80FB).

;; The functions of the Toolbox's set for the keyboard and the mouse, tool set 9: the count of entries with this one,
;; and each function's address less one.
AdbFunctions:
    .dword (AdbFunctionsEnd - AdbFunctions) / 4
    .dword FIRMWARE_BANK + BootAdbTools - 1
    .dword FIRMWARE_BANK + ACCEPT_CALL - 1
    .dword FIRMWARE_BANK + ACCEPT_CALL - 1
    .dword FIRMWARE_BANK + GetAdbVersion - 1
    .dword FIRMWARE_BANK + ACCEPT_CALL - 1
    .dword FIRMWARE_BANK + GetAdbStatus - 1
    .dword FIRMWARE_BANK + ACCEPT_CALL - 1
    .dword FIRMWARE_BANK + ACCEPT_CALL - 1
    .dword FIRMWARE_BANK + SendMicroCommand - 1
    .dword FIRMWARE_BANK + ReadMicroData - 1
    .dword FIRMWARE_BANK + ReadMicroMemory - 1
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + ACCEPT_CALL - 1
.else
    .dword FIRMWARE_BANK + ResetAdb - 1
.endif
    .dword FIRMWARE_BANK + StartReceive - 1
    .dword FIRMWARE_BANK + Receive - 1
    .dword FIRMWARE_BANK + LetAbsoluteDevice - 1
    .dword FIRMWARE_BANK + StopAbsoluteDevice - 1
    .dword FIRMWARE_BANK + GetAbsoluteState - 1
    .dword FIRMWARE_BANK + SetAbsoluteScale - 1
    .dword FIRMWARE_BANK + GetAbsoluteScale - 1
    .dword FIRMWARE_BANK + PollDevice - 1
    .dword FIRMWARE_BANK + RemoveDevice - 1
    .dword FIRMWARE_BANK + ClearDevices - 1

;; The byte after <AdbFunctions>.
AdbFunctionsEnd:

;; The function that does nothing, for ADBStartUp, ADBShutDown, ADBReset and the numbers that have none.
.if ROM_VERSION = 3
ACCEPT_CALL = GetAbsoluteState::Succeed
.else
ACCEPT_CALL = AcceptCall
.endif

;; ADBBootInit: the state starts with absolute devices let and with no scale, no command waits, and the list of
;; <PollDevice> is not touched but its count. The vectors of the response and of a request for service jump to
;; <ResponseHandler> and <ServiceRequestHandler>.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc BootAdbTools
    .a16
    .i16
    sep #%00010000
    .i8
    phb
.if ROM_VERSION = 0
    pea $E1E1
    plb
    plb
.else
    jsr SetFirmwareDataBank
.endif

    ; The low byte is the state, and the high byte the events.
    lda #ADB_ABSOLUTE
    sta a:AdbState
    stz a:AdbDevices
    stz a:NextDevice
    ldx #ABSOLUTE_SCALE_SIZE - 2

    ;; The next word, from the last: two at once, one byte apart.
    ClearScale:
    stz a:AbsoluteScale,x
    dex
    bpl ClearScale

    ; <CompletionJump> gets its opcode. The routine's address comes later.
    ldx #JML_OPCODE
    stx a:CompletionJump

    ; The request for service.
    ldx #FIRMWARE_BANK >> 16
    stx a:ServiceRequestVector + 3
    lda #ServiceRequestHandler
    sta a:ServiceRequestVector + 1

    ; The response.
    ldx #FIRMWARE_BANK >> 16
    stx a:ResponseVector + 3
    lda #ResponseHandler
    sta a:ResponseVector + 1
    rep #%00010000
    .i16
    bra GetAbsoluteState::RestoreBank
.endproc
.a8
.i8

.if ROM_VERSION != 3
;; ADBStartUp, ADBShutDown, ADBReset and the numbers that have no function: does nothing.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc AcceptCall
    .a16
    .i16
    bra GetAbsoluteState::Succeed
.endproc
.a8
.i8
.endif

;; ADBVersion: puts the version in the caller's result.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc GetAdbVersion
    .a16
    .i16
    phb
    lda #ADB_VERSION
    bra GetAbsoluteState::StoreResult
.endproc
.a8
.i8

;; ADBStatus: puts true in the caller's result, $FFFF or in ROM 00 1: the tools are always there.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc GetAdbStatus
    .a16
    .i16
    phb
.if ROM_VERSION = 0
    lda #1
.else
    lda #$FFFF
.endif
    bra GetAbsoluteState::StoreResult
.endproc
.a8
.i8

;; AbsOn: lets an absolute device, as a tablet, be polled. ROM 00 changes the byte in bank `WRONG_BANK`, so nothing
;; happens.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc LetAbsoluteDevice
    .a16
    .i16
    phb
.if ROM_VERSION = 0
    pea WRONG_BANK << 8
    plb
    plb
.else
    jsr SetFirmwareDataBank
.endif
    lda #ADB_ABSOLUTE
    tsb a:AdbState
    bra GetAbsoluteState::RestoreBank
.endproc
.a8
.i8

;; AbsOff: stops what <LetAbsoluteDevice> lets. ROM 00 changes the byte in bank `WRONG_BANK`, so nothing stops.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc StopAbsoluteDevice
    .a16
    .i16
    phb
.if ROM_VERSION = 0
    pea WRONG_BANK << 8
    plb
    plb
.else
    jsr SetFirmwareDataBank
.endif
    lda #ADB_ABSOLUTE
    trb a:AdbState
    bra GetAbsoluteState::RestoreBank
.endproc
.a8
.i8

;; ReadAbs: puts 1 in the caller's result when an absolute device may be polled, and otherwise 0. ROM 00 looks at the
;; byte in bank `WRONG_BANK`, so its answer says nothing.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
;; Entry:
;;   StoreResult = puts A in the caller's result
;;   RestoreBank = pulls the data bank, and returns without an error
;;   Succeed = returns without an error
.proc GetAbsoluteState
    .a16
    .i16
    phb
.if ROM_VERSION = 0
    pea WRONG_BANK << 8
    plb
    plb
.else
    jsr SetFirmwareDataBank
.endif
    lda #0
    bit a:AdbState - 1
    bvc StoreResult
    inc a

    ;; Puts A in the caller's result.
    ;; In: A = the result
    StoreResult:
    sta 8,s

    ;; Pulls the data bank. The stack has the data bank.
    RestoreBank:
    plb

    ;; No error.
    Succeed:
    lda #0
    clc
    rtl
.endproc
.a8
.i8

;; GetAbsScale: copies <AbsoluteScale> to the caller's record.
;; The stack has the record's address.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc GetAbsoluteScale
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs
    ldy #ABSOLUTE_SCALE_SIZE - 1

    ;; The next byte, from the last.
    NextByte:
    lda a:AbsoluteScale,y
    sta [Command],y
    dey
    bpl NextByte
    bra SetAbsoluteScale::Return
.endproc
.i8

;; SetAbsScale: copies the caller's record to <AbsoluteScale>.
;; The stack has the record's address.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
;; Entry:
;;   Return = returns without an error, for a function with 4 bytes of arguments
.proc SetAbsoluteScale
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs
    ldy #ABSOLUTE_SCALE_SIZE - 1

    ;; The next byte, from the last.
    NextByte:
    lda [Command],y
    sta a:AbsoluteScale,y
    dey
    bpl NextByte

    ;; Returns without an error, for a function with 4 bytes of arguments.
    Return:
    ldx #4
    jmp ReturnGood
.endproc
.i8
