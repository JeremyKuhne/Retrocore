; retrocore: style=strict
;; The BIOS's attached units, 128 to 147: the SOS devices that have no unit of their own.

;; Not 0 for an attached unit whose last character was a DLE, so that the next is a count of blanks.
AttachedDleFlags:
    .res MAX_ATTACHED

;; Reads from an attached unit.
;; In: Stack = under the return address: the block, the count of bytes, the buffer's address, the unit, a byte that is
;;   not used, and the control word
;; Out: X = the I/O result
.proc AttachedRead

    ;; The return address.
    Caller = $04

    ;; The buffer's address, in the data's banks.
    ReadBuffer = $FC

    ; Pull the return address, the block, the count and the buffer, which SOS finds through zero page.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta DeviceReadParameters::Block
    pla
    sta DeviceReadParameters::Block+1
    pla
    sta DeviceReadParameters::Count
    pla
    sta DeviceReadParameters::Count+1
    pla
    sta ReadBuffer
    pla
    sta ReadBuffer+1
    lda XBytes+DataBase+1
    sta XBytes+ReadBuffer+1
    lda #<ReadBuffer
    sta DeviceReadParameters::Buffer
    lda #0
    sta DeviceReadParameters::Buffer+1

    ; Find the unit's device, and read.
    pla
    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    tax
    lda AttachedDevices,x
    sta DeviceReadParameters::Device
    pla
    pla
    pla
    jsr DeviceRead
    tax
    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts

    NoUnit:
    pla
    pla
    pla
    ldx #IO_BAD_UNIT
    bne Done
.endproc

;; Writes to an attached unit.
;;
;; The control word's bit 2 keeps a DLE and its count from becoming blanks, and bit 3 keeps a line feed from following
;; each Return. With both set the bytes go straight to the device; otherwise they are built up on the heap and written
;; when it is full and at the end. In: Stack = under the return address: the block, the count of bytes, their address,
;; the unit, a byte that is not used,
;;   and the control word
;; Out: X = the I/O result
.proc AttachedWrite

    ;; The return address.
    Caller = $04

    ;; Not 0 to write a DLE and its count as they are.
    KeepsDle = $06

    ;; Not 0 to add no line feeds.
    AddsNoLineFeed = $07

    ;; How many bytes are left.
    BytesLeft = $08

    ;; The bytes' address.
    Bytes = $0A

    ;; The unit, less 128.
    Unit = $0C

    ;; One more than the blanks left to write for a DLE.
    Blanks = $0D

    ;; Where the next byte goes on the heap.
    Next = $0E

    ;; The address SOS writes from.
    WriteBuffer = $FC

    ; Pull the return address, the block, the count and the address.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta DeviceWriteParameters::Block
    pla
    sta DeviceWriteParameters::Block+1
    pla
    sta BytesLeft
    pla
    sta BytesLeft+1
    pla
    sta Bytes
    pla
    sta Bytes+1
    lda XBytes+DataBase+1
    sta XBytes+Bytes+1
    lda XBytes+DataBase+1
    sta XBytes+WriteBuffer+1
    lda #<WriteBuffer
    sta DeviceWriteParameters::Buffer
    lda #0
    sta DeviceWriteParameters::Buffer+1

    ; Find the unit's device.
    pla
    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    sta Unit
    tax
    lda AttachedDevices,x
    sta DeviceWriteParameters::Device

    ; Look at the control word.
    pla
    pla
    tax
    pla
    txa
    and #CONTROL_KEEP_DLE | CONTROL_NO_LINE_FEED
    cmp #CONTROL_KEEP_DLE | CONTROL_NO_LINE_FEED
    bne WriteInParts

    ; Write the bytes as they are.
    lda BytesLeft
    sta DeviceWriteParameters::Count
    lda BytesLeft+1
    sta DeviceWriteParameters::Count+1
    lda Bytes
    sta WriteBuffer
    lda Bytes+1
    sta WriteBuffer+1
    jsr DeviceWrite
    tax
    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts

    NoUnit:
    pla
    pla
    pla
    ldx #IO_BAD_UNIT
    bne Done

    ; Start building the bytes up at the top of the heap.
    WriteInParts:
    and #CONTROL_KEEP_DLE
    sta KeepsDle
    txa
    and #CONTROL_NO_LINE_FEED
    sta AddsNoLineFeed
    lda HeapTop
    sta Next
    sta WriteBuffer
    lda HeapTop+1
    sta Next+1
    sta WriteBuffer+1
    lda XBytes+DataBase+1
    sta XBytes+Next+1
    ldx BytesLeft
    jmp CheckLeft

    ; Take each byte.
    NextByte:
    ldx #0
    lda (Bytes,x)
    jsr AddCharacter
    inc Bytes
    bne Counted
    inc Bytes+1
    Counted:
    dec BytesLeft
    CheckLeft:
    bne NextByte
    dec BytesLeft+1
    bpl NextByte

    ; Write the last of them.
    jsr WriteOut
    lda Caller+1
    pha
    lda Caller
    pha
    rts

    ;; Adds a character, with what the control word asks for.
    ;; In: A = the character
    AddCharacter:
    ; After a DLE, the character gives a count of blanks, 32 more than there are.
    ldy KeepsDle
    bne NotDle
    ldy Unit
    ldx AttachedDleFlags,y
    beq CheckDle
    sec
    sbc #ASCII_SPACE - 1
    sta Blanks
    NextBlank:
    lda #ASCII_SPACE
    dec Blanks
    beq BlanksDone
    jsr AddByte
    jmp NextBlank

    BlanksDone:
    lda #0
    ldy Unit
    sta AttachedDleFlags,y
    rts

    ; A DLE is not written.
    CheckDle:
    cmp #ASCII_DLE
    bne NotDle
    lda #1
    sta AttachedDleFlags,y
    rts

    ; Return may need a line feed.
    NotDle:
    ldy AddsNoLineFeed
    bne AddOne
    cmp #ASCII_CR
    bne AddOne
    jsr AddByte
    lda #ASCII_LF
    jsr AddByte
    rts

    AddOne:
    jsr AddByte
    rts

    ;; Adds a byte, writing the others out first when they have reached the program stack. On an error it returns from
    ;; <AttachedWrite>.
    ;; In: A = the byte
    AddByte:
    tay
    sec
    lda Next
    sbc ProgramStackTop
    lda Next+1
    sbc ProgramStackTop+1
    bcc HasRoom
    jsr WriteOut
    cpx #IO_OK
    beq Store
    pla
    pla
    pla
    pla
    lda Caller+1
    pha
    lda Caller
    pha
    rts

    HasRoom:
    ldx #IO_OK
    Store:
    tya
    ldy #0
    sta (Next),y
    inc Next
    bne Added
    inc Next+1
    Added:
    rts

    ;; Writes out the bytes built up so far.
    ;; Out: X = the I/O result
    WriteOut:
    ; How many are there?
    sec
    lda Next
    sbc HeapTop
    sta DeviceWriteParameters::Count
    lda Next+1
    sbc HeapTop+1
    sta DeviceWriteParameters::Count+1
    lda DeviceWriteParameters::Count
    bne WriteThem
    lda DeviceWriteParameters::Count+1
    beq NothingToWrite

    ; Write them, and start again.
    WriteThem:
    jsr DeviceWrite
    tax
    lda HeapTop
    sta Next
    lda HeapTop+1
    sta Next+1
    rts

    NothingToWrite:
    ldx #IO_OK
    rts
