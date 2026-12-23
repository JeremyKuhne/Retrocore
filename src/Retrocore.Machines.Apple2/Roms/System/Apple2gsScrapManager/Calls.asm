; retrocore: style=strict
;; The Scrap Manager's table of functions and its calls.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
ScrapFunctions:
    .dword (ScrapBootInit - ScrapFunctions) / 4
    .dword FIRMWARE_BANK + ScrapBootInit - 1
    .dword FIRMWARE_BANK + ScrapStartUp - 1
    .dword FIRMWARE_BANK + ScrapShutDown - 1
    .dword FIRMWARE_BANK + ScrapVersion - 1
    .dword FIRMWARE_BANK + ScrapReset - 1
    .dword FIRMWARE_BANK + ScrapStatus - 1
    .dword FIRMWARE_BANK + ScrapNoFunction - 1
    .dword FIRMWARE_BANK + ScrapNoFunction - 1
    .dword FIRMWARE_BANK + UnloadScrap - 1
    .dword FIRMWARE_BANK + LoadScrap - 1
    .dword FIRMWARE_BANK + ZeroScrap - 1
    .dword FIRMWARE_BANK + PutScrap - 1
    .dword FIRMWARE_BANK + GetScrap - 1
    .dword FIRMWARE_BANK + GetScrapHandle - 1
    .dword FIRMWARE_BANK + GetScrapSize - 1
    .dword FIRMWARE_BANK + GetScrapPath - 1
    .dword FIRMWARE_BANK + SetScrapPath - 1
    .dword FIRMWARE_BANK + GetScrapCount - 1
    .dword FIRMWARE_BANK + GetScrapState - 1

