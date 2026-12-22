;; DUP.SYS: COPYING FILES
;;
;; Option C, and what option O shares with it.

;; <COPY_OPTION>'s prompt.
COPY_TEXT:
    .byte "COPY--FROM, TO?", EOL

;; The message for a device that can't be copied from or to, a disk to itself, or an /A that can't be used.
NOT_ALLOWED_TEXT:
    .byte "OPTION NOT ALLOWED", EOL

;; How the copy is made: <COPY_WILD> and <COPY_SWAPPING>.
COPY_FLAGS:
    .byte 0

;; How many files a copy of several has done or passed over, to find the next in the directory.
FILES_COPIED:
    .byte 0

;; The files of the directory passed on the way to the next.
FILES_PASSED:
    .byte 0

;; The directory's line for a file: two characters, the name (8), the extension (3) and the size.
DIRECTORY_LINE:
    .res DIRECTORY_LINE_SIZE

;; The message for each file copied by a wild card, with its name after it.
COPYING_TEXT:
    .byte "  COPYING---"

;; The name of the file being copied, ending in an end of line.
COPY_NAME:
    .byte "DN:"
    .res 17

;; Option C: copies a file, or all the files on a disk that the first name matches but those with the extension SYS.
;; With /A after the second name, a copy of one file to a disk is added to the end of the file there.
;; See: <COPY_FILE>, <COPY_WILD_CARDS>
COPY_OPTION:
    .word COPY_TEXT

    jsr READ_NAME
    lda NAME_PLACE
    sta SECOND_NAME
    lda NAMES
    cmp #'D'
    bne COPY_ONE
    ldx #0
    jsr FIND_WILD_CARD
    beq COPY_SEVERAL
COPY_ONE:
    jmp COPY_FILE
COPY_SEVERAL:
    lda #COPY_WILD

;; Copies the files on a disk that a name with wild cards matches, but those with the extension SYS. The new files on a
;; disk have the same names: only the drive of the second name counts.
;; In: A = <COPY_WILD> for <COPY_OPTION>, <COPY_SWAPPING> for <DUPLICATE_FILE_OPTION>, NAMES = the name
COPY_WILD_CARDS:
    sta COPY_FLAGS
    lda #0
    sta FILES_COPIED

;; Copies the next file of several: reads the directory from its start again, up to the first file not yet copied.
;; In: COPY_FLAGS = how, FILES_COPIED = the files done, NAMES = the name with wild cards
COPY_NEXT:
    lda #0
    sta FILES_PASSED
    ldx #IOCB_SIZE
    lda #OPDIR+OREAD
    sta ICAX1,x
    lda #COPN
    sta ICCOM,x
    lda #<NAMES
    sta ICBAL,x
    lda #>NAMES
    sta ICBAH,x
    jsr DO_IOCB
COPY_READ_LINE:
    lda #CGTXTR
    sta ICCOM,x
    lda #DIRECTORY_LINE_SIZE
    sta ICBLL,x
    lda #0
    sta ICBLH,x
    lda #<DIRECTORY_LINE
    sta ICBAL,x
    lda #>DIRECTORY_LINE
    sta ICBAH,x
    jsr DO_IOCB

    ; A digit is the last line's, the count of free sectors: there are no more files.
    lda DIRECTORY_LINE
    cmp #'0'
    bcc COPY_IS_FILE
    cmp #':'
    bcs COPY_IS_FILE
    lda #CCLOSE
    sta ICCOM,x
    jsr DO_IOCB
    jmp MENU
COPY_IS_FILE:
    lda FILES_COPIED
    cmp FILES_PASSED
    beq COPY_THIS_FILE
    inc FILES_PASSED
    bne COPY_READ_LINE
COPY_THIS_FILE:
    inc FILES_COPIED
    lda #CCLOSE
    sta ICCOM,x
    jsr DO_IOCB
    ldy #2
COPY_TEST_SYS:
    lda DIRECTORY_LINE+2+NAME_MAIN,y
    cmp SYS_TEXT,y
    bne COPY_NAME_DRIVE
    dey
    bpl COPY_TEST_SYS
    bmi COPY_NEXT                   ; always: a file with the extension SYS isn't copied

;; The extension <COPY_NEXT> passes over.
SYS_TEXT:
    .byte "SYS"

