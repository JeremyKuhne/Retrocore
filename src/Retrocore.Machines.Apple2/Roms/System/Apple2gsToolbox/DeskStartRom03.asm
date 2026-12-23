; retrocore: style=strict
;; The Desk Manager of ROM 03, tool set 5, version 3.0: its function table, its start and its shutdown ($C57B-$C845).
;; It has the new desk accessories too, and they and the run queue are in a list whose handle is the tool set's work
;; area.

;; The functions of the Desk Manager: the count of entries with this one, and each function's address less one.
DeskFunctions:
    .dword (DeskBootInit - DeskFunctions) / 4
    .dword FIRMWARE_BANK + DeskBootInit - 1
    .dword FIRMWARE_BANK + DeskStartUp - 1
    .dword FIRMWARE_BANK + DeskShutDown - 1
    .dword FIRMWARE_BANK + DeskVersion - 1
    .dword FIRMWARE_BANK + DeskReset - 1
    .dword FIRMWARE_BANK + DeskStatus - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + SaveScrn - 1
    .dword FIRMWARE_BANK + RestScrn - 1
    .dword FIRMWARE_BANK + SaveAll - 1
    .dword FIRMWARE_BANK + RestAll - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + InstallNDA - 1
    .dword FIRMWARE_BANK + InstallCDA - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + ChooseCDA - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + SetDAStrPtr - 1
    .dword FIRMWARE_BANK + GetDAStrPtr - 1
    .dword FIRMWARE_BANK + OpenNDA - 1
    .dword FIRMWARE_BANK + CloseNDA - 1
    .dword FIRMWARE_BANK + SystemClick - 1
    .dword FIRMWARE_BANK + SystemEdit - 1
    .dword FIRMWARE_BANK + SystemTask - 1
    .dword FIRMWARE_BANK + SystemEvent - 1
    .dword FIRMWARE_BANK + GetNumNDAs - 1
    .dword FIRMWARE_BANK + CloseNDAByWinPtr - 1
    .dword FIRMWARE_BANK + CloseAllNDAs - 1
    .dword FIRMWARE_BANK + FixAppleMenu - 1
    .dword FIRMWARE_BANK + AddToRunQ - 1
    .dword FIRMWARE_BANK + RemoveFromRunQ - 1
    .dword FIRMWARE_BANK + RemoveCDA - 1
    .dword FIRMWARE_BANK + RemoveNDA - 1

;; DeskBootInit: makes the lists of the classic and of the new desk accessories.
;; Out: A = 0, carry = clear
.proc DeskBootInit
    jsr BootCdaList
    jsr BootNdaList
    jsr FinishBoot
    jml FIRMWARE_BANK + Return0
.endproc

;; Makes the list of the new desk accessories, which is empty, and has it as the Desk Manager's work area.
.proc BootNdaList
    jsr StartNdaCall
    lda #NDA_LIST_ENTRIES
    ldx #ATTRIBUTE_NO_SPECIAL
    jsr NewDeskHandle
    bcc HaveList

    ; There is no memory. A bug of Apple's: the failure shows the error for an accessory's name.
    brl FixAppleMenu::Fail

    ;; <StartNdaCall> would have found the handle here, so it goes there.
    HaveList:
    sta NdaListHandle
    stx NdaListHandle + 2
    pea 0
    pea DESK_MANAGER_TOOLS
    pei (NdaListHandle + 2)
    pei (NdaListHandle)
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    jsr LockNdaList
    lda #0
    ldy #NDA_LIST_COUNT
    sta [NdaList],y
    ldy #NDA_LIST_STARTED
    sta [NdaList],y
    ldy #NDA_LIST_MENU_SHOWS
    sta [NdaList],y
    ldy #NDA_LIST_RUN_QUEUE
    sta [NdaList],y
    iny
    iny
    sta [NdaList],y
    pha
    pha
    pea TICK_COUNT_ADDRESS
    ldx #TOOL_GET_ADDR
    jsl ToolDispatcher
    ldy #NDA_LIST_TICKS
    pla
    sta [NdaList],y
    iny
    iny
    pla
    sta [NdaList],y
    jsr UnlockNdaList
    jsr EndNdaCall
    rts
.endproc

;; Sets <DeskManagerVector> to <ShowAccessories>, and makes the list of the classic accessories with the ROM's own.
.proc BootCdaList
    php
    sei
    pea DESK_MANAGER_VECTOR
    pea FIRMWARE_BANK >> 16
    pea ShowAccessories
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
    lda #NO_ACCESSORIES_SHOWN
    sta AccessoriesShown
    lda #ReadKeyboard & $FFFF
    sta KeyReader
    lda #0
    sta AccessoryCount
    lda #ACCESSORIES_ADDED
    sta ListFree
    pha
    pea DESK_OWNER
    ldx #TOOL_GET_NEW_ID
    jsl ToolDispatcher
    pla
    sta DeskOwner
    lda #ACCESSORIES_ADDED * HANDLE_SIZE
    ldx #ATTRIBUTE_NO_SPECIAL
    jsr NewDeskHandle
    bcc HaveList
    brl FixAppleMenu::Fail

    ;; Installs the alternate display, and sets the menu's texts.
    HaveList:
    sta ListHandle
    txa
    sta ListHandle + 2
    pea FIRMWARE_BANK >> 16
    pea AlternateDisplay
    ldx #TOOL_INSTALL_CDA
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    pea AlternateDisplay
    pea FIRMWARE_BANK >> 16
    pea DeskStrings
    ldx #TOOL_SET_DA_STR_PTR
    jsl ToolDispatcher

    ; Adds the Monitor's and the memory peeker, if a program, the Control Panel or the Monitor has asked for them.
    jsl ReinstallAccessories
    plp
    rts
