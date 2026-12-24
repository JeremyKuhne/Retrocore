; retrocore: style=strict
;; The Miscellaneous Tools' calls for the IDs of the memory's owners, the interrupts and the firmware ($9D52-$A0EF).

.if ROM_VERSION = 0
.include "IdentifiersRom00.asm"
.else
;; GetNewID: makes a new ID of a type: the first number from 1 to 255 that no ID of the type has.
;;
;; The IDs are words in a block that grows by one for each. The number is in the low byte, and the type in bits 15-12.
;; Bits 11-8 are the program's, and don't count for the comparison. A bug of Apple's: with one ID in the table it is
;; not compared at all, so the new one can be the same. In ROM 03, whose table is empty at first, the first ID also goes
;; to the word after the table, and the second one takes its place.
;;
;; ROM 03 gives no IDs of the types of the tool sets, the System Loader and the Tool Locator.
;; Out: A = 0 or the error, carry = set for an error
.proc GetNewID
    ;; The table's address.
    Table = $01

    ;; The place of the last ID in the table.
    Last = $05

    ;; The ID to look for.
    Id = $07

    ;; The bytes of the table that the search has not matched yet.
    Left = $09

    ;; The caller's type, and the bits of its own.
    Tag = $14

    ;; The caller's result.
    Result = $16

.if ROM_VERSION = 3
    lda 7,s
    and #ID_TYPE
    cmp #ID_TYPE_TOOL_SET
    beq BadType
    cmp #ID_TYPE_SYSTEM_LOADER
    beq BadType
    cmp #ID_TYPE_TOOL_LOCATOR
    bne MakeRoom

    ;; A program can't get an ID of these types.
    BadType:
    ldx #ERROR_BAD_PARAMETER
    jmp Return2::WithError

    ;; Makes the table longer by an ID.
    MakeRoom:
    phd
    phb
    lda #0
    pha
    pha
    pha
    pha
    pha
    tsc
    tcd
    jsr GetIdTableSize
    sta Last
    sta Left
    inc a
    inc a
    jsr SetIdTableSize
.else
    phd
    phb
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    pea 0
    pea 0
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    plx
    stx Last
    stx Left
    inx
    inx
    pla
    lda IdTableHandle + 2
    tay
    phy
    lda IdTableHandle
    pha
    pea 0
    phx
    phy
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
.endif
    jsr FindIdTable
    stx Table
    sty Table + 2
    ldy Last
    beq CheckType
    dey
    dey
    sty Last

    ;; Starts with number 1.
    CheckType:
    lda Tag
    and #ID_TYPE
    inc a
    sta Id
    and #ID_TYPE
    bne LookForId
    ldx #ERROR_BAD_PARAMETER
    bra Finish

    ;; Looks for the ID from the table's end.
    LookForId:
    lda Tag
    and #ID_AUXILIARY
    sta Tag
    cpy #0
    beq HaveId

    ;; Compares an ID.
    NextEntry:
    lda [Table],y
    and #~ID_AUXILIARY & $FFFF
    cmp Id
    beq NextNumber
    cpy #0
    beq HaveId
    dey
    dey
    bra NextEntry

    ;; The number is taken, so the search starts again with the next one.
    NextNumber:
    inc Id
    ldy Last
    dec Left
    dec Left
    bne NextEntry

    ;; Adds the ID to the table.
    HaveId:
    lda Id
    ora Tag
    sta Result
    ldy Last
    iny
    iny
    sta [Table],y
    ldx #0

    ; All 255 numbers of the type are taken.
    and #ID_NUMBER
    bne Finish
    ldx #ERROR_NO_ID

    ;; Ends with the error in X, or 0.
    Finish:
.if ROM_VERSION != 3
    phx
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    plx
.endif
    pla
    pla
    pla
    pla
    pla
    plb
    pld
    cpx #0
    bne Failed
    jmp Return2

    ;; Makes the table smaller again.
    Failed:
    phx
.if ROM_VERSION = 3
    jsr GetIdTableSize
    dec a
    dec a
    jsr SetIdTableSize
.else
    pea 0
    pea 0
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    sec
    lda 1,s
    sbc #ID_SIZE
    sta 1,s
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
.endif
    plx
    jmp Return2::WithError
.endproc

