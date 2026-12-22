;; DUP.SYS: SAVING A BINARY FILE
;;
;; Option K.

;; Option K: saves memory as a binary file, with an address to start at once loaded (INIT) and one to run (RUN), if
;; they are given. With /A after the name it is added to the end of the file there.
;; See: <SAVE_FILE>
SAVE_OPTION:
    .word SAVE_TEXT

    lda #0
    sta SAVE_INIT+1
    sta SAVE_RUN+1
    jsr READ_NAME

    ; The option after the name, for later, and the name's end without what follows it.
    lda OPTION_LETTER
    pha
    ldx NAME_PLACE
    lda #EOL
    sta NAMES-1,x
    jsr READ_ADDRESS
    sta VECTOR_SEGMENT
    stx VECTOR_SEGMENT+1
    cpx #>SAVE_LOW_END
    bcs SAVE_END_ADDRESS
    dec SAVE_NEEDS_MEMORY+1
SAVE_END_ADDRESS:
    jsr READ_ADDRESS
    sta VECTOR_SEGMENT+2
    stx VECTOR_SEGMENT+3
    sec
    sbc VECTOR_SEGMENT
    sta SAVE_LENGTH_LOW+1
    txa
    sbc VECTOR_SEGMENT+1
    bpl SAVE_ADDRESSES
    jmp MENU                        ; the length less one is 32K or more, as when the end is just before the start
SAVE_ADDRESSES:
    sta SAVE_LENGTH_HIGH+1
    cpy #EOL
    beq SAVE_OPEN
    jsr READ_ADDRESS
    sta INITAD
    stx INITAD+1
    ora INITAD+1
    beq SAVE_RUN_ADDRESS
    dec SAVE_INIT+1
SAVE_RUN_ADDRESS:
    cpy #EOL
    beq SAVE_OPEN
    jsr READ_ADDRESS
    jsr TEST_INPUT
    sta RUNAD
    stx RUNAD+1
    ora RUNAD+1
    beq SAVE_OPEN
    dec SAVE_RUN+1

;; Opens the file and writes its header, and leaves the segments to the resident part.
;; In: the stack = the option, 'A' to append, IOCB 1 = the name's address, VECTOR_SEGMENT = the first and last address,
;;   SAVE_LENGTH_LOW+1, SAVE_LENGTH_HIGH+1 = the length less one
;; See: <SAVE_FILE>
SAVE_OPEN:
    lda #0
    sta APPENDING
    pla
    cmp #'A'
    bne SAVE_OPEN_FILE
    dec APPENDING
SAVE_OPEN_FILE:
    ldx #IOCB_SIZE
    lda #COPN
    sta ICCOM,x
    bit APPENDING
    bmi SAVE_APPEND
    lda #OWRIT
    bne SAVE_MODE
SAVE_APPEND:
    lda #OWRIT+OPAPND
SAVE_MODE:
    sta ICAX1,x
    jsr DO_IOCB

    ; $FF, $FF and the segment's addresses, or only the addresses for one added to a file.
    lda #CPBINR
    sta ICCOM,x
    lda #<FILE_HEADER
    sta ICBAL,x
    lda #>FILE_HEADER
    sta ICBAH,x
    lda #FILE_HEADER_SIZE
    sta ICBLL,x
    lda #0
    sta ICBLH,x
    bit APPENDING
    bpl SAVE_HEADER
    lda #SEGMENT_HEADER_SIZE
    sta ICBLL,x
    lda #<VECTOR_SEGMENT
    sta ICBAL,x
    lda #>VECTOR_SEGMENT
    sta ICBAH,x
SAVE_HEADER:
    jsr DO_IOCB
    ldx #IOCB_SIZE
SAVE_LENGTH_LOW:
    lda #<(DUP_END-DUP_BEGIN)       ; the operand: the segment's length less one
    sta ICBLL,x
SAVE_LENGTH_HIGH:
    lda #>(DUP_END-DUP_BEGIN)       ; the operand: its high byte
    sta ICBLH,x
    inc ICBLL,x
    bne SAVE_ADDRESS
    inc ICBLH,x
SAVE_ADDRESS:
    lda VECTOR_SEGMENT
    sta ICBAL,x
    lda VECTOR_SEGMENT+1
    sta ICBAH,x
    jmp SAVE_FILE

;; <SAVE_OPTION>'s prompt.
SAVE_TEXT:
    .byte "SAVE-GIVE FILE,START,END(,INIT,RUN)", EOL
