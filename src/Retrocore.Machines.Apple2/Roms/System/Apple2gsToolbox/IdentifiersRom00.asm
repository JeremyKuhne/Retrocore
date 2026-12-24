; retrocore: style=strict
;; The Miscellaneous Tools' calls for the IDs of the memory's owners, in ROM 00 ($9DC8-$A032).

;; GetNewID: makes a new ID of a type: one more than the last ID of the type in the table, or number 1.
;;
;; The IDs are words in a block that grows by one for each. The number is in the low byte, and the type in bits 15-12.
;; Bits 11-8 are the program's. A bug of Apple's: those of the last ID with the type go to the new one too. With number
;; 255 last there are no more IDs, whatever numbers are free.
;; Out: A = 0 or the error, carry = set for an error
.proc GetNewID
    ;; The bytes of the table with the new ID, and then the IDs that are left, two words.
    Left = $01

    ;; The type.
    Type = $05

    ;; The last ID of the type.
    Id = $07

    ;; The caller's type, and the bits of its own.
    Tag = $12

    ;; The caller's result.
    Result = $14

    phd
    phb
    pea 0
    pea 0
    pea 0
    pea 0
    tsc
    tcd

    ; Makes the table longer by an ID.
    pea 0
    pea 0
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    clc
    pla
    adc #ID_SIZE
    sta Left
    pla
    adc #0
    sta Left + 2
    lda IdTableHandle + 2
    tay
    phy
    lda IdTableHandle
    pha
    ldx Left + 2
    phx
    ldx Left
    phx
    phy
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    jsr FindIdTable
    lsr Left + 2
    ror Left
    jsr CountIdEntry
    lda Tag
    and #ID_TYPE
    sta Id
    sta Type
    bne LookForId
    ldx #ERROR_BAD_PARAMETER
    bra Finish

    ;; Looks for the last ID of the type.
    LookForId:
    lda Tag
    and #ID_AUXILIARY
    sta Tag

    ;; Looks at an ID.
    NextEntry:
    lda Left
    ora Left + 2
    beq HaveId
    lda a:0,x
    and #ID_TYPE
    cmp Type
    bne SkipEntry
    lda a:0,x
    sta Id

    ;; Goes to the next one.
    SkipEntry:
    jsr SkipIdEntry
    jsr CountIdEntry
    bra NextEntry

    ;; Adds the new ID to the table.
    HaveId:
    lda Id
    inc a
    ora Tag
    sta Result
    sta a:0,x
    ldx #0

    ; Number 255 was the last one.
    and #ID_NUMBER
    bne Finish
    ldx #ERROR_NO_ID

    ;; Ends with the error in X, or 0.
    Finish:
    phx
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    plx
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
    lda 3,s
    sbc #0
    sta 3,s
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    plx
    jmp Return2::WithError
.endproc

;; Goes to the next ID of the table, which may be in the next bank. A bug of Apple's: the next bank's number is not
;; pushed, so at the end of a bank plb takes the return address. And only the first of the two bytes is checked for the
;; end.
;; In: X = the address, B = its bank
;; Out: X = the next one's address, B = its bank
.proc SkipIdEntry
    inx
    bne SameBank
    phb
    phb
    pla
    inc a
    xba
    plb
    plb

    ;; The bank is right.
    SameBank:
    inx
    rts
.endproc

;; Takes one from <GetNewID::Left>, <DeleteID::Left> or <StatusID::Left>.
.proc CountIdEntry
    ;; The IDs that are left, two words.
    Left = $01

    sec
    lda Left
    sbc #1
    sta Left
    lda Left + 2
    sbc #0
    sta Left + 2
    rts
.endproc

;; DeleteID: takes the IDs with the parameter's type and number out of the table. An ID that is not there is no error.
;; Out: A = 0, carry = clear
.proc DeleteID
    ;; The IDs that are left, two words.
    Left = $01

    ;; The count of the IDs found, and then the bytes to take off.
    Found = $05

    ;; The ID.
    Tag = $10

    phd
    phb
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    lda Tag
    and #~ID_AUXILIARY & $FFFF
    sta Tag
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
    sta Left
    pla
    sta Left + 2
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    jsr FindIdTable
    lsr Left + 2
    ror Left

    ;; Compares an ID.
    NextEntry:
    lda Left
    ora Left + 2
    beq SetSize
    lda a:0,x
    and #~ID_AUXILIARY & $FFFF
    cmp Tag
    beq HaveId
    jsr SkipIdEntry
    jsr CountIdEntry
    bra NextEntry

    ;; Moves the IDs after it down.
    HaveId:
    inc Found
    lda Left + 2
    pha
    lda Left
    pha
    phb
    phx

    ;; Moves an ID. The last move reads the word after the table.
    NextMove:
    lda Left + 2
    ora Left
    beq Moved
    lda a:2,x
    sta a:0,x
    jsr SkipIdEntry
    jsr CountIdEntry
    bra NextMove

    ;; Goes on with the ID that is in its place now.
    Moved:
    plx
    plb
    pla
    sta Left
    pla
    sta Left + 2
    jsr CountIdEntry
    bra NextEntry

    ;; Makes the table smaller.
    SetSize:
    asl Found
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
    lda 3,s
    sbc #0
    sta 3,s
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    pla
    pla
    plb
    jmp Return2::PullPage
.endproc

;; StatusID: asks whether an ID is in the table.
;; Out: A = 0 or <ERROR_NO_ID>, carry = set for an error
.proc StatusID
    ;; The IDs that are left, two words. The high one is $FFFF when the ID is there.
    Left = $01

    ;; The ID.
    Tag = $0E

    phd
    phb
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
    sta Left
    pla
    sta Left + 2
    lsr Left + 2
    ror Left
    jsr FindIdTable
    lda Tag
    and #~ID_AUXILIARY & $FFFF
    sta Tag

    ;; Compares an ID.
    NextEntry:
    lda Left + 2
    ora Left
    beq Finish
    lda a:0,x
    and #~ID_AUXILIARY & $FFFF
    cmp Tag
    beq IsThere
    jsr SkipIdEntry
    jsr CountIdEntry
    bra NextEntry

    ;; The ID is in the table.
    IsThere:
    stz Left + 2
    dec Left + 2

    ;; Unlocks the table.
    Finish:
    lda IdTableHandle + 2
    pha
    lda IdTableHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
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