;; DeleteID: takes an ID out of the table, the first with the parameter's type and number. An ID that is not there is
;; no error.
;;
;; The guide has it delete all IDs with that type and number.
;; Out: A = 0, carry = clear
.proc DeleteID
    ;; The table's address.
    Table = $01

    ;; The table's bytes.
    Size = $05

    ;; 1 when the ID was there, and then the bytes to take off.
    Found = $07

    ;; The ID.
    Tag = $12

    phd
    phb
.if ROM_VERSION = 3
    lda #0
    pha
    pha
    pha
    pha
.else
    pea 0
    pea 0
    pea 0
    pea 0
.endif
    tsc
    tcd
    lda Tag
    and #~ID_AUXILIARY & $FFFF
    sta Tag
.if ROM_VERSION = 3
    jsr GetIdTableSize
    sta Size
.else
    lda IdTableHandle + 2
    tay
    phy
    lda IdTableHandle
    pha
    phy
    pha
    pea 0
    pea 0
    phy
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    sta Size
    pla
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
.endif
    jsr FindIdTable
    stx Table
    sty Table + 2
    lda Size
    beq SetSize
    ldy #0

    ;; Compares an ID.
    NextEntry:
    lda [Table],y
    and #~ID_AUXILIARY & $FFFF
    cmp Tag
    beq HaveId
    iny
    iny
    cpy Size
    bne NextEntry
    beq SetSize

    ;; Moves the IDs after it down.
    HaveId:
    inc Found

    ;; Moves an ID. The last move reads the word after the table.
    NextMove:
    cpy Size
    beq SetSize
    iny
    iny
    lda [Table],y
    dey
    dey
    sta [Table],y
    iny
    iny
    bra NextMove

    ;; Makes the table smaller.
    SetSize:
    asl Found
.if ROM_VERSION = 3
    jsr GetIdTableSize
    sec
    sbc Found
    jsr SetIdTableSize
.else
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    pea 0
    pea 0
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    sec
    lda 1,s
    sbc Found
    sta 1,s
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
.endif
    pla
    pla
    pla
    pla
    plb
    jmp Return2::PullPage
.endproc

;; StatusID: asks whether an ID is in the table.
;; Out: A = 0 or <ERROR_NO_ID>, carry = set for an error
.proc StatusID
    ;; The table's address.
    Table = $01

    ;; The table's bytes, and 0 when the ID is not there.
    Size = $05

    ;; The ID.
    Tag = $10

    phd
    phb
.if ROM_VERSION = 3
    lda #0
    pha
    pha
    pha
    tsc
    tcd
    jsr GetIdTableSize
    sta Size
.else
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    pea 0
    pea 0
    lda IdTableHandle + 2
    tay
    phy
    lda IdTableHandle
    pha
    phy
    pha
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    sta Size
    pla
.endif
    jsr FindIdTable
    stx Table
    sty Table + 2
    lda Tag
    and #~ID_AUXILIARY & $FFFF
    sta Tag
    ldy #0

    ;; Compares an ID.
    NextEntry:
    cpy Size
    beq NotThere
    lda [Table],y
    and #~ID_AUXILIARY & $FFFF
    cmp Tag
    beq Finish
    iny
    iny
    bra NextEntry

    ;; The ID is not in the table.
    NotThere:
    stz Size

    ;; Unlocks the table, which ROM 03 never locks.
    Finish:
.if ROM_VERSION != 3
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
.endif
    pla
    pla
    pla
    plb
    cmp #0
    beq Failed
    jmp Return2::PullPage

    ;; Ends with the error.
    Failed:
    ldx #ERROR_NO_ID
    jmp Return2::PullPageWithError
.endproc
.endif

;; IntSource: turns a source of interrupts on or off.
;; Out: A = 0 or the error, carry = set for an error
.proc IntSource
    lda 7,s
    asl a
    tax
    cpx #INTERRUPT_SWITCH_COUNT * 2
    bcs Failed
    pea Back - 1
    lda FIRMWARE_BANK + InterruptSwitches,x
    pha
    sep #%00110000
    .a8
    .i8
    rts

    ;; The routine comes back here, with the carry set for an error.
    Back:
    rep #%00110000
    .a16
    .i16
    bcs Failed
    jmp Return2

    ;; There is no such source.
    Failed:
    ldx #ERROR_BAD_PARAMETER
    jmp Return2::WithError
.endproc

