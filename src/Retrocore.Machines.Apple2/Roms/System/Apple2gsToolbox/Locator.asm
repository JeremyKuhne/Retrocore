; retrocore: style=strict
;; The Tool Locator's functions, tool set 1 ($01F3-$06FC).

;; TLBootInit: starts the Memory Manager, makes the tables of work areas, and boots the other tool sets.
;; Out: A = 0 or the first error, X = the same, carry = set for an error
.proc TLBootInit
    ;; The address of the tool pointer table.
    Tools = $01

    ;; The handle of the system's work area pointer table, and then its address.
    Table = $05

    tsc
    sec
    sbc #8
    tcs
    phd
    tcd
    ldx #TOOL_MM_BOOT_INIT
    jsl ToolDispatcher
    bcc MemoryGood
    jmp Finish

    ;; The Memory Manager runs.
    MemoryGood:
    jsl MemoryVectors
    lda SystemTools
    sta Tools
    lda SystemTools + 2
    sta Tools + 2
    lda [Tools]
    asl a
    asl a
.if ROM_VERSION = 0
    pea 0
    pea 0
    pea 0
    pha
    pea LOCATOR_OWNER
    pea ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HaveTable
    plx
    plx
    jmp Finish
.else
    jsr MakeTable
    bcc HaveTable
    brl Finish
.endif

    ;; The handle of the table is there.
    HaveTable:
.if ROM_VERSION = 0
    pla
    sta Table
    pla
    sta Table + 2
.elseif ROM_VERSION = 3
    sta Table
    stx Table + 2
.else
    stx Table
    sty Table + 2
.endif
    lda [Table]
    tax
    ldy #2
    lda [Table],y
    sta Table + 2
    sta SystemWorkAreas + 2
    stx Table
    txa
    sta SystemWorkAreas
    lda [Tools]
    asl a
    asl a
    tay
    dey
    dey
    lda #0

    ;; Clears a word of the table.
    ClearNext:
    sta [Table],y
    dey
    dey
    bpl ClearNext
.if ROM_VERSION = 0
    jsr DropUserTools
.endif
    jsr MakeUserWorkAreas
    bcs Finish

    ; The number of the function, on the stack.
    pea FUNCTION_BOOT | MISCELLANEOUS_TOOLS

    ;; Boots a tool set: function 1 of the next one.
    BootNext:
    lda 1,s
    tax
    jsl ToolDispatcher
    bcs NoBoot

    ;; Goes on with the next set.
    NextSet:
    lda 1,s
    inc a
    sta 1,s
    bra BootNext

    ;; A set without the function is no error.
    NoBoot:
    cmp #ERROR_NO_FUNCTION
    beq NextSet

    ; The end of the table is no error either.
    ldx #0
    cmp #ERROR_NO_TOOL_SET
    beq Ended
    tax

    ;; Takes the number off the stack.
    Ended:
    pla

    ;; Ends with the error in X. A bug of Apple's: after `MakeTable` and <MakeUserWorkAreas> the error is in A, and X
    ;; has something else.
    Finish:
    pld
    tsc
    clc
    adc #8
    tcs
    txa
    cmp #1
    bcs Return
    jsl MemoryVectors + 4
.if ROM_VERSION = 3
    lda #0
    sta DefaultTools
    sta DefaultTools + 2

    ; The default tool pointer table is a copy of the ROM's.
    ldx #TOOL_SET_DEFAULT_TPT
    jsl ToolDispatcher
.endif
    clc

    ;; Returns with carry set for an error.
    Return:
    rtl
.endproc

;; Makes the user's work area pointer table, with one entry.
;; Out: carry = set for an error, A = the error then
.proc MakeUserWorkAreas
    ;; The table's handle, and then its address.
    Table = $03

.if ROM_VERSION = 0
    pea 0
    pea 0
    pea 0
    pea 4
    pea LOCATOR_OWNER
    pea ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HaveTable
    plx
    plx
    rts

    ;; The handle is still on the stack.
    HaveTable:
