; retrocore: style=strict
;; The Tool Locator's calls that keep the text screen and its state, and set them again ($C8D6-$CC4D of bank
;; $FD).

;; SaveTextState: keeps the text screen, its soft switches, the zero page and the Text Tool Set's devices in a new
;; block, and shows the text screen.
;; Out: A = 0 or the error, carry = set for an error
.proc SaveTextState
    ;; The caller's direct page.
    KeptPage = $01

    ;; The address of the block.
    State = $03

    ;; The block's handle, for the caller.
    StateHandle = $0D

    pha
    pha
    phd
    tsc
    tcd
    phb
    pea $E0E0
    plb
    plb
    pha
    pha
    pea 0
    pea TEXT_STATE_SIZE
    pea LOCATOR_OWNER + 1
    pea 0
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HaveBlock

    ; There is no memory. The error is in X.
    plx
    plx
    tax
    brl Finish

    ;; Gets its address. The soft switches come first.
    HaveBlock:
    pla
    sta StateHandle
    pla
    sta StateHandle + 2
    lda [StateHandle]
    sta State
    ldy #HANDLE_ADDRESS + 2
    lda [StateHandle],y
    sta State + 2
    sep #%00110000
    .a8
    .i8
    lda a:StateRegister
    ldy #TEXT_STATE_REGISTER
    sta [State],y
    lda a:Store80State
    ldy #TEXT_STATE_STORE_80
    sta [State],y
    lda a:VideoMode
    ldy #TEXT_STATE_VIDEO
    sta [State],y
    rep #%00110000
    .a16
    .i16

    ; Each word is two of the switches' states.
    lda a:TextState
    ldy #TEXT_STATE_TEXT
    sta [State],y
    lda a:Page2State
    ldy #TEXT_STATE_PAGE_2
    sta [State],y
    lda a:AlternateCharactersState
    ldy #TEXT_STATE_CHARACTERS
    sta [State],y
    lda CursorCharacter
    ldy #TEXT_STATE_CURSOR
    sta [State],y
    sep #%00100000
    .a8
    lda a:Slot3RomState
    ldy #TEXT_STATE_SLOT_3
    sta [State],y
    rep #%00100000
    .a16
    ldx #0
    ldy #TEXT_STATE_ZERO_PAGE

    ;; Copies the zero page.
    CopyZeroPage:
    lda l:0,x
    sta [State],y
    iny
    iny
    inx
    inx
    cpx #ZERO_PAGE_SIZE
    bcc CopyZeroPage
    sep #%00110000
    .a8
    .i8

    ; Shows the text screen, the first page, without the Super Hi-Res screen.
    lda a:VideoMode
    and #~VIDEO_SUPER_HI_RES & $FF
    sta a:VideoMode
    sta a:TextOn
    sta a:MixedOff
    sta a:Page2Off
    lda #$FF
    sta l:InverseMask
    rep #%00110000
    .a16
    .i16
    pha
    pha
    pha
    ldx #TOOL_GET_OUTPUT_DEVICE
    jsl ToolDispatcher
    ldy #TEXT_STATE_OUTPUT
    pla
    sta [State],y
    iny
    iny
    pla
    sta [State],y
    iny
    iny
    pla
    sta [State],y
    pha
    pha
    ldx #TOOL_GET_OUT_GLOBALS
    jsl ToolDispatcher
    ldy #TEXT_STATE_OUTPUT_MASKS
    pla
    sta [State],y
    pla
    iny
    iny
    sta [State],y
    pha
    pha
    pha
    ldx #TOOL_GET_INPUT_DEVICE
    jsl ToolDispatcher
    ldy #TEXT_STATE_INPUT
    pla
    sta [State],y
    iny
    iny
    pla
    sta [State],y
    iny
    iny
    pla
    sta [State],y
    pha
    pha
    ldx #TOOL_GET_IN_GLOBALS
    jsl ToolDispatcher
    ldy #TEXT_STATE_INPUT_MASKS
    pla
    sta [State],y
    iny
    iny
    pla
    sta [State],y
    jsl FIRMWARE_BANK + SaveTextPages
    ldx #0

    ;; Ends the call with the error in X.
    Finish:
    plb
    pld
    pla
    pla
    txa
    cmp #1
    rtl
.endproc

