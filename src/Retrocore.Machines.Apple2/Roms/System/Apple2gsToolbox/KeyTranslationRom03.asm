; retrocore: style=strict
;; The translation of the keys in ROM 03, before they are events ($ECDF-$EDB7). The table is a resource, whose layout
;; is in the *Toolbox Reference*'s chapter 31.

;; Translates the key that <KeyboardInterrupt> is about to post. A dead key waits for the next one, and the two make a
;; character together. When they don't, the dead key gets an event of its own first.
;; Out: carry = set for a dead key, which gets no event yet, and without the Event Manager
.proc TranslateKey
    ;; The key, in the caller's message, below the kept handle.
    Key = $09

    ;; The modifiers, in the message's high word.
    Modifiers = $0B

    ;; The address of the table of the tool sets' work areas.
    WorkAreas = $01

    phd
    lda SystemWorkAreas + 2
    pha
    lda SystemWorkAreas
    pha
    tsc
    tcd
    ldy #EVENT_MANAGER * 4
    lda [WorkAreas],y
    ply
    ply

    ; Without the Event Manager there is no table.
    cmp #0
    beq Leave
    tcd
    lda KeyTableHandle + 2
    bne HaveTable
    clc
    bra Leave

    ;; Has the table's address in the place of its handle.
    HaveTable:
    pei (KeyTableHandle + 2)
    pei (KeyTableHandle)
    ldy #2
    lda [KeyTableHandle],y
    tax
    lda [KeyTableHandle]
    sta KeyTableHandle
    stx KeyTableHandle + 2
    lda Modifiers,s
    and #EVENT_OPTION
    beq WithoutOption
    bra WithOption

    ;; Puts the handle back.
    Finish:
    pla
    sta KeyTableHandle
    pla
    sta KeyTableHandle + 2

    ;; Returns.
    Leave:
    pld
    rts

    ;; The table's second half is for the Option key.
    WithOption:
    lda Key,s
    ora #$80
    bra Translate

    ;; The first half is for the others.
    WithoutOption:
    lda Key,s

    ;; Does a dead key wait?
    Translate:
    tay
    lda [KeyTableHandle],y
    and #$00FF
    tax
    lda DeadKey
    bne FindDeadKey
    tya
    and #$80
    beq NotDead
    stx DeadKey
    ldy #DEAD_KEYS

    ;; Is it a dead key itself?
    NextDeadKey:
    lda [KeyTableHandle],y
    and #$00FF
    beq NotDead
    cmp DeadKey
    beq Wait
    iny
    iny
    bra NextDeadKey

    ;; It isn't, and it takes the key's place.
    NotDead:
    txa
    stz DeadKey
    sta Key,s
    clc
    bra Finish

    ;; It is, and it waits in <DeadKey>.
    Wait:
    sec
    bra Finish

    ;; Finds the dead key that waits.
    FindDeadKey:
    ldy #DEAD_KEYS

    ;; Is it this one?
    NextEntry:
    lda [KeyTableHandle],y
    and #$00FF
    beq PutKey
    cmp DeadKey
    beq HaveDeadKey
    iny
    iny
    bra NextEntry

    ;; Finds the character in its replacements.
    HaveDeadKey:
    lda [KeyTableHandle],y
    and #$FF00
    xba
    asl a
    clc
    adc #DEAD_KEYS
    tay
    phx

    ;; Is it this one?
    NextReplacement:
    lda [KeyTableHandle],y
    and #$00FF
    beq NoReplacement
    cmp 1,s
    beq Replace
    iny
    iny
    bra NextReplacement

    ;; X has the character that takes the key's place.
    PutKey:
    txa
    sta Key,s
    stz DeadKey
    clc
    bra Finish

    ;; Takes the replacement.
    Replace:
    plx
    lda [KeyTableHandle],y
    and #$FF00
    xba
    tax
    bra PutKey

    ;; The two don't go together. Posts the dead key by itself, as with the Option key.
    NoReplacement:
    pla
    sta Key,s

    ; Only makes room for the result.
    lda Modifiers,s
    pha
    pea EVENT_KEY_DOWN
    ora #EVENT_OPTION
    pha
    lda DeadKey
    pha
    ldx #TOOL_POST_EVENT
    jsl ToolDispatcher
    pla
    stz DeadKey
    clc
    brl Finish
.endproc
