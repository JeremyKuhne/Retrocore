; retrocore: style=strict
;; The Miscellaneous Tools' call that replaces bytes, and their last calls ($A4BC-$A746).

;; Munger: looks for bytes in a text and puts others in their place. The text keeps its size: what gets too long is
;; lost, and a text that gets shorter ends with the pad character. A text that is shorter than the bytes to look for
;; is taken as a match when it is the start of them.
;;
;; The caller's word with the pad character serves as a variable: it has the difference of the two sizes after a
;; replacement, and 0 after the others.
;;
;; Bugs of Apple's: after a replacement the result stays as the caller pushed it. With 0 for the address of the new
;; bytes the call only moves the pointer, but by the size of the new bytes and not of the ones found.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
.proc Munger
    ;; The place in the text.
    Place = $01

    ;; The bytes to look for, and later the text's end or the bytes to its place.
    Target = $05

    ;; The text's start, and later the byte after the match.
    TextAddress = $09

    ;; The text's size, and later the bytes after the match.
    Left = $0D

    ;; Where the bytes after the match go, and later where the pad characters go.
    NewPlace = $0F

    ;; The pad character.
    Pad = $13

    ;; The bytes of the variables.
    LOCAL_BYTES = $14

    ;; The caller's D.
    OldDirect = $15

    ;; The address of the word with the pad character.
    PadAddress = $1D

    ;; The count of the new bytes.
    NewSize = $21

    ;; The new bytes.
    New = $23

    ;; The count of the bytes to look for.
    TargetSize = $27

    ;; Those bytes, or 0 to replace the first bytes of the text.
    TargetAddress = $29

    ;; The address of the text's size.
    SizeAddress = $2D

    ;; The address of the pointer to the text.
    PointerAddress = $31

    ;; The caller's result: -1 when the bytes are not in the text.
    Result = $35

    phd
    tsc
    sec
    sbc #LOCAL_BYTES
    tcs
    tcd
    lda [PointerAddress]
    sta TextAddress
    sta Place
    ldy #2
    lda [PointerAddress],y
    sta TextAddress + 2
    sta Place + 2
    lda [SizeAddress]
    sta Left
    cmp NewSize
    bcs LimitTarget
    sta NewSize

    ;; Limits the size of the bytes to look for to the text's.
    LimitTarget:
    cmp TargetSize
    bcs GetPad
    sta TargetSize

    ;; Gets the pad character.
    GetPad:
    lda [PadAddress]
    sta Pad
    lda TargetAddress
    sta Target
    tax
    lda TargetAddress + 2
    sta Target + 2
    bne CheckSizes
    cpx #0
    bne CheckSizes
.if ROM_VERSION = 0

    ; A bug of Apple's: <Left> becomes 0 here, though the text has bytes left.
    sta Left
.endif
    bra Found

    ;; Is the text longer?
    CheckSizes:
    lda Left
    sec
    sbc TargetSize
    beq CompareAll
    bcc CompareAll
    jmp LookFor

    ;; The text is not longer, so only its start can match.
    CompareAll:
    lda Left
    sta TargetSize
    jsr CompareTarget
    beq Found

    ;; The bytes are not in the text.
    NotFound:
    lda #0
    sta [PadAddress]
    sta Result
    dec Result
    jmp Finish

    ;; X has the places to look at, less one.
    LookFor:
    tax

    ;; Compares the bytes at a place.
    NextPlace:
    lda TargetSize
    jsr CompareTarget
    beq Found
    inc Place
    bne CountDown
    inc Place + 2

    ;; Counts the places down.
    CountDown:
    dex
    bpl NextPlace
    bra NotFound

    ;; Are there new bytes?
    Found:
    lda New
    bne Replace
    lda New + 2
    bne Replace
.if ROM_VERSION = 0
    lda [SizeAddress]
    sta Left
