; retrocore: style=strict
;; The Desk Manager, tool set 5: its start, the interrupt that brings up the classic desk accessories, and the calls
;; that keep the program's text screen ($AD17-$AFCA). In ROM 01 the new desk accessories need the rest of the tool
;; set from disk.

.if ROM_VERSION = 3

.include "DeskStartRom03.asm"

.else

;; DeskBootInit: sets <DeskManagerVector> to <ShowAccessories>, and makes the list of the accessories with the ROM's
;; own.
;; Out: A = 0, carry = clear
.proc DeskBootInit
    php
    sei
    pea DESK_MANAGER_VECTOR
    pea FIRMWARE_BANK >> 16
    pea ShowAccessories
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
    lda #NO_ACCESSORIES_SHOWN
    sta AccessoriesShown
    lda #ReadKeyboard
    sta KeyReader
    lda #0
    sta AccessoryCount
    lda #ACCESSORIES_ADDED
    sta ListFree
    pea 0
    pea DESK_OWNER
    ldx #TOOL_GET_NEW_ID
    jsl ToolDispatcher
    pla
    sta DeskOwner
    pea 0
    pea 0
    pea 0
    pea ACCESSORIES_ADDED * HANDLE_SIZE
    lda DeskOwner
    pha
    pea ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcs Failed
    pla
    sta ListHandle
    pla
    sta ListHandle + 2
    pea FIRMWARE_BANK >> 16
    pea AlternateDisplay
    jsl FIRMWARE_BANK + CallInstallCDA
    pea FIRMWARE_BANK >> 16
    pea AlternateDisplay
    pea FIRMWARE_BANK >> 16
    pea DeskStrings
    ldx #TOOL_SET_DA_STR_PTR
    jsl ToolDispatcher

.if ROM_VERSION != 0
    ; Adds the Monitor's and the memory peeker, if the program has asked for them.
    jsl ReinstallAccessories
.endif
    plp
    jmp Return0

    ;; There is no memory for the list.
    Failed:
    brk $11
.endproc

;; Calls <InstallCDA>, which wants the return addresses that the dispatcher leaves.
.proc CallInstallCDA
    jsl FIRMWARE_BANK + InstallCDA
    rtl
.endproc

;; The task for the Scheduler when the system was busy: shows the accessories' menu.
.proc ShowLater
    sep #%00110000
    .a8
    .i8
    jsl FIRMWARE_BANK + ShowAccessories
    rep #%00110000
    .a16
    .i16
    rtl
.endproc

;; Handles Control-Apple-Escape, or the Event Manager's event for it: shows the accessories' menu, and then goes back
;; to the program. While the system is busy the Scheduler does it later.
;;
;; The menu runs with the system's stack page and direct page. The program's stack page is in <KeptStackPage> until
;; then.
;; Out: carry = clear
.proc ShowAccessories
    .a8
    .i8
    php
    lda AccessoriesShown
    inc a
    beq CheckBusy
    brl Finish

    ;; Is the system busy?
    CheckBusy:
    rep #%00110000
    .a16
    .i16
    lda BusyWord
    beq ShowMenu
    pea 0
    pea FIRMWARE_BANK >> 16
    pea ShowLater
    ldx #TOOL_SCH_ADD_TASK
    jsl ToolDispatcher
    pla

    ; This leaves <AccessoriesShown> as it is.
    sep #%00110000
    .a8
    .i8
    lda AccessoriesShown
    dec a
    cmp #NO_ACCESSORIES_SHOWN
    beq Leave
    lda #NO_ACCESSORIES_SHOWN

    ;; A bug of Apple's: the pull should be plp. The data bank gets the processor's status.
    Leave:
    sta AccessoriesShown
    plb
    clc
    rtl

    ;; Keeps the stack, and shows the menu.
    ShowMenu:
    .a16
    .i16
    tsc
    sta KeptStack
    phb
    ldx #STACK_PAGE
    ldy #KeptStackPage & $FFFF
    lda #256 - 1
    mvn 0, BANK_E0 >> 16
    plb
    lda #STACK_PAGE + $FB
    tcs
    ldx #TOOL_SAVE_ALL
    jsl ToolDispatcher
    ldx #TOOL_CHOOSE_CDA
    jsl ToolDispatcher
    ldx #TOOL_REST_ALL
    jsl ToolDispatcher
    lda #NO_ACCESSORIES_SHOWN
    sta AccessoriesShown
    sep #%00110000
    .a8
    .i8
    phb
    pla
    sta KeptBank
    rep #%00110000
    .a16
    .i16
    ldx #KeptStackPage & $FFFF
    ldy #STACK_PAGE
    lda #256 - 1
    mvn BANK_E0 >> 16, 0
    lda KeptStack
    tcs
    sep #%00110000
    .a8
    .i8
    lda KeptBank
    pha
    plb

    ;; Ends.
    Finish:
    plp
    clc
    rtl
