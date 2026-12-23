; retrocore: style=strict
;; The new desk accessories and the run queue in ROM 03 ($D8A3-$E1CE). The functions but <SystemEvent> start with
;; <StartNdaCall>, which gets them a direct page on the stack with the caller's parameters at $21.

;; SystemEvent: takes an event from the Event Manager. For the desk accessories' one it shows the menu of the classic
;; accessories, and it gives the others to the new accessories. The caller's result says whether the event was used.
;; Out: A = 0, carry = clear
;; Entry:
;;   Finish = ends the call, with the first direct page of the call
.proc SystemEvent
    ;; The address of the list, from <GetNdaListAddress>.
    List = $03

    ;; The tool set's work area, the list's handle.
    ListHandle = $07

    ;; The event's kind.
    Kind = $12

    ;; The caller's result.
    Used = $22

    php
    sei
    phy
    pha
    phy
    pha
    phd
    tsc
    tcd
    stz Used
    lda Kind
    cmp #EVENT_DESK_ACCESSORY
    beq ShowMenu
    jsr GetNdaListAddress

    ; While the menu shows, the event is nobody's.
    ldy #NDA_LIST_MENU_SHOWS
    lda [List],y
    bne Finish
    brl SendEvent

    ;; Shows the menu, unless it shows already. <KeyReader> goes from <ReadKeyboard> to <ReadKeyEvent> until then.
    ShowMenu:
    sep #%00110000
    .a8
    .i8
    lda AccessoriesShown
    pha
    rep #%00110000
    .a16
    .i16
    jsr GetNdaListAddress
    ldy #NDA_LIST_MENU_SHOWS
    lda [List],y
    bne Took
    lda KeyReader
    pha
    clc
    adc #ReadKeyEvent - ReadKeyboard
    sta KeyReader
    ldy #NDA_LIST_STARTED
    lda [List],y
    pha
    lda #0
    sta [List],y
    ldy #NDA_LIST_MENU_SHOWS
    lda #DESK_STARTED
    sta [List],y
    sep #%00110000
    .a8
    .i8
    lda l:ShadowRegister & $FFFF
    pha
    and #~SHADOW_NO_TEXT_1 & $FF
    sta l:ShadowRegister & $FFFF
    rep #%00110000
    .a16
    .i16
    jsl FIRMWARE_BANK + ShowMenuNow
    sep #%00110000
    .a8
    .i8
    pla
    sta l:ShadowRegister & $FFFF
    rep #%00110000
    .a16
    .i16
    jsr GetNdaListAddress
    ldy #NDA_LIST_STARTED
    pla
    sta [List],y
    ldy #NDA_LIST_MENU_SHOWS
    lda #0
    sta [List],y
    pla
    sta KeyReader

    ;; The event was used.
    Took:
    lda #1
    sta Used
    sep #%00110000
    .a8
    .i8
    pla
    sta AccessoriesShown
    rep #%00110000

    ;; Ends the call.
    Finish:
    .a16
    .i16
    pld
    pla
    pla
    pla
    pla
    plp
    jml FIRMWARE_BANK + Return16
.endproc

;; Gets the list's address, with the direct page of <SystemEvent>.
.proc GetNdaListAddress
    lda [SystemEvent::ListHandle]
    sta SystemEvent::List
    ldy #HANDLE_ADDRESS + 2
    lda [SystemEvent::ListHandle],y
    sta SystemEvent::List + 2
    rts
.endproc

;; The rest of <SystemEvent>: gives the event to an accessory, with a new direct page.
.proc SendEvent
    ;; The address of the list.
    List = $03

    ;; The tool set's work area, the list's handle.
    ListHandle = $07

    ;; The event, which is the call's parameter.
    Event = $11

    ;; The caller's result.
    Used = $21

    ; Takes the first direct page and the processor's status off.
    pld
    pla
    ply
    pla
    ply
    plp
    phy
    pha
    phy
    pha
    phd
    tsc
    tcd
    lda Event
    asl a
    tax
    lda [ListHandle]
    sta List
    ldy #HANDLE_ADDRESS + 2
    lda [ListHandle],y
    sta List + 2
    ldy #NDA_LIST_STARTED
    lda [List],y
    bne CheckKind
    lda #0
    bra Finish

    ;; Is it one of the kinds up to <EVENT_ACTIVATE>?
    CheckKind:
    cpx #EVENT_ACTIVATE * 2 + 2
    bcc Send
    lda #0
    bra Finish

    ;; Goes to its routine.
    Send:
    jsr (SystemEventRoutines,x)

    ;; Ends the call.
    Finish:
    sta Used
    pld
    pla
    pla
    pla
    pla
    jml FIRMWARE_BANK + Return16
.endproc

;; The routine for each kind of event, from 0.
SystemEventRoutines:
    .word NoAccessory
    .word NoAccessory
    .word SendToFront
    .word SendToFront
    .word SendToFront
    .word SendToFront
    .word SendToWindow
    .word NoAccessory
    .word SendToWindow
    .word NoAccessory
    .word NoAccessory
    .word NoAccessory
    .word NoAccessory
    .word NoAccessory
    .word NoAccessory
    .word NoAccessory

