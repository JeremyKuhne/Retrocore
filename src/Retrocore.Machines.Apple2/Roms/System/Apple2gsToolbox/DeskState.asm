; retrocore: style=strict
;; The Desk Manager's calls that keep the program's state while the accessories' menu shows, and <SystemEvent>
;; ($AFCB-$B4E3).

;; SaveAll: keeps the state of the program and sets up the text screen. Only the Desk Manager calls it.
;;
;; The code can keep two copies of some of the firmware's memory, and <KeptCopy> says which one to use, but it is
;; always 0 here. The room for the second one is not all free.
;; Out: A = 0, carry = clear, B = 0, D = 0
.proc SaveAll
.if ROM_VERSION = 3
    ; No mouse has been found yet, so <PutMouseBack> does nothing if the menu ends early.
    lda #0
    sta KeptMouseMode
.endif
    sep #%00110000
    .a8
    .i8
    phb
    pla
    sta KeptBank
    lda #BANK_E0 >> 16
    pha
    plb
    lda #0
    sta a:KeptCopy
    lda a:StateRegister
    sta a:KeptState
    lda #STATE_LANGUAGE_CARD_ROM | STATE_BANK_2
    sta a:StateRegister
    phb
    lda a:KeptCopy
    rep #%00110000
    .a16
    .i16
    bpl KeepInterrupts
    jmp BadCopy

    ;; Keeps what the interrupt handler has.
    KeepInterrupts:
    beq FirstInterrupts
    ldx #InterruptsSeen & $FFFF
    ldy #KeptInterrupts & $FFFF
    bra CopyInterrupts

    ;; The copy for 0.
    FirstInterrupts:
    ldx #InterruptsSeen & $FFFF
    ldy #KeptInterrupts0 & $FFFF

    ;; Copies it.
    CopyInterrupts:
    lda #KEPT_INTERRUPTS_SIZE - 1
    mvn BANK_E1 >> 16, BANK_E0 >> 16
    sep #%00110000
    .a8
    .i8
    ldy a:KeptCopy
    lda VerticalBlankForUser
    sta a:KeptUserBlank,y
    rep #%00110000
    .a16
    .i16
    tya
    beq FirstRegisters
    ldx #BreakVariables & $FFFF
    ldy #KeptRegisters & $FFFF
    bra CopyRegisters

    ;; The copy for 0.
    FirstRegisters:
    ldx #BreakVariables & $FFFF
    ldy #KeptRegisters0 & $FFFF

    ;; Copies the registers of the program that the interrupt stopped.
    CopyRegisters:
    lda #KEPT_REGISTERS_SIZE - 1
    mvn BANK_E1 >> 16, BANK_E0 >> 16
    plb
    phd
    pla
    sta a:KeptDirect
    lda #0
    pha
    pld
    sep #%00110000
    .a8
    .i8
    lda Store80State
    sta a:Kept80Store
    lda VideoMode
    sta a:KeptVideoMode
    rep #%00110000
    .a16
    .i16

    ; The text and mixed modes, then page two and hi-res, and then the characters and 80 columns.
    lda TextState
    sta a:KeptDisplay
    lda Page2State
    sta a:KeptDisplay + 2
    lda AlternateCharactersState
    sta a:KeptDisplay + 4
    jsr KeepScreen
    ldx #0
    ldy #KeptZeroPage & $FFFF
    lda #256 - 1
    mvn 0, BANK_E0 >> 16
    jsr KeepMouse
    lda CursorCharacter
    sta a:KeptCursor
    sep #%00110000
    .a8
    .i8

    ; Applies the Control Panel's settings.
    sec
    jsl ApplySettingsVector
    lda Slot3RomState
    sta a:KeptSlot3
    lda VideoMode
    and #~VIDEO_SUPER_HI_RES & $FF
    sta VideoMode
    sta TextOn
    sta MixedOff
    sta Page2Off
    lda #INVERSE_FLAG_NORMAL
    sta l:InverseFlag
    rep #%00110000
    .a16
    .i16
    pha
    pha
    pha
    ldx #TOOL_GET_OUTPUT_DEVICE
    jsl ToolDispatcher
    pla
    sta a:KeptOutput
    pla
    sta a:KeptOutput + 2
    pla
    sta a:KeptOutput + 4
    pha
    pha
    ldx #TOOL_GET_OUT_GLOBALS
    jsl ToolDispatcher
    pla
    sta a:KeptOutputMasks
    pla
    sta a:KeptOutputMasks + 2
    pha
    pha
    pha
    ldx #TOOL_GET_INPUT_DEVICE
    jsl ToolDispatcher
    pla
    sta a:KeptInput
    pla
    sta a:KeptInput + 2
    pla
    sta a:KeptInput + 4
    pha
    pha
    ldx #TOOL_GET_IN_GLOBALS
    jsl ToolDispatcher
    pla
    sta a:KeptInputMasks
    pla
    sta a:KeptInputMasks + 2
    pea $FF
    pea 0
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher
    bcc SetOutput

    ; Each of these is a failure that the code does not expect.
    brk $01

    ;; Makes slot 3 the output.
    SetOutput:
    pea 0
    pea 0
    pea SLOT_80_COLUMNS
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher
    bcc WaitForSlot
    brk $02

    ;; Waits until slot 3 has its firmware 256 times in all.
    WaitForSlot:
    sep #%00110000
    .a8
    .i8
    ldx #0

    ;; Looks for the bytes that say that it has Pascal entries.
    NextLook:
    lda a:SLOT_ROM_START + $0300 + PASCAL_ID_1
    cmp #PASCAL_ID_1_VALUE
    bne ShowSlot
    lda a:SLOT_ROM_START + $0300 + PASCAL_ID_2
    cmp #PASCAL_ID_2_VALUE
    bne ShowSlot
    inx
    bne NextLook
    bra StartOutput

    ;; Selects the built-in firmware.
    ShowSlot:
    sta SlotC3RomOff
    bra NextLook

    ;; Starts the device.
    StartOutput:
    rep #%00110000
    .a16
    .i16
    pea TEXT_OUTPUT
    ldx #TOOL_INIT_TEXT_DEV
    jsl ToolDispatcher
    bcc SetWidth
    brk $03

    ;; Goes to 40 columns if the Control Panel has them.
    SetWidth:
    pea 0
    pea SETTING_COLUMNS
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    sta a:MenuColumns
    bne Finish
    pea CHARACTER_40_COLUMNS
    ldx #TOOL_WRITE_CHAR
    jsl ToolDispatcher

    ;; Lets interrupts come again.
    Finish:
    lda #0
    pha
    plb
    plb
    cli
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + Return0
.else
    jmp Return0