;; ScrapBootInit: makes the work area and an empty table. The scrap is in memory if there is no file for it, or if
;; GS/OS isn't running, and in the file otherwise.
;;
;; With a work area from before, the call only has the standard path be the file's again.
;; In: A = the low word of the work area's handle or 0, Y = its high word
.proc ScrapBootInit
    ;; The pointer to the work area.
    Area = $01

    ;; The pointer to the table.
    TablePointer = $05

    ;; The table's handle.
    TableHandle = $09

    ;; The work area's handle.
    AreaHandle = $0D

    jsl IncrementBusyVector
    phd
    phb
    phk
    plb
    cpy #0
    beq MakeArea
    phy
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    tsc
    tcd
    lda [AreaHandle]
    sta Area
    ldy #2
    lda [AreaHandle],y
    sta Area + 2
    lda #ScrapPath
    ldy #SCRAP_PATH
    sta [Area],y
    lda #FIRMWARE_BANK >> 16
    iny
    iny
    sta [Area],y
    brl Store

    ;; Makes the work area, locked.
    MakeArea:
    pea 0
    pea 0
    pea 0
    pea SCRAP_AREA_SIZE
    pea SCRAP_OWNER
    pea ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc MakeTable
    brl DropHandle

    ;; Makes the table, for the number of entries alone.
    MakeTable:
    pea 0
    pea 0
    pea 0
    pea ENTRIES_OFFSET
    pea SCRAP_OWNER
    pea ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc Prepare
    brl DropTwoHandles

    ;; Sets the work area: the table, which has no entries, and the path.
    Prepare:
    pha
    pha
    pha
    pha
    tsc
    tcd
    lda [AreaHandle]
    sta Area
    ldy #2
    lda [AreaHandle],y
    sta Area + 2
    lda [TableHandle]
    sta TablePointer
    lda [TableHandle],y
    sta TablePointer + 2
    lda TableHandle
    ldy #SCRAP_TABLE
    sta [Area],y
    iny
    iny
    lda TableHandle + 2
    sta [Area],y
    lda #ScrapPath
    ldy #SCRAP_PATH
    sta [Area],y
    lda #FIRMWARE_BANK >> 16
    iny
    iny
    sta [Area],y
    lda #0
    sta [TablePointer]

    ; Is there a file for the scrap? Only GS/OS can tell.
    lda #0
    ldy #SCRAP_IN_MEMORY
    sta [Area],y
    lda SystemEntry
    and #$00FF
    cmp #JUMP_LONG
    bne InMemory
    lda SystemStackEntry
    and #$00FF
    cmp #JUMP_LONG
    bne InMemory
    lda SystemReserved
    bne InMemory
    lda SystemKind
    and #1
    beq InMemory
    lda SystemStarted
    and #1
    beq InMemory
    lda #ScrapPath
    ldy #SCRAP_INFO_PATH
    sta [Area],y
    lda #FIRMWARE_BANK >> 16
    iny
    iny
    sta [Area],y
    lda Area
    clc
    adc #SCRAP_INFO_PATH
    tax
    lda Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_GET_FILE_INFO
    jsl SystemStackEntry
    bcc ClearCount

    ;; The scrap is in memory.
    InMemory:
    lda #1
    ldy #SCRAP_IN_MEMORY
    sta [Area],y

    ;; No change yet.
    ClearCount:
    lda #0
    ldy #SCRAP_CHANGES
    sta [Area],y

    ;; Stores the work area's handle for the tool set, and unlocks it.
    Store:
    pea 0
    pea SCRAP_TOOL_SET
    lda AreaHandle + 2
    pha
    lda AreaHandle
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    ldy #HANDLE_ATTRIBUTES
    lda [AreaHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [AreaHandle],y
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    pla

    ;; Ends the call.
    End:
    plb
    ldy #0
    jml EndBusyCall

    ;; There is no memory for the table: drops both results.
    DropTwoHandles:
    plx
    plx

    ;; There is no memory for the work area: ends with the error.
    DropHandle:
    plx
    plx
    tax
    bra End
.endproc

;; ScrapStartUp: does nothing.
.proc ScrapStartUp
    ldy #0
    jml EndPlainCall
.endproc

;; ScrapShutDown: does nothing.
.proc ScrapShutDown
    ldy #0
    jml EndPlainCall
.endproc

;; ScrapVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
.proc ScrapVersion
    lda #$0300
    sta 7,s
    lda #0
    clc
    rtl
.endproc

;; ScrapReset: disposes of all the scrap's blocks, and starts the tool set again. A and Y have what <TOOL_SET_WAP>
;; returns with, instead of the work area's handle 0.
.proc ScrapReset
    pea SCRAP_OWNER
    ldx #TOOL_DISPOSE_ALL
    jsl ToolDispatcher
    pea 0
    pea SCRAP_TOOL_SET
    pea 0
    pea 0
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    brl ScrapBootInit
.endproc

;; ScrapStatus: puts $FFFF for true in the caller's result.
.proc ScrapStatus
    lda #$FFFF
    sta 7,s
    ldy #0
    jml EndPlainCall
.endproc

;; Ends a call that the tool set doesn't have with <ERROR_NO_FUNCTION>.
.proc ScrapNoFunction
    ldx #ERROR_NO_FUNCTION
    ldy #0
    jml EndCall
.endproc

;; The path of the scrap's file on the startup disk, after its length.
ScrapPath:
    .byte 18, "*/system/clipboard"

;; UnloadScrap: writes the scrap to its file, if it is in memory, and frees its data.
.proc UnloadScrap
    phy
    pha
    jsr BeginCall
    ldy #SCRAP_IN_MEMORY
    lda [BeginCall::Area],y
    beq End
    jsr WriteScrap

    ;; Ends the call, with the error in A.
    End:
    tax
    jsr FinishCall
    ldy #0
    jml EndBusyCall
.endproc

;; LoadScrap: reads the scrap from its file, if it is there. It is no error if there is no file.
.proc LoadScrap
    phy
    pha
    jsr BeginCall
    ldy #SCRAP_IN_MEMORY
    lda [BeginCall::Area],y
    beq Read
    lda #0
    bra End

    ;; Reads the file.
    Read:
    jsr ReadScrap
    bcc End
    cmp #SYSTEM_ERROR_NOT_FOUND
    beq NoFile

    ;; Ends the call, with the error in A.
    End:
    tax
    jsr FinishCall
    ldy #0
    jml EndBusyCall

    ;; There is no file.
    NoFile:
    lda #0
    bra End
.endproc

;; ZeroScrap: empties the scrap, in memory or on the disk, and counts the change.
.proc ZeroScrap
    phy
    pha
    jsr BeginCall
    ldy #SCRAP_IN_MEMORY
    lda [BeginCall::Area],y
    beq DeleteFile
    jsr EmptyTable
    bcs Failed

    ;; One more change.
    CountChange:
    ldy #SCRAP_CHANGES
    lda [BeginCall::Area],y
    inc a
    sta [BeginCall::Area],y
    ldx #0

    ;; Ends the call.
    End:
    jsr FinishCall
    ldy #0
    jml EndBusyCall

    ;; The scrap is on the disk: deletes its file, and has the empty table in memory be the scrap.
    DeleteFile:
    jsr DeleteScrapFile
    lda #1
    ldy #SCRAP_IN_MEMORY
    sta [BeginCall::Area],y
    bra CountChange

    ;; Ends the call with an error.
    Failed:
    tax
    bra End
.endproc

;; PutScrap: adds data to the scrap's entry of a type, or makes the entry. A scrap on the disk is loaded first.
.proc PutScrap
    ;; The pointer to the data.
    Source = $2D

    ;; The type of the data.
    Type = $31

    ;; The number of bytes.
    Size = $33

    phy
    pha
    jsr BeginCall
    ldy #SCRAP_IN_MEMORY
    lda [BeginCall::Area],y
    bne Find

    ; A bug of Apple's: an error of the load is lost.
    jsr ReadScrap

    ;; Has the scrap an entry of this type?
    Find:
    jsr LockTable
    lda Type
    jsr FindEntry
    bcs MakeEntry
    jmp AddData

    ;; It hasn't: makes the table larger by an entry.
    MakeEntry:
    jsr UnlockTable
    pea 0
    pea 0
    ldy #SCRAP_TABLE + 2
    lda [BeginCall::Area],y
    pha
    dey
    dey
    lda [BeginCall::Area],y
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    lda 1,s
    sta BeginCall::Place
    lda 3,s
    sta BeginCall::Place + 2
    lda 1,s
    clc
    adc #ENTRY_BYTES
    sta 1,s
    bcc Resize
    lda 3,s
    inc a
    sta 3,s

    ;; The new size of the table.
    Resize:
    ldy #SCRAP_TABLE + 2
    lda [BeginCall::Area],y
    pha
    dey
    dey
    lda [BeginCall::Area],y
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc AddEntry
    jmp Failed

    ;; The new entry has a block of no bytes.
    AddEntry:
    jsr LockTable
    lda [BeginCall::TablePointer]
    inc a
    sta [BeginCall::TablePointer]
    lda BeginCall::TablePointer
    clc
    adc BeginCall::Place
    sta BeginCall::Entry
    lda BeginCall::TablePointer + 2
    adc BeginCall::Place + 2
    sta BeginCall::Entry + 2
    lda Type
    sta [BeginCall::Entry]
    ldy #ENTRY_SIZE
    lda #0
    sta [BeginCall::Entry],y
    iny
    iny
    sta [BeginCall::Entry],y
    pea 0
    pea 0
    pea 0
    pea 0
    pea SCRAP_OWNER
    pea ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc StoreData
    jmp Failed

    ;; Stores the block's handle.
    StoreData:
    ldy #ENTRY_DATA
    pla
    sta [BeginCall::Entry],y
    iny
    iny
    pla
    sta [BeginCall::Entry],y

    ;; Makes the entry's block larger, and copies the data to its end.
    AddData:
    lda BeginCall::TablePointer
    clc
    adc BeginCall::Place
    sta BeginCall::Entry
    lda BeginCall::TablePointer + 2
    adc BeginCall::Place + 2
    sta BeginCall::Entry + 2
    ldy #ENTRY_SIZE
    lda [BeginCall::Entry],y
    clc
    adc Size
    tax
    iny
    iny
    lda [BeginCall::Entry],y
    adc Size + 2
    pha
    phx
    ldy #ENTRY_DATA + 2
    lda [BeginCall::Entry],y
    pha
    dey
    dey
    lda [BeginCall::Entry],y
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Failed
    ldy #ENTRY_DATA
    lda [BeginCall::Entry],y
    sta BeginCall::DataHandle
    iny
    iny
    lda [BeginCall::Entry],y
    sta BeginCall::DataHandle + 2
    jsr LockData
    lda BeginCall::Data
    ldy #ENTRY_SIZE
    adc [BeginCall::Entry],y
    sta BeginCall::Data
    lda BeginCall::Data + 2
    iny
    iny
    adc [BeginCall::Entry],y
    sta BeginCall::Data + 2
    lda Source + 2
    pha
    lda Source
    pha
    lda BeginCall::Data + 2
    pha
    lda BeginCall::Data
    pha
    lda Size + 2
    pha
    lda Size
    pha
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher
    jsr UnlockData
    clc
    ldy #ENTRY_SIZE
    lda [BeginCall::Entry],y
    adc Size
    sta [BeginCall::Entry],y
    iny
    iny
    lda [BeginCall::Entry],y
    adc Size + 2
    sta [BeginCall::Entry],y
    jsr UnlockTable
    ldx #0

    ;; Ends the call.
    End:
    jsr FinishCall
    ldy #10
    jml EndBusyCall

    ;; Ends the call with an error. After an error of the <TOOL_NEW_HANDLE> above, the call doesn't come back, a bug
    ;; of Apple's: the 4 bytes for the handle are still on the stack.
    Failed:
    tax
    bra End
.endproc

;; GetScrap: copies the scrap's data of a type to the program's block, which gets their size.
.proc GetScrap
    ;; The type of the data.
    Type = $2D

    ;; The handle of the program's block.
    Destination = $2F

    phy
    pha
    jsr BeginCall
    ldy #SCRAP_IN_MEMORY
    lda [BeginCall::Area],y
    bne Find
    jsr ReadScrap

    ;; Has the scrap an entry of this type?
    Find:
    jsr LockTable
    lda Type
    jsr FindEntry
    bcc Copy
    lda #ERROR_BAD_SCRAP_TYPE
    bra Failed

    ;; Copies its data.
    Copy:
    lda BeginCall::TablePointer
    clc
    adc BeginCall::Place
    sta BeginCall::Entry
    lda BeginCall::Place + 2
    adc BeginCall::TablePointer + 2
    sta BeginCall::Entry + 2
    ldy #ENTRY_SIZE + 2
    lda [BeginCall::Entry],y
    pha
    dey
    dey
    lda [BeginCall::Entry],y
    pha
    lda Destination + 2
    pha
    lda Destination
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Failed
    ldy #ENTRY_DATA + 2
    lda [BeginCall::Entry],y
    pha
    dey
    dey
    lda [BeginCall::Entry],y
    pha
    lda Destination + 2
    pha
    lda Destination
    pha
    ldy #ENTRY_SIZE + 2
    lda [BeginCall::Entry],y
    pha
    dey
    dey
    lda [BeginCall::Entry],y
    pha
    ldx #TOOL_HAND_TO_HAND
    jsl ToolDispatcher
    jsr UnlockTable
    ldx #0

    ;; Ends the call.
    End:
    jsr FinishCall
    ldy #6
    jml EndBusyCall

    ;; Ends the call with an error. The table stays locked: a bug of Apple's.
    Failed:
    tax
    bra End
.endproc

;; GetScrapHandle: puts the handle of the scrap's data of a type in the caller's result.
.proc GetScrapHandle
    ;; The type of the data.
    Type = $2D

    ;; The handle.
    Result = $2F

    phy
    pha
    jsr BeginCall
    ldy #SCRAP_IN_MEMORY
    lda [BeginCall::Area],y
    bne Find
    jsr ReadScrap

    ;; Has the scrap an entry of this type?
    Find:
    jsr LockTable
    lda Type
    jsr FindEntry
    bcc Take
    lda #ERROR_BAD_SCRAP_TYPE
    bra Failed

    ;; Takes its handle.
    Take:
    lda BeginCall::TablePointer
    clc
    adc BeginCall::Place
    sta BeginCall::Entry
    lda BeginCall::Place + 2
    adc BeginCall::TablePointer + 2
    sta BeginCall::Entry + 2
    ldy #ENTRY_DATA
    lda [BeginCall::Entry],y
    sta Result
    iny
    iny
    lda [BeginCall::Entry],y
    sta Result + 2
    ldx #0

    ;; Ends the call.
    End:
    phx
    jsr UnlockTable
    plx
    jsr FinishCall
    ldy #2
    jml EndBusyCall

    ;; Ends the call with an error.
    Failed:
    tax
    bra End
.endproc

;; GetScrapSize: puts the size of the scrap's data of a type in the caller's result.
.proc GetScrapSize
    ;; The type of the data.
    Type = $2D

    ;; The number of bytes.
    Result = $2F

    phy
    pha
    jsr BeginCall
    ldy #SCRAP_IN_MEMORY
    lda [BeginCall::Area],y
    bne Find
    jsr ReadScrap

    ;; Has the scrap an entry of this type?
    Find:
    jsr LockTable
    lda Type
    jsr FindEntry
    bcc Take
    lda #ERROR_BAD_SCRAP_TYPE
    bra Failed

    ;; Takes its size.
    Take:
    lda BeginCall::TablePointer
    clc
    adc BeginCall::Place
    sta BeginCall::Entry
    lda BeginCall::Place + 2
    adc BeginCall::TablePointer + 2
    sta BeginCall::Entry + 2
    ldy #ENTRY_SIZE
    lda [BeginCall::Entry],y
    sta Result
    iny
    iny
    lda [BeginCall::Entry],y
    sta Result + 2
    ldx #0

    ;; Ends the call.
    End:
    phx
    jsr UnlockTable
    plx
    jsr FinishCall
    ldy #2
    jml EndBusyCall

    ;; Ends the call with an error.
    Failed:
    tax
    bra End
.endproc

;; GetScrapPath: puts the pointer to the path of the scrap's file in the caller's result.
.proc GetScrapPath
    ;; The work area's handle, then the pointer to it.
    Area = $03

    ;; The pointer to the path.
    Result = $0D

    phy
    pha
    phd
    tsc
    tcd
    ldy #2
    lda [Area],y
    tax
    lda [Area]
    sta Area
    txa
    sta Area + 2
    ldy #SCRAP_PATH
    lda [Area],y
    sta Result
    iny
    iny
    lda [Area],y
    sta Result + 2
    pld
    pla
    pla
    ldy #0
    jml EndPlainCall
.endproc

;; SetScrapPath: sets the pointer to the path of the scrap's file. The path isn't copied.
.proc SetScrapPath
    ;; The work area's handle, then the pointer to it.
    Area = $03

    ;; The pointer to the path.
    Path = $0D

    phy
    pha
    phd
    tsc
    tcd
    ldy #2
    lda [Area],y
    tax
    lda [Area]
    sta Area
    txa
    sta Area + 2
    lda Path
    ldy #SCRAP_PATH
    sta [Area],y
    lda Path + 2
    iny
    iny
    sta [Area],y
    pld
    pla
    pla
    ldy #4
    jml EndPlainCall
.endproc

;; GetScrapCount: puts the number of changes to the scrap in the caller's result.
.proc GetScrapCount
    ;; The work area's handle, then the pointer to it.
    Area = $03

    ;; The number of changes.
    Result = $0D

    phy
    pha
    phd
    tsc
    tcd
    ldy #2
    lda [Area],y
    tax
    lda [Area]
    sta Area
    txa
    sta Area + 2
    ldy #SCRAP_CHANGES
    lda [Area],y
    sta Result
    pld
    pla
    pla
    ldy #0
    jml EndPlainCall
.endproc

;; GetScrapState: puts 1 in the caller's result when the scrap is in memory, or 0 when it is on the disk.
.proc GetScrapState
    ;; The work area's handle, then the pointer to it.
    Area = $03

    ;; 1 or 0.
    Result = $0D

    phy
    pha
    phd
    tsc
    tcd
    ldy #2
    lda [Area],y
    tax
    lda [Area]
    sta Area
    txa
    sta Area + 2
    ldy #SCRAP_IN_MEMORY
    lda [Area],y
    sta Result
    pld
    pla
    pla
    ldy #0
    jml EndPlainCall
.endproc