.endproc
.a16
.i16

;; DeskStartUp: does nothing in this ROM.
;; Out: A = 0, carry = clear
.proc DeskStartUp
    jmp Return0
.endproc

;; DeskShutDown: does nothing in this ROM.
;; Out: A = 0, carry = clear
.proc DeskShutDown
    jmp Return0
.endproc

;; DeskVersion: puts the version in the caller's result: 1.0 in ROM 00, and 2.0 in ROM 01.
;; Out: A = 0, carry = clear
.proc DeskVersion
    lda #DESK_VERSION
    sta 7,s
    jmp Return0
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
    jmp Return0
.endproc

;; DeskStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
.proc DeskStatus
    lda #$FFFF
    sta 7,s
    jmp Return0
.endproc

;; The functions of the Desk Manager: the count of entries with this one, and each function's address less one.
DeskFunctions:
    .dword (DeskFunctionsEnd - DeskFunctions) / 4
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
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + InstallCDA - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + ChooseCDA - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + SetDAStrPtr - 1
    .dword FIRMWARE_BANK + GetDAStrPtr - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + SystemEvent - 1
    .dword FIRMWARE_BANK + Return0 - 1

;; The byte after <DeskFunctions>.
DeskFunctionsEnd:

.endif

;; SaveScrn: keeps the four text pages: text page one of banks $00, $01, $E0 and $E1. After ROM 00 the firmware's
;; <Apple2gsFunctions:ShowBreak> calls it. In ROM 00 the return goes wrong.
;; Out: A = 0, carry = clear
.proc SaveScrn
    phb
    jsr KeepScreen
    plb
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + Return0
.elseif ROM_VERSION = 0

    ; A bug of Apple's: this takes D off the stack, where only the return address is.
    jmp Return0::PullPage
.else
    jmp Return0
.endif
.endproc

;; Keeps the four text pages, for <SaveScrn> and <SaveAll>.
;; Out: B = $E0
.proc KeepScreen
    rep #%00110000
    ldx #TEXT_PAGE
    ldy #KeptScreens & $FFFF
    lda #TEXT_PAGE_SIZE - 1
    mvn 0, BANK_E0 >> 16
    ldx #TEXT_PAGE
    ldy #(KeptScreens & $FFFF) + TEXT_PAGE_SIZE
    lda #TEXT_PAGE_SIZE - 1
    mvn 1, BANK_E0 >> 16
    ldx #TEXT_PAGE
    ldy #(KeptScreens & $FFFF) + 2 * TEXT_PAGE_SIZE
    lda #TEXT_PAGE_SIZE - 1
    mvn BANK_E0 >> 16, BANK_E0 >> 16
    ldx #TEXT_PAGE
    ldy #(KeptScreens & $FFFF) + 3 * TEXT_PAGE_SIZE
    lda #TEXT_PAGE_SIZE - 1
    mvn BANK_E1 >> 16, BANK_E0 >> 16
    rts