.else
    lda #4
    jsr MakeTable
    bcs Return
.if ROM_VERSION = 3
    phx
    pha
.else
    phy
    phx
.endif
.endif
    phd
    tsc
    tcd
    lda [Table]
    tax
    ldy #2
    lda [Table],y
    sta Table + 2
    sta UserWorkAreas + 2
    stx Table
    txa
    sta UserWorkAreas
    lda #0
    sta [Table]
    ldy #2
    sta [Table],y
    pld
    pla
    pla

    ;; Returns.
    Return:
    rts
.endproc

.if ROM_VERSION = 3
;; TLShutDown: ends the program's use of the Toolbox, which drops its patches and the user's tool sets.
;; Out: A = 0, carry = clear
.proc TLShutDown
    jsr ResetTools

    ; Falls into <TLStartUp>.
.endproc

;; TLStartUp: forgets the user's tool sets: frees their tool pointer table, and cuts their work area pointer table to
;; one entry.
;; Out: A = 0, carry = clear
.proc TLStartUp
; Falls into <DropUserTools>.
.endproc
.else
.if ROM_VERSION = 0
;; TLStartUp: drops the user's tool sets.
;; Out: A = 0, carry = clear
.proc TLStartUp
    jsr DropUserTools
    jmp Return0
.endproc

;; TLShutDown: ends the program's use of the Toolbox, which drops the user's tool sets.
;; Out: A = 0, carry = clear
.proc TLShutDown
    jsr DropUserTools
    jmp Return0
.endproc

;; TLVersion: means to put the version, <LOCATOR_VERSION>, in the caller's result. A bug of Apple's: it stores one byte
;; too low, so the version's high byte is in the result's low byte, and its low byte in the bank of the return address.
;; Out: A = 0, carry = clear
.proc TLVersion
    lda #LOCATOR_VERSION
    sta 6,s
    jmp Return0
.endproc
.else
;; TLShutDown: ends the program's use of the Toolbox, which drops the user's tool sets. The function at the start of a
;; program, `TLStartUp`, does the same.
;; Out: A = 0, carry = clear
.proc TLShutDown
    jsr DropUserTools
    jmp Return0
.endproc
.endif

;; TLReset: resets the tool sets. When one has an error the Toolbox boots again, and the machine stops with
;; <ResetFailed>.
;; Out: A = 0, carry = clear
.proc TLReset
    ldx #TOOL_MM_RESET
    jsl ToolDispatcher
    jsr DropUserTools

    ; The last error, and the number of the function.
    pea 0
    pea FUNCTION_RESET | MISCELLANEOUS_TOOLS

    ;; Resets a tool set: function 5 of the next one.
    ResetNext:
    lda 1,s
    tax
    jsl ToolDispatcher
    bcs NoReset

    ;; Goes on with the next set.
    NextSet:
    lda 1,s
    inc a
    sta 1,s
    bra ResetNext

    ;; A set without the function is no error, and one past the table ends it.
    NoReset:
    cmp #ERROR_NO_TOOL_SET
    beq Ended
    cmp #ERROR_NO_FUNCTION
    beq NextSet
    sta 3,s
    bra NextSet

    ;; Takes the number and the error off the stack.
    Ended:
    pla
    pla
    bne Failed
    jmp Return0

    ;; There was an error.
    Failed:
    ; SysFailMgr does not return.
    pha
    pea FIRMWARE_BANK >> 16
    pea ResetFailed
    ldx #TOOL_TL_BOOT_INIT
    jsl ToolDispatcher
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher
.endproc

;; The text before the error's number when <TLReset> fails, with its length.
ResetFailed:
    .byte 14, "Cannot Reset $"