.endproc

;; Resets an attached unit.
;; In: A = the unit
;; Out: X = the I/O result
.proc AttachedInit
    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    tax
    lda AttachedDevices,x
    sta DeviceRequestParameters::Device
    jmp ResetDevice

    NoUnit:
    ldx #IO_BAD_UNIT
    rts
.endproc

;; The status of an attached unit: see <UnitRequest>.
;; In: A = the unit
.proc AttachedStatus

    ;; The return address.
    Caller = $04

    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    tax
    lda AttachedDevices,x
    sta DeviceRequestParameters::Device
    lda #0
    sta UnitRequest::SplitsRemote
    jmp UnitRequest

    ; Drop the list's address and the control word.
    NoUnit:
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    pla
    pla
    pla
    lda Caller+1
    pha
    lda Caller
    pha
    ldx #IO_BAD_UNIT
    rts
.endproc

.if VERSION >= 110

;; Empties SOS's prefix.
.proc SetEmptyPrefix
    lda #1
    sta SosParameters
    lda PrefixAddress
    sta SosParameter
    lda PrefixAddress+1
    sta SosParameter+1
    SosCall SOS_SET_PREFIX, SosParameters
    rts
.endproc

;; Reads SOS's prefix into <Prefix>. Nothing calls it.
.proc GetPrefix
    lda #2
    sta SosParameters
    lda PrefixAddress
    sta SosParameter
    lda PrefixAddress+1
    sta SosParameter+1
    lda #MAX_PATHNAME
    sta SosParameter+2
    SosCall SOS_GET_PREFIX, SosParameters
    rts
.endproc
.endif