.endif

    ;; <KeptCopy> cannot be negative.
    BadCopy:
    brk $FF
.endproc

;; Looks for a mouse card, turns its mouse off, and keeps its mode and limits. The built-in mouse counts as one.
;; In: B = $E0
.proc KeepMouse
    lda #SLOT_ROM_START + $0700
    sta a:SlotPage

    ;; Does the slot have the bytes of mouse firmware?
    NextSlot:
    lda a:SlotPage
    pha
    sep #%00110000
    .a8
    .i8
    ldy #MOUSE_CARD_ID_1
    lda (1,s),y
    cmp #MOUSE_CARD_ID_1_VALUE
    bne GoOn
    ldy #MOUSE_CARD_ID_2
    lda (1,s),y
    cmp #MOUSE_CARD_ID_2_VALUE
    beq HaveMouse

    ;; Goes to the next slot, down to slot 1.
    GoOn:
    rep #%00110000
    .a16
    .i16
    pla
    lda a:SlotPage
    xba
    dec a
    cmp #SLOT_ROM_START >> 8
    beq NoMouse
    xba
    sta a:SlotPage
    bra NextSlot

    ;; There is none.
    NoMouse:
    lda #$FFFF
    sta a:KeptMouseMode
    bra Finish

    ;; Keeps its mode.
    HaveMouse:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pla
    xba
    and #$0F
    sta a:KeptMouseSlot
    clc
    adc #MouseMode
    tax
    sep #%00100000
    .a8
    lda $00,x
    beq MouseOff
    sta a:KeptMouseMode
    sep #%00110000
    .i8
    lda MouseSlot
    pha
    lda a:KeptMouseSlot
    sta MouseSlot
    rep #%00110000
    .a16
    .i16
    lda #0
    pha
    ldx #TOOL_SET_MOUSE
    jsl ToolDispatcher
    bra KeepLimits

    ;; It is off.
    MouseOff:
    .a8
    rep #%00110000
    .a16
    lda #0
    sta a:KeptMouseMode
    bra Finish

    ;; Keeps its limits.
    KeepLimits:
    pea 0
    pea 0
    pea 0
    pea 0
    ldx #TOOL_GET_MOUSE_CLAMP
    jsl ToolDispatcher
    pla
    sta a:KeptHighY
    pla
    sta a:KeptLowY
    pla
    sta a:KeptHighX
    pla
    sta a:KeptLowX
    sep #%00110000
    .a8
    .i8
    pla
    sta MouseSlot
    rep #%00110000

    ;; Returns.
    Finish:
    .a16
    .i16
    rts
.endproc

