;; DUP.SYS: SHORT OPTIONS
;;
;; Options E, I, B, M, N, H, L, F and G, most of which are one command of the file manager or the resident part.

;; Option E: renames a file, or the files that a name with wild cards matches.
;; See: <XRENAME>
RENAME_OPTION:
    .word RENAME_TEXT

    jsr READ_NAME
    jsr TAKE_PLAIN_NAME
    jsr TEST_INPUT
    jsr TEST_NAME_DRIVE
    lda #RENAME_COMMAND
    ldx #IOCB_SIZE
    sta ICCOM,x
    jsr DO_IOCB
    jmp MENU

;; <RENAME_OPTION>'s prompt.
RENAME_TEXT:
    .byte "RENAME - GIVE OLD NAME, NEW", EOL

;; Goes back to the menu if the disk in the first name's drive isn't DOS 2's.
;; In: NAMES = the name
;; Uses: A, X, Y, COPY_BUFFER, NAME_PLACE, LINE_PLACE, SOURCE_IOCB, COUNTER, DUNIT, DCOMND
;; See: <TEST_DOS2_DISK>
TEST_NAME_DRIVE:
    ldy #1
    lda NAMES+1
    cmp #':'
    beq TEST_NAME_DRIVE_NUMBER
    and #%00001111
    tay
TEST_NAME_DRIVE_NUMBER:
    sty SOURCE_DRIVE
    jmp TEST_DOS2_DISK

;; Option I: formats a disk.
;; See: <XFORMAT>
FORMAT_OPTION:
    .word FORMAT_TEXT

    jsr READ_LINE
    jsr READ_DRIVE
    clc
    adc #'0'
    sta FORMAT_TEXT_DRIVE
    sta FORMAT_NAME+1
    jsr TEST_INPUT
    lda #<TYPE_Y_TO_FORMAT_TEXT
    ldx #>TYPE_Y_TO_FORMAT_TEXT
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
    cmp #'Y'
    bne FORMAT_DONE
    lda #<FORMAT_NAME
    ldx #IOCB_SIZE
    sta ICBAL,x
    lda #>FORMAT_NAME
    sta ICBAH,x
    lda #FORMAT_COMMAND
    sta ICCOM,x
    jsr DO_IOCB
FORMAT_DONE:
    jmp MENU

;; <FORMAT_OPTION>'s prompt.
FORMAT_TEXT:
    .byte "WHICH DRIVE TO FORMAT?", EOL

;; <FORMAT_OPTION>'s question, with the drive's number put in it.
TYPE_Y_TO_FORMAT_TEXT:
    .byte "TYPE ", '"', "Y", '"', " TO FORMAT DISK "
FORMAT_TEXT_DRIVE:
    .byte "1"

;; An empty line, and the end of the question.
BLANK_TEXT:
    .byte EOL

;; The name <FORMAT_OPTION> formats by, with the drive's number put in it.
FORMAT_NAME:
    .byte "D1:", EOL

;; Option B: goes back to the cartridge, if there is one.
;; See: <RUN_CARTRIDGE>
CARTRIDGE_OPTION:
    .word RUN_OPTION-1              ; NO_CARTRIDGE_TEXT's end of line: no prompt

    ; If CARTFG takes two values it is RAM.
    ldy CARTFG
    lda #%10101010
    sta CARTFG
    cmp CARTFG
    bne CARTRIDGE_IN_SLOT
    lda #%01010101
    sta CARTFG
    cmp CARTFG
    bne CARTRIDGE_IN_SLOT
    sty CARTFG
NO_CARTRIDGE:
    lda #<NO_CARTRIDGE_TEXT
    ldx #>NO_CARTRIDGE_TEXT
    jsr PRINT_MESSAGE
    jmp MENU
CARTRIDGE_IN_SLOT:
    ; The byte before is 0 in a cartridge, and the flags are steady and not 0.
    lda CART
    bne NO_CARTRIDGE
    tax
CARTRIDGE_TEST_FLAGS:
    lda CARTFG
    beq NO_CARTRIDGE
    cmp CARTFG
    bne NO_CARTRIDGE
    inx
    bne CARTRIDGE_TEST_FLAGS

    ; Put the OS's own vertical blank routines back.
    jsr OPEN_EDITOR
    lda #VBLANK_IMMEDIATE
    ldx #>SYSVBV
    ldy #<SYSVBV
    jsr SETVBV
    lda #VBLANK_DEFERRED
    ldx #>XITVBV
    ldy #<XITVBV
    jsr SETVBV
    jmp RUN_CARTRIDGE

