;; DUP.SYS: THE DIRECTORY AND DELETING
;;
;; Options A and D.

;; Option A, the directory: copies the text of a disk's directory to the screen, or to the second name's file.
;; See: <DFMOPN>
DIRECTORY_OPTION:
    .word DIRECTORY_TEXT

    jsr READ_NAME
    jsr USE_SMALL_BUFFER

    ; A name that is only a device's becomes all its files: "*.*".
    ldx NAME_PLACE
    lda #EOL
    sta NAMES-1,x
    lda NAMES-2,x
    cmp #':'
    bne DIRECTORY_SECOND_NAME
    lda #'*'
    sta NAMES-1,x
    sta NAMES+1,x
    lda #'.'
    sta NAMES,x
    lda #EOL
    sta NAMES+2,x
    inx
    inx
    inx
    stx NAME_PLACE
DIRECTORY_SECOND_NAME:
    stx SECOND_NAME
    ldx #2*IOCB_SIZE
    jsr SET_NAME_ADDRESS
    jsr TAKE_NAME
    jsr TEST_INPUT
    lda #OPDIR+OREAD
    ldx #IOCB_SIZE
    sta ICAX1,x
    lda #COPN
    sta ICCOM,x
    stx SOURCE_IOCB
    cpx #IOCB_SIZE
    bne DIRECTORY_OPEN+1            ; never taken: X is still IOCB 1's
DIRECTORY_OPEN:
    jsr DO_IOCB

    ; No second name leaves "D:" there, and the list goes to the screen.
    lda NAME_PLACE
    sec
    sbc SECOND_NAME
    cmp #3
    beq DIRECTORY_DEFAULT
DIRECTORY_TO_FILE:
    jmp COPY_DESTINATION
DIRECTORY_DEFAULT:
    ldx SECOND_NAME
    lda NAMES,x
    cmp #'D'
    bne DIRECTORY_TO_FILE
    jmp COPY_TO_EDITOR

;; <DIRECTORY_OPTION>'s prompt.
DIRECTORY_TEXT:
    .byte "DIRECTORY--SEARCH SPEC,LIST FILE?", EOL

;; Option D: deletes the files a name matches, asking about each, or with /N after the name all of them at once.
;; See: <XDELETE>
DELETE_OPTION:
    .word DELETE_TEXT

    jsr READ_NAME
    jsr TEST_INPUT
    jsr TEST_NAME_DRIVE
    lda NAMES
    cmp #'D'
    beq DELETE_ON_DISK
    lda #<NOT_DISK_TEXT
    ldx #>NOT_DISK_TEXT
    jsr PRINT_MESSAGE
    jmp MENU

;; <DELETE_OPTION>'s message for a name that isn't a disk's.
NOT_DISK_TEXT:
    .byte "NOT A DISK FILE", EOL

DELETE_ON_DISK:
    ldx #IOCB_SIZE
    lda OPTION_LETTER
    cmp #'N'
    bne DELETE_ASKING
    lda #DELETE_COMMAND
    sta ICCOM,x
    jsr DO_IOCB
    jmp MENU
DELETE_ASKING:
    lda #<TYPE_Y_TO_DELETE_TEXT
    ldx #>TYPE_Y_TO_DELETE_TEXT
    jsr PRINT_MESSAGE

    ; Each file is deleted by its own name, through IOCB 2.
    lda #0
    sta LINES_KEPT
    ldx #2*IOCB_SIZE
    lda #DELETE_COMMAND
    sta ICCOM,x
    lda #<(COPY_BUFFER-3)
    sta ICBAL,x
    lda #>(COPY_BUFFER-3)
    sta ICBAH,x
    lda #'D'
    sta COPY_BUFFER-3
    lda #':'
    sta COPY_BUFFER-1
    lda NAMES+1
    cmp #':'
    bne DELETE_DRIVE
    lda #'1'
DELETE_DRIVE:
    sta COPY_BUFFER-2
DELETE_DIRECTORY:
    ; Read the directory's text from its start, a line for each file. After a deletion that is done again, passing over
    ; the files that were kept.
    ldx #IOCB_SIZE
    lda #COPN
    sta ICCOM,x
    lda #OPDIR+OREAD
    sta ICAX1,x
    lda #<NAMES
    sta ICBAL,x
    lda #>NAMES
    sta ICBAH,x
    jsr DO_IOCB
    lda #<COPY_BUFFER
    sta ICBAL,x
    lda #>COPY_BUFFER
    sta ICBAH,x
    lda #CGTXTR
    sta ICCOM,x
    lda #0
    sta LINES_READ
DELETE_LINE:
    ldx #IOCB_SIZE
    lda #0
    sta ICBLL,x
    lda #1
    sta ICBLH,x
    jsr DO_IOCB
    lda COPY_BUFFER+1
    cmp #' '                        ; a file's line has a space here, the last one the count of free sectors
    bne DELETE_DONE
    inc LINES_READ
    lda LINES_READ
    cmp LINES_KEPT
    bmi DELETE_LINE

    ; Turn the line into a name: up to 8 characters, a period and the extension.
    ldx #0
    ldy #2
DELETE_NAME:
    lda COPY_BUFFER,y
    cmp #' '
    beq DELETE_PERIOD
    sta COPY_BUFFER,x
    inx
    iny
    cpx #NAME_MAIN
    bmi DELETE_NAME
DELETE_PERIOD:
    lda #'.'
    sta COPY_BUFFER,x
    inx
    ldy #2+NAME_MAIN
DELETE_EXTENSION:
    lda COPY_BUFFER,y
    sta COPY_BUFFER,x
    iny
    inx
    cpy #2+NAME_SIZE
    bmi DELETE_EXTENSION
    stx NAME_LENGTH
    lda #'?'
    sta COPY_BUFFER,x
    inx
    lda #EOL
    sta COPY_BUFFER,x
    lda #<(COPY_BUFFER-3)
    ldx #>(COPY_BUFFER-3)
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
    cmp #'Y'
    bne DELETE_LINE
    lda LINES_READ
    sta LINES_KEPT                  ; the next file takes the deleted one's place
    ldx NAME_LENGTH
    lda #EOL
    sta COPY_BUFFER,x
    ldx #2*IOCB_SIZE
    jsr DO_IOCB
    jsr DELETE_CLOSE_DIRECTORY
    jmp DELETE_DIRECTORY
DELETE_DONE:
    jsr DELETE_CLOSE_DIRECTORY
    jmp MENU

;; Closes the directory, IOCB 1.
;; Out: A, Y = the status, X = IOCB 1's offset
DELETE_CLOSE_DIRECTORY:
    ldx #IOCB_SIZE
    lda #CCLOSE
    sta ICCOM,x
    jmp DO_IOCB

;; <DELETE_OPTION>'s heading, when it asks.
TYPE_Y_TO_DELETE_TEXT:
    .byte "TYPE ", '"', "Y", '"', " TO DELETE...", EOL

;; <DELETE_OPTION>'s prompt.
DELETE_TEXT:
    .byte "DELETE FILE SPEC", EOL