;; The routines of <IntSource>, their addresses less one.
InterruptSwitches:
    .word KeyboardOn - 1
    .word KeyboardOff - 1
    .word VerticalBlankOn - 1
    .word VerticalBlankOff - 1
    .word QuarterSecondOn - 1
    .word QuarterSecondOff - 1
    .word SecondOn - 1
    .word SecondOff - 1
    .word NoSwitch1 - 1
    .word NoSwitch2 - 1
    .word AdbOn - 1
    .word AdbOff - 1
    .word ScanLineOn - 1
    .word ScanLineOff - 1
    .word ExternalOn - 1
    .word ExternalOff - 1

;; Turns the keyboard's interrupt on. The hardware has none, so <KeyboardTask> looks at the keyboard at every vertical
;; blanking, whose interrupt this turns on too, but for ROM 00's bug: that returns before it does. A second call finds
;; the task in the list, which is no error here.
;; Out: carry = clear
.proc KeyboardOn
    .a8
    .i8
    lda #KEYBOARD_INTERRUPTS_ON
    sta KeyboardInterrupts
    rep #%00110000
    .a16
    .i16
    lda #1
    sta KeyboardHeartBeat + 4
    lda #HEARTBEAT_SIGNATURE
    sta KeyboardHeartBeat + 6
    lda #KeyboardTask
    pha
    xba
    and #$FF00
    ora #JML_OPCODE
    sta KeyboardHeartBeat + 8
    pla
    and #$FF00
    ora #FIRMWARE_BANK >> 16
    xba
    sta KeyboardHeartBeat + 10
    pea KeyboardHeartBeat >> 16
    pea KeyboardHeartBeat & $FFFF
    ldx #TOOL_SET_HEART_BEAT
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    clc
.if ROM_VERSION = 0
    rts
.else
    bra VerticalBlankOn
.endif
.endproc
.a16
.i16

;; The heartbeat task that makes the keyboard interrupt: goes to <KeyboardVector> when a key is waiting, and runs
;; again at the next tick.
.proc KeyboardTask
    .a8
    .i8
    lda #1
    sta KeyboardHeartBeat + 4
    lda l:Keyboard
    bpl Finish
    jml KeyboardVector

    ;; There is no key.
    Finish:
    rtl
.endproc
.a16
.i16

;; Turns the keyboard's interrupt off. The one of vertical blanking stays on in ROM 00 and ROM 01. In ROM 03
;; <DelHeartBeat> turns it off when nothing else needs it. Without the task in the list, <IntSource> gives an error.
;; Out: carry = set for an error
.proc KeyboardOff
    .a8
    .i8
    lda #0
    sta KeyboardInterrupts
    rep #%00110000
    .a16
    .i16
    pea KeyboardHeartBeat >> 16
    pea KeyboardHeartBeat & $FFFF
    ldx #TOOL_DEL_HEART_BEAT
    jsl ToolDispatcher
    rts
.endproc

;; Turns the interrupt of vertical blanking on.
.proc VerticalBlankOn
    .a8
    .i8
    lda l:MegaInterruptEnable
    ora #MEGA_VERTICAL_BLANK
    sta l:MegaInterruptEnable
    rts
.endproc
.a16
.i16

;; Turns the interrupt of vertical blanking off.
.proc VerticalBlankOff
    .a8
    .i8
    lda l:MegaInterruptEnable
    and #~MEGA_VERTICAL_BLANK & $FF
    sta l:MegaInterruptEnable
    rts
.endproc
.a16
.i16

;; Turns the quarter-second timer's interrupt on.
.proc QuarterSecondOn
    .a8
    .i8
    lda l:MegaInterruptEnable
    ora #MEGA_QUARTER_SECOND
    sta l:MegaInterruptEnable
    rts
.endproc
.a16
.i16

;; Turns the quarter-second timer's interrupt off.
.proc QuarterSecondOff
    .a8
    .i8
    lda l:MegaInterruptEnable
    and #~MEGA_QUARTER_SECOND & $FF
    sta l:MegaInterruptEnable
    rts
.endproc
.a16
.i16

;; Turns the interrupt of the clock's second on.
.proc SecondOn
    .a8
    .i8
    lda l:VgcInterrupts
    ora #VGC_SECOND_ENABLE
    sta l:VgcInterrupts
    rts
.endproc
.a16
.i16

;; Turns the interrupt of the clock's second off.
.proc SecondOff
    .a8
    .i8
    lda l:VgcInterrupts
    and #~VGC_SECOND_ENABLE & $FF
    sta l:VgcInterrupts
    rts