;; TLStatus: puts "true" in the caller's result, as the Tool Locator is always active. A bug of Apple's in ROM 00: it
;; goes a byte too low, over the bank of the return address, so the return goes to bank $FF.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetResult = puts A there
.proc TLStatus
    lda #$FFFF

    ;; Puts A in the caller's result.
    SetResult:
.if ROM_VERSION = 0

    ; A bug of Apple's: this is a byte below the caller's result.
    sta 6,s
.else
    sta 7,s
.endif
    jmp Return0
.endproc
.if ROM_VERSION = 1

;; TLVersion: puts the version, <LOCATOR_VERSION>, in the caller's result.
;; Out: A = 0, carry = clear
.proc TLVersion
    lda #LOCATOR_VERSION
    bra TLStatus::SetResult
.endproc
.endif
.endif

;; Forgets the user's tool sets: frees their tool pointer table, and cuts their work area pointer table to one entry.
;; In ROM 03 it is the end of <TLShutDown>, and ends the call.
;; Out: A = 16 bits wide
.proc DropUserTools
    ;; The handle of the table of work areas.
    Handle = $03

    lda UserTools
    cmp #NoUserTools
    bne FreeTables
    lda UserTools + 2
    cmp #FIRMWARE_BANK >> 16
.if ROM_VERSION = 3
    beq NoTools
.else
    bne FreeTables
    rts
.endif

    ;; There is a table to free.
    FreeTables:
.if ROM_VERSION = 0
    pea 0
    pea 0
    lda UserTools + 2
    and #$00FF
    pha
    lda UserTools
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    bcs NoToolTable

    ; HUnlock gets a copy of the handle, and DisposeHandle the one that is on the stack.
    lda 3,s
    pha
    lda 3,s
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bra UseEmptyTable

    ;; The table is not in a block of its own.
    NoToolTable:
    pla
    pla

    ;; The user has no tool sets now.
    UseEmptyTable:
    lda #NoUserTools
    sta UserTools
    lda #FIRMWARE_BANK >> 16
    sta UserTools + 2
    pea 0
    pea 0
    lda UserWorkAreas + 2
    and #$00FF
    pha
    lda UserWorkAreas
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    bcs Finish

    ; Unlocks the block, cuts it to an entry, and locks it again. <UserWorkAreas> stays as it was.
    lda 3,s
    pha
    lda 3,s
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    bcs Finish
    pea 0
    pea 4
    lda 7,s
    pha
    lda 7,s
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Finish
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    rts

    ;; Drops the handle.
    Finish:
    plx
    plx
    rts