;; An event that no accessory takes.
;; Out: A = 0
.proc NoAccessory
    lda #0
    rts
.endproc

;; Gives an event to the front window's accessory, if it wants its kind.
;; Out: A = 0, or $8000 if the event was used
;; Entry:
;;   Nobody = ends for an event that no accessory takes, after <StartNdaCall>
.proc SendToFront
    ;; The event.
    FrontEvent = $2D

    lda SendEvent::ListHandle
    ldy SendEvent::ListHandle + 2
    jsr StartNdaCall
    jsr LockNdaList
    jsr FindFront
    bcc Nobody
    lda FrontEvent
    asl a
    tax
    lda FIRMWARE_BANK + NdaEventBits,x
    ldy #NDA_EVENT_MASK
    and [NdaEntry],y
    bne SendToWindow::SendIt

    ;; No accessory takes it.
    Nobody:
    jsr UnlockNdaList
    jsr EndNdaCall
    lda #0
    rts
.endproc

;; The bit in an accessory's mask for each kind of event.
NdaEventBits:
    .word $0001, $0002, $0004, $0008, $0010, $0020, $0040, $0080
    .word $0100, $0200

;; Gives an event to the accessory whose window is in its message.
;; Out: A = 0, or $8000 if the event was used
;; Entry:
;;   SendIt = gives the event to the accessory of <NdaEntry>, after <StartNdaCall>
.proc SendToWindow
    ;; The event.
    WindowEvent = $2D

    lda SendEvent::ListHandle
    ldy SendEvent::ListHandle + 2
    jsr StartNdaCall
    jsr LockNdaList
    lda WindowEvent + 2
    ldx WindowEvent + 4
    jsr FindByWindow
    bcc SendToFront::Nobody

    ;; Its address, for the accessory, is on the stack in bank $00.
    SendIt:
    jsr UseNdaResources
    tdc
    clc
    adc #WindowEvent
    tax
    ldy #0
    lda #NDA_ACTION_EVENT
    jsl FIRMWARE_BANK + CallAction
    jsr PutResourcesBack
    jsr UnlockNdaList
    jsr EndNdaCall
    lda #$8000
    rts
.endproc

;; Shows the menu of the classic accessories, for <SystemEvent>. It runs with the system's stack page. The program's
;; one is in <KeptStackPage> until then.
.proc ShowMenuNow
    phb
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
    ldx #KeptStackPage & $FFFF
    ldy #STACK_PAGE
    lda #256 - 1
    mvn BANK_E0 >> 16, 0
    lda KeptStack
    tcs
    plb
    rtl
.endproc