;; <CARTRIDGE_OPTION>'s message when there is none.
NO_CARTRIDGE_TEXT:
    .byte "NO CARTRIDGE", EOL

;; Option M: goes to a program at an address. It has no return address.
;; See: <RUN_AT_ADDRESS>
RUN_OPTION:
    .word RUN_TEXT

    jsr READ_LINE
    jsr READ_ADDRESS
    jsr TEST_INPUT
    sta DSKUTL
    stx DSKUTL+1
    lda CHARACTERS_LEFT
    cmp #HEX_DIGITS                 ; no digits: no address
    beq OPTION_DONE
    jsr OPEN_EDITOR
    jmp RUN_AT_ADDRESS

;; <RUN_OPTION>'s prompt.
RUN_TEXT:
    .byte "RUN FROM WHAT ADDRESS?", EOL

;; <MEMSAV_OPTION>'s question.
MEMSAV_TEXT:
    .byte "TYPE ", '"', "Y", '"', " TO CREATE MEM.SAV", EOL

;; Option N: makes MEM.SAV, the file that keeps the user's memory while DUP.SYS is in it.
;; See: <SAVE_MEMORY>
MEMSAV_OPTION:
    .word MEMSAV_TEXT

    jsr READ_ANSWER
    cmp #'Y'
    bne MEMSAV_DONE
    jsr FIND_MEMSAV
    bmi MEMSAV_NEW
    lda #<MEMSAV_EXISTS_TEXT
    ldx #>MEMSAV_EXISTS_TEXT
    jsr PRINT_MESSAGE
MEMSAV_DONE:
    jsr CLOSE_FILES
OPTION_DONE:
    jmp MENU
MEMSAV_NEW:
    jsr SAVE_MEMORY
    bpl MEMSAV_DONE
    jmp SHOW_ERROR_Y

;; <MEMSAV_OPTION>'s message when the file is there.
MEMSAV_EXISTS_TEXT:
    .byte "MEM.SAV FILE ALREADY EXISTS", EOL

;; Option H: writes DOS.SYS and DUP.SYS on a disk.
;;
;; Opening a file named DOS.SYS to write is enough for the first: the file manager writes itself (<WRTDOS>). DUP.SYS is
;; saved as option K would, from where it is in memory.
;; See: <SAVE_OPEN>
WRITE_DOS_OPTION:
    .word WRITE_DOS_TEXT

    jsr READ_LINE
    jsr READ_DRIVE
    jsr TEST_INPUT
    sta SOURCE_DRIVE
    ora #'0'
    sta DOS_NAME_DRIVE
    sta WRITE_TEXT_DRIVE
    jsr TEST_DOS2_DISK
    lda #<TYPE_Y_TO_WRITE_TEXT
    ldx #>TYPE_Y_TO_WRITE_TEXT
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
    cmp #'Y'
    bne WRITE_DOS_DONE
    lda #<WRITING_DOS_TEXT
    ldx #>WRITING_DOS_TEXT
    jsr PRINT_MESSAGE
    lda #COPN
    ldx #IOCB_SIZE
    sta ICCOM,x
    lda #<DOS_NAME
    sta ICBAL,x
    lda #>DOS_NAME
    sta ICBAH,x
    lda #OWRIT
    sta ICAX1,x
    jsr DO_IOCB
    ldx #IOCB_SIZE
    lda #CCLOSE
    sta ICCOM,x
    jsr DO_IOCB

    ; Then DUP.SYS, by its name in the resident part.
    ldx #DUP_NAME_SIZE
WRITE_DOS_DUP_NAME:
    lda DUP_NAME-1,x
    sta NAMES-1,x
    dex
    bne WRITE_DOS_DUP_NAME
    lda DOS_NAME_DRIVE
    sta NAMES+1
    stx NAME_PLACE                  ; X is 0
    ldx #IOCB_SIZE
    jsr SET_NAME_ADDRESS
    lda #<DUP_BEGIN
    sta VECTOR_SEGMENT
    lda #>DUP_BEGIN
    sta VECTOR_SEGMENT+1
    lda #<DUP_END
    sta VECTOR_SEGMENT+2
    lda #<(DUP_END-DUP_BEGIN)
    sta SAVE_LENGTH_LOW+1
    lda #>(DUP_END-DUP_BEGIN)
    sta SAVE_LENGTH_HIGH+1
    lda #>DUP_END
    sta VECTOR_SEGMENT+3
    pha                             ; not "A": a new file
    lda #<DUP_START
    sta RUNAD
    lda #>DUP_START
    sta RUNAD+1
    dec SAVE_RUN+1
    jmp SAVE_OPEN