.else
    pha
    pha
    lda UserTools + 2
    and #$00FF
    pha
    lda UserTools
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher

    ; The handle that FindHandle left on the stack.
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda #NoUserTools
    sta UserTools
    lda #FIRMWARE_BANK >> 16
    sta UserTools + 2
    pha
    pha
    lda UserWorkAreas + 2
    and #$00FF
    pha
    lda UserWorkAreas
    pha
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher

    ; Unlocks the block, cuts it to an entry, and locks it again.
    phd
    tsc
    tcd
    ldy #HandleAttributes
    lda [Handle],y
    and #~ATTRIBUTE_LOCKED & $FFFF
    sta [Handle],y
    pea 0
    pea 4
    pei (Handle + 2)
    pei (Handle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    ldy #HandleAttributes
    lda [Handle],y
    ora #ATTRIBUTE_LOCKED
    sta [Handle],y
    lda [Handle]
    sta UserWorkAreas
    dey
    dey
    lda [Handle],y
    sta UserWorkAreas + 2
    pld
    pla
    pla
.if ROM_VERSION = 3
    ;; Returns.
    NoTools:
    jmp Return0
.else
    rts
.endif
.endif
.endproc

.if ROM_VERSION = 3
;; TLReset: resets the tool sets. When one has an error the Toolbox boots again, and the machine stops with
;; <ResetFailed>.
;; Out: A = 0, carry = clear
.proc TLReset
    ldx #TOOL_MM_RESET
    jsl ToolDispatcher

    ; The last error, and the number of the function.
    pea 0
    pea FUNCTION_RESET | MISCELLANEOUS_TOOLS

    ;; Resets a tool set: function 5 of the next one.
    ResetNext:
    lda 1,s
    tax
    jsl ToolDispatcher
    bcs NoReset

    ;; Goes on with the next set.
    NextSet:
    lda 1,s
    inc a
    sta 1,s
    bra ResetNext

    ;; A set without the function is no error, and one past the table ends it.
    NoReset:
    cmp #ERROR_NO_TOOL_SET
    beq Ended
    cmp #ERROR_NO_FUNCTION
    beq NextSet
    sta 3,s
    bra NextSet

    ;; Takes the number and the error off the stack.
    Ended:
    pla
    pla
    bne Failed
    ldx #TOOL_TL_SHUT_DOWN
    jsl ToolDispatcher
    jmp Return0

    ;; There was an error.
    Failed:
    ; SysFailMgr does not return.
    pha
    pea FIRMWARE_BANK >> 16
    pea ResetFailed
    ldx #TOOL_TL_BOOT_INIT
    jsl ToolDispatcher
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher
.endproc

;; The text before the error's number when <TLReset> fails, with its length.
ResetFailed:
    .byte 14, "Cannot Reset $"

;; TLStatus: puts "true" in the caller's result, as the Tool Locator is always active.
;; Out: A = 0, carry = clear
.proc TLStatus
    lda #$FFFF
    bra TLVersion::SetResult
.endproc

;; TLVersion: puts the version, <LOCATOR_VERSION>, in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetResult = puts A there
.proc TLVersion
    lda #LOCATOR_VERSION

    ;; Puts A in the caller's result.
    SetResult:
    sta 7,s
    jmp Return0
.endproc
.endif

;; GetTSPtr: puts the address of a tool set's function pointer table in the caller's result.
;; Out: A = 0, carry = clear
.proc GetTSPtr
    ;; The tool set's number, and then the address of the tool pointer table.
    Table = $09

    ;; Bit 15 for a user's tool set.
    UserOrSystem = $0B

    ;; The caller's result.
    Result = $0D

    phd
    tsc
    tcd
    ldx Table
    bit UserOrSystem
    bmi UserTable
    lda SystemTools
    sta Table
    lda SystemTools + 1
    bra HaveTable

    ;; Takes the user's table.
    UserTable:
    lda UserTools
    sta Table
    lda UserTools + 1

    ;; Looks the set up. The code does not check that the table has it.
    HaveTable:
    sta Table + 1
    txa
    and #$00FF
    asl a
    asl a
    tay
    lda [Table],y
    sta Result
    iny
    iny
    lda [Table],y
    sta Result + 2
    jmp Return4::PullPage
.endproc

;; SetTSPtr: gives a tool set a function pointer table, and calls its boot function. The first time it makes a copy of
;; the tool pointer table in RAM, and it makes the tables larger for a number past their end.
;; Out: A = 0, carry = clear
.proc SetTSPtr
    ;; The address of the tool pointer table before the call.
    OldTools = $01

    ;; The address of the set's function pointer table before the call.
    OldFunctions = $05

    ;; The address of the table in RAM.
    Tools = $09

    ;; The address of the work area pointer table.
    WorkAreas = $0D

    ;; A table's handle.
    Handle = $11

    ;; The two return addresses.
    Returns = $15

    ;; The function pointer table for the set.
    NewFunctions = $1B

    ;; The tool set's number.
    ToolSet = $1F

    ;; Bit 15 for a user's tool set.
    UserOrSystem = $21

    tsc
    sec
    sbc #20
    tcs
    phd
    tcd
.if ROM_VERSION = 3
    lda SystemState
    and #TOOL_PATCHES_ALLOWED
    bne Allowed

    ; Without that bit, a table for the Tool Locator or the Desk Manager is ignored.
    lda ToolSet
    cmp #LOCATOR_TOOLS
    beq CheckKind
    cmp #DESK_MANAGER_TOOLS
    bne Allowed

    ;; It is one of the two. Is it for the system's tool set?
    CheckKind:
    lda UserOrSystem
    bne Allowed
    brl Finish

    ;; The table may be set.
    Allowed:
.endif
    bit UserOrSystem
    bmi UserTables
    lda SystemTools
    sta OldTools
    lda SystemTools + 2
    sta OldTools + 2
    lda SystemWorkAreas
    sta WorkAreas
    lda SystemWorkAreas + 2
    bra HaveTables

    ;; Takes the user's tables.
    UserTables:
    lda UserTools
    sta OldTools
    lda UserTools + 2
    sta OldTools + 2
    lda UserWorkAreas
    sta WorkAreas
    lda UserWorkAreas + 2

    ;; Looks whether the tool pointer table is in the ROM.
    HaveTables:
    sta WorkAreas + 2
.if ROM_VERSION = 0
    bit UserOrSystem
    bpl CheckSystemTable
    lda OldTools
    cmp #NoUserTools
    bne InRam
    lda OldTools + 1
    cmp #(FIRMWARE_BANK + NoUserTools) >> 8
    beq CopyTable
    bra InRam

    ;; The system's table: is it <RomToolSets>?
    CheckSystemTable:
    lda OldTools
    cmp #RomToolSets
    bne InRam
    lda OldTools + 1
    cmp #(FIRMWARE_BANK + RomToolSets) >> 8
    beq CopyTable

    ;; The table is in RAM already.
    InRam:
    lda OldTools
    sta Tools
    lda OldTools + 1
    sta Tools + 1
.else
    lda OldTools + 2
    and #$00FF
    cmp #FIRMWARE_BANK >> 16
    beq CopyTable
    lda OldTools
.if ROM_VERSION = 3
    cmp #NoUserTools
    bne InRam
    lda OldTools + 2
    cmp #FIRMWARE_BANK >> 16
    bne InRam
    bra CopyTable

    ;; The table is in RAM already.
    InRam:
    lda OldTools
.endif
    sta Tools
    lda OldTools + 2
    sta Tools + 2
.endif
    bra CheckSet

    ;; Copies the ROM's table to a block of its own.
    CopyTable:
    lda [OldTools]
    asl a
    asl a
.if ROM_VERSION = 0
    pea 0
    pea 0
    pea 0
    pha
    pea LOCATOR_OWNER
    pea ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    sta Handle
    pla
    sta Handle + 2
.else
    jsr MakeTable
.if ROM_VERSION = 3
    sta Handle
    stx Handle + 2
.else
    stx Handle
    sty Handle + 2
.endif
.endif
    lda [Handle]
    sta Tools
    ldy #2
    lda [Handle],y
    sta Tools + 2
    pei (OldTools + 2)
    pei (OldTools)
    pei (Tools + 2)
    pei (Tools)
    lda [OldTools]
    asl a
    asl a
    pea 0
    pha
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher
    jsr SetToolTable

    ;; Looks whether the table has an entry for the set.
    CheckSet:
    lda ToolSet
.if ROM_VERSION != 3
    and #$00FF
.endif
    cmp [OldTools]
    bcc SetEntry
    jsr GrowTables
    lda ToolSet
.if ROM_VERSION != 3
    and #$00FF
.endif

    ;; Sets the entry.
    SetEntry:
    asl a
    asl a
    tay
    lda [OldTools],y
    sta OldFunctions
    lda NewFunctions
    sta [Tools],y
    iny
    iny
    lda [OldTools],y
    sta OldFunctions + 2
    lda NewFunctions + 2
    sta [Tools],y
    lda [NewFunctions]
    beq BootSet
    asl a
    asl a
    tay
    dey
    dey

    ;; Looks at an entry of the new function pointer table, from the last one down.
    CheckFunction:
    lda [NewFunctions],y
    bne GoOn
    dey
    dey
    lda [NewFunctions],y
    bne GoOnLow

    ; An entry that is 0 gets the address that the old table has. After <GrowTables> that is from past the old table's
    ; end.
    lda [OldFunctions],y
    sta [NewFunctions],y
    iny
    iny
    lda [OldFunctions],y
    sta [NewFunctions],y

    ;; Goes on with the function before.
    GoOn:
    dey
    dey

    ;; Goes on from the entry's low word.
    GoOnLow:
    dey
    dey
    bpl CheckFunction

    ;; Boots the set.
    BootSet:
    lda ToolSet
.if ROM_VERSION = 3
    cmp #MEMORY_MANAGER_TOOLS
    bne CallBoot

    ; The Memory Manager's boot function is called only when it is in RAM.
    ldy #6
    lda [NewFunctions],y
    cmp #$00F0
    bcs Finish
    lda #MEMORY_MANAGER_TOOLS

    ;; Calls the boot function.
    CallBoot:
.else
    and #$00FF
.endif
    ora #FUNCTION_BOOT
    tax
    bit UserOrSystem
    bpl SystemSet
    jsl UserToolDispatcher
    bra Finish

    ;; It is a system tool set.
    SystemSet:
    jsl ToolDispatcher

    ;; Moves the return addresses over the parameters.
    Finish:
    ldx #0
    lda Returns + 4
    sta UserOrSystem
    lda Returns + 2
    sta ToolSet
    lda Returns
    sta NewFunctions + 2
    pld
    tsc
    clc
    adc #28
    tcs
    txa
    cmp #1
    rtl
.endproc

;; Makes <SetTSPtr>'s table in RAM the tool pointer table.
.proc SetToolTable
    bit SetTSPtr::UserOrSystem
    bmi UserTable
    lda SetTSPtr::Tools
    sta SystemTools
.if ROM_VERSION = 0
    lda SetTSPtr::Tools + 1
    sta SystemTools + 1
.else
    lda SetTSPtr::Tools + 2
    sta SystemTools + 2
.endif
    bra Return

    ;; Sets the user's.
    UserTable:
    lda SetTSPtr::Tools
    sta UserTools
.if ROM_VERSION = 0
    lda SetTSPtr::Tools + 1
    sta UserTools + 1
.else
    lda SetTSPtr::Tools + 2
    sta UserTools + 2
.endif

    ;; Returns.
    Return:
    rts
.endproc

;; Makes both of <SetTSPtr>'s tables large enough for its tool set. The new entries have <NoFunctions> and no work
;; area.
.proc GrowTables
.if ROM_VERSION = 0
    pea 0
    pea 0
.else
    pha
    pha
.endif
    pei (SetTSPtr::Tools + 2)
    pei (SetTSPtr::Tools)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    pla
    sta SetTSPtr::Handle
    pla
    sta SetTSPtr::Handle + 2
    pei (SetTSPtr::Handle + 2)
    pei (SetTSPtr::Handle)
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    lda SetTSPtr::ToolSet
    and #$00FF
    inc a
    asl a
    asl a
    pea 0
    pha
    pei (SetTSPtr::Handle + 2)
    pei (SetTSPtr::Handle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    pei (SetTSPtr::Handle + 2)
    pei (SetTSPtr::Handle)
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    lda [SetTSPtr::Handle]
    sta SetTSPtr::Tools
    ldy #2
    lda [SetTSPtr::Handle],y
    sta SetTSPtr::Tools + 2
    jsr SetToolTable
.if ROM_VERSION = 0
    pea 0
    pea 0
.else
    pha
    pha
.endif
    pei (SetTSPtr::WorkAreas + 2)
    pei (SetTSPtr::WorkAreas)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    pla
    sta SetTSPtr::Handle
    pla
    sta SetTSPtr::Handle + 2
    pei (SetTSPtr::Handle + 2)
    pei (SetTSPtr::Handle)
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    lda SetTSPtr::ToolSet
    and #$00FF
    inc a
    asl a
    asl a
    pea 0
    pha
    pei (SetTSPtr::Handle + 2)
    pei (SetTSPtr::Handle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    pei (SetTSPtr::Handle + 2)
    pei (SetTSPtr::Handle)
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    lda [SetTSPtr::Handle]
    sta SetTSPtr::WorkAreas
    ldy #2
    lda [SetTSPtr::Handle],y
    sta SetTSPtr::WorkAreas + 2
    bit SetTSPtr::UserOrSystem
    bmi UserTable
    lda SetTSPtr::WorkAreas
    sta SystemWorkAreas
.if ROM_VERSION = 0
    lda SetTSPtr::WorkAreas + 1
    sta SystemWorkAreas + 1
.else
    lda SetTSPtr::WorkAreas + 2
    sta SystemWorkAreas + 2
.endif
    bra FillTables

    ;; Sets the user's.
    UserTable:
    lda SetTSPtr::WorkAreas
    sta UserWorkAreas
.if ROM_VERSION = 0
    lda SetTSPtr::WorkAreas + 1
    sta UserWorkAreas + 1
.else
    lda SetTSPtr::WorkAreas + 2
    sta UserWorkAreas + 2
.endif

    ;; Fills the new entries, from the first one past the count.
    FillTables:
    lda [SetTSPtr::Tools]
    and #$00FF
    asl a
    asl a
    tay

    ;; Fills an entry, and counts it.
    FillNext:
    lda #NoFunctions
    sta [SetTSPtr::Tools],y
    lda #0
    sta [SetTSPtr::WorkAreas],y
    iny
    iny
    lda #FIRMWARE_BANK >> 16
    sta [SetTSPtr::Tools],y
    lda #0
    sta [SetTSPtr::WorkAreas],y
    iny
    iny
    lda [SetTSPtr::Tools]
    inc a
    sta [SetTSPtr::Tools]
    lda SetTSPtr::ToolSet
    and #$00FF
    inc a
    cmp [SetTSPtr::Tools]
    beq Return
    bcs FillNext

    ;; Returns.
    Return:
    rts
.endproc

;; GetFuncPtr: puts a function's entry of its function pointer table, its address less one, in the caller's result.
;; Out: A = 0 or the error, carry = set for an error
.proc GetFuncPtr
    ;; The address of the tool pointer table.
    Tools = $01

    ;; The address of the set's function pointer table.
    Functions = $05

    ;; The tool set's number, and the function's in the byte after it.
    ToolSet = $11

    ;; Bit 15 for a user's tool set.
    UserOrSystem = $13

    ;; The caller's result.
    Result = $15

    phd
    pha
    pha
    pha
    pha
    tsc
    tcd
    bit UserOrSystem
    bmi UserTable
    lda SystemTools
    sta Tools
    lda SystemTools + 1
    bra HaveTable

    ;; Takes the user's table.
    UserTable:
    lda UserTools
    sta Tools
    lda UserTools + 1

    ;; Checks the set's number.
    HaveTable:
    sta Tools + 1
    lda ToolSet
    and #$00FF
    beq NoToolSet
    cmp [Tools]
    bcc CheckFunction

    ;; There is no such tool set.
    NoToolSet:
    ldx #ERROR_NO_TOOL_SET_HERE
    bra Finish

    ;; Checks the function's number.
    CheckFunction:
    asl a
    asl a
    tay
    lda [Tools],y
    sta Functions
    iny
    lda [Tools],y
    sta Functions + 1
    lda ToolSet + 1
    and #$00FF
    beq NoFunction
    cmp [Functions]
    bcc LoadEntry

    ;; The set has no such function.
    NoFunction:
    ldx #ERROR_NO_FUNCTION_HERE
    bra Finish

    ;; Takes the entry.
    LoadEntry:
    asl a
    asl a
    tay
    lda [Functions],y
    sta Result
    iny
    lda [Functions],y
    sta Result + 1
    ldx #0

    ;; Takes the frame off the stack.
    Finish:
    pla
    pla
    pla
    pla
    jmp Return4::PullPageWithError
.endproc

;; GetWAP: puts the address of a tool set's work area in the caller's result.
;; Out: A = 0, carry = clear
.proc GetWAP
    ;; The tool set's number, and then the address of the work area pointer table.
    Table = $09

    ;; Bit 15 for a user's tool set.
    UserOrSystem = $0B

    ;; The caller's result.
    Result = $0D

    phd
    tsc
    tcd
    ldx Table
    bit UserOrSystem
    bmi UserTable
    lda SystemWorkAreas
    sta Table
    lda SystemWorkAreas + 2
    bra HaveTable

    ;; Takes the user's table.
    UserTable:
    lda UserWorkAreas
    sta Table
    lda UserWorkAreas + 2

    ;; Looks the set up. The code does not check that the table has it.
    HaveTable:
    sta Table + 2
    txa
    and #$00FF
    asl a
    asl a
    tay
    lda [Table],y
    sta Result
    iny
    iny
    lda [Table],y
    sta Result + 2
    jmp Return4::PullPage
.endproc

;; SetWAP: gives a tool set a work area.
;; Out: A = 0 or the error, carry = set for an error
.proc SetWAP
    ;; The address of the tool pointer table, for its count.
    Tools = $01

    ;; The address of the work area.
    NewArea = $0D

    ;; The tool set's number, and then the address of the work area pointer table.
    Table = $11

    ;; Bit 15 for a user's tool set.
    UserOrSystem = $13

    phd
    pea 0
    pea 0
    tsc
    tcd
    ldx Table
    bit UserOrSystem
    bmi UserTable
    lda SystemWorkAreas
    sta Table
    lda SystemWorkAreas + 2
    sta Table + 2
    lda SystemTools
    sta Tools
    lda SystemTools + 2
    bra HaveTable

    ;; Takes the user's tables.
    UserTable:
    lda UserWorkAreas
    sta Table
    lda UserWorkAreas + 2
    sta Table + 2
    lda UserTools
    sta Tools
    lda UserTools + 2

    ;; Checks the set's number.
    HaveTable:
    sta Tools + 2
    txa
    and #$00FF
    beq NoToolSet
    cmp [Tools]
    bcc SetEntry

    ;; There is no such tool set.
    NoToolSet:
    ldx #ERROR_NO_TOOL_SET_HERE
    pla
    pla
    jmp Return8::PullPageWithError

    ;; Sets the entry.
    SetEntry:
    asl a
    asl a
    tay
    lda NewArea
    sta [Table],y
    iny
    iny
    lda NewArea + 2
    sta [Table],y
    pla
    pla
    jmp Return8::PullPage
.endproc

.if ROM_VERSION != 0
;; Asks the Memory Manager for a locked block for a table.
;; In: A = its size
;; Out: carry = set for an error, A = the error then. In ROM 01 X = the handle's low word and Y = its high word, and in
;;   ROM 03 A = its low word and X = its high word
.proc MakeTable
    ; Room for the handle.
.if ROM_VERSION = 3
    ldx #ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL

    ;; Takes the attributes in X.
    AnyAttributes:
.endif
    pha
    pha
    pea 0
    pha
.if ROM_VERSION = 3
    pea LOCATOR_OWNER + 1
.else
    pea LOCATOR_OWNER
.endif
.if ROM_VERSION = 3
    phx
.else
    pea ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL
.endif

    ; The address counts only for a block with a fixed one.
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
.if ROM_VERSION = 3
    bcs NoBlock
    pla
    plx
    rts

    ;; There is no memory: drops the result.
    NoBlock:
    plx
    plx
    rts
.else
    plx
    ply
    rts
.endif
.endproc
.endif