.endproc
.a16
.i16

;; Turns the scan line interrupt on.
.proc ScanLineOn
    .a8
    .i8
    lda l:VgcInterrupts
    ora #VGC_SCAN_LINE_ENABLE
    sta l:VgcInterrupts
    rts
.endproc
.a16
.i16

;; Turns the scan line interrupt off.
.proc ScanLineOff
    .a8
    .i8
    lda l:VgcInterrupts
    and #~VGC_SCAN_LINE_ENABLE & $FF
    sta l:VgcInterrupts
    rts
.endproc
.a16
.i16

;; Turns the video chip's external interrupt on.
.proc ExternalOn
    .a8
    .i8
    lda l:VgcInterrupts
    ora #VGC_EXTERNAL_ENABLE
    sta l:VgcInterrupts
    rts
.endproc
.a16
.i16

;; Turns the video chip's external interrupt off.
.proc ExternalOff
    .a8
    .i8
    lda l:VgcInterrupts
    and #~VGC_EXTERNAL_ENABLE & $FF
    sta l:VgcInterrupts
    rts
.endproc
.a16
.i16

;; Does nothing, for source 8, which Apple reserves.
.proc NoSwitch1
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; Does nothing, for source 9, which Apple reserves.
.proc NoSwitch2
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; Turns the interrupt of the Apple Desktop Bus's data on.
.proc AdbOn
    .a8
    .i8
    lda l:KeyboardMouseStatus
    ora #ADB_DATA_INTERRUPT
    sta l:KeyboardMouseStatus
    rts
.endproc
.a16
.i16

;; Turns the interrupt of the Apple Desktop Bus's data off.
.proc AdbOff
    .a8
    .i8
    lda l:KeyboardMouseStatus
    and #~ADB_DATA_INTERRUPT & $FF
    sta l:KeyboardMouseStatus
    rts
.endproc
.a16
.i16

;; GetTick: gives the count of vertical blankings that the heartbeat has handled.
;; Out: A = 0, carry = clear
.proc GetTick
    php
    sei
    lda TickCounter
    sta 8,s
    lda TickCounter + 2
    sta 10,s
    plp
    jmp Return0
.endproc

;; FWEntry: calls a routine in bank $00 in emulation mode, with A, X and Y from the caller, and gives what it leaves
;; in them and its flags. ROM 03 tells the Slot Arbiter first whether the routine is in a slot's page, and has it put
;; the slots back after it.
;; Out: A = 0, carry = clear
.proc FWEntry
    ;; The routine's address.
    Address = $09

    ;; The routine's Y.
    InY = $0B

    ;; The routine's X.
    InX = $0D

    ;; The routine's A.
    InA = $0F

    ;; What the routine leaves in Y.
    OutY = $11

    ;; What it leaves in X.
    OutX = $13

    ;; What it leaves in A.
    OutA = $15

    ;; Its flags, in the high byte, and in ROM 00 in the low one.
    OutFlags = $17

    phd
    tsc
    tcd
    lda Address
.if ROM_VERSION = 3
    ; Is the routine in $C000-$C7FE, where the pages of the slots are?
    cmp #SLOT_ROM_START
    bcc NotInSlot
    cmp #SLOT_ROM_START + $07FF
    bcs NotInSlot
    lda #SLOTS_FOR_ROUTINE
    jsl SlotArbiterVector
    phx
    bra CallIt

    ;; The routine doesn't depend on a slot.
    NotInSlot:
    lda #SLOTS_NO_DEPENDENCE
    jsl SlotArbiterVector
    phx

    ;; The slots as they were are on the stack.
    CallIt:
    lda Address
.endif
    dec a
    pea Back - 1
    pha
    ldy InY
    ldx InX
    lda InA
    brl RunEmulation

    ;; The routine comes back here.
    Back:
    php
    and #$FF
    sta OutA
    stx OutX
    sty OutY
    lda 1,s
.if ROM_VERSION = 0

    ; A bug of Apple's: the flags belong in the high byte.
    and #$FF
.else
    and #PROGRAM_FLAGS
    xba
.endif
    sta OutFlags
    rep #%00100000
.if ROM_VERSION = 3
    plp
    plx
    php
    lda #SLOTS_BACK
    jsl SlotArbiterVector
.endif
    plp
    jmp Return8::PullPage
.endproc
