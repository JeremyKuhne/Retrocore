; retrocore: style=strict
;; The Memory Peeker, a classic desk accessory ($1800-$1BFF).

;; Adds the Memory Peeker to the classic desk accessories.
;; Out: A = 0 or the error, carry = set for an error, A, X, Y = 16 bits wide
.proc InstallMemoryPeeker
    rep #%00110000
    pea .bankbyte(FIRMWARE_BANK)
    pea PeekerHeader
    ldx #TOOL_INSTALL_CDA
    jsl ToolDispatcher
    rtl
.endproc

;; The desk accessory: shows a list of handles for each key of its menu, until Q.
;; Entry:
;;   Stop = what the Desk Manager calls when the accessory goes, but not in ROM 00: nothing
.proc RunMemoryPeeker
    ; Keeps the output device and its masks.
    pea 0
    pea 0
    pea 0
    ldx #TOOL_GET_OUTPUT_DEVICE
    jsl ToolDispatcher
    pea 0
    pea 0
    ldx #TOOL_GET_OUTPUT_MASKS
    jsl ToolDispatcher

    ; All characters get bit 7.
    pea $00FF
    pea $0080
    ldx #TOOL_SET_OUTPUT_MASKS
    jsl ToolDispatcher

    ; The output goes to slot 3's screen.
    pea 0
    pea 0
    pea 3
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher

    ; Starts the input and the output.
    pea 0
    ldx #TOOL_START_TEXT_DEVICE
    jsl ToolDispatcher
    pea 1
    ldx #TOOL_START_TEXT_DEVICE
    jsl ToolDispatcher

    ;; The menu. The keys come after it.
    ShowMenu:
    rep #%00110000
    pea .bankbyte(FIRMWARE_BANK)
    pea PeekMenu
    ldx #TOOL_WRITE_LINE
    jsl ToolDispatcher

    ;; The next key.
    NextKey:
.if ROM_VERSION = 3
    jsr ReadPeekKey
.else
    pea 0
    pea 0
    ldx #TOOL_READ_CHARACTER
    jsl ToolDispatcher
    pla
.endif
    and #$007F
    cmp #'a'
    bcc CheckKey
    eor #'a' ^ 'A'

    ;; The key, in upper case.
    CheckKey:
    cmp #'U'
    beq ShowUsed
    cmp #'P'
    beq ShowPurge
    cmp #'F'
    beq ShowFree
    cmp #'Q'
    bne NextKey

    ;; The caller's output comes back.
    Quit:
    rep #%00110000
    ldx #TOOL_SET_OUTPUT_MASKS
    jsl ToolDispatcher
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher

    ;; The end.
    Stop:
    rtl

    ;; U: the used list.
    ShowUsed:
    ldx #0
    bra ShowList

    ;; P: the purge list.
    ShowPurge:
    ldx #PurgeList - UsedList
    bra ShowList

    ;; F: the free list.
    ShowFree:
    ldx #FreeList - UsedList
    bra ShowList
.endproc

.if ROM_VERSION = 3
;; Shows the handles of a list, a line for each, and for the used list a line for each gap and the total of the free
;; memory. A key stops it until the next key, and Escape ends the list. It goes back to <RunMemoryPeeker::ShowMenu>.
;; In: X = the list, an offset from <UsedList>
.proc ShowList
    php
    lda UsedList,x
    sta PeekHandle
    lda UsedList + 2,x
    sta PeekHandle + 2
    stz PeekCount
    stz PeekTotal
    stz PeekTotal + 2
    pea .bankbyte(FIRMWARE_BANK)
    pea PeekTitles
    ldx #TOOL_WRITE_LINE
    jsl ToolDispatcher
    sep #%00110000

    ;; The next handle.
    NextHandle:
    .a8
    .i8
    jsr CheckPeekKey
    bcs Return
    lda PeekHandle
    ora PeekHandle + 1
    ora PeekHandle + 2
    bne CopyHandle

    ; The total of the free memory. It leaves out byte 2 of the total here, so the line does not come for a whole number
    ; of banks below 256, 0 too.
    lda PeekTotal
    ora PeekTotal + 1
    ora PeekTotal + 3
    beq Return
    ldx #60

    ;; The next character of the last line, from the last.
    NextLetter:
    lda FIRMWARE_BANK + PeekTotalLine,x
    sta PeekLine,x
    dex
    bpl NextLetter
    ldx #PeekTotal - PeekCount
    jsr AddNumber::AddThreeBytes
    jsr WritePeekLine

    ;; The end of the list.
    Return:
    plp
    jmp RunMemoryPeeker::ShowMenu

    ;; The handle's lines.
    CopyHandle:
    stz PeekLine
    ldy #HANDLE_BYTES - 1

    ;; The next byte of the handle, from the last.
    NextByte:
    lda [PeekHandle],y
    tyx
    sta PeekRecord,x
    dey
    bpl NextByte
    jsr ShowHandle
    bra NextHandle
