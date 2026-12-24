; retrocore: style=strict
;; The Miscellaneous Tools' calls that pack and unpack bytes ($A0F0-$A4BB). A packet starts with a byte that has its
;; kind in bits 7-6 and a count less one in the rest. The kinds are <PACKET_BYTES> for bytes that follow as they are,
;; <PACKET_REPEATED> for the next byte some times, <PACKET_FOURS> for the next four bytes some times, and
;; <PACKET_REPEATED_FOURS> for the next byte four times as often.

;; PackBytes: packs bytes until they or the room for them end. It moves the caller's pointer and size on, for the next
;; call.
;;
;; It looks for 8 bytes whose halves are equal. Without them at the next four places, it writes the bytes before them.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
.proc PackBytes
    ;; The next byte to pack.
    Source = $01

    ;; Where the next packet goes.
    Packet = $05

    ;; The end of the room, less the bytes of the longest packet.
    End = $09

    ;; The packet before, or -1.
    LastPacket = $0D

    ;; The bytes that are left.
    Left = $11

    ;; After a packet <PACKET_REPEATED_FOURS>: its byte, and the byte after it.
    LastBytes = $13

    ;; The bytes of the variables.
    LOCAL_BYTES = $14

    ;; The caller's D.
    OldDirect = $15

    ;; The bytes of the room.
    RoomSize = $1D

    ;; Where the packets go.
    Room = $1F

    ;; The address of the count of bytes to pack.
    SizeAddress = $23

    ;; The address of the pointer to them.
    PointerAddress = $27

    ;; The caller's result: the bytes of the packets.
    Result = $2B

    phd
    tsc
    sec
    sbc #LOCAL_BYTES
    tcs
    tcd
    lda [PointerAddress]
    tax
    ldy #2
    lda [PointerAddress],y
    sta Source + 2
    stx Source
    lda [SizeAddress]
    sta Left
    lda RoomSize
    sec
    sbc #LONGEST_PACKET
    clc
    adc Room
    sta End
    lda Room + 2
    sta Packet + 2
    adc #0
    sta End + 2
    lda Room
    sta Packet
    lda #0

    ; This writes even when there is nothing to pack. The size 0 then counts as 65,536, so it packs memory until the
    ; room is full.
    tay
    sta [Packet],y

    ; The two bytes start out different.
    sta LastBytes
    inc LastBytes
    lda #$FFFF
    sta LastPacket
    sta LastPacket + 2

    ;; Do four bytes repeat here?
    NextPacket:
    jsr CheckFours
    bcc CountFours
    jmp LookAhead

    ;; X has how often they do.
    CountFours:
    ldx #1

    ;; Do the next four repeat them?
    NextFour:
    jsr CheckFours
    bcs HaveFours
    cpx #PACKET_COUNTS
    beq HaveFours
    lda Left
    beq HaveFours
    sec
    sbc #4
    bcc HaveFours
    lda Source
    clc
    adc #4
    sta Source
    lda Source + 2
    adc #0
    sta Source + 2
    inx
    lda Left
    sec
    sbc #4
    sta Left
    bra NextFour

    ;; The four bytes are repeated.
    HaveFours:
    dex
    phx
    jsr CountEqual
    beq HaveRun
    pla
    ora #PACKET_FOURS
    ldy #0
    sta [Packet],y
    lda [Source],y
    iny
    sta [Packet],y
    iny
    lda [Source],y
    sta LastBytes
    iny
    sta [Packet],y
    lda Packet
    sta LastPacket
    clc
    adc #LONGEST_PACKET
    sta Packet
    lda Packet + 2
    sta LastPacket + 2
    adc #0
    sta Packet + 2
    bra TakeFour

    ;; The four bytes are equal, so one is enough.
    HaveRun:
    pla
    ora #PACKET_REPEATED_FOURS
    sta [Packet]
    ldy #3
    lda [Source],y
    sta LastBytes
    ldy #1
    sta [Packet],y
    lda Packet
    sta LastPacket
    clc
    adc #2
    sta Packet
    lda Packet + 2
    sta LastPacket + 2
    adc #0
    sta Packet + 2

    ;; The last four bytes.
    TakeFour:
    ldx #4
    jmp TakeBytes

    ;; Y has the bytes before a repeat, up to four.
    LookAhead:
    jsr CheckFours
    bcc HaveOther
    iny
    cpy #4
    bcc LookAhead

    ;; Has the bytes to write in one of the other packets.
    HaveOther:
    phy
    ldy #0
    jsr CountEqual
    txa
    plx
    ldy #0
    pha
    txa
    sec
    sbc 1,s
    bcc LimitCount
    lda 1,s
    tax

    ;; X has the smaller of the bytes that are equal and the bytes before the repeat.
    LimitCount:
    pla
    txa
    cmp Left
    bcc CheckLast
    ldx Left

    ;; If the packet before is one <PACKET_REPEATED_FOURS> and the next byte is the same, these bytes make it longer.
    CheckLast:
    lda LastBytes
    xba
    cmp LastBytes
    bne WriteRun
    lda LastPacket + 2
    cmp #$FFFF
    beq WriteRun
    lda [LastPacket],y
    and #$FF
    cmp #PACKET_REPEATED_FOURS
    bne WriteRun

    ; Four bytes less one, and the new ones.
    txa
    clc
    adc #3
    ora #PACKET_REPEATED
    pha
    lda [LastPacket],y
    and #$FF00
    sta [LastPacket],y
    pla
    ora [LastPacket],y
    sta [LastPacket],y

    ;; X bytes are packed.
    TakeBytes:
    txa
    clc
    adc Source
    sta Source
    lda Source + 2
    adc #0
    sta Source + 2
    phx
    lda Left
    sec
    sbc 1,s
    plx
    sta Left
    cmp #0
    bne CheckRoom
    jmp Finish

    ;; Is there room for another packet?
    CheckRoom:
    lda Packet + 2
    cmp End + 2
    bne GoOn
    lda Packet
    cmp End
    bcc GoOn
    jmp Finish

    ;; Goes on with the next packet.
    GoOn:
    ldy #0
    jmp NextPacket

    ;; Three or four equal bytes make a packet.
    WriteRun:
    cpx #3
    bcc WriteBytes
    beq ThreeEqual
    lda #PACKET_REPEATED_FOURS
    bra WriteTwo

    ;; Three of them.
    ThreeEqual:
    lda #PACKET_REPEATED | 2

    ;; Writes the kind and the byte.
    WriteTwo:
    pha
    lda [Source],y
    and #$FF
    xba
    sta [Packet],y
    pla
    ora [Packet],y
    sta [Packet],y
    txy
    dey
    lda [Source],y
    sta LastBytes
    ldy #0

    ;; The packet has two bytes.
    MoveOn:
    lda Packet
    sta LastPacket
    clc
    adc #2
    sta Packet
    lda Packet + 2
    sta LastPacket + 2
    adc #0
    sta Packet + 2
    bra TakeBytes

    ;; One or two bytes go as they are, in the packet before if it has the kind and room.
    WriteBytes:
    lda LastPacket + 2
    cmp #$FFFF
    beq NewBytes
    lda [LastPacket],y
    and #PACKET_KINDS
    cmp #PACKET_BYTES
    bne NewBytes
    lda [LastPacket],y
    and #$FF
    cmp #PACKET_BYTES | (PACKET_COUNTS - 1)
    beq NewBytes
    cpx #2
    bne AddBytes
    cmp #PACKET_BYTES | (PACKET_COUNTS - 2)
    bne AddBytes

    ; The packet before has room for only one.
    ldx #1

    ;; Makes the packet before longer.
    AddBytes:
    txa
    clc
    adc [LastPacket],y
    sta [LastPacket],y
    lda [Source],y
    sta LastBytes
    sta [Packet],y
    txa
    clc
    adc Packet
    sta Packet
    lda Packet + 2
    adc #0
    sta Packet + 2
    jmp TakeBytes

    ;; Starts a packet with one byte.
    NewBytes:
    lda [Source],y
    sta LastBytes
    and #$FF
    xba
    sta [Packet],y
    ldx #1
    bra MoveOn

    ;; Gives the results.
    Finish:
    lda Packet
    sec
    sbc Room
    sta Result

    ; The bytes that this call took come off the size.
    lda Source
    sec
    sbc [PointerAddress]
    pha
    lda [SizeAddress]
    sec
    sbc 1,s
    sta [SizeAddress]
    pla
    lda Source
    sta [PointerAddress]
    lda Source + 2
    ldy #2
    sta [PointerAddress],y
    lda OldDirect
    tcd

    ; The two return addresses move over the parameters.
    lda 23,s
    sta 37,s
    lda 25,s
    sta 39,s
    lda 27,s
    sta 41,s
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

