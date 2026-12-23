; retrocore: style=strict
;; The jumps to the network's start, and the table of its calls ($1C00-$1C71).

;; The entries of the network's code: the jump to <PrepareNetwork>, which the start of the machine calls, and what
;; follows it.
;; Entry:
;;   ResetEntry = the same for <ResetNetwork>, which Control-Reset calls
.proc NetworkEntries
    jmp PrepareNetwork

    ;; The entry for Control-Reset.
    ResetEntry:
    jmp ResetNetwork
.if ROM_VERSION != 3

    ;; The entry for a jsl. Nothing in the ROM calls it.
    FarEntry:
    jsr PrepareNetwork
    rtl
.endif
.endproc

;; The calls: for each number the address of its routine with its bank, and the bytes of page zero from <PreviousEntry>
;; on that it uses. <CallNetwork> keeps the 8 bytes before them for each call. The calls that are 0 here are in the code
;; that AppleShare's software loads.
CallTable:
    .dword 0
    .word StartNetwork
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word GetNetworkInfo
    .byte .bankbyte(FIRMWARE_BANK), 16
    .word GetPacketHeaders
    .byte .bankbyte(FIRMWARE_BANK), 16
    .word StartTimer
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word StopTimer
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word StartFromNetwork
    .byte .bankbyte(FIRMWARE_BANK), 0
    .word WriteLink
    .byte .bankbyte(FIRMWARE_BANK), 16
    .word ReadPacketBuffer
    .byte .bankbyte(FIRMWARE_BANK), 16
    .word AttachProtocol
    .byte .bankbyte(FIRMWARE_BANK), 16
    .word DetachProtocol
    .byte .bankbyte(FIRMWARE_BANK), 16
    .word OpenSocket
    .byte .bankbyte(FIRMWARE_BANK), 14
    .word CloseSocket
    .byte .bankbyte(FIRMWARE_BANK), 14
    .word SendDatagram
    .byte .bankbyte(FIRMWARE_BANK), 14
    .word RegisterName
    .byte .bankbyte(FIRMWARE_BANK), 14
    .word RemoveName
    .byte .bankbyte(FIRMWARE_BANK), 14
    .word LookUpName
    .byte .bankbyte(FIRMWARE_BANK), 14
    .word LookUpName::ConfirmName
    .byte .bankbyte(FIRMWARE_BANK), 14
    .word SendRequest
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word CancelRequest
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word OpenResponder
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word CloseResponder
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word ListenForRequest
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word SendResponse
    .byte .bankbyte(FIRMWARE_BANK), 32
    .dword 0
    .word ReleaseTransaction
    .byte .bankbyte(FIRMWARE_BANK), 32
    .assert * = CallTable + CALL_TABLE_SIZE, "The table has CALL_TABLE_SIZE bytes."
.if ROM_VERSION = 3

;; The two calls that stop what another call has started, from $45 on, as <CallTable> has the rest.
CancelCalls:
    .word StopTimer
    .byte .bankbyte(FIRMWARE_BANK), 32
    .word CancelLookup
    .byte .bankbyte(FIRMWARE_BANK), 14
    .assert * = CancelCalls + CANCEL_CALLS_SIZE, "The table has CANCEL_CALLS_SIZE bytes."
.endif