COPY_NAME_DRIVE:
    ; Make the file's name, with the drive from the name given.
    ldy #'1'
    lda NAMES+1
    cmp #':'
    beq COPY_NAME_START
    tay
COPY_NAME_START:
    sty COPY_NAME+1
    ldx #2
    ldy #3
COPY_NAME_CHARACTER:
    lda DIRECTORY_LINE,x
    cmp #' '
    beq COPY_NAME_SPACE
    sta COPY_NAME,y
    iny
COPY_NAME_SPACE:
    inx
    cpx #2+NAME_MAIN
    bne COPY_NAME_CHARACTER
    lda DIRECTORY_LINE,x
    cmp #' '
    beq COPY_NAME_DONE
    lda #'.'
    sta COPY_NAME,y
    iny
COPY_EXTENSION_CHARACTER:
    lda DIRECTORY_LINE,x
    cmp #' '
    beq COPY_EXTENSION_SPACE
    sta COPY_NAME,y
    iny
COPY_EXTENSION_SPACE:
    inx
    cpx #2+NAME_SIZE
    bne COPY_EXTENSION_CHARACTER
COPY_NAME_DONE:
    lda #EOL
    sta COPY_NAME,y
    lda #<COPYING_TEXT
    ldx #>COPYING_TEXT
    jsr PRINT_MESSAGE
    bit COPY_FLAGS
    bvc COPY_OPEN_SOURCE
    ldx #IOCB_SIZE
    lda #<COPY_NAME
    sta ICBAL,x
    lda #>COPY_NAME
    sta ICBAH,x
    jmp SWAP_COPY
COPY_OPEN_SOURCE:
    jsr CHOOSE_BUFFER
    ldx #IOCB_SIZE
    lda #COPN
    sta ICCOM,x
    lda #OREAD
    sta ICAX1,x
    lda #<COPY_NAME
    sta ICBAL,x
    lda #>COPY_NAME
    sta ICBAH,x
    stx SOURCE_IOCB
    jsr DO_IOCB

    ; Take the second name from the line again, keeping the places, so the next file finds it there too.
    ldx #2*IOCB_SIZE
    jsr SET_NAME_ADDRESS
    lda NAME_PLACE
    pha
    lda LINE_PLACE
    pha
    jsr TAKE_NAME
    pla
    sta LINE_PLACE
    pla
    sta NAME_PLACE
    ldx SECOND_NAME
    lda NAMES,x
    cmp #'D'
    beq COPY_TO_DISK
    jmp COPY_DESTINATION
COPY_TO_DISK:
    ldy #'1'
    lda NAMES+1,x
    cmp #':'
    beq COPY_DRIVES
    tay
COPY_DRIVES:
    cpy COPY_NAME+1                 ; a disk can't be copied to itself
    bne COPY_OTHER_DRIVE
    jsr CLOSE_FILES
    jmp COPY_NOT_ALLOWED
COPY_OTHER_DRIVE:
    ldx #2*IOCB_SIZE
    sty COPY_NAME+1
    lda #<COPY_NAME
    sta ICBAL,x
    lda #>COPY_NAME
    sta ICBAH,x
    jmp COPY_TO_NEW_FILE

;; Copies one file, from the first name to the second.
;; In: NAMES = the first name, SECOND_NAME = where the second goes
COPY_FILE:
    ldx #2*IOCB_SIZE
    jsr SET_NAME_ADDRESS
    jsr TAKE_NAME
    ldx SECOND_NAME
    jsr REFUSE_DOS_SYS
    ldx SECOND_NAME
    jsr FIND_WILD_CARD
    bne COPY_TEST_SOURCE
    lda #<WILD_CARDS_TEXT
    ldx #>WILD_CARDS_TEXT
    jsr PRINT_MESSAGE
    jmp MENU

;; <COPY_FILE>'s message for a second name with a wild card.
WILD_CARDS_TEXT:
    .byte "WILD CARDS NOT ALLOWED IN DESTINATION", EOL

COPY_TEST_SOURCE:
    jsr TEST_INPUT
    jsr CHOOSE_BUFFER

    ; Files come from any device but the keyboard (K), the cassette (C) and the screen (S). The screen editor (E) is
    ; IOCB 0, open already.
    lda NAMES
    cmp #'K'
    beq COPY_NOT_ALLOWED
    cmp #'C'
    beq COPY_NOT_ALLOWED
    cmp #'E'
    bne COPY_SOURCE_DEVICE
    ldx #0
    stx SOURCE_IOCB
    jmp COPY_DESTINATION