;; Counts the equal bytes from <PackBytes::Source> on.
;; In: Y = 0
;; Out: X = 1 to 4, zero = set for 4
.proc CountEqual
    ldx #1
    lda [PackBytes::Source],y
    xba
    cmp [PackBytes::Source],y
    bne Finish
    inx
    iny
    cmp [PackBytes::Source],y
    bne Finish
    inx
    iny
    cmp [PackBytes::Source],y
    bne Finish
    inx
    cpx #4

    ;; Returns.
    Finish:
    rts
.endproc

;; Compares the four bytes at <PackBytes::Source> and Y with the next four.
;;
;; The test of the size takes one of 32,776 or more bytes for a negative one, so a repeat of four bytes only counts
;; below that.
;; In: Y = the offset
;; Out: carry = clear if they are equal and 8 bytes are left
;; Keeps: X, Y
.proc CheckFours
    phy
    lda [PackBytes::Source],y
    iny
    iny
    iny
    iny
    cmp [PackBytes::Source],y
    bne Different
    dey
    dey
    lda [PackBytes::Source],y
    iny
    iny
    iny
    iny
    cmp [PackBytes::Source],y
    bne Different
    lda PackBytes::Left
    sec
    sbc #8
    bmi Different
    ply
    clc
    rts

    ;; They are not equal.
    Different:
    ply
    sec
    rts
