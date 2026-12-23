; retrocore: style=strict
;; The linked lists of the transactions and the timers ($1E33-$1FAD).

;; Calls a routine for each entry of a list, until it returns with carry set.
;; The stack has the address of the list's head less Y, and then the routine; <WalkList> takes both. The routine gets
;; the entry in <ThisEntry>, the one before it in <PreviousEntry> and the one after it in <NextEntry>, and may take the
;; entry out of the list with <UnlinkEntry>.
;; In: Y = the offset of the link in an entry
;; Out: Y = the offset
.proc WalkList
    rep #%00110000
    lda 5,s
    sta PreviousEntry
    lda #.bankbyte(NETWORK_BANK)
    sta PreviousEntry + 2
    tyx
    lda [PreviousEntry],y
    sta ThisEntry
    iny
    iny
    lda [PreviousEntry],y
    sta ThisEntry + 2
    txy
    sty WalkOffset

    ;; Goes on with <ThisEntry>, or ends when it is 0.
    NextInList:
    lda ThisEntry
    ora ThisEntry + 2
    beq Finish
    lda [ThisEntry],y
    sta NextEntry
    tyx
    iny
    iny
    lda [ThisEntry],y
    sta NextEntry + 2
    phx
    txy

    ; Calls the routine, whose address less 1 goes on the stack after the return address.
    pea WalkList::Called - 1
    lda 7,s
    dec a
    pha
    rts

    ;; The routine returned: goes on unless carry is set.
    Called:
    rep #%00110000
    ply
    bcs Finish
    lda ThisEntry
    sta PreviousEntry
    lda ThisEntry + 2
    sta PreviousEntry + 2
    lda NextEntry
    sta ThisEntry
    lda NextEntry + 2
    sta ThisEntry + 2
    brl NextInList

    ;; Takes the arguments off the stack.
    Finish:
    lda 1,s
    sta 5,s
    tsc
    clc
    adc #4
    tcs
    rts
.endproc

;; Takes <ThisEntry> out of its list. The entry before it is then <ThisEntry>.
;; In: Y = the offset of the link
;; Keeps: Y
.proc UnlinkEntry
    tyx

    ; The entry before gets the link.
    lda NextEntry
    sta [PreviousEntry],y
    iny
    iny
    lda NextEntry + 2
    sta [PreviousEntry],y
    ldy GuardDepth
    beq Unlinked

    ;; Corrects each place in <WalkGuards> that has the entry.
    CorrectGuard:
    lda ThisEntry + 2
    cmp WalkGuards + 2,y
    bne NextGuard
    lda ThisEntry
    cmp WalkGuards,y
    bne NextGuard
    lda PreviousEntry
    sta WalkGuards,y
    lda PreviousEntry + 2
    sta WalkGuards + 2,y

    ;; Goes on with the guard before it.
    NextGuard:
    dey
    dey
    dey
    dey
    bne CorrectGuard

    ;; Goes back to the entry before.
    Unlinked:
    lda PreviousEntry
    sta ThisEntry
    lda PreviousEntry + 2
    sta ThisEntry + 2
    txy
    rts
.endproc

;; <UnlinkEntry> for a jsl. Nothing in the ROM calls it.
;; In: Y = the offset of the link
.proc UnlinkEntryFar
    jsr UnlinkEntry
    rtl
.endproc

;; Keeps <ThisEntry> in <WalkGuards>, where the changes of a list correct it while a program's routine runs.
.proc GuardWalk
    ldx GuardDepth
    inx
    inx
    inx
    inx
    stx GuardDepth
    lda ThisEntry
    sta WalkGuards,x
    lda ThisEntry + 2
    sta WalkGuards + 2,x
    rts
.endproc

;; Takes <ThisEntry> back, with <NextEntry>.
;; In: Y = the offset of the link
;; Keeps: Y
.proc UnguardWalk
    ldx GuardDepth
    lda WalkGuards + 2,x
    sta ThisEntry + 2
    lda WalkGuards,x
    sta ThisEntry
    dex
    dex
    dex
    dex
    lda [ThisEntry],y
    sta NextEntry
    iny
    iny
    lda [ThisEntry],y
    sta NextEntry + 2
    dey
    dey
    stx GuardDepth
    rts