;; Keeps the four text pages, those of the banks $00, $01, $E0 and $E1.
;; In: SaveTextState::State = the block
.proc SaveTextPages
    ldx #0
    ldy #TEXT_STATE_MAIN

    ;; Copies a word of bank $00.
    CopyMain:
    lda l:TEXT_PAGE,x
    sta [SaveTextState::State],y
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyMain
    ldx #0
    ldy #TEXT_STATE_AUXILIARY

    ;; Copies a word of bank $01.
    CopyAuxiliary:
    lda l:AUXILIARY_BANK + TEXT_PAGE,x
    sta [SaveTextState::State],y
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyAuxiliary
    ldx #0
    ldy #TEXT_STATE_SCREEN

    ;; Copies a word of bank $E0.
    CopyScreen:
    lda l:SLOW_BANK + TEXT_PAGE,x
    sta [SaveTextState::State],y
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyScreen
    ldx #0
    ldy #TEXT_STATE_SCREEN_AUXILIARY

    ;; Copies a word of bank $E1.
    CopyScreenAuxiliary:
    lda l:SLOW_AUXILIARY_BANK + TEXT_PAGE,x
    sta [SaveTextState::State],y
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyScreenAuxiliary
    rtl
.endproc

;; RestoreTextState: sets the text screen and the rest as <SaveTextState> found them, and disposes of the block.
;; Out: A = 0 or the error, carry = set for an error
.proc RestoreTextState
    ;; The address of the block.
    State = $03

    ;; The block's handle, from the caller.
    StateHandle = $0D

    pha
    pha
    phd
    tsc
    tcd
    phb
    pea $E0E0
    plb
    plb
    lda [StateHandle]
    sta State
    ldy #HANDLE_ADDRESS + 2
    lda [StateHandle],y
    sta State + 2
    sep #%00110000
    .a8
    .i8
    ldy #TEXT_STATE_STORE_80
    lda [State],y
    bpl NoStore80
    sta a:Store80On
    bra HaveStore80

    ;; The 80-column store was off.
    NoStore80:
    sta a:Store80Off

    ;; The 80 columns.
    HaveStore80:
    ldy #TEXT_STATE_COLUMNS_80
    lda [State],y
    bpl NoColumns80
    sta a:Columns80On
    bra HaveColumns80

    ;; They were off.
    NoColumns80:
    sta a:Columns80Off

    ;; The Super Hi-Res screen's bits.
    HaveColumns80:
    ldy #TEXT_STATE_VIDEO
    lda [State],y
    and #VIDEO_RESTORED
    ora a:VideoMode
    sta a:VideoMode
    ldy #TEXT_STATE_TEXT
    lda [State],y
    bpl Graphics
    sta a:TextOn
    bra HaveText

    ;; It wasn't the text screen.
    Graphics:
    sta a:TextOff

    ;; The mixed screen.
    HaveText:
    ldy #TEXT_STATE_MIXED
    lda [State],y
    bpl NotMixed
    sta a:MixedOn
    bra HaveMixed

    ;; It wasn't mixed.
    NotMixed:
    sta a:MixedOff

    ;; The second page.
    HaveMixed:
    ldy #TEXT_STATE_PAGE_2
    lda [State],y
    bpl FirstPage
    sta a:Page2On
    bra HavePage

    ;; It was the first page.
    FirstPage:
    sta a:Page2Off

    ;; The high resolution.
    HavePage:
    ldy #TEXT_STATE_HIRES
    lda [State],y
    bpl LowResolution
    sta a:HiResOn
    bra HaveResolution

    ;; It was the low resolution.
    LowResolution:
    sta a:HiResOff

    ;; The other characters.
    HaveResolution:
    ldy #TEXT_STATE_CHARACTERS
    lda [State],y
    bpl NormalCharacters
    sta a:AlternateCharactersOn
    bra HaveCharacters

    ;; They were off.
    NormalCharacters:
    sta a:AlternateCharactersOff

    ;; The characters are set.
    HaveCharacters:
    ; This sets nothing, as <AlternateCharactersState> only gives a state. It clears the keyboard's strobe.
    sta a:AlternateCharactersState
    ldy #TEXT_STATE_SLOT_3
    lda [State],y
    bpl InternalSlot3
    sta a:SlotC3RomOn
    bra HaveSlot3

    ;; It was the built-in one.
    InternalSlot3:
    sta a:SlotC3RomOff

    ;; The state register, after the soft switches that it has too.
    HaveSlot3:
    ldy #TEXT_STATE_REGISTER
    lda [State],y
    sta a:StateRegister
    rep #%00110000
    .a16
    .i16
    ldy #TEXT_STATE_CURSOR
    lda [State],y
    sta CursorCharacter
    ldx #0
    ldy #TEXT_STATE_ZERO_PAGE

    ;; Copies the zero page.
    CopyZeroPage:
    lda [State],y
    sta l:0,x
    iny
    iny
    inx
    inx
    cpx #ZERO_PAGE_SIZE
    bcc CopyZeroPage
    rep #%00110000
    ldy #TEXT_STATE_OUTPUT + 4
    lda [State],y
    pha
    dey
    dey
    lda [State],y
    pha
    dey
    dey
    lda [State],y
    pha
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher
    ldy #TEXT_STATE_OUTPUT_MASKS + 2
    lda [State],y
    pha
    dey
    dey
    lda [State],y
    pha
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher
    ldy #TEXT_STATE_INPUT + 4
    lda [State],y
    pha
    dey
    dey
    lda [State],y
    pha
    dey
    dey
    lda [State],y
    pha
    ldx #TOOL_SET_INPUT_DEVICE
    jsl ToolDispatcher
    ldy #TEXT_STATE_INPUT_MASKS + 2
    lda [State],y
    pha
    dey
    dey
    lda [State],y
    pha
    ldx #TOOL_SET_IN_GLOBALS
    jsl ToolDispatcher

    ; The text pages have the slots' variables too, in their screen holes. Those stay as they are now.
    php
    sei
    jsr PushScreenHoles
    jsl FIRMWARE_BANK + RestoreTextPages
    jsr PullScreenHoles
    plp
    pei (StateHandle + 2)
    pei (StateHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    tax
    plb
    pld
    pla
    pla
    ldy #4
    jml ToStrip
.endproc

;; Copies the four text pages back.
;; In: RestoreTextState::State = the block
.proc RestoreTextPages
    ldx #0
    ldy #TEXT_STATE_MAIN

    ;; Copies a word of bank $00.
    CopyMain:
    lda [RestoreTextState::State],y
    sta l:TEXT_PAGE,x
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyMain
    ldx #0
    ldy #TEXT_STATE_AUXILIARY

    ;; Copies a word of bank $01.
    CopyAuxiliary:
    lda [RestoreTextState::State],y
    sta l:AUXILIARY_BANK + TEXT_PAGE,x
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyAuxiliary
    ldx #0
    ldy #TEXT_STATE_SCREEN

    ;; Copies a word of bank $E0.
    CopyScreen:
    lda [RestoreTextState::State],y
    sta l:SLOW_BANK + TEXT_PAGE,x
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyScreen
    ldx #0
    ldy #TEXT_STATE_SCREEN_AUXILIARY

    ;; Copies a word of bank $E1.
    CopyScreenAuxiliary:
    lda [RestoreTextState::State],y
    sta l:SLOW_AUXILIARY_BANK + TEXT_PAGE,x
    iny
    iny
    inx
    inx
    cpx #TEXT_PAGE_SIZE
    bcc CopyScreenAuxiliary
    rtl
.endproc

;; Puts the screen holes of the slots on the stack, but slot 3's, whose bytes the 80-column firmware has.
;; Out: S = 8 bytes for each slot, from slot 1 up
.proc PushScreenHoles
    ply
    sep #%00100000
    .a8
    ldx #1

    ;; A slot's bytes, one in each eighth of the page.
    NextSlot:
    cpx #3
    beq StepSlot
    lda l:SCREEN_HOLES,x
    pha
    lda l:SCREEN_HOLES + $80,x
    pha
    lda l:SCREEN_HOLES + $100,x
    pha
    lda l:SCREEN_HOLES + $180,x
    pha
    lda l:SCREEN_HOLES + $200,x
    pha
    lda l:SCREEN_HOLES + $280,x
    pha
    lda l:SCREEN_HOLES + $300,x
    pha
    lda l:SCREEN_HOLES + $380,x
    pha

    ;; Goes on to the next slot.
    StepSlot:
    inx
    cpx #8
    bcc NextSlot
    rep #%00110000
    .a16
    phy
    rts
.endproc

;; Gets back what <PushScreenHoles> has put on the stack.
;; In: S = 8 bytes for each slot, from slot 7 down
.proc PullScreenHoles
    ply
    sep #%00100000
    .a8
    ldx #7

    ;; A slot's bytes.
    NextSlot:
    cpx #3
    beq StepSlot
    pla
    sta l:SCREEN_HOLES + $380,x
    pla
    sta l:SCREEN_HOLES + $300,x
    pla
    sta l:SCREEN_HOLES + $280,x
    pla
    sta l:SCREEN_HOLES + $200,x
    pla
    sta l:SCREEN_HOLES + $180,x
    pla
    sta l:SCREEN_HOLES + $100,x
    pla
    sta l:SCREEN_HOLES + $80,x
    pla
    sta l:SCREEN_HOLES,x

    ;; Goes on to the next slot.
    StepSlot:
    dex
    bne NextSlot
    rep #%00110000
    .a16
    phy
    rts
.endproc