.endproc
.a16
.i16

;; The menu.
PeekMenu:
    .byte PeekTitles - PeekMenu - 1
    .byte "U= Used list  P= Purge list  F= Free list  Q= Quit"

;; The titles of the columns.
PeekTitles:
    .byte PeekTotalLine - PeekTitles - 1
    .byte $8D, $8D
    .byte "#    Handle  Addr  Attr  ID    Size    Prev   Next"

;; The line for the total of the free memory. The count ends before the equals sign, so the number goes over it.
PeekTotalLine:
    .byte 53
    .byte $8D
    .byte "                                  Total Free Memory =        "

;; Shows a handle's line, and one for the gap after its block when it has one: the gap's address and its size.
;; In: PeekHandle = the handle, PeekRecord = its copy
;; Out: PeekHandle = the next one
;; Out: PeekTotal = with the gap's bytes
.proc ShowHandle
    .a8
    .i8
    ; The gap after the block. The purge and the free lists have none.
    rep #%00100000
    .a16
    stz PeekGap
    stz PeekGap + 2
    lda PeekRecord + HandleNext
    ora PeekRecord + HandleNext + 2
    beq MakeLine
    ldy #2
    lda [PeekRecord + HandleNext]
    ora [PeekRecord + HandleNext],y
    beq MakeLine
    lda [PeekRecord + HandleNext]
    sec
    sbc [PeekHandle]
    sta PeekGap
    lda [PeekRecord + HandleNext],y
    sbc [PeekHandle],y
    sta PeekGap + 2
    lda PeekGap
    sec
    sbc PeekRecord + HandleSize
    sta PeekGap
    lda PeekGap + 2
    sbc PeekRecord + HandleSize + 2
    sta PeekGap + 2

    ; Adds it to the total.
    lda PeekGap
    clc
    adc PeekTotal
    sta PeekTotal
    lda PeekGap + 2
    adc PeekTotal + 2
    sta PeekTotal + 2

    ;; The line: the count, the handle, the address, the attributes, the owner, the size, the one before it and the one
    ;; after it.
    MakeLine:
    inc PeekCount
    sep #%00110000
    .a8
    ldx #0
    jsr AddNumber::AddTwoBytes
    ldx #PeekHandle - PeekCount
    jsr AddNumber::AddThreeBytes
    ldx #PeekRecord - PeekCount
    jsr AddNumber::AddThreeBytes
    ldx #PeekRecord + HandleAttributes - PeekCount
    jsr AddNumber::AddTwoBytes
    ldx #PeekRecord + HandleOwner - PeekCount
    jsr AddNumber::AddTwoBytes
    ldx #PeekRecord + HandleSize - PeekCount
    jsr AddNumber
    ldx #PeekRecord + HandlePrevious - PeekCount
    jsr AddNumber::AddThreeBytes
    ldx #PeekRecord + HandleNext - PeekCount
    jsr AddNumber::AddThreeBytes

    jsr WritePeekLine

    ; A gap of 0 bytes is not shown.
    lda PeekGap
    ora PeekGap + 1
    ora PeekGap + 2
    beq GetNext

    ; The gap's address and its size take the place of the block's.
    rep #%00110000
    .a16
    .i16
    lda PeekRecord
    clc
    adc PeekRecord + HandleSize
    sta PeekRecord
    lda PeekRecord + 2
    adc PeekRecord + HandleSize + 2
    sta PeekRecord + 2

    ; Nothing uses this.
    lda PeekRecord
    bne StoreGapSize
    lda PeekRecord + 2

    ;; The size.
    StoreGapSize:
    lda PeekGap
    sta PeekRecord + HandleSize
    lda PeekGap + 2
    sta PeekRecord + HandleSize + 2
    sep #%00110000
    .a8
    .i8

    ; They go under the titles of the block's.
    ldy #12
    jsr AddSpaces
    ldx #PeekRecord - PeekCount
    jsr AddNumber::AddThreeBytes
    ldy #10
    jsr AddSpaces
    ldx #PeekRecord + HandleSize - PeekCount
    jsr AddNumber
    jsr WritePeekLine

    ;; Goes on with the next.
    GetNext:
    ldx #3

    ;; The next byte of the next handle's address, from the last.
    NextOfNext:
    lda PeekRecord + HandleNext,x
    sta PeekHandle,x
    dex
    bpl NextOfNext
    rts