.endproc

;; Puts an entry first in a list.
;; The stack has the address of the list's head less Y, and then the entry's address with its bank; <LinkEntry> takes
;; both.
;; In: Y = the offset of the link in an entry
.proc LinkEntry
    plx
    pla
    sta ThisEntry
    pla
    sta ThisEntry + 2
    pla

    ; <PreviousEntry> is the head's address less Y here.
    sta PreviousEntry
    phx
    tyx
    lda (PreviousEntry),y
    sta [ThisEntry],y
    iny
    iny
    lda (PreviousEntry),y
    sta [ThisEntry],y

    ; The head gets the new entry's address.
    lda ThisEntry + 2
    sta (PreviousEntry),y
    txy
    lda ThisEntry
    sta (PreviousEntry),y
    ldy GuardDepth
    beq Done

    ;; Corrects each guard that has the list's head.
    CorrectGuard:
    lda PreviousEntry
    cmp WalkGuards,y
    bne NextGuard
    lda #.bankbyte(NETWORK_BANK)
    cmp WalkGuards + 2,y
    bne NextGuard
    lda ThisEntry + 2
    sta WalkGuards + 2,y
    lda ThisEntry
    sta WalkGuards,y

    ;; Goes on with the guard before it.
    NextGuard:
    dey
    dey
    dey
    dey
    bne CorrectGuard

    ;; Returns.
    Done:
    rts
.endproc

;; Finds the entry of a list whose fields match, and makes it the call's list. Its fields start at offset 8.
;; The stack has the address of the list's head less Y, and then the table that says for each field what it has to
;; match; <FindEntry> takes both. A byte of the table is an offset in <FieldSource>, or 0 for a field that may have any
;; value. From a byte with <FIELD_IN_HEADER> on, the bytes are offsets in <TransactionHeader>. <FIELDS_END> ends the
;; table.
;; In: Y = the offset of the link in an entry
;; Out: CallList = the entry, zero = set when there is none
.proc FindEntry
    rep #%00110000
    tyx
    stz EntryFound
    stz CopyingFields
    pla
    sta WalkReturn
    pla
    sec
    sbc #FIELDS_START
    sta OtherEntry
    phk
    phk
    pla
    sta OtherEntry + 2
    pea CopyFields::MatchFields
    jsr WalkList
    pei (WalkReturn)
    lda EntryFound
    rts
.endproc

;; Copies fields to <ThisEntry>, from where a table for <FindEntry> says. <OtherEntry> has the table's address less 8.
;; Entry:
;;   MatchFields = compares them, for <WalkList>, when <CopyingFields> is 0
;; Out: carry = set for an entry that matches
.proc CopyFields
    sep #%00110000
    .a8
    .i8
    lda #1
    sta CopyingFields

    ;; <WalkList>'s routine: compares, when <CopyingFields> is 0.
    MatchFields:
    .a16
    .i16
    sep #%01110000
    .a8
    .i8
    ldy #FIELDS_START - 1

    ;; Goes on with the next field.
    NextField:
    iny
    lda [OtherEntry],y
    beq NextField
    bpl LoadField
    inc a
    beq EndOfTable
    dec a
    and #~FIELD_IN_HEADER & $FF
    rep #%01000000

    ;; Loads the field, by overflow from <FieldSource> or <TransactionHeader>.
    LoadField:
    phy
    tay
    lda [FieldSource],y
    bvs UseField
    lda TransactionHeader,y

    ;; Copies or compares the field.
    UseField:
    ply
    ldx CopyingFields
    beq CompareField
    sta [ThisEntry],y
    bra NextField

    ;; Compares it.
    CompareField:
    cmp [ThisEntry],y
    beq NextField
    clc

    ;; Goes on with the next entry, or ends the copy.
    NoMatch:
    rep #%00110000
    .a16
    .i16
    rts

    ;; Every field matches: takes the entry.
    EndOfTable:
    .a8
    .i8
    ldx CopyingFields
    bne NoMatch
    rep #%00110000
    .a16
    .i16
    lda ThisEntry
    sta CallList
    lda ThisEntry + 2
    sta CallList + 2
    inc EntryFound
    sec
    rts
.endproc
