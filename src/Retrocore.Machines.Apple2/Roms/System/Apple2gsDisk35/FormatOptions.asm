; retrocore: style=strict
;; The choices for a format, which only ROM 03 has ($4397-$4500 of its bank $FF).
;;
;; GS/OS asks a drive how its disks can be formatted, with the subcall $0003 of its device status call. ROM 03 answers
;; for two kinds of disk, <KIND_ONE_SIDE> with an interleave of 2, and <KIND_TWO_SIDES> with 2 or 4; it knows of more
;; kinds in <KindBlocks> and <FormatKinds>, but offers no others. An option's number is its kind's, but
;; <OPTION_INTERLEAVE_2>.

;; Command 11: gives the options in a list, for GS/OS's call of that name. The list starts with 8 bytes: the count of
;; options, the count of those to show, the one to recommend and the disk's own kind. Each option then has 16 bytes: its
;; number, the option that goes with it, which stays 0, <FormatKinds>'s flags, the count of blocks in 4 bytes, the bytes
;; of a block, the interleave and the size in kilobytes. The disk is read when its kind is not known.
;; In: BufferPointer = the list
;; In: Parameters = the size of the list, from 58. All of it is cleared up to 768 bytes, and 513 bytes of a longer one
;; Out: X, Y = 56, the count of its bytes
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER> or <ERROR_OFFLINE>
.proc GetFormatOptions
    clc
    jsr CheckDisk
    bcc TestKind

    ; An error ends it only when there is no disk in the drive.
    bvc TestKind

    ;; Ends with the error in A.
    Fail:
    brl SetError

    ;; Reads a disk that is not known. One that does not read has no kind.
    TestKind:
    bpl TestSize
    jsr IdentifyDisk
    bcc TestSize
    cmp #ERROR_OFFLINE
    beq Fail
    bra TestSize

    ;; The list is too small.
    BadSize:
    sep #%00110000
    lda #ERROR_BAD_CONTROL_PARAMETER
    bra Fail

    ;; Checks the list's size.
    TestSize:
    rep #%00010000
    .i16
    ldy Parameters
    dey
    bmi BadSize
    cpy #$300
    bcc TestSmall
    ldy #$200

    ;; The options must fit.
    TestSmall:
    cpy #OPTIONS_SIZE + 1
    bcc BadSize
    lda #0

    ;; Clears the list, but for its first byte.
    Clear:
    sta [BufferPointer],y
    dey
    bne Clear
    sep #%00010000
    .i8

    ; Two options so far, both to show, and the one to recommend.
    lda #2
    sta [BufferPointer],y
    iny
    iny
    lda #2
    sta [BufferPointer],y
    iny
    iny
    lda #OPTION_INTERLEAVE_2
    sta [BufferPointer],y
    ldx a:Drive
    lda a:DriveStates,x
    and #STATE_KIND
    iny
    iny
    sta [BufferPointer],y
    rep #%00100000
    .a16
    lda #OPTIONS_HEADER_SIZE
    clc
    adc BufferPointer
    sta OptionPointer
    sep #%00100000
    .a8
    lda BufferPointer + 2
    bcc StoreBank
    inc a

    ;; The bank, after a carry.
    StoreBank:
    sta OptionPointer + 2
    lda #OPTION_INTERLEAVE_2
    jsr PutOption
    lda #KIND_ONE_SIDE
    jsr PutOption
    ldx #OPTIONS_SIZE
    ldy #0
    clc
    rts
.endproc

;; Puts an option in the list, and after it the one that <FormatKinds> links to it, which it adds to both counts.
;; In: A = the option
;; In: OptionPointer = the place, whose bytes are 0
;; Out: OptionPointer = the place after it
.proc PutOption
    ldy #0

    ;; The option in A.
    Put:
    sta [OptionPointer]
    tax
    lda l:FIRMWARE_BANK + FormatKinds,x
    and #KIND_FLAGS
    ldy #4
    sta [OptionPointer],y
    lda l:FIRMWARE_BANK + FormatKinds,x
    lsr a
    lsr a
    lsr a
    lsr a
    ldy #12
    sta [OptionPointer],y
    lda l:FIRMWARE_BANK + KindBlocks,x
    ldy #6
    sta [OptionPointer],y
    iny
    lda l:FIRMWARE_BANK + KindBlocks + 1,x
    sta [OptionPointer],y
    ldy #11
    lda #>BLOCK_SIZE
    sta [OptionPointer],y

    ; The size in kilobytes is half the count of blocks.
    lda l:FIRMWARE_BANK + KindBlocks + 1,x
    lsr a
    ldy #15
    sta [OptionPointer],y
    lda l:FIRMWARE_BANK + KindBlocks,x
    ror a
    dey
    sta [OptionPointer],y
    lda OptionPointer
    clc
    adc #OPTION_SIZE
    sta OptionPointer
    bcc TestLink
    rep #%00100000
    .a16
    inc OptionPointer + 1
    sep #%00100000
    .a8

    ;; Goes on with the option that is linked, if there is one.
    TestLink:
    lda l:FIRMWARE_BANK + FormatKinds + 1,x
    beq Return
    tax
    ldy #2
    lda [BufferPointer],y
    inc a
    sta [BufferPointer],y
    ldy #0
    lda [BufferPointer],y
    inc a
    sta [BufferPointer],y
    txa
    bra Put

    ;; The option is in the list.
    Return:
    rts