.endproc
.else
;; Shows the handles of a list, a line for each, and for the used list the free memory. After ROM 00 interrupts are off
;; meanwhile. It goes back to <RunMemoryPeeker::ShowMenu>.
;; In: X = the list, an offset from <UsedList>
.proc ShowList
.if ROM_VERSION != 0
    php
    sei
.endif
    lda UsedList,x
    sta PeekHandle
    lda UsedList + 2,x
    sta PeekHandle + 2
    stz PeekCount
    stz PeekTotal
    stz PeekTotal + 2
    pea .bankbyte(FIRMWARE_BANK)
    pea PeekTitles
    ldx #TOOL_WRITE_LINE
    jsl ToolDispatcher
    sep #%00110000

    ;; The next handle.
    NextHandle:
    .a8
    .i8
    lda PeekHandle
    ora PeekHandle + 1
    ora PeekHandle + 2
    bne ShowHandle

    ; The total of the free memory. It leaves out byte 2 of the total here, so the line does not come for a whole number
    ; of banks below 256, 0 too.
    lda PeekTotal
    ora PeekTotal + 1
    ora PeekTotal + 3
    beq Return
    ldx #60

    ;; The next character of the last line, from the last.
    NextLetter:
    lda FIRMWARE_BANK + PeekTotalLine,x
    sta PeekLine,x
    dex
    bpl NextLetter
    ldx #PeekTotal - PeekCount
    jsr AddNumber::AddThreeBytes
    jsr WritePeekLine

    ;; The end of the list.
    Return:
.if ROM_VERSION != 0
    plp