;; InstallNDA: adds a new desk accessory to the list. The Apple menu has it from the next <FixAppleMenu> on.
;; Out: A = 0 or the error, carry = set for an error
.proc InstallNDA
    ;; The list's new size, and then the ID of the accessory's memory.
    NewSize = $01

    ;; The caller's handle of the accessory.
    NewNda = $21

    jsr StartNdaCall
    jsr LockNdaList
    lda [NdaList]
    inc a
    pha
    pha
    pha
    pea NDA_ENTRY_SIZE
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    lda NewSize,s
    clc
    adc #NDA_LIST_ENTRIES
    sta NewSize,s
    bcc HaveSize
    lda NewSize + 2,s
    inc a
    sta NewSize + 2,s

    ;; The entry's place is an entry's size before the new end.
    HaveSize:
    lda NewSize,s
    sec
    sbc #NDA_ENTRY_SIZE
    sta NdaWork
    lda NewSize + 2,s
    sbc #0
    sta NdaWork + 2
    jsr UnlockNdaList
    pei (NdaListHandle + 2)
    pei (NdaListHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Failed
    jsr LockNdaList
    lda [NdaList]
    inc a
    sta [NdaList]
    lda NdaList
    clc
    adc NdaWork
    sta NdaEntry
    lda NdaList + 2
    adc NdaWork + 2
    sta NdaEntry + 2
    lda NewNda
    sta NdaHandle
    lda NewNda + 2
    sta NdaHandle + 2
    jsr GetNdaRecord
    lda #0
    sta [NdaEntry]
    ldy #0

    ;; Copies the addresses of its routines, its period and its mask.
    NextWord:
    lda [NdaRecord],y
    iny
    iny
    sta [NdaEntry],y
    cpy #NDA_CODES_SIZE
    bcc NextWord
    ldy #NDA_WINDOW
    lda #0
    sta [NdaEntry],y
    iny
    iny
    sta [NdaEntry],y
    ldy #NDA_HANDLE
    lda NewNda
    sta [NdaEntry],y
    iny
    iny
    lda NewNda + 2
    sta [NdaEntry],y
    ldy #HANDLE_OWNER
    lda [NewNda],y

    ; Without a valid handle the ID is 0.
    pha
    pei (NewNda + 2)
    pei (NewNda)
    ldx #TOOL_CHECK_HANDLE
    jsl ToolDispatcher
    bcc HaveOwner
    lda #0
    sta NewSize,s

    ;; Keeps the ID.
    HaveOwner:
    pla
    ldy #NDA_OWNER
    sta [NdaEntry],y
    jsr UnlockNdaList
    ldx #0

    ;; Ends the call.
    Finish:
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return4::WithError

    ;; There is no memory. The list stays unlocked.
    Failed:
    tax
    bra Finish
.endproc

;; OpenNDA: opens a new desk accessory, or brings its window to the front if it is open.
;; Out: A = 0 or the error, carry = set for an error
.proc OpenNDA
    ;; The caller's number of the accessory, from 1.
    Number = $21

    ;; The caller's result: the offset of its entry in the list.
    Reference = $23

    jsr StartNdaCall
    jsr LockNdaList
    lda Number
    dec a
    cmp [NdaList]
    bcc Find
    brl NotFound

    ;; Finds the entry.
    Find:
    pha
    pha
    pha
    pea NDA_ENTRY_SIZE
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    plx
    clc
    adc #NDA_LIST_ENTRIES
    sta Reference
    clc
    adc NdaList
    sta NdaEntry
    lda NdaList + 2
    bcc HaveEntry
    inc a

    ;; Is it open?
    HaveEntry:
    sta NdaEntry + 2
    lda [NdaEntry]
    beq OpenIt
    ldy #NDA_WINDOW + 2
    lda [NdaEntry],y
    pha
    dey
    dey
    lda [NdaEntry],y
    pha
    ldx #TOOL_SELECT_WINDOW
    jsl ToolDispatcher
    bra Good

    ;; Calls its routine, which returns the window.
    OpenIt:
    jsr UseNdaResources
    pea 0
    pea 0
    jsl FIRMWARE_BANK + CallOpen
    lda 1,s
    ora 3,s
    bne Opened
    pla
    pla
    bra PutResources

    ;; Keeps the window, and the time for its runs.
    Opened:
    ldy #NDA_WINDOW
    pla
    sta [NdaEntry],y
    iny
    iny
    pla
    sta [NdaEntry],y
    lda #DESK_STARTED
    sta [NdaEntry]
    pha
    pha
    ldx #TOOL_GET_TICK
    jsl ToolDispatcher
    ldy #NDA_LAST_RUN
    pla
    sta [NdaEntry],y
    iny
    iny
    pla
    sta [NdaEntry],y

    ;; Takes the resources of before again.
    PutResources:
    jsr PutResourcesBack

    ;; There is no error.
    Good:
    ldx #0

    ;; Ends the call.
    Finish:
    phx
    jsr UnlockNdaList
    plx
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return2::WithError

    ;; There is no such accessory.
    NotFound:
    ldx #ERROR_ACCESSORY_NOT_FOUND
    bra Finish
.endproc

;; CloseNDA: closes a new desk accessory if it is open.
;; Out: A = 0, carry = clear
.proc CloseNDA
    ;; The caller's reference from <OpenNDA>.
    Reference = $21

    jsr StartNdaCall
    jsr LockNdaList
    lda NdaList
    clc
    adc Reference
    sta NdaEntry
    lda NdaList + 2
    bcc HaveEntry
    inc a

    ;; Is it open?
    HaveEntry:
    sta NdaEntry + 2
    lda [NdaEntry]
    beq Finish
    jsr CloseEntry

    ;; Ends the call.
    Finish:
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return2
.endproc

;; CloseNDAByWinPtr: closes the new desk accessory that has a window.
;; Out: A = 0 or the error, carry = set for an error
.proc CloseNDAByWinPtr
    ;; The caller's window.
    Window = $21

    jsr StartNdaCall
    jsr LockNdaList
    lda Window
    ldx Window + 2
    jsr FindByWindow
    bcc NotFound
    jsr CloseEntry
    ldx #0

    ;; Ends the call.
    Finish:
    phx
    jsr UnlockNdaList
    plx
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return4::WithError

    ;; No accessory has it.
    NotFound:
    ldx #ERROR_NOT_ACCESSORY_WINDOW
    bra Finish
.endproc

;; CloseAllNDAs: closes all new desk accessories that are open.
;; Out: A = 0, carry = clear
.proc CloseAllNDAs
    ;; The count of the accessories that have been looked at.
    Index = $01

    jsr StartNdaCall
    jsr LockNdaList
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
    lda [NdaEntry]
    beq StepEntry
    jsr CloseEntry

    ;; Goes on to the next one.
    StepEntry:
    lda NdaEntry
    clc
    adc #NDA_ENTRY_SIZE
    sta NdaEntry
    bcc CountUp
    inc NdaEntry + 2

    ;; Counts it.
    CountUp:
    lda Index,s
    inc a
    sta Index,s
    bra NextOne

    ;; All have been looked at.
    Finish:
    pla
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return0
.endproc

;; Calls the routine of an accessory that closes it.
;; In: NdaEntry = its entry
.proc CloseEntry
    jsr UseNdaResources
    jsl FIRMWARE_BANK + CallClose
    jsr PutResourcesBack
    ldy #NDA_WINDOW
    lda #0
    sta [NdaEntry],y
    iny
    iny
    sta [NdaEntry],y
    lda #0
    sta [NdaEntry]
    rts
.endproc

;; SystemTask: calls the front window's accessory for the cursor, and each open accessory and each item of the run
;; queue whose period is over.
;; Out: A = 0, carry = clear
.proc SystemTask
    ;; The count of the accessories that have been looked at.
    Index = $01

    ;; The tick, from the count that the interrupt keeps.
    Now = $05

    ;; The address of that count.
    Ticks = $11

    jsr StartNdaCall
    jsr LockNdaList
    jsr FindFront
    bcc GetTicks
    jsr UseNdaResources
    lda #NDA_ACTION_CURSOR
    jsl FIRMWARE_BANK + CallAction
    jsr PutResourcesBack

    ;; Reads the count of the ticks with interrupts off.
    GetTicks:
    ldy #NDA_LIST_TICKS
    lda [NdaList],y
    sta Ticks
    iny
    iny
    lda [NdaList],y
    sta Ticks + 2
    php
    sei
    lda [Ticks]
    sta Now
    ldy #2
    lda [Ticks],y
    sta Now + 2
    plp
    lda NdaList
    clc
    adc #NDA_LIST_ENTRIES
    sta NdaEntry
    lda NdaList + 2
    adc #0
    sta NdaEntry + 2
    pea 0

    ;; Is there another accessory, and is it open, with a period?
    NextOne:
    lda Index,s
    cmp [NdaList]
    bcs StartQueue
    lda [NdaEntry]
    beq StepEntry
    ldy #NDA_PERIOD
    lda [NdaEntry],y
    cmp #$FFFF
    beq StepEntry

    ; The ticks since the last run. Only the low word counts.
    lda Now
    sec
    ldy #NDA_LAST_RUN
    sbc [NdaEntry],y
    tax
    iny
    iny
    lda Now + 2
    sbc [NdaEntry],y
    bpl HaveTicks
    txa
    eor #$FFFF
    inc a
    tax

    ;; Is the period over?
    HaveTicks:
    txa
    ldy #NDA_PERIOD
    cmp [NdaEntry],y
    bcc StepEntry
    ldy #NDA_LAST_RUN
    lda Now
    sta [NdaEntry],y
    iny
    iny
    lda Now + 2
    sta [NdaEntry],y
    jsr UseNdaResources
    lda #NDA_ACTION_RUN
    jsl FIRMWARE_BANK + CallAction
    jsr PutResourcesBack

    ;; Goes on to the next one.
    StepEntry:
    lda NdaEntry
    clc
    adc #NDA_ENTRY_SIZE
    sta NdaEntry
    bcc CountUp
    inc NdaEntry + 2

    ;; Counts it.
    CountUp:
    pla
    inc a
    pha
    bra NextOne

    ;; The run queue has its first item in the list.
    StartQueue:
    pla
    ldy #NDA_LIST_RUN_QUEUE
    lda [NdaList],y
    sta NdaEntry
    iny
    iny
    lda [NdaList],y
    sta NdaEntry + 2

    ;; Is there another item?
    NextItem:
    lda NdaEntry
    bne CheckPeriod
    lda NdaEntry + 2
    beq Finish

    ;; Does it have a period?
    CheckPeriod:
    ldy #RUN_ITEM_PERIOD
    lda [NdaEntry],y
    cmp #$FFFF
    beq StepItem
    lda Now
    sec
    ldy #RUN_ITEM_LAST_RUN
    sbc [NdaEntry],y
    tax
    iny
    iny
    lda Now + 2
    sbc [NdaEntry],y
    bpl HaveItemTicks
    txa
    eor #$FFFF
    inc a
    tax

    ;; Is its period over?
    HaveItemTicks:
    txa
    ldy #RUN_ITEM_PERIOD
    cmp [NdaEntry],y
    bcc StepItem
    ldy #RUN_ITEM_LAST_RUN
    lda Now
    sta [NdaEntry],y
    iny
    iny
    lda Now + 2
    sta [NdaEntry],y
    ldy #RUN_ITEM_SIGNATURE
    lda [NdaEntry],y
    cmp #RUN_ITEM_MARK
    bne StepItem
    jsl FIRMWARE_BANK + CallRunItem

    ;; Goes on to the item after it.
    StepItem:
    lda [NdaEntry]
    tax
    ldy #RUN_ITEM_NEXT + 2
    lda [NdaEntry],y
    sta NdaEntry + 2
    stx NdaEntry
    bra NextItem

    ;; Ends the call.
    Finish:
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return0
.endproc

;; SystemClick: handles a click in the window of a new desk accessory.
;; Out: A = 0, carry = clear
.proc SystemClick
    ;; The part of the window, from <FindWindow>.
    Part = $21

    ;; The window.
    ClickedWindow = $23

    ;; The address of the event.
    ClickEvent = $27

    jsr StartNdaCall
    jsr LockNdaList
    lda Part
    and #$7FFF
    sec
    sbc #PART_CONTENT
    asl a
    tax
    jsr (SystemClickRoutines,x)
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return10
.endproc

;; The routine for each part of a window, from <PART_CONTENT>.
SystemClickRoutines:
    .word ClickContent
    .word ClickDrag
    .word ClickGrow
    .word ClickGoAway
    .word ClickZoom
    .word ClickContent
    .word ClickContent
    .word ClickContent
    .word ClickContent

;; Gives a click to the accessory of the front window, or brings the window to the front.
.proc ClickContent
    jsr GetFrontWindow
    cmp SystemClick::ClickedWindow
    bne SelectClickedWindow
    cpx SystemClick::ClickedWindow + 2
    bne SelectClickedWindow
    jsr FindByWindow
    bcc Finish
    jsr UseNdaResources
    lda #NDA_ACTION_EVENT
    ldx SystemClick::ClickEvent
    ldy SystemClick::ClickEvent + 2
    jsl FIRMWARE_BANK + CallAction
    jsr PutResourcesBack

    ;; Returns.
    Finish:
    rts
.endproc

;; Brings the window of the click to the front.
.proc SelectClickedWindow
    lda SystemClick::ClickedWindow + 2
    pha
    lda SystemClick::ClickedWindow
    pha
    ldx #TOOL_SELECT_WINDOW
    jsl ToolDispatcher
    rts
.endproc

;; Moves the window. It comes to the front first, unless the Apple key is down.
.proc ClickDrag
    ldy #EVENT_MODIFIERS
    lda [SystemClick::ClickEvent],y
    and #EVENT_COMMAND
    bne CheckButton
    jsr GetFrontWindow
    cmp SystemClick::ClickedWindow
    bne BringToFront
    cpx SystemClick::ClickedWindow + 2
    beq CheckButton

    ;; It isn't at the front.
    BringToFront:
    jsr SelectClickedWindow

    ;; Is the button still down?
    CheckButton:
    pha
    pea 0
    ldx #TOOL_STILL_DOWN
    jsl ToolDispatcher
    pla
    beq Finish
    pea 0
    ldy #EVENT_WHERE + 2
    lda [SystemClick::ClickEvent],y
    pha
    dey
    dey
    lda [SystemClick::ClickEvent],y
    pha
    pea 8
    pea 0
    pea 0
    lda SystemClick::ClickedWindow + 2
    pha
    lda SystemClick::ClickedWindow
    pha
    ldx #TOOL_DRAG_WINDOW
    jsl ToolDispatcher

    ;; Returns.
    Finish:
    rts
.endproc

;; Changes the window's size, or brings the window to the front.
.proc ClickGrow
    jsr GetFrontWindow
    cmp SystemClick::ClickedWindow
    bne SelectClickedWindow
    cpx SystemClick::ClickedWindow + 2
    bne SelectClickedWindow
    pha
    pha
    pea 20
    pea 10
    ldy #EVENT_WHERE + 2
    lda [SystemClick::ClickEvent],y
    pha
    dey
    dey
    lda [SystemClick::ClickEvent],y
    pha
    lda SystemClick::ClickedWindow + 2
    pha
    lda SystemClick::ClickedWindow
    pha
    ldx #TOOL_GROW_WINDOW
    jsl ToolDispatcher
    lda SystemClick::ClickedWindow + 2
    pha
    lda SystemClick::ClickedWindow
    pha
    ldx #TOOL_SIZE_WINDOW
    jsl ToolDispatcher
    rts
.endproc

;; Closes the accessory, if the button comes up in the close box.
.proc ClickGoAway
    pha
    ldy #EVENT_WHERE + 2
    lda [SystemClick::ClickEvent],y
    pha
    dey
    dey
    lda [SystemClick::ClickEvent],y
    pha
    lda SystemClick::ClickedWindow + 2
    pha
    lda SystemClick::ClickedWindow
    pha
    ldx #TOOL_TRACK_GO_AWAY
    jsl ToolDispatcher
    pla
    beq Finish
    lda SystemClick::ClickedWindow
    ldx SystemClick::ClickedWindow + 2
    jsr FindByWindow
    bcc Finish
    jsr CloseEntry

    ;; Returns.
    Finish:
    rts
.endproc

;; Zooms the window, if the button comes up in the zoom box.
.proc ClickZoom
    pea 0
    ldy #EVENT_WHERE + 2
    lda [SystemClick::ClickEvent],y
    pha
    dey
    dey
    lda [SystemClick::ClickEvent],y
    pha
    lda SystemClick::ClickedWindow + 2
    pha
    lda SystemClick::ClickedWindow
    pha
    ldx #TOOL_TRACK_ZOOM
    jsl ToolDispatcher
    pla
    beq Finish
    lda SystemClick::ClickedWindow + 2
    pha
    lda SystemClick::ClickedWindow
    pha
    ldx #TOOL_ZOOM_WINDOW
    jsl ToolDispatcher

    ;; Returns.
    Finish:
    rts
.endproc

;; SystemEdit: gives a command of the Edit menu to the front window's accessory.
;; Out: A = 0, carry = clear
.proc SystemEdit
    ;; The caller's code: 1 for undo, and then cut, copy, paste and clear.
    EditCommand = $21

    ;; The caller's result: what the accessory gives, or 0 without one.
    Used = $23

    jsr StartNdaCall
    jsr LockNdaList
    stz Used
    jsr GetFrontWindow
    jsr FindByWindow
    bcc Finish
    jsr UseNdaResources
    lda EditCommand
    clc
    adc #NDA_ACTION_EDIT
    jsl FIRMWARE_BANK + CallAction
    sta Used
    jsr PutResourcesBack

    ;; Ends the call.
    Finish:
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return2
.endproc

;; FixAppleMenu: puts the names of the new desk accessories in a menu, after its items. Each name gets the accessory's
;; number, from 1, after its `H`, which is the item's number.
;; Out: A = 0, carry = clear
;; Entry:
;;   Fail = ends in <SysFailMgr>
.proc FixAppleMenu
    ;; The count of the accessories that are in it.
    Index = $01

    ;; The caller's number of the menu.
    MenuNumber = $21

    jsr StartNdaCall
    jsr LockNdaList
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
    pea 0

    ;; Is there another?
    NextOne:
    lda Index,s
    cmp [NdaList]
    bcc GetName
    brl Finish

    ;; Gets the text of its item.
    GetName:
    ldy #NDA_HANDLE
    lda [NdaEntry],y
    sta NdaHandle
    iny
    iny
    lda [NdaEntry],y
    sta NdaHandle + 2
    jsr GetNdaRecord
    lda NdaRecord
    clc
    adc #NDA_RECORD_NAME
    sta NdaRecord
    bcc FindMark
    inc NdaRecord + 2

    ;; Looks for the backslash before its settings.
    FindMark:
    sep #%00100000
    .a8
    ldy #1

    ;; Is this it?
    NextCharacter:
    lda [NdaRecord],y
    cmp #'\'
    beq AfterMark
    iny
    cpy #$FF
    bcc NextCharacter
    bra Fail

    ;; Goes on after it.
    AfterMark:
    iny

    ;; Is this the `H` of a number?
    NextSetting:
    lda [NdaRecord],y
    cmp #'H'
    beq HavePlace
    cmp #'h'
    beq HavePlace
    iny
    cpy #$FF
    bcc NextSetting
    bra Fail

    ;; Puts the number there, and adds the item at the menu's end.
    HavePlace:
    rep #%00100000
    .a16
    iny
    lda Index,s
    inc a
    sta [NdaRecord],y
    lda NdaRecord + 2
    pha
    lda NdaRecord
    pha
    pea $FFFF
    lda MenuNumber
    pha
    ldx #TOOL_INSERT_M_ITEM
    jsl ToolDispatcher
    lda NdaEntry
    clc
    adc #NDA_ENTRY_SIZE
    sta NdaEntry
    bcc CountUp
    inc NdaEntry + 2

    ;; Counts it.
    CountUp:
    lda Index,s
    inc a
    sta Index,s
    bra NextOne

    ;; Ends the call.
    Finish:
    pla
    jsr UnlockNdaList
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return2

    ;; A name has no `H`, or <DeskBootInit> got no memory.
    Fail:
    rep #%00110000
    lda #ERROR_BAD_ACCESSORY_NAME
    and #$00FF
    ora #DESK_MANAGER_TOOLS << 8
    pha
    pea 0
    pea 0
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher
.endproc

;; GetNumNDAs: gives the count of the new desk accessories. It leaves the list locked.
;; Out: A = 0, carry = clear
.proc GetNumNDAs
    ;; The caller's result.
    Count = $21

    jsr StartNdaCall
    jsr LockNdaList
    lda [NdaList]
    sta Count
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return0
.endproc

;; Locks the list, or another handle in <NdaListHandle>.
;; Out: NdaList = the address
.proc LockNdaList
    ldy #HANDLE_ATTRIBUTES
    lda [NdaListHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [NdaListHandle],y
    dey
    dey
    lda [NdaListHandle],y
    sta NdaList + 2
    lda [NdaListHandle]
    sta NdaList
    rts
.endproc

;; Unlocks what <LockNdaList> locked.
.proc UnlockNdaList
    ldy #HANDLE_ATTRIBUTES
    lda [NdaListHandle],y
    and #~ATTRIBUTE_LOCKED & $FFFF
    sta [NdaListHandle],y
    rts
.endproc

;; Gets an accessory's address.
;; In: NdaHandle = its handle
;; Out: NdaRecord = the address
.proc GetNdaRecord
    ldy #HANDLE_ADDRESS + 2
    lda [NdaHandle],y
    sta NdaRecord + 2
    lda [NdaHandle]
    sta NdaRecord
    rts
.endproc

;; Finds the accessory that has a window.
;; In: A = the low word of the window, X = its high word
;; Out: carry = set if there is one, NdaEntry = its entry
.proc FindByWindow
    ;; The window.
    Wanted = $01

    phx
    pha
    ldy #NDA_LIST_ENTRIES
    ldx #1

    ;; Is there another accessory?
    NextOne:
    txa
    cmp [NdaList]
    beq Compare
    bcs NotFound

    ;; Is it this one's window?
    Compare:
    tya
    clc
    adc #NDA_WINDOW
    tay
    lda [NdaList],y
    iny
    iny
    cmp Wanted,s
    bne StepEntry
    lda [NdaList],y
    cmp Wanted + 2,s
    beq Found

    ;; Y is at the window's high word.
    StepEntry:
    tya
    clc
    adc #NDA_ENTRY_SIZE - NDA_WINDOW - 2
    tay
    inx
    bra NextOne

    ;; Gets the entry's address.
    Found:
    pla
    pla
    tya
    sec
    sbc #NDA_WINDOW + 2
    sta NdaWork
    stz NdaWork + 2
    lda NdaList
    clc
    adc NdaWork
    sta NdaEntry
    lda NdaList + 2
    adc NdaWork + 2
    sta NdaEntry + 2
    sec
    rts

    ;; There is none.
    NotFound:
    pla
    pla
    clc
    rts
.endproc

;; Finds the accessory of the front window.
;; Out: carry = set if there is one, NdaEntry = its entry
.proc FindFront
    jsr GetFrontWindow
    tay
    bne FindByWindow
    txy
    bne FindByWindow
    clc
    rts
.endproc

;; Makes an accessory the current resource application, if the Resource Manager is started. The one of before goes on
;; the stack, for <PutResourcesBack>.
;; In: NdaEntry = the accessory's entry
.proc UseNdaResources
    plx
    pha
    phx
    pea 0
    ldx #TOOL_RESOURCE_STATUS
    jsl ToolDispatcher
    pla
    bcs Finish
    beq Finish
    pha
    ldx #TOOL_GET_CUR_RESOURCE_APP
    jsl ToolDispatcher
    pla
    sta 3,s
    ldy #NDA_OWNER
    lda [NdaEntry],y
    pha
    ldx #TOOL_SET_CUR_RESOURCE_APP
    jsl ToolDispatcher

    ;; Returns.
    Finish:
    rts
.endproc

;; Takes the resource application from the stack that <UseNdaResources> left there.
.proc PutResourcesBack
    plx
    pla
    phx
    pha
    pea 0
    ldx #TOOL_RESOURCE_STATUS
    jsl ToolDispatcher
    pla
    plx
    tay
    bcs Finish
    beq Finish
    phx
    ldx #TOOL_SET_CUR_RESOURCE_APP
    jsl ToolDispatcher

    ;; Returns.
    Finish:
    rts
.endproc

;; Calls the routine of an accessory that opens it, whose own rtl returns to the caller. It puts the window's address in
;; the 4 bytes that the caller has on the stack for it.
;; The routine gets A, X and Y as they are.
;; In: NdaEntry = the accessory's entry
;; Entry:
;;   GoThere = calls the routine whose address ends at the place in Y, with A, a byte, A and Y pushed
.proc CallOpen
    pha
    phb
    pha
    phy
    ldy #NDA_OPEN_CODE + 1

    ;; The address less one goes under A and Y, for the rtl.
    GoThere:
    lda [NdaEntry],y
    sta 6,s
    dey
    lda [NdaEntry],y
    dec a
    sta 5,s
    ply
    pla
    rtl
.endproc

;; Calls the routine of an accessory that closes it, whose own rtl returns to the caller.
;; In: NdaEntry = the accessory's entry
.proc CallClose
    pha
    phb
    pha
    phy
    ldy #NDA_CLOSE_CODE + 1
    bra CallOpen::GoThere
.endproc

;; Calls the routine of an accessory for the Desk Manager's start or end, whose own rtl returns to the caller.
;; In: A = 0 for the end, NdaEntry = the accessory's entry
.proc CallInit
    pha
    phb
    pha
    phy
    ldy #NDA_INIT_CODE + 1
    bra CallOpen::GoThere
.endproc

;; Calls the routine of an accessory for an action, whose own rtl returns to the caller.
;; In: A = the action, X, Y = what it takes, NdaEntry = the accessory's entry
.proc CallAction
    pha
    phb
    pha
    phy
    ldy #NDA_ACTION_CODE + 1
    bra CallOpen::GoThere
.endproc

;; Starts a function: makes the system busy, and gets a direct page on the stack, whose bytes from $15 on are the work
;; area, the caller's direct page and the return addresses.
;; In: A, Y = the tool set's work area
;; Out: D = the direct page, B = this bank
.proc StartNdaCall
    plx
    phd
    phy
    pha
    tsc
    sec
    sbc #$14
    tcs
    tcd
    phb
    phk
    plb
    jsl IncrementBusyVector
    phx
    rts
.endproc

;; Ends what <StartNdaCall> began.
;; Keeps: X
.proc EndNdaCall
    ply
    plb
    tsc
    clc
    adc #$14 + 4
    tcs
    pld
    phy
    jsl DecrementBusyVector
    rts
.endproc

;; AddToRunQ: adds an item to the run queue. It leaves the list locked.
;; Out: A = 0 or the error, carry = set for an error
.proc AddToRunQ
    ;; The caller's address of the item.
    Item = $21

    jsr StartNdaCall
    jsr LockNdaList
    pei (Item + 2)
    pei (Item)
    lda NdaList
    clc
    adc #NDA_LIST_RUN_QUEUE
    tax
    lda NdaList + 2
    adc #0
    pha
    phx
    ldx #TOOL_ADD_TO_QUEUE
    jsl ToolDispatcher
    tax
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return4::WithError
.endproc

;; RemoveFromRunQ: takes an item out of the run queue. It leaves the list locked.
;; Out: A = 0 or the error, carry = set for an error
.proc RemoveFromRunQ
    ;; The caller's address of the item.
    Item = $21

    jsr StartNdaCall
    jsr LockNdaList
    pei (Item + 2)
    pei (Item)
    lda NdaList
    clc
    adc #NDA_LIST_RUN_QUEUE
    tax
    lda NdaList + 2
    adc #0
    pha
    phx
    ldx #TOOL_DELETE_FROM_QUEUE
    jsl ToolDispatcher
    tax
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return4::WithError
.endproc

;; Runs an item of the run queue, whose own rtl returns to the caller.
;; In: NdaEntry = the item
.proc CallRunItem
    pha
    phb
    pha
    phy
    lda NdaEntry + 1
    sta 6,s
    lda #RUN_ITEM_CODE
    clc
    adc NdaEntry
    dec a
    sta 5,s
    ply
    pla
    rtl
.endproc

;; RemoveNDA: takes a new desk accessory out of the list, but leaves its memory alone.
;;
;; A bug of Apple's: it doesn't move its own place in the list as it moves the entries down, so with two or more
;; accessories after this one, the first of them comes twice and the last one is lost.
;; Out: A = 0 or the error, carry = set for an error
.proc RemoveNDA
    ;; The list's new size.
    NewSize = $01

    ;; The caller's handle of the accessory.
    OldNda = $21

    jsr StartNdaCall
    jsr LockNdaList
    lda #NDA_LIST_ENTRIES
    clc
    adc NdaList
    sta NdaEntry
    lda NdaList + 2
    adc #0
    sta NdaEntry + 2
    lda [NdaList]
    pha

    ;; Is there another accessory?
    NextOne:
    pla
    beq NotFound
    dec a
    pha
    ldy #NDA_HANDLE
    lda OldNda
    cmp [NdaEntry],y
    bne StepEntry
    iny
    iny
    lda OldNda + 2
    cmp [NdaEntry],y
    bne StepEntry
    bra Found

    ;; It isn't this one.
    StepEntry:
    lda NdaEntry
    clc
    adc #NDA_ENTRY_SIZE
    sta NdaEntry
    lda NdaEntry + 2
    adc #0
    sta NdaEntry + 2
    bra NextOne

    ;; Counts it out.
    Found:
    lda [NdaList]
    dec a
    sta [NdaList]

    ;; Moves the entry after it down, once for each one that follows.
    MoveNext:
    pla
    beq Shorten
    dec a
    pha
    ldx #NDA_ENTRY_SIZE - 2
    ldy #2 * NDA_ENTRY_SIZE - 2

    ;; Copies a word.
    NextWord:
    lda [NdaEntry],y
    phy
    phx
    ply
    sta [NdaEntry],y
    ply
    dey
    dey
    dex
    dex
    cpx #$FFFE
    bne NextWord
    bra MoveNext

    ;; It isn't in the list, which stays locked.
    NotFound:
    ldx #ERROR_ACCESSORY_NOT_FOUND
    bra Finish

    ;; Makes the list shorter by an entry.
    Shorten:
    pha
    pha
    lda [NdaList]
    pha
    pea NDA_ENTRY_SIZE
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    lda NewSize,s
    clc
    adc #NDA_LIST_ENTRIES
    sta NewSize,s
    lda NewSize + 2,s
    adc #0
    sta NewSize + 2,s
    jsr UnlockNdaList
    pei (NdaListHandle + 2)
    pei (NdaListHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Failed
    ldx #0

    ;; Ends the call.
    Finish:
    jsr EndNdaCall
    jml FIRMWARE_BANK + Return4::WithError

    ;; X has the error.
    Failed:
    tax
    bra Finish
.endproc

;; Gets the front window.
;; Out: A = the low word of it, X = its high word
.proc GetFrontWindow
    pha
    pha
    ldx #TOOL_FRONT_WINDOW
    jsl ToolDispatcher
    pla
    plx
    rts
.endproc