.endproc

;; What <PutOption> says of each option, by its number: the interleave times 16 with <KIND_FLAGS>, and the option that
;; it links to, or 0.
FormatKinds:
    .byte 0, 0
    .byte 2 << 4 | KIND_APPLE | KIND_KILOBYTES, 0
    .byte 4 << 4 | KIND_APPLE | KIND_KILOBYTES, 0
    .byte 1 << 4 | KIND_APPLE | KIND_MEGABYTES, 0
    .byte 1 << 4 | KIND_APPLE | KIND_MEGABYTES, 0
    .byte 3 << 4 | KIND_APPLE, 0
    .byte 2 << 4 | KIND_APPLE | KIND_KILOBYTES, KIND_TWO_SIDES
.assert * - FormatKinds = DISK_KINDS * 2, "Each kind has two bytes."

    ; Not used.
    .byte 0, 0

;; Command 10: chooses one of <GetFormatOptions>'s options for the next format. The list has the option's number, or 0
;; to take the choice back, and may have an interleave, 1 to 8, for it; each has 2 bytes. An odd number, or one from 13,
;; is an error, but a kind of <KindBlocks> that is not offered is not.
;; In: BufferPointer = the list
;; In: Parameters = the count of its bytes: 0, 2 or 4; 0 takes the format back, but not the drive's choice
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER> or <ERROR_BAD_CONTROL>
.proc SetFormatOptions
    lda Parameters + 1
    beq TestSize

    ;; The size, or the interleave, is wrong.
    BadList:
    lda #ERROR_BAD_CONTROL_PARAMETER
    brl SetError

    ;; There is no such option.
    BadOption:
    lda #ERROR_BAD_CONTROL
    brl SetError

    ;; Checks the size.
    TestSize:
    lda Parameters
    beq TakeBack
    cmp #5
    bcs BadList
    lsr a
    bcs BadList
    lda [BufferPointer]
    cmp #OPTION_INTERLEAVE_2 + 1
    bcs BadOption
    and #1
    bne BadOption
    ldx a:Drive
    lda [BufferPointer]
    bne Choose

    ;; Takes the choice back. Without a list, X still is the command's number times 2 from <RunCommandDefault>, 20: the
    ;; format goes back too, but the byte that changes is one of <Marks>, a place that every sector fills.
    TakeBack:
    lda #KIND_TWO_SIDES
    sta a:ChosenFormats,x
    jsr TakeBackFormat
    bra Return

    ;; Keeps the option, with its sides and its interleave.
    Choose:
    ldy #TWO_SIDES
    sty a:FormatSides
    cmp #KIND_ONE_SIDE
    bne Keep
    stz a:FormatSides

    ;; The interleave is the table's when the list has none.
    Keep:
    sta a:ChosenFormats,x
    tax
    lda l:FIRMWARE_BANK + FormatKinds,x
    lsr a
    lsr a
    lsr a
    lsr a
    sta a:Interleave
    lda Parameters
    cmp #4
    bcc Return
    ldy #2
    lda [BufferPointer],y
    beq Return
    cmp #MOST_INTERLEAVE + 1
    bcs BadList
    sta a:Interleave

    ;; No error.
    Return:
    clc
    rts
.endproc

;; Goes back to a format of two sides with an interleave of 4, if the drive has an option from <SetFormatOptions>.
;; In: X = the drive
;; Keeps: X, Y
.proc TakeBackFormat
    lda a:ChosenFormats,x
    beq Return
    lda #TWO_SIDES
    sta a:FormatSides
    lda #DEFAULT_INTERLEAVE
    sta a:Interleave
    stz a:ChosenFormats,x

    ;; The format is as at the start.
    Return:
    rts
.endproc