.endif
    lda TargetSize
    bne OnlyMove
    sta Left

    ;; Moves the caller's pointer.
    OnlyMove:
    jsr PassMatch
    lda #0
    sta Result
    sta [PadAddress]
    jmp SetPointer

    ;; Works out where the bytes after the match go.
    Replace:
    jsr PassMatch
    ldy #2
    lda [PointerAddress]
    clc
    adc [SizeAddress]
    sta Target
    lda [PointerAddress],y
    adc #0
    sta Target + 2
    lda Left
    pha
    lda TargetSize
    sec
    sbc NewSize
    sta [PadAddress]
    lda Place
    clc
    adc NewSize
    sta NewPlace
    lda Place + 2
    adc #0
    sta NewPlace + 2
    cmp Target + 2
    bcs CheckEnd

    ;; A negative difference: some of them don't fit.
    CheckGrowth:
    lda [PadAddress]
    bpl MoveRest
    clc
    adc Left
    sta Left
    sta 1,s
    bra MoveRest

    ;; Do the new bytes reach the text's end?
    CheckEnd:
    bne LimitNew
    lda Target
    cmp NewPlace
    bcs CheckGrowth

    ;; Only new bytes fit.
    LimitNew:
    lda Target
    sec
    sbc Place
    sta NewSize
    pla
    jmp CopyNew

    ;; Moves the bytes after the match.
    MoveRest:
    plx
    lda TextAddress + 2
    pha
    lda TextAddress
    pha
    lda NewPlace + 2
    pha
    lda NewPlace
    pha
    pea 0
    phx
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher
    lda TargetSize
    sec
    sbc NewSize
    beq CopyNew
    bcc CopyNew
    pha
    lda TextAddress
    clc
    adc Left
    sta NewPlace
    tax
    lda TextAddress + 2
    adc #0
    sta NewPlace + 2
    txa
    sec
    sbc 1,s
    sta NewPlace
    lda NewPlace + 2
    sbc #0
    sta NewPlace + 2

    ; The first pad character, and then an even count of them.
    lda [NewPlace]
    and #$FF00
    ora Pad
    sta [NewPlace]
    lda Pad
    xba
    ora Pad
    tax
    lda 1,s
    and #1
    beq PadWords
    pla
    dec a
    beq CopyNew
    pha
    inc NewPlace
    bne PadWords

    ; A bug of Apple's: the bank is a byte further.
    inc NewPlace + 1

    ;; Fills up from the end, a word at a time.
    PadWords:
    ply
    txa

    ;; Writes a word.
    NextPad:
    dey
    dey
    sta [NewPlace],y
    bne NextPad

    ;; Copies the new bytes.
    CopyNew:
.if ROM_VERSION != 0
    lda NewSize
    beq SetPointer
.endif
    lda New + 2
    pha
    lda New
    pha
    lda Place + 2
    pha
    lda Place
    pha
.if ROM_VERSION = 0

    ; A bug of Apple's: with no new bytes, the two addresses stay on the stack, and the return goes wrong.
    lda NewSize
    beq SetPointer
.endif
    pea 0
.if ROM_VERSION != 0
    lda NewSize
.endif
    pha
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher

    ;; Moves the caller's pointer to after the new bytes, and gives the rest of the size.
    SetPointer:
    ldy #2
    lda Place
    clc
    adc NewSize
    sta [PointerAddress]
    lda Place + 2
    adc #0
    sta [PointerAddress],y
    lda Left
    sta [SizeAddress]

    ;; Moves the return addresses over the parameters.
    Finish:
    lda OldDirect
    tcd
    lda 23,s
    sta 47,s
    lda 25,s
    sta 49,s
    lda 27,s
    sta 51,s
    tsc
    clc
    adc #Result - 7
    tcs
.if ROM_VERSION != 0

    ; ROM 00 returns with the stack pointer in A.
    lda #0
    clc
.endif
    rtl
.endproc

;; Goes to the byte after the match, in <Munger::TextAddress> and <Munger::NewPlace>, and has the bytes from there in
;; <Munger::Left>.
.proc PassMatch
    lda Munger::Place
    clc
    adc Munger::TargetSize
    sta Munger::NewPlace
    lda Munger::Place + 2
    adc #0
    sta Munger::NewPlace + 2
    lda Munger::NewPlace
    sec
    sbc Munger::TextAddress
    sta Munger::Target
    lda Munger::Left
    sec
    sbc Munger::Target
    sta Munger::Left
    lda Munger::NewPlace
    sta Munger::TextAddress
    lda Munger::NewPlace + 2
    sta Munger::TextAddress + 2
    rts
.endproc