;; Gives the mouse its mode and its limits again.
;; In: B = $E0
.proc PutMouseBack
    lda a:KeptMouseMode
    bmi Finish
    beq Finish
    sep #%00110000
    .a8
    .i8
    lda MouseSlot
    pha
    lda a:KeptMouseSlot
    sta MouseSlot
    rep #%00110000
    .a16
    .i16
    lda a:KeptMouseMode
    pha
    ldx #TOOL_SET_MOUSE
    jsl ToolDispatcher
    lda a:KeptLowX
    pha
    lda a:KeptHighX
    pha
    lda a:KeptLowY
    pha
    lda a:KeptHighY
    pha
    ldx #TOOL_CLAMP_MOUSE
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    pla
    sta MouseSlot
    rep #%00110000

    ;; Returns.
    Finish:
    .a16
    .i16
    rts
.endproc

;; RestAll: gives the program its state back. Only the Desk Manager calls it.
;;
;; A bug of Apple's: the data bank is $E1 when it calls <PutScreenBack>, so that does not find the mouse's slot.
;; Out: A = 0, carry = clear
.proc RestAll
    sei
    sep #%00110000
    .a8
    .i8
    lda #BANK_E0 >> 16
    pha
    plb
    lda a:Kept80Store
    bmi MainStore
    sta Store80Off
    bra SetColumns

    ;; The program had 80STORE on.
    MainStore:
    sta Store80On

    ;; Sets the columns.
    SetColumns:
    lda a:KeptDisplay + 5
    bmi Columns80
    sta Columns80Off
    bra PutInterrupts

    ;; There were 80.
    Columns80:
    sta Columns80On

    ;; Puts back what the interrupt handler had.
    PutInterrupts:
    phb
    lda a:KeptCopy
    rep #%00110000
    .a16
    .i16
    beq FirstInterrupts
    ldx #KeptInterrupts & $FFFF
    ldy #InterruptsSeen & $FFFF
    bra CopyInterrupts

    ;; The copy for 0.
    FirstInterrupts:
    ldx #KeptInterrupts0 & $FFFF
    ldy #InterruptsSeen & $FFFF

    ;; Copies it.
    CopyInterrupts:
    lda #KEPT_INTERRUPTS_SIZE - 1
    mvn BANK_E0 >> 16, BANK_E1 >> 16
    sep #%00110000
    .a8
    .i8
    plb
    ldy a:KeptCopy
    lda a:KeptUserBlank,y
    sta VerticalBlankForUser
    phb
    rep #%00110000
    .a16
    .i16
    tya
    beq FirstRegisters
    ldx #KeptRegisters & $FFFF
    ldy #BreakVariables & $FFFF
    bra CopyRegisters

    ;; The copy for 0.
    FirstRegisters:
    ldx #KeptRegisters0 & $FFFF
    ldy #BreakVariables & $FFFF

    ;; Copies the program's registers.
    CopyRegisters:
    lda #KEPT_REGISTERS_SIZE - 1
    mvn BANK_E0 >> 16, BANK_E1 >> 16
    jsr PutScreenBack
    ldx #KeptZeroPage & $FFFF
    ldy #0
    lda #256 - 1
    mvn BANK_E0 >> 16, 0
    plb
    jsr PutMouseBack
    lda a:KeptCursor
    sta CursorCharacter
    lda a:KeptDirect
    pha
    pld
    sep #%00110000
    .a8
    .i8
    lda a:KeptVideoMode
    and #VIDEO_SUPER_HI_RES | VIDEO_LINEAR
    ora VideoMode
    sta VideoMode
    lda a:KeptDisplay + 4
    bpl NormalCharacters
    sta AlternateCharactersOn
    bra SetText

    ;; It had the normal characters.
    NormalCharacters:
    sta AlternateCharactersOff

    ;; Sets text or graphics.
    SetText:
    lda a:KeptDisplay
    bpl Graphics
    sta TextOn
    bra SetMixed

    ;; It had graphics.
    Graphics:
    sta TextOff

    ;; Sets the mixed mode.
    SetMixed:
    lda a:KeptDisplay + 1
    bpl NoMixed
    sta MixedOn
    bra SetPage

    ;; It was off.
    NoMixed:
    sta MixedOff

    ;; Sets the page.
    SetPage:
    lda a:KeptDisplay + 2
    bpl PageOne
    sta Page2On
    bra SetHiRes

    ;; It was page one.
    PageOne:
    sta Page2Off

    ;; Sets hi-res.
    SetHiRes:
    lda a:KeptDisplay + 3
    bpl LowRes
    sta HiResOn
    bra SetSlot3

    ;; It was off.
    LowRes:
    sta HiResOff

    ;; Sets slot 3's firmware.
    SetSlot3:
    lda a:KeptSlot3
    bpl BuiltIn
    sta SlotC3RomOn
    bra PutState

    ;; It was the built-in one, so the Text Tools can have their devices back. With a card's they stay as they are.
    BuiltIn:
    sta SlotC3RomOff
    rep #%00110000
    .a16
    .i16
    lda a:KeptOutput + 4
    pha
    lda a:KeptOutput + 2
    pha
    lda a:KeptOutput
    pha
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher
    lda a:KeptOutputMasks + 2
    pha
    lda a:KeptOutputMasks
    pha
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher
    lda a:KeptInput + 4
    pha
    lda a:KeptInput + 2
    pha
    lda a:KeptInput
    pha
    ldx #TOOL_SET_INPUT_DEVICE
    jsl ToolDispatcher
    lda a:KeptInputMasks + 2
    pha
    lda a:KeptInputMasks
    pha
    ldx #TOOL_SET_IN_GLOBALS
    jsl ToolDispatcher
    sep #%00110000

    ;; Puts the state register back.
    PutState:
    .a8
    .i8
    lda a:KeptState
    sta a:StateRegister
    rep #%00110000
    .a16
    .i16

    ; The interrupt handler's return sets the speed from the program's registers, so the Control Panel's setting goes
    ; there.
    pea 0
    pea SETTING_SPEED
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    sep #%00110000
    .a8
    .i8
    bne Fast
    lda BreakSpeed
    and #~SPEED_FAST & $FF
    sta BreakSpeed
    bra SetVolume

    ;; The Control Panel's speed is the fast one.
    Fast:
    lda BreakSpeed
    ora #SPEED_FAST
    sta BreakSpeed

    ;; Sets the volume.
    SetVolume:
    rep #%00110000
    .a16
    .i16
    pea 0
    pea SETTING_VOLUME
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    sep #%00110000
    .a8
    .i8
    sta SoundVolume
    lda KeptBank
    pha
    plb
    rep #%00110000
    .a16
    .i16
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + Return0
.else
    jmp Return0
