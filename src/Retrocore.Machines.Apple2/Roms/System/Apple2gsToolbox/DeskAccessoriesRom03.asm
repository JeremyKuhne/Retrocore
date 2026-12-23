; retrocore: style=strict
;; The classic desk accessories' list in ROM 03, and what shows their menu ($CD32-$CFA0).

;; InstallCDA: adds an accessory to the menu.
;; Out: A = 0, carry = clear
.proc InstallCDA
    ;; The handle of the list.
    List = $03

    ;; The address of the list.
    Entries = $07

    ;; The caller's handle of the accessory.
    Accessory = $11

    pha
    pha
    pha
    pha
    phd
    tsc
    tcd
    phb
    pea (BANK_E0 >> 8) | (BANK_E0 >> 16)
    plb
    plb

    ; The list grows when less than 4 places are left.
    lda a:ListFree
    lsr a
    lsr a
    bne AddIt
    jsr GrowList

    ;; Puts the handle at the list's end.
    AddIt:
    lda a:ListHandle
    sta List
    lda a:ListHandle + 2
    sta List + 2
    jsr GetCdaEntries
    lda a:AccessoryCount
    asl a
    asl a
    tay
    lda Accessory
    sta [Entries],y
    lda Accessory + 2
    iny
    iny
    sta [Entries],y
    dec a:ListFree
    inc a:AccessoryCount
    plb
    pld
    pla
    pla
    pla
    pla
    jml FIRMWARE_BANK + Return4
.endproc

;; Gets the list's address, with the direct page of <InstallCDA> or <RemoveCDA>.
.proc GetCdaEntries
    ldy #HANDLE_ADDRESS + 2
    lda [InstallCDA::List]
    sta InstallCDA::Entries
    lda [InstallCDA::List],y
    sta InstallCDA::Entries + 2
    rts
.endproc

;; Makes the list of the accessories 8 places longer. It unlocks the list first.
.proc GrowList
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    pha
    pha
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    lda 1,s
    clc
    adc #ACCESSORIES_ADDED * HANDLE_SIZE
    sta 1,s
    lda 3,s
    adc #0
    sta 3,s
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    lda a:ListFree
    clc
    adc #ACCESSORIES_ADDED
    sta a:ListFree
    rts
.endproc

;; RemoveCDA: takes an accessory out of the menu, but leaves its memory alone.
;; Out: A = 0 or the error, carry = set for an error
.proc RemoveCDA
    ;; The handle of the list, and then its new size.
    List = $03

    ;; The address of the list.
    Entries = $07

    ;; The caller's handle of the accessory.
    Accessory = $11

    pha
    pha
    pha
    pha
    phd
    tsc
    tcd
    phb
    pea (BANK_E0 >> 8) | (BANK_E0 >> 16)
    plb
    plb
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    lda a:ListHandle
    sta List
    lda a:ListHandle + 2
    sta List + 2
    jsr GetCdaEntries
    ldy #0

    ;; Is there another accessory?
    NextOne:
    tya
    lsr a
    lsr a
    cmp a:AccessoryCount
    bne Compare
    brl NotFound

    ;; Is it this one?
    Compare:
    lda Accessory
    cmp [Entries],y
    bne SkipHigh
    iny
    iny
    lda Accessory + 2
    cmp [Entries],y
    bne SkipLow

    ;; Moves the ones after it down, one at a time.
    MoveNext:
    iny
    iny
    tya
    lsr a
    lsr a
    cmp a:AccessoryCount
    beq Removed
    lda [Entries],y
    tax
    iny
    iny
    lda [Entries],y
    dey
    dey
    dey
    dey
    sta [Entries],y
    dey
    dey
    txa
    sta [Entries],y
    iny
    iny
    iny
    iny
    iny
    iny
    bra MoveNext

    ;; The low word differs.
    SkipHigh:
    iny
    iny

    ;; The high word differs.
    SkipLow:
    iny
    iny
    bra NextOne

    ;; Unlocks the list, and makes it 8 places shorter if it has 20 free ones.
    Removed:
    dec a:AccessoryCount
    inc a:ListFree
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    ldx #0
    lda a:ListFree
    cmp #CDA_LIST_SPARE
    bcc Finish
    pea 0
    pea 0
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    sec
    sbc #ACCESSORIES_ADDED * HANDLE_SIZE
    sta List
    pla
    sbc #0
    sta List + 2
    lda List + 2
    pha
    lda List
    pha
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    lda a:ListFree
    sec
    sbc #ACCESSORIES_ADDED
    sta a:ListFree
    ldx #0
    bra Finish

    ;; The accessory isn't in the list.
    NotFound:
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    ldx #ERROR_ACCESSORY_NOT_FOUND

    ;; Ends the call.
    Finish:
    plb
    pld
    pla
    pla
    pla
    pla
    jml FIRMWARE_BANK + Return4::WithError