.endproc

;; RestScrn: puts the text pages back that <SaveScrn> kept. The mouse's slot is a word in bank $E0, so the caller has to
;; have that data bank; the function does not set it. In ROM 00 the return goes wrong.
;; Out: A = 0, carry = clear
.proc RestScrn
    phb
    jsr PutScreenBack
    plb
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + Return0
.elseif ROM_VERSION = 0

    ; A bug of Apple's: this takes D off the stack, where only the return address is.
    jmp Return0::PullPage
.else
    jmp Return0
.endif
.endproc

;; Puts the text pages back, for <RestScrn> and <RestAll>. The slots' bytes in the screen's holes stay as they are
;; now, but for the mouse card's and slot 3's.
;; In: B = $E0, for the mouse's slot
;; Out: B = $E1
.proc PutScreenBack
    rep #%00110000
    ldx #7

    ;; Keeps the slot's bytes.
    NextSlot:
    cpx a:KeptMouseSlot
    beq CountDown
    cpx #SLOT_80_COLUMNS
    beq CountDown
    jsr KeepSlotBytes

    ;; Goes to the next slot.
    CountDown:
    dex
    bne NextSlot
    ldx #KeptScreens & $FFFF
    ldy #TEXT_PAGE
    lda #TEXT_PAGE_SIZE - 1
    mvn BANK_E0 >> 16, 0
    ldx #(KeptScreens & $FFFF) + TEXT_PAGE_SIZE
    ldy #TEXT_PAGE
    lda #TEXT_PAGE_SIZE - 1
    mvn BANK_E0 >> 16, 1
    ldx #(KeptScreens & $FFFF) + 2 * TEXT_PAGE_SIZE
    ldy #TEXT_PAGE
    lda #TEXT_PAGE_SIZE - 1
    mvn BANK_E0 >> 16, BANK_E0 >> 16
    ldx #(KeptScreens & $FFFF) + 3 * TEXT_PAGE_SIZE
    ldy #TEXT_PAGE
    lda #TEXT_PAGE_SIZE - 1
    mvn BANK_E0 >> 16, BANK_E1 >> 16
    rts
.endproc

;; Copies a slot's eight bytes of the screen's holes to the text pages that <PutScreenBack> puts back in banks $00 and
;; $E0.
;; In: X = the slot
;; Keeps: X
.proc KeepSlotBytes
    sep #%00110000
    .a8
    .i8
    lda l:MouseX,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + MouseX - TEXT_PAGE,x
    sta KeptScreens + MouseX - TEXT_PAGE,x
    lda l:MouseY,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + MouseY - TEXT_PAGE,x
    sta KeptScreens + MouseY - TEXT_PAGE,x
    lda l:MouseXHigh,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + MouseXHigh - TEXT_PAGE,x
    sta KeptScreens + MouseXHigh - TEXT_PAGE,x
    lda l:MouseYHigh,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + MouseYHigh - TEXT_PAGE,x
    sta KeptScreens + MouseYHigh - TEXT_PAGE,x
    lda l:SlotBytes6,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + SlotBytes6 - TEXT_PAGE,x
    sta KeptScreens + SlotBytes6 - TEXT_PAGE,x
    lda l:SlotBytes7,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + SlotBytes7 - TEXT_PAGE,x
    sta KeptScreens + SlotBytes7 - TEXT_PAGE,x
    lda l:MouseStatus,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + MouseStatus - TEXT_PAGE,x
    sta KeptScreens + MouseStatus - TEXT_PAGE,x
    lda l:MouseMode,x
    sta KeptScreens + 2 * TEXT_PAGE_SIZE + MouseMode - TEXT_PAGE,x
    sta KeptScreens + MouseMode - TEXT_PAGE,x
    rep #%00110000
    .a16
    .i16
    rts
.endproc
