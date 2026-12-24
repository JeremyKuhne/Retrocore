; retrocore: style=strict
;; The tables of the two tool sets, and the start and end of their functions ($0000-$01ED).

;; The functions of the Toolbox's Memory Manager, tool set 2: the count of entries with this one, and each function's
;; address less one.
MemoryFunctions:
    .dword (RamDiskFunctions - MemoryFunctions) / 4
    .dword FIRMWARE_BANK + BootMemoryManager - 1
    .dword FIRMWARE_BANK + StartMemoryManager - 1
.if ROM_VERSION = 0
    .dword FIRMWARE_BANK + IgnoreCall - 1
.else
    .dword FIRMWARE_BANK + StopMemoryManager - 1
.endif
    .dword FIRMWARE_BANK + GetMemoryVersion - 1
    .dword FIRMWARE_BANK + ResetMemoryManager - 1
    .dword FIRMWARE_BANK + GetMemoryStatus - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + MakeBlock - 1
    .dword FIRMWARE_BANK + RemakeBlock - 1
    .dword FIRMWARE_BANK + RestoreBlock - 1
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + AddRoomRoutine - 1
    .dword FIRMWARE_BANK + RemoveRoomRoutine - 1
.else
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
.endif
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + DiscardBlock - 1
    .dword FIRMWARE_BANK + DiscardOwned - 1
    .dword FIRMWARE_BANK + PurgeBlock - 1
    .dword FIRMWARE_BANK + PurgeOwned - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + GetBlockSize - 1
    .dword FIRMWARE_BANK + SetBlockSize - 1
    .dword FIRMWARE_BANK + FindBlock - 1
    .dword FIRMWARE_BANK + GetFreeMemory - 1
    .dword FIRMWARE_BANK + GetLargestGap - 1
    .dword FIRMWARE_BANK + GetTotalMemory - 1
    .dword FIRMWARE_BANK + CheckHandle - 1
    .dword FIRMWARE_BANK + CompactMemory - 1
    .dword FIRMWARE_BANK + LockBlock - 1
    .dword FIRMWARE_BANK + LockOwned - 1
    .dword FIRMWARE_BANK + UnlockBlock - 1
    .dword FIRMWARE_BANK + UnlockOwned - 1
    .dword FIRMWARE_BANK + SetPurgeLevel - 1
    .dword FIRMWARE_BANK + SetOwnedPurgeLevel - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + CopyToBlock - 1
    .dword FIRMWARE_BANK + CopyFromBlock - 1
    .dword FIRMWARE_BANK + CopyBlock - 1
    .dword FIRMWARE_BANK + CopyMemory - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + GetAvailableMemory - 1
.else
    .dword FIRMWARE_BANK + IgnoreCall - 1
.endif

;; The functions of the RAM disk, tool set 13, which Apple's documents only have as the system's.
RamDiskFunctions:
    .dword (RamDiskFunctionsEnd - RamDiskFunctions) / 4
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + GetMemoryVersion - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + GetMemoryStatus - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + CallRamDisk - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + GetRamDiskSize - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1
    .dword FIRMWARE_BANK + IgnoreRamDiskCall - 1

;; The byte after <RamDiskFunctions>.
RamDiskFunctionsEnd:

;; The RAM disk's functions that do nothing.
;; Out: A = 0, carry = clear
.proc IgnoreRamDiskCall
    jsl FIRMWARE_BANK + EnterRamDiskCall
    jmp LeaveCall
.endproc

;; The Memory Manager's functions that do nothing.
;; Out: A = 0, carry = clear
.proc IgnoreCall
    jsl EnterVector
    jml LeaveVector
.endproc

;; The bytes of the arguments of the Memory Manager's functions, from function 1.
ArgumentSizes:
.if ROM_VERSION = 3
    .byte 0, 0, 2, 0, 0, 0, 0, 0, $0C, $10, 4, 4, 4, 0, 0, 4
.else
    .byte 0, 0, 2, 0, 0, 0, 0, 0, $0C, $10, 4, 0, 0, 0, 0, 4
