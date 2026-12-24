; retrocore: style=strict
;; The Miscellaneous Tools' calls for a failure and for the firmware's addresses ($98FA-$9963).

;; SysFailMgr: stops the machine, with an error's number and a message, or the firmware's own message for the address
;; 0. It goes to <SystemDeathVector> and never returns.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the test looks at the low word of the message's address twice, so a message at
;; the start of a bank counts as none.
.proc SysFailMgr
    clc
    lda 7,s
.if ROM_VERSION = 3
    ora 9,s
.else
    ora 7,s
.endif
    bne Go
    sec

    ;; Takes the dispatcher's return address off the stack, 3 bytes.
    Go:
    phb
    pla
    pla
    jml SystemDeathVector
.endproc

;; GetAddr: gives the address of one of the firmware's variables.
;; Out: A = 0 or the error, carry = set for an error
.proc GetAddr
    lda 7,s
    asl a
    asl a
    cmp #FIRMWARE_ADDRESS_COUNT * 4
    bcc GetIt
    ldx #ERROR_BAD_PARAMETER
    jmp Return2::WithError

    ;; Takes the address from <FirmwareAddresses>.
    GetIt:
    tax
    lda FIRMWARE_BANK + FirmwareAddresses,x
    sta 9,s
    lda FIRMWARE_BANK + FirmwareAddresses + 2,x
    sta 11,s
    jmp Return2
.endproc

;; The addresses that <GetAddr> gives.
FirmwareAddresses:
    .dword InterruptsSeen
    .dword InterruptsSeen + 1
    .dword InterruptsSeen + 4
    .dword InterruptsSeen + 5
    .dword InterruptsSeen + 6
    .dword TickCounter
    .dword SoundVolume
    .dword InterruptDepth
    .dword SoundInterruptSeen
    .dword BreakVariables
    .dword JournalFlag
    .dword MouseSlot
    .dword MouseLowLimits
    .dword AbsoluteLowLimits
.if ROM_VERSION != 0
    .dword SerialInterrupts
.endif