.endproc

;; UnPackBytes: unpacks packets until they or the room for the bytes end. It moves the caller's pointer and size on,
;; for the next call.
;;
;; A bug of Apple's: the check of the room takes a packet of <PACKET_FOURS> for half as long as it is, so it can write
;; past the end.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
.proc UnPackBytes
    ;; The next byte of the packets.
    Packet = $01

    ;; Where the next byte goes.
    Place = $05

    ;; The end of the packets.
    End = $09

    ;; The packet's first byte, and the one after it.
    Kind = $0D

    ;; <Kind> as a high byte, for bit.
    KindTest = $0C

    ;; The bytes of room that are left.
    Left = $11

    ;; The bytes of the variables.
    LOCAL_BYTES = $14

    ;; The caller's D.
    OldDirect = $15

    ;; The address of the count of bytes to unpack.
    SizeAddress = $1D

    ;; The address of the pointer to their place.
    PointerAddress = $21

    ;; The bytes of the packets.
    PacketsSize = $25

    ;; The packets.
    Packets = $27

    ;; The caller's result: the bytes of the packets that are done.
    Result = $2B

    phd
    tsc
    sec
    sbc #LOCAL_BYTES
    tcs
    tcd
    lda [PointerAddress]
    tax
    ldy #2
    lda [PointerAddress],y
    sta Place + 2
    stx Place
    lda [SizeAddress]
    sta Left
    lda Packets
    sta Packet
    clc
    adc PacketsSize
    sta End
    lda Packets + 2
    sta Packet + 2
    adc #0
    sta End + 2

    ;; X has the count less one.
    NextPacket:
    ldy #0
    lda [Packet],y
    sta Kind
    and #PACKET_COUNTS - 1
    tax
    inc Packet
    bne GetKind
    inc Packet + 2

    ;; Negative and overflow have the kind.
    GetKind:
    bit KindTest
    bmi CheckFours
    bvs GetByte
    bra HaveBytes

    ;; The kind is one of the two with fours.
    CheckFours:
    bvs HaveRepeatedFours
    bra HaveFours

    ;; The packet does not fit.
    NoRoom:
    pla
    jmp Finish

    ;; The bytes follow as they are.
    HaveBytes:
    ; The other kinds have a word on the stack too.
    pha
    bra CheckRoom

    ;; Has the byte twice on the stack, to write a word at a time.
    GetByte:
    lda Kind
    and #$FF00
    pha
    xba
    ora 1,s
    sta 1,s
    bra CheckRoom

    ;; Four times the count.
    HaveRepeatedFours:
    inx
    txa
    asl a
    asl a
    tax
    dex
    bra GetByte

    ;; Twice the count, for the loop.
    HaveFours:
    inx
    txa
    asl a
    tax
    dex
    pha

    ;; Is there room, and is the packet complete?
    CheckRoom:
    cpx Left
    bcs NoRoom
    lda #1
    bit KindTest
    bvs CheckEnd
    bmi FourFollow
    txa
    inc a
    bra CheckEnd

    ;; Four bytes follow.
    FourFollow:
    lda #4

    ;; A has the bytes that follow.
    CheckEnd:
    clc
    adc Packet
    pha
    lda Packet + 2
    adc #0
    cmp End + 2
    bcc Drop
    pla
    cmp End
    bcc StartWriting
    beq StartWriting
    bra NoRoom

    ;; Takes the low word off the stack.
    Drop:
    pla

    ;; Writes the bytes.
    StartWriting:
    cpx #0

    ;; X has the bytes less one.
    NextWord:
    bmi MoveOn
    bit KindTest
    bmi CheckRepeated
    bvs WriteSame
    cpx #0
    beq LastByte
    lda [Packet],y
    sta [Place],y
    iny
    iny
    jmp CountDown

    ;; Writes a byte that is left over.
    LastByte:
    sep #%00100000
    .a8
    lda [Packet],y
    sta [Place],y
    rep #%00100000
    .a16
    iny
    jmp CountDown

    ;; Writes the byte twice.
    WriteSame:
    cpx #0
    beq LastSame
    lda 1,s
    sta [Place],y
    iny
    iny
    jmp CountDown

    ;; Writes one that is left over.
    LastSame:
    sep #%00100000
    .a8
    lda 1,s
    sta [Place],y
    rep #%00100000
    .a16
    iny
    jmp CountDown

    ;; The two kinds with fours.
    CheckRepeated:
    bvs WriteSame
    lda [Packet]
    sta [Place],y
    phy
    ldy #2
    lda [Packet],y
    ply
    iny
    iny
    sta [Place],y
    iny
    iny

    ;; Has written two.
    CountDown:
    dex
    dex
    bra NextWord

    ;; Goes to the next packet.
    MoveOn:
    pla
    lda Kind
    and #PACKET_COUNTS - 1
    inc a
    bit KindTest
    bmi CheckKind
    bvc AddBytes

    ;; One byte followed.
    OneByte:
    lda #1

    ;; A has the bytes that followed.
    AddBytes:
    clc
    adc Packet
    sta Packet
    lda Packet + 2
    adc #0
    sta Packet + 2
    bra TakeRoom

    ;; Four bytes, or one.
    CheckKind:
    bvs OneByte
    lda #4
    bra AddBytes

    ;; Y has the bytes that were written.
    TakeRoom:
    tya
    clc
    adc Place
    sta Place
    lda Place + 2
    adc #0
    sta Place + 2
    tya
    sta Kind
    lda Left
    sec
    sbc Kind
    sta Left
    jmp NextPacket

    ;; Gives the results.
    Finish:
    ; The byte that did not start a packet does not count.
    lda Packet
    sec
    sbc Packets
    dec a
    sta Result
    lda Place
    sec
    sbc [PointerAddress]

    ; The bytes that this call wrote come off the size.
    pha
    lda [SizeAddress]
    sec
    sbc 1,s
    sta [SizeAddress]
    pla
    lda Place
    sta [PointerAddress]
    lda Place + 2
    ldy #2
    sta [PointerAddress],y
    lda OldDirect
    tcd

    ; The two return addresses move over the parameters.
    lda 23,s
    sta 37,s
    lda 25,s
    sta 39,s
    lda 27,s
    sta 41,s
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