;; Compares the bytes to look for with those at <Munger::Place>.
;; In: A = their count
;; Out: zero = set if they are equal
;; Keeps: X
.proc CompareTarget
    ldy #0
    phx
    cmp #0
    bne CheckOdd
    lda #0
    bra Finish

    ;; The first byte of an odd count goes alone.
    CheckOdd:
    pha
    and #1
    beq CompareWords
    lda [Munger::Place]
    and #$FF
    pha
    lda [Munger::Target]
    and #$FF
    cmp 1,s
    beq EvenRest
    pla
    pla

    ;; The bytes are not equal.
    Different:
    lda #1

    ;; Sets Z from A.
    Finish:
    plx
    cmp #0
    rts

    ;; The rest is an even count.
    EvenRest:
    pla
    pla
    dec a
.if ROM_VERSION != 0

    ; A bug of Apple's in ROM 00: it goes on with a count of 0, and compares what comes after the bytes.
    beq Equal
.endif
    pha
    ldy #1

    ;; X has the count.
    CompareWords:
    plx

    ;; Compares two bytes.
    NextWord:
    lda [Munger::Place],y
    cmp [Munger::Target],y
    bne Different
    iny
    iny
    dex
    dex
    bne NextWord

    ;; All are equal.
    Equal:
    lda #0
    bra Finish
.endproc

;; GetIRQEnable: tells which of the interrupts of <IntSource> are on, a bit each.
;; Out: A = 0, carry = clear
.proc GetIRQEnable
    ;; The caller's result.
    Result = $09

    phd
    tsc
    tcd
    stz Result
    sep #%00100000
    .a8
    lda KeyboardInterrupts
    tsb Result
    lda l:MegaInterruptEnable
    pha
    and #MEGA_VERTICAL_BLANK
    beq AddQuarter
    lda #STATUS_VERTICAL_BLANK
    tsb Result

    ;; Adds the bit of the quarter-second timer, and the others.
    AddQuarter:
    pla
    and #MEGA_QUARTER_SECOND
    asl a
    tsb Result
    lda l:VgcInterrupts
    pha
    and #VGC_SECOND_ENABLE
    asl a
    asl a
    tsb Result
    lda l:KeyboardMouseStatus
    and #ADB_DATA_INTERRUPT
    lsr a
    lsr a
    tsb Result
    pla
    and #VGC_SCAN_LINE_ENABLE | VGC_EXTERNAL_ENABLE
    tsb Result
    rep #%00110000
    .a16
    jmp Return0::PullPage
.endproc

.if ROM_VERSION != 3
;; SetAbsClamp: sets the limits for the position of an absolute device, such as a tablet.
;; Out: A = 0, carry = clear
.proc SetAbsClamp
    lda 13,s
    sta AbsoluteLowLimits
    lda 9,s
    sta AbsoluteLowLimits + 2
    lda 11,s
    sta AbsoluteHighLimits
    lda 7,s
    sta AbsoluteHighLimits + 2
.if ROM_VERSION = 0
    jmp Return8
.else
    jml FIRMWARE_BANK + Return8
.endif
.endproc

;; GetAbsClamp: gives the limits for the position of an absolute device.
;; Out: A = 0, carry = clear
.proc GetAbsClamp
    lda AbsoluteLowLimits
    sta 13,s
    lda AbsoluteLowLimits + 2
    sta 9,s
    lda AbsoluteHighLimits
    sta 11,s
    lda AbsoluteHighLimits + 2
    sta 7,s
.if ROM_VERSION = 0

    ; A bug of Apple's: the call has no parameters, so this drops its results.
    jmp Return8
.else
    jml FIRMWARE_BANK + Return0
.endif
.endproc
.endif

.if ROM_VERSION != 0
;; SysBeep: rings the bell, with <FWEntry> and the Monitor's routine for it.
;; Out: A = 0, carry = clear
.proc SysBeep
    ldx #8
    lda #RING_BELL

    ;; Pushes the routine's address as each of the call's parameters, and as the room for its results.
    NextWord:
    pha
    dex
    bne NextWord
    ldx #TOOL_FW_ENTRY
    jsl ToolDispatcher
    pla
    pla
    pla
    pla
    jmp Return0
.endproc
.endif