COPY_SOURCE_DEVICE:
    cmp #'S'
    beq COPY_NOT_ALLOWED
    ldx #IOCB_SIZE
    lda #COPN
    sta ICCOM,x
    lda #OREAD
    sta ICAX1,x
    stx SOURCE_IOCB
    cpx #IOCB_SIZE
    bne COPY_NOT_ALLOWED+6          ; never taken: X is still IOCB 1's
    jsr DO_IOCB

;; Opens the destination, and copies.
;; In: NAMES, SECOND_NAME = the second name, SOURCE_IOCB = the source's IOCB, open
;; See: <COPY_TO_EDITOR>
COPY_DESTINATION:
    ldx SECOND_NAME
    lda NAMES,x
    cmp #'K'
    beq COPY_NOT_ALLOWED
    cmp #'E'
    bne COPY_TEST_APPEND

;; Copies to the screen, IOCB 0.
;; In: SOURCE_IOCB = the source's IOCB, open
COPY_TO_EDITOR:
    lda #0
    sta DESTINATION_IOCB
    jmp COPY_DATA

;; Says that the option isn't allowed, closes the files and goes to the menu.
COPY_NOT_ALLOWED:
    lda #<NOT_ALLOWED_TEXT
    ldx #>NOT_ALLOWED_TEXT
    jsr PRINT_MESSAGE
    jsr CLOSE_FILES
    jmp MENU
COPY_TEST_APPEND:
    cmp #'C'
    beq COPY_NOT_ALLOWED
    ldx OPTION_LETTER
    cpx #'A'
    bne COPY_TO_NEW_FILE
    cmp #'D'
    bne COPY_NOT_ALLOWED
    lda #OWRIT+OPAPND
    bne COPY_OPEN_DESTINATION
COPY_TO_NEW_FILE:
    lda #OWRIT
COPY_OPEN_DESTINATION:
    ldx #2*IOCB_SIZE
    sta ICAX1,x
    lda #COPN
    sta ICCOM,x
    stx DESTINATION_IOCB
    jsr DO_IOCB
    lda #0
    sta ICAX2,x

;; Copies all the source has to the destination, a buffer at a time, and closes them.
;; In: SOURCE_IOCB, DESTINATION_IOCB = the IOCBs, 0 for the screen editor, (DSKUTL) = the buffer, BUFFER_SIZE = its
;;   size
COPY_DATA:
    lda #CGBINR
    ldx SOURCE_IOCB
    ldy DESTINATION_IOCB
    sta ICCOM,x
    lda #CPBINR
    sta ICCOM,y
    lda DSKUTL
    sta ICBAL,x
    sta ICBAL,y
    lda DSKUTL+1
    sta ICBAH,x
    sta ICBAH,y
COPY_BUFFER_FULL:
    ldx SOURCE_IOCB
    lda BUFFER_SIZE
    sta ICBLL,x
    lda BUFFER_SIZE+1
    sta ICBLH,x
    jsr CIOV
    sty READ_STATUS
    ldx DESTINATION_IOCB
    ldy SOURCE_IOCB
    lda ICBLL,y
    sta ICBLL,x
    lda ICBLH,y
    sta ICBLH,x
    ora ICBLL,y
    beq COPY_TEST_STATUS
    jsr DO_IOCB
COPY_TEST_STATUS:
    lda READ_STATUS
    bpl COPY_BUFFER_FULL            ; more to read
    cmp #EOFERR
    beq COPY_CLOSE
    jmp SHOW_ERROR
COPY_CLOSE:
    ldx SOURCE_IOCB
    beq COPY_CLOSE_DESTINATION
    lda #CCLOSE
    sta ICCOM,x
    jsr CIOV
COPY_CLOSE_DESTINATION:
    ldx DESTINATION_IOCB
    beq COPY_END_LINE
    lda #CCLOSE
    sta ICCOM,x
    jsr CIOV
COPY_END_LINE:
    ldx DESTINATION_IOCB
    bne COPY_DONE
    lda #<BLANK_TEXT
    ldx #>BLANK_TEXT
    jsr PRINT_TEXT
COPY_DONE:
    bit COPY_FLAGS
    bpl COPY_TO_MENU
    jmp COPY_NEXT
COPY_TO_MENU:
    jmp MENU