.endif
.endproc

.if ROM_VERSION != 3

;; SystemEvent: takes the event for the desk accessories from the Event Manager, and shows their menu, which reads its
;; keys as events then. The caller's result says whether the event was that.
;; Out: A = 0, carry = clear
.proc SystemEvent
    php
    sei

    ; The event's kind.
    lda 8,s
    cmp #EVENT_DESK_ACCESSORY
    bne NotOurs
    lda #ReadKeyEvent
    sta KeyReader
    sep #%00110000
    .a8
    .i8
    jsl FIRMWARE_BANK + ShowAccessories
    rep #%00110000
    .a16
    .i16
    lda #ReadKeyboard
    sta KeyReader
    lda #1
    sta 24,s
    plp
    jmp Return16

    ;; The event is another.
    NotOurs:
    lda #0
    sta 24,s
    plp
    jmp Return16
.endproc

;; The menu's frame, whose lines have MouseText letters, and its text. Each line ends with a 0.
MenuText:
    .byte $A0
    .res 38, $DF
    .byte $A0, 0

;; The title, "Desk Accessories".
MenuTitle:
    .byte "Z", $A0, "A", $A0, $C4, $E5, $F3, $EB, $A0, $C1, $E3, $E3, $E5, $F3, $F3, $EF, $F2, $E9, $E5, $F3, $A0
    .res 18, ' '
    .byte "_", 0

;; The line under the title.
MenuTitleLine:
    .byte "Z"
    .res 38, 'L'
    .byte "_", 0
    ; Not used.
    .byte "Z", $FF, "$", $A0, "_", 0

;; "Select:" with two arrows, and "Open:" with the return's sign.
MenuKeys:
    .byte "Z", $A0, $D3, $E5, $EC, $E5, $E3, $F4, $BA, $A0, "J", $A0, "K"
    .res 17, $A0
    .byte $CF, $F0, $E5, $EE, $BA, $A0, "M", $A0, $A0, "_", 0

;; The last line.
MenuBottomLine:
    .byte $A0
    .res 38, 'L'
    .byte 0

;; The addresses of the menu's title, of the names of the first and the last item, and of the line with the keys.
;; <SetDAStrPtr> can give others.
DeskStrings:
    .dword FIRMWARE_BANK + MenuTitle
    .dword FIRMWARE_BANK + ControlPanelName
    .dword FIRMWARE_BANK + QuitName
    .dword FIRMWARE_BANK + MenuKeys

;; "Control Panel".
ControlPanelName:
    .byte $C3, $EF, $EE, $F4, $F2, $EF, $EC, $A0, $D0, $E1, $EE, $E5, $EC, 0

;; "Quit".
QuitName:
    .byte $D1, $F5, $E9, $F4, 0

.endif