WRITE_DOS_DONE:
    jmp MENU

;; <WRITE_DOS_OPTION>'s prompt.
WRITE_DOS_TEXT:
    .byte "DRIVE TO WRITE DOS FILES TO?", EOL

;; <WRITE_DOS_OPTION>'s message while it writes.
WRITING_DOS_TEXT:
    .byte "WRITING NEW DOS FILES", EOL

;; <WRITE_DOS_OPTION>'s question, with the drive's number put in it.
TYPE_Y_TO_WRITE_TEXT:
    .byte "TYPE ", '"', "Y", '"', " TO WRITE DOS TO DRIVE "
WRITE_TEXT_DRIVE:
    .byte "1.", EOL

;; DOS.SYS's name, with the drive's number put in it.
DOS_NAME:
    .byte 'D'
DOS_NAME_DRIVE:
    .byte "1:"
DOS_NAME_FILE:
    .byte "DOS.SYS", EOL

;; <TEST_DOS2_DISK>'s message.
NOT_DOS2_TEXT:
    .byte "ERROR - NOT VERSION 2 FORMAT.", EOL

;; Goes back to the menu if a disk isn't DOS 2's, by its VTOC.
;; In: SOURCE_DRIVE = the drive
;; Out: SECTOR_SIZE = the drive's sectors' size, low byte
;; Uses: A, X, Y, COPY_BUFFER, NAME_PLACE, LINE_PLACE, SOURCE_IOCB, COUNTER, DUNIT, DCOMND
TEST_DOS2_DISK:
    lda #0
    sta SECTOR_SIZE
    lda SOURCE_DRIVE
    jsr DRIVE_STATUS
    bcs TEST_DOS2_VTOC
    lda #$80                        ; 128 bytes
    sta SECTOR_SIZE
TEST_DOS2_VTOC:
    jsr READ_VTOC
    lda COPY_BUFFER
    cmp #VTOC_DOS2
    beq TEST_DOS2_RETURN
    lda #<NOT_DOS2_TEXT
    ldx #>NOT_DOS2_TEXT
    jsr PRINT_MESSAGE
    jmp MENU
TEST_DOS2_RETURN:
    rts

;; Option L: loads a binary file and runs it, or with /N after the name only loads it.
;; See: <LOAD_FILE>
LOAD_OPTION:
    .word LOAD_TEXT

    jsr READ_NAME
    lda #0
    ldx OPTION_LETTER
    sta LOAD_ONLY
    cpx #'N'
    bne LOAD_CALL
    dec LOAD_ONLY
LOAD_CALL:
    jsr TEST_INPUT
    jsr LOAD_FILE
    cpx #0
    beq LOAD_OPTION_DONE
    cpx #LOAD_NOT_BINARY_FILE
    beq LOAD_BAD_FILE
    tya                             ; the status
    jmp SHOW_ERROR
LOAD_BAD_FILE:
    lda #<BAD_LOAD_FILE_TEXT
    ldx #>BAD_LOAD_FILE_TEXT
    jsr PRINT_MESSAGE
    jsr CLOSE_FILES
LOAD_OPTION_DONE:
    jmp MENU

;; <LOAD_OPTION>'s message for a file that isn't binary.
BAD_LOAD_FILE_TEXT:
    .byte "BAD LOAD FILE", EOL

;; <LOAD_OPTION>'s prompt.
LOAD_TEXT:
    .byte "LOAD FROM WHAT FILE?", EOL

;; Option F: locks the files a name matches.
;; See: <XLOCK>
LOCK_OPTION:
    .word LOCK_TEXT

    jsr READ_NAME
    jsr TEST_INPUT
    lda #LOCK_COMMAND
    ldx #IOCB_SIZE
    sta ICCOM,x
    jsr DO_IOCB
    jmp MENU

;; <LOCK_OPTION>'s prompt.
LOCK_TEXT:
    .byte "WHAT FILE TO LOCK?", EOL

;; Option G: unlocks the files a name matches.
;; See: <XUNLOCK>
UNLOCK_OPTION:
    .word UNLOCK_TEXT

    jsr READ_NAME
    jsr TEST_INPUT
    lda #UNLOCK_COMMAND
    ldx #IOCB_SIZE
    sta ICCOM,x
    jsr DO_IOCB
    jmp MENU

;; <UNLOCK_OPTION>'s prompt.
UNLOCK_TEXT:
    .byte "WHAT FILE TO UNLOCK?", EOL