.endif
    .byte 2, 4, 2, 0, 0, 0, 0, 4, 8, 4, 0, 0, 0, 4, 0, 4
    .byte 2, 4, 2, 6, 4, 4, 0, $0C, $0C, $0C, $0C, 0, 0, 0, 0

;; The same for the RAM disk's.
RamDiskArgumentSizes:
    .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0

;; What <MemoryVectors> get at the start.
MemoryVectors0:
    jml FIRMWARE_BANK + IgnoreVector1
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + ForgetPlacesFar
.else
    jml FIRMWARE_BANK + IgnoreVector2
.endif
    jml FIRMWARE_BANK + EnterCall
    jml FIRMWARE_BANK + LeaveCall
    jml FIRMWARE_BANK + FindRoom
    jml FIRMWARE_BANK + FitInGap
    jml FIRMWARE_BANK + AllocateBlock
    jml FIRMWARE_BANK + TakeFreeHandle
    jml FIRMWARE_BANK + MakeHandleTable
    jml FIRMWARE_BANK + MoveBytes
    jml FIRMWARE_BANK + MakeRoom
    jml FIRMWARE_BANK + CompactRegion
    jml FIRMWARE_BANK + PurgeRegion
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + AskRoomRoutines
.else
    jml FIRMWARE_BANK + GiveUp
.endif
    jml FIRMWARE_BANK + KeepSystemBlocks

;; Does for the RAM disk's functions what <EnterCall> does.
;; In: X = the function's number in the high byte
.proc EnterRamDiskCall
    txa
    xba
    sep #%00110000
    .a8
    .i8
    and #$FF
    tax
    lda #.bankbyte(MEMORY_BANK)
    pha
    lda FIRMWARE_BANK + RamDiskArgumentSizes - 1,x
    bra EnterCall::MakePage
.endproc
.a16
.i16

;; Starts a function: makes its page zero on the stack, with the data bank $E1, and makes the system busy. The function
;; calls it by <EnterVector>.
;; In: X = the function's number in the high byte
;; Out: D = the page, with <CallError> and <PurgePass> at 0, and <ArgumentSize> set
;; Entry:
;;   MakePage = goes on with the size of the arguments in A, and the data bank for the function on the stack
.proc EnterCall
    txa
    xba
    sep #%00110000
    .a8
    .i8
    and #$FF
    tax
    lda #.bankbyte(MEMORY_BANK)
    pha
    lda FIRMWARE_BANK + ArgumentSizes - 1,x

    ;; Makes the page. The return address and the data bank come from the stack first, for the page goes under them.
    MakePage:
    rep #%00110000
    .a16
    .i16
    plx
    ply
    and #$00FF
    pha
    tsc
    sec
    sbc #PAGE_BYTES
    tcs
    phb
    phd
    tcd
    stz PurgePass
    stz CallError
    phy
    phx

    ; Interrupt routines must leave the Memory Manager alone until <LeaveCall>.
    jsl IncrementBusyVector
    plb
    rtl
.endproc

;; Ends a function: takes its page zero and its arguments from the stack, and returns to the dispatcher.
;; In: D = the page, CallError = 0 or the error
;; Out: A = 0 or the error, carry = set for an error
.proc LeaveCall
    jsl DecrementBusyVector

    ; The two return addresses go over the arguments.
    ldx ArgumentSize
    lda ReturnAddresses + 4
    sta ReturnAddresses + 4,x
    lda ReturnAddresses + 2
    sta ReturnAddresses + 2,x
    lda ReturnAddresses
    sta ReturnAddresses,x
    tsc
    clc
    adc ArgumentSize
    adc #ReturnAddresses + 2
    tax
    pld
    plb
    pla
    cmp #1
    txs
.if ROM_VERSION != 0
    bcs ReturnError
    rtl
.endif

    ;; The same for an error.
    ReturnError:
    rtl
.endproc

;; Returns from a function that has no page zero.
;; Out: A = 0, carry = clear
.proc ReturnGood
    lda #0
    clc
    rtl
.endproc