.endif
    jmp RunMemoryPeeker::ShowMenu

    ;; The handle's line.
    ShowHandle:
    stz PeekLine
    ldy #HANDLE_BYTES - 1

    ;; The next byte of the handle, from the last.
    NextByte:
    lda [PeekHandle],y
    tyx
    sta PeekRecord,x
    dey
    bpl NextByte

    ; The gap after the block. The purge and the free lists have none.
    rep #%00100000
    .a16
    stz PeekGap
    stz PeekGap + 2
    lda PeekRecord + HandleNext
    ora PeekRecord + HandleNext + 2
    beq MakeLine
    ldy #2
    lda [PeekRecord + HandleNext]
    ora [PeekRecord + HandleNext],y
    beq MakeLine
    lda [PeekRecord + HandleNext]
    sec
    sbc [PeekHandle]
    sta PeekGap
    lda [PeekRecord + HandleNext],y
    sbc [PeekHandle],y
    sta PeekGap + 2
    lda PeekGap
    sec
    sbc PeekRecord + HandleSize
    sta PeekGap
    lda PeekGap + 2
    sbc PeekRecord + HandleSize + 2
    sta PeekGap + 2

    ; Adds it to the total.
    lda PeekGap
    clc
    adc PeekTotal
    sta PeekTotal
    lda PeekGap + 2
    adc PeekTotal + 2
    sta PeekTotal + 2

    ;; The line: the count, the handle, the address, the attributes, the owner, the size, the one before it and the one
    ;; after it.
    MakeLine:
    inc PeekCount
    sep #%00110000
    .a8
    ldx #0
    jsr AddNumber::AddTwoBytes
    ldx #PeekHandle - PeekCount
    jsr AddNumber::AddThreeBytes
    ldx #PeekRecord - PeekCount
    jsr AddNumber::AddThreeBytes
    ldx #PeekRecord + HandleAttributes - PeekCount
    jsr AddNumber::AddTwoBytes
    ldx #PeekRecord + HandleOwner - PeekCount
    jsr AddNumber::AddTwoBytes
    ldx #PeekRecord + HandleSize - PeekCount
    jsr AddNumber
    ldx #PeekRecord + HandlePrevious - PeekCount
    jsr AddNumber::AddThreeBytes
    ldx #PeekRecord + HandleNext - PeekCount
    jsr AddNumber::AddThreeBytes

    ; A gap of 0 bytes is not shown.
    lda PeekGap
    ora PeekGap + 1
    ora PeekGap + 2
    beq EndLine
    ldx #PeekGap - PeekCount
    jsr AddNumber::AddThreeBytes

    ;; The line is ready.
    EndLine:
    jsr WritePeekLine

    ; Goes on with the next.
    ldx #3

    ;; The next byte of the next handle's address, from the last.
    NextOfNext:
    lda PeekRecord + HandleNext,x
    sta PeekHandle,x
    dex
    bpl NextOfNext
    jmp NextHandle
.endproc
.endif
.a16
.i16

;; Adds a number of 4 bytes in hexadecimal and a space to the line.
;; In: X = the offset of its low byte from <PeekCount>
;; Entry:
;;   AddThreeBytes = adds one of 3 bytes
;;   AddTwoBytes = adds one of 2 bytes
.proc AddNumber
    .a8
    .i8
    phx
    lda PeekHandle + 1,x
    jsr AddByte
    plx

    ;; A number of 3 bytes.
    AddThreeBytes:
    phx
    lda PeekHandle,x
    jsr AddByte
    plx

    ;; A number of 2 bytes.
    AddTwoBytes:
    phx
    lda PeekCount + 1,x
    jsr AddByte
    plx
    lda PeekCount,x
    jsr AddByte
    jsr AddSpace
    rts
.endproc
.a16
.i16

;; Adds a byte in hexadecimal to the line.
;; In: A = the byte
;; Entry:
;;   AddCharacter = adds the character in A
.proc AddByte
    .a8
    .i8
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    jsr AddDigit
    pla
    and #%00001111

    ;; A digit.
    AddDigit:
    ; Characters with bit 7 set.
    ora #'0' | $80
    cmp #('9' | $80) + 1
    bcc AddCharacter
    adc #'A' - '9' - 2

    ;; A character.
    AddCharacter:
    ldx PeekLine
    sta PeekLine + 1,x
    inc PeekLine
    rts
.endproc
.a16
.i16

.if ROM_VERSION = 3
;; Adds spaces to the line.
;; In: Y = the count
.proc AddSpaces
    .a8
    .i8
    cpy #0
    beq Return

    ;; The next one.
    NextSpace:
    jsr AddSpace
    dey
    bne NextSpace

    ;; The end.
    Return:
    rts
.endproc
.a16
.i16
.endif

;; Adds a space to the line.
.proc AddSpace
    .a8
    .i8
    lda #' ' | $80
    bra AddByte::AddCharacter
.endproc
.a16
.i16

;; Writes the line and starts a new one.
;; Out: A, X, Y = 8 bits wide
.proc WritePeekLine
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pea 0
    pea PeekLine
    ldx #TOOL_WRITE_LINE
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    stz PeekLine
    rts
.endproc
.a16
.i16

.if ROM_VERSION = 3
;; The accessory's handle, for the Desk Manager: the address of <PeekerAccessory>, and a word of 0 where a handle has
;; its attributes.
PeekerHeader:
    .dword FIRMWARE_BANK + PeekerAccessory
    .word 0