.endproc

;; SetDAStrPtr: sets the menu's texts, and the handle of the first accessory, which is the alternate display.
;; Out: A = 0, carry = clear
.proc SetDAStrPtr
    ;; The handle of the list, and then its address.
    List = $01

    ;; The caller's address of the table of texts.
    Strings = $0E

    ;; The caller's handle of the accessory.
    Accessory = $12

    phd
    phb
    pha
    pha
    tsc
    tcd
    pea (BANK_E0 >> 8) | (BANK_E0 >> 16)
    plb
    plb
    lda Strings
    sta a:DeskStringTable
    lda Strings + 2
    sta a:DeskStringTable + 2
    lda a:ListHandle + 2
    sta List + 2
    lda a:ListHandle
    sta List
    ldy #HANDLE_ATTRIBUTES
    lda [List],y
    ora #ATTRIBUTE_LOCKED
    sta [List],y
    ldy #HANDLE_ADDRESS + 2
    lda [List],y
    tax
    lda [List]
    sta List
    stx List + 2
    ldy #2
    lda Accessory
    sta [List]
    lda Accessory + 2
    sta [List],y
    lda a:ListHandle + 2
    sta List + 2
    lda a:ListHandle
    sta List
    ldy #HANDLE_ATTRIBUTES
    lda [List],y
    and #~ATTRIBUTE_LOCKED & $FFFF
    sta [List],y
    pla
    pla
    plb
    pld
    jml FIRMWARE_BANK + Return8
.endproc

;; GetDAStrPtr: gives the address of the table of the menu's texts.
;; Out: A = 0, carry = clear
.proc GetDAStrPtr
    lda DeskStringTable
    sta 7,s
    lda DeskStringTable + 2
    sta 9,s
    jml FIRMWARE_BANK + Return0
.endproc

;; Handles Control-Apple-Escape: shows the accessories' menu, or has the Scheduler do it later while the system is
;; busy.
;; Out: carry = clear
.proc ShowAccessories
    .a8
    .i8
    php
    lda AccessoriesShown
    inc a
    bne Finish
    lda BusyWord
    bne ShowLater
    jsl FIRMWARE_BANK + RunMenu
    bra Finish

    ;; The system is busy.
    ShowLater:
    rep #%00110000
    .a16
    .i16
    pha
    pea FIRMWARE_BANK >> 16
    pea RunMenu
    ldx #TOOL_SCH_ADD_TASK
    jsl ToolDispatcher
    pla
    sep #%00110000
    .a8
    .i8
    lda #NO_ACCESSORIES_SHOWN & $FF
    sta AccessoriesShown

    ;; Goes back to the program.
    Finish:
    plp
    clc
    rtl
.endproc
.a16
.i16

;; Shows the accessories' menu, and then goes back to the program. It runs with the system's stack page. The program's
;; one is in <KeptStackPage> until then.
.proc RunMenu
    .a8
    .i8
    php
    phb
    rep #%00110000
    .a16
    .i16
    tsc
    sta KeptStack
    ldx #STACK_PAGE
    ldy #KeptStackPage & $FFFF
    lda #256 - 1
    mvn 0, BANK_E0 >> 16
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
    ldx #KeptStackPage & $FFFF
    ldy #STACK_PAGE
    lda #256 - 1
    mvn BANK_E0 >> 16, 0
    lda KeptStack
    tcs
    plb
    plp
    .a8
    .i8
    rtl
.endproc
.a16
.i16