.endproc

;; Allocates a block for the Desk Manager.
;; In: A = the size, X = the attributes
;; Out: carry = set for an error, A = the low word of the handle, or the error, X = the handle's high word without an
;;   error
.proc NewDeskHandle
    pha
    pha
    pea 0
    pha
    lda DeskOwner
    pha
    phx
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcs Failed
    pla
    plx
    rts

    ;; Takes the empty result off.
    Failed:
    plx
    plx
    rts
.endproc

;; DeskStartUp: starts the Desk Manager, and calls the new accessories' routines for that.
;; Out: A = 0, carry = clear
.proc DeskStartUp
    jsr StartNdaCall
    jsr LockNdaList
    ldy #NDA_LIST_STARTED
    lda #DESK_STARTED
    sta [NdaList],y
    jsr CallNdaInits
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return0
.endproc

;; DeskShutDown: closes the new accessories and calls the routines of all accessories for the shutdown, but for the
;; classic ones in ROM.
;; Out: A = 0, carry = clear
.proc DeskShutDown
    ;; The classic accessories that are left, less one.
    Left = $01

    pha
    lda SystemState
    ora #TOOL_PATCHES_ALLOWED
    sta SystemState
    lda SystemKind
    and #$00FF
    bne CloseAll
    lda SystemState
    and #SYSTEM_OLD_GSOS
    beq CloseAll

    ; An old GS/OS was there, and ProDOS 8 is now: forgets it, so that the patches are looked for again.
    lda SystemState
    and #~SYSTEM_IS_GSOS & $FFFF
    sta SystemState

    ;; A and Y have the work area for the function.
    CloseAll:
    pla
    phy
    pha
    ldx #TOOL_CLOSE_ALL_NDAS
    jsl ToolDispatcher
    pla
    ply
    jsr StartNdaCall
    jsr LockNdaList
    ldy #NDA_LIST_STARTED
    lda #0
    sta [NdaList],y
    jsr CallNdaInits
    jsr UnlockNdaList
    lda AccessoryCount
    dec a
    bmi Finish
    pha
    lda ListHandle
    sta NdaListHandle
    lda ListHandle + 2
    sta NdaListHandle + 2
    jsr LockNdaList
    lda NdaList
    sta NdaEntry
    lda NdaList + 2
    sta NdaEntry + 2

    ;; Is this accessory in RAM?
    NextOne:
    lda [NdaEntry]
    sta NdaHandle
    ldy #2
    lda [NdaEntry],y
    sta NdaHandle + 2
    jsr GetNdaRecord

    ; The bank and the high byte of its address.
    lda NdaRecord + 1
    cmp #ROM_BANKS << 8
    bcs StepEntry
    jsl FIRMWARE_BANK + ShutDownCda

    ;; Goes on to the next one.
    StepEntry:
    lda NdaEntry
    clc
    adc #4
    sta NdaEntry
    bcc CountDown
    inc NdaEntry + 2

    ;; Is there another?
    CountDown:
    lda Left,s
    dec a
    sta Left,s
    bpl NextOne
    pla
    jsr UnlockNdaList

    ;; Ends the call.
    Finish:
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return0
.endproc

;; Calls a classic accessory's shutdown, whose own rtl returns to the caller. Its address is the second one after the
;; name.
;; In: NdaRecord = the accessory
.proc ShutDownCda
    lda [NdaRecord]
    and #$00FF
    clc
    adc #CDA_SHUTDOWN + 1
    tay
    lda [NdaRecord],y
    pha
    dey
    lda [NdaRecord],y
    phb
    dec a
    sta 1,s
    rtl
.endproc

;; Calls the routine of each new accessory for the Desk Manager's start or end.
;; In: A = 0 for the end, NdaList = the list
.proc CallNdaInits
    ;; The count of the accessories that have been called.
    Index = $01

    pha
    pea 0
    lda NdaList
    clc
    adc #NDA_LIST_ENTRIES
    sta NdaEntry
    lda NdaList + 2
    bcc HaveEntry
    inc a

    ;; Has the first one's entry.
    HaveEntry:
    sta NdaEntry + 2

    ;; Is there another?
    NextOne:
    lda Index,s
    cmp [NdaList]
    bcs Finish
    jsr UseNdaResources

    ; The caller's A, under the kept resource application and the count.
    lda 5,s
    jsl FIRMWARE_BANK + CallInit
    jsr PutResourcesBack
    lda Index,s
    inc a
    sta Index,s
    lda NdaEntry
    clc
    adc #NDA_ENTRY_SIZE
    sta NdaEntry
    bcc GoOn
    inc NdaEntry + 2

    ;; Goes on to the next one.
    GoOn:
    bra NextOne

    ;; All have been called.
    Finish:
    pla
    pla
    rts
.endproc

;; DeskVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
.proc DeskVersion
    lda #DESK_VERSION
    sta 7,s
    jml FIRMWARE_BANK + Return0
.endproc

;; DeskReset: forgets that the accessories' menu was there.
;; Out: A = 0, carry = clear
.proc DeskReset
    sep #%00110000
    .a8
    .i8
    lda #NO_ACCESSORIES_SHOWN & $FF
    sta AccessoriesShown
    rep #%00110000
    .a16
    .i16
    jml FIRMWARE_BANK + Return0
.endproc

;; DeskStatus: puts <NDA_LIST_STARTED> in the caller's result.
;; Out: A = 0, carry = clear
.proc DeskStatus
    ;; The caller's result.
    Status = $21

    jsr StartNdaCall
    jsr LockNdaList
    ldy #NDA_LIST_STARTED
    lda [NdaList],y
    sta Status
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return0
.endproc