;; The accessory: its name, and the addresses that start it and stop it.
PeekerAccessory:
    .byte 13, "Memory Peeker"
    .dword FIRMWARE_BANK + RunMemoryPeeker
    .dword FIRMWARE_BANK + RunMemoryPeeker::Stop

;; Waits for a key: from the Event Manager, or from the keyboard when the Event Manager gives an error.
;; Out: A = the key
.proc ReadPeekKey
    pha
    pea $FFFF
    pea 0
    pea PeekEvent
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher
    bcs ReadKeyboard
    pla
    beq ReadPeekKey
    lda PeekEvent
    cmp #EVENT_KEY_DOWN
    beq GetKey
    cmp #EVENT_AUTO_KEY
    bne ReadPeekKey

    ;; The event has the key.
    GetKey:
    lda PeekEventMessage
    rts

    ;; There is no Event Manager.
    ReadKeyboard:
    pla
    sep #%00110000
    .a8
    .i8

    ;; Waits for the keyboard.
    WaitKey:
    lda SLOW_BANK + Keyboard
    bpl WaitKey
    sta SLOW_BANK + KeyboardStrobe
    rep #%00110000
    .a16
    .i16
    and #$007F
    rts
.endproc

;; Looks for a key, and leaves it there.
;; Out: carry = set when there is one
.proc IsPeekKeyDown
    pea 0
    pea EVENT_MASK_KEYS
    pea 0
    pea PeekEvent
    ldx #TOOL_EVENT_AVAILABLE
    jsl ToolDispatcher
    bcs LookAtKeyboard
    pla
    beq NoKey
    bra HasKey

    ;; There is no Event Manager.
    LookAtKeyboard:
    pla
    sep #%00110000
    .a8
    lda SLOW_BANK + Keyboard
    rep #%00110000
    .a16
    bpl NoKey

    ;; There is a key.
    HasKey:
    sec
    rts

    ;; There is none.
    NoKey:
    clc
    rts
.endproc

;; Waits for another key when there is one: a key stops the list, and the next one lets it go on. The registers stay as
;; wide as they are.
;; Out: carry = set when one of the two is Escape
.proc CheckPeekKey
    php
    rep #%00110000
    jsr IsPeekKeyDown
    bcc GoOn
    jsr ReadPeekKey
    cmp #ESCAPE_KEY
    beq Stop
    jsr ReadPeekKey
    cmp #ESCAPE_KEY
    bne GoOn

    ;; Escape.
    Stop:
    plp
    sec
    rts

    ;; The list goes on.
    GoOn:
    plp
    clc
    rts
.endproc
.else
;; A string in characters with bit 7 set.
;; Parameters: text = the characters
.macro HighText text
    .repeat .strlen(text), index
        .byte .strat(text, index) | $80
    .endrepeat
.endmacro

;; The menu.
PeekMenu:
    .byte PeekTitles - PeekMenu - 1
    HighText "U= Used list  P= Purge list  F= Free list  Q= Quit"

;; The titles of the columns.
PeekTitles:
    .byte PeekTotalLine - PeekTitles - 1
    .byte $8D, $8D
    HighText "#    Handle  Addr  Attr  ID    Size    Prev   Next   Free"

;; The line for the total of the free memory. The count ends before the equals sign, so the number goes over it.
PeekTotalLine:
    .byte 53
    .byte $8D
    HighText "                                  Total Free Memory =        "

;; The accessory's handle, for the Desk Manager: the address of <PeekerAccessory>.
PeekerHeader:
    .dword FIRMWARE_BANK + PeekerAccessory

;; The accessory: its name, and the addresses that start it and stop it. ROM 00 has none to stop it.
PeekerAccessory:
    .byte 13, "Memory Peeker"
    .dword FIRMWARE_BANK + RunMemoryPeeker
.if ROM_VERSION = 0
    .dword 0
.else
    .dword FIRMWARE_BANK + RunMemoryPeeker::Stop
.endif

    .res $1C00 - *, 0
.endif
