;; ADDING HANDLERS' NAMES TO HATABS ($EEBC-$EEF8)
;;
;; PENTV's routine, which adds a device's letter and its handler's table to HATABS.

HATABS_LAST_ENTRY = $21             ;; the last entry's offset; its third byte is PUPBT1, on these machines
HANDLER_NAME_NO_ROOM = $FF          ;; Y when HATABS is full

;; PENTV: adds a device's letter and its handler's table to HATABS.
;; In: X = the letter, A = the table's address's high byte, Y = its low byte
;; Out: carry = clear when it was added, with A as it was and Y = the letter
;; Uses: X, Y
;; Errors: carry = set with X = the offset of the address in the entry that has the letter already; carry = set,
;;   Y = HANDLER_NAME_NO_ROOM when the table is full
;; See: <PENTV>, <HATABS>
HANDLER_NAME_ENTER:
    pha
    tya
    pha
    txa
    ldx #0
HANDLER_NAME_FIND:
    cmp HATABS,x
    beq HANDLER_NAME_EXISTS
    inx
    inx
    inx
    cpx #HATABS_LAST_ENTRY+1
    bmi HANDLER_NAME_FIND
    ldx #0
    tay
    lda #$00
HANDLER_NAME_FREE:
    cmp HATABS,x
    beq HANDLER_NAME_STORE
    inx
    inx
    inx
    cpx #HATABS_LAST_ENTRY+1
    bmi HANDLER_NAME_FREE
    pla
    pla
    ldy #HANDLER_NAME_NO_ROOM
    sec
    rts
HANDLER_NAME_EXISTS:
    pla
    tay
    pla
    inx
    sec
    rts
HANDLER_NAME_STORE:
    tya
    sta HATABS,x
    pla
    sta HATABS+1,x
    pla
    sta HATABS+2,x
    clc
    rts
