; retrocore: style=strict
;; The Event Manager's calls for the keys in ROM 03 ($EF17-$F042).

;; SetAutoKeyLimit: sets how many events may be in the queue for a repeated key to go into it.
;; Out: A = 0 or the error, carry = set for an error
.proc SetAutoKeyLimit
    ;; The caller's limit.
    Limit = $09

    phd
    tcd
    bne SetIt
    ldx #$0603
    jml FIRMWARE_BANK + Return2::PullPageWithError

    ;; Keeps it.
    SetIt:
    lda Limit,s
    inc a
    sta AutoKeyLimit
    jml FIRMWARE_BANK + Return2 + 1
.endproc

;; GetKeyTranslation: gives the number of the keystroke translation table, from the Control Panel's settings.
;; Out: A = 0 or the error, carry = set for an error
.proc GetKeyTranslation
    ;; The caller's result.
    Number = $09

    phd
    tcd
    bne GetIt
    ldx #$0603
    bra Finish

    ;; Reads the setting.
    GetIt:
    pha
    lda #SETTING_KEY_TABLE
    pha
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    bcs PutIt
    lda #0

    ;; Puts it in the result.
    PutIt:
    tax
    pla
    sta Number,s

    ;; X has the error.
    Finish:
    pld
    txa
    cmp #1
    rtl
.endproc

;; SetKeyTranslation: gets a keystroke translation table from the resources, and keeps its number in the Control
;; Panel's settings. Without that table it takes the standard one, and else none.
;; Out: A = 0 or the error, carry = set for an error
.proc SetKeyTranslation
    ;; The caller's number of the table: 0 for none, or a negative one for that of the setting.
    Number = $09

    phd
    tcd
    bne SetIt
    ldx #$0603
    brl Finish

    ;; The Event Manager's owner is the resource application, if the Resource Manager is started.
    SetIt:
    stz KeptResourceOwner
    pea 0
    ldx #TOOL_RESOURCE_STATUS
    jsl ToolDispatcher
    pla
    beq DropOld
    pha
    ldx #TOOL_GET_CUR_RESOURCE_APP
    jsl ToolDispatcher
    pla
    sta KeptResourceOwner
    pei (EventOwner)
    ldx #TOOL_SET_CUR_RESOURCE_APP
    jsl ToolDispatcher

    ;; Is there a table already?
    DropOld:
    lda KeyTableHandle
    ora KeyTableHandle + 2
    bne ReleaseOld
    brl TakeNumber

    ;; Releases it, with its number from the setting.
    ReleaseOld:
    pha
    lda #SETTING_KEY_TABLE
    pha
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    bcc HaveOld
    tax
    pla
    brl Finish

    ;; Has its number.
    HaveOld:
    pla
    and #$00FF
    ora #KEY_TABLE_ID
    tax
    pea KEY_TABLE_TYPE
    pea KEY_TABLE_ID_HIGH
    phx
    ldx #TOOL_RELEASE_ROM_RESOURCE
    jsl ToolDispatcher
    bcc TakeNumber
    tax
    pla
    brl Finish

    ;; There is no table now.
    TakeNumber:
    stz KeyTableHandle
    stz KeyTableHandle + 2
    stz DeadKey
    lda Number,s
    bpl GetTable
    pha
    pea SETTING_KEY_TABLE
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    sta Number,s

    ;; Gets the new one, if the number isn't 0.
    GetTable:
    lda Number,s
    beq KeepNumber
    and #$00FF
    ora #KEY_TABLE_ID
    tax
    pha
    pha
    pea KEY_TABLE_TYPE
    pea KEY_TABLE_ID_HIGH
    phx
    ldx #TOOL_GET_ROM_RESOURCE
    jsl ToolDispatcher
    bcc HaveTable
    pla
    pla
    lda Number,s
    cmp #KEY_TABLE_STANDARD
    beq NoTable
    lda #KEY_TABLE_STANDARD
    sta Number,s
    bra GetTable

    ;; There is no standard one either.
    NoTable:
    lda #0
    sta Number,s
    bra KeepNumber

    ;; Keeps its handle.
    HaveTable:
    pla
    sta KeyTableHandle
    pla
    sta KeyTableHandle + 2

    ;; Keeps the number in the setting.
    KeepNumber:
    lda Number,s
    pha
    lda #SETTING_KEY_TABLE
    pha
    ldx #TOOL_WRITE_B_PARAM
    jsl ToolDispatcher
    lda #0

    ;; Puts the resource application back. The error is in X.
    Finish:
    phx
    pea 0
    ldx #TOOL_RESOURCE_STATUS
    jsl ToolDispatcher
    pla
    beq Leave
    pei (KeptResourceOwner)
    ldx #TOOL_SET_CUR_RESOURCE_APP
    jsl ToolDispatcher

    ;; Moves the return addresses over the parameter.
    Leave:
    plx
    lda 7,s
    sta Number,s
    lda 5,s
    sta 7,s
    lda 3,s
    sta 5,s
    pld
    pla
    txa
    cmp #1
    rtl
.endproc
