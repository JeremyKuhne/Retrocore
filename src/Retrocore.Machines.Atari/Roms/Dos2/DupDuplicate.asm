;; DUP.SYS: DUPLICATING
;;
;; Options J and O, which copy a whole disk or files to another disk, with one drive too, and the choice of a buffer.

;; <DUPLICATE_DISK_OPTION>'s prompt.
DUPLICATE_DISK_TEXT:
    .byte "DUP DISK-SOURCE,DEST DRIVES?", EOL

;; The question of <TAKE_PROGRAM_AREA> and <CHOOSE_BUFFER>, before <INVALIDATES_TEXT>.
PROGRAM_AREA_TEXT:
    .byte "TYPE ", '"', "Y", '"', " IF OK TO USE PROGRAM AREA", EOL

;; The rest of the question.
INVALIDATES_TEXT:
    .byte "CAUTION: A ", '"', "Y", '"', " INVALIDATES MEM.SAV.", EOL

;; Reads the disk's VTOC into DUP.SYS's buffer, and starts at the disk's first sector.
;; In: SOURCE_DRIVE = the drive, SECTOR_SIZE = its sectors' size
;; Out: DAUX1/DAUX2 = 1, MAP_PLACE, MAP_BITS, MAP_BYTE = the start of the map of free sectors
;; Uses: A, X, Y
;; See: <NEXT_IN_MAP>
READ_VTOC:
    lda #>VTOC_SECTOR
    sta DAUX2
    lda #<VTOC_SECTOR
    sta DAUX1
    lda #>COPY_BUFFER
    sta DBUFHI
    lda #<COPY_BUFFER
    sta DBUFLO
    jsr READ_SECTOR
    lda #0
    sta MAP_PLACE
    lda COPY_BUFFER+DVDSMP
    sta MAP_BYTE
    lda #8
    sta MAP_BITS
    lda #0
    sta DAUX2
    lda #1
    sta DAUX1
    rts

;; Option J: copies a disk's sectors that are in use to another disk, with one drive or two.
;;
;; It reads as many sectors as memory holds, then writes them, in turn. The two passes go over the same sectors, so
;; each has its own place in the map (<SWAP_PASSES>).
DUPLICATE_DISK_OPTION:
    .word DUPLICATE_DISK_TEXT

    lda #0
    sta TWO_DRIVES
    jsr READ_LINE
    jsr READ_DRIVE
    sta SOURCE_DRIVE
    jsr READ_DRIVE
    sta DESTINATION_DRIVE
    jsr TEST_INPUT
    lda #$80                        ; 128 bytes
    sta SECTOR_SIZE
    lda #0
    sta SECTOR_SIZE+1
    lda SOURCE_DRIVE
    jsr DRIVE_STATUS
    bcc DUPLICATE_TEST_DRIVES
    ldx #0
    stx SECTOR_SIZE
    inx
    stx SECTOR_SIZE+1               ; 256 bytes
DUPLICATE_TEST_DRIVES:
    lda DESTINATION_DRIVE
    jsr DRIVE_STATUS
    bcc DUPLICATE_SMALL_SECTORS
    bit SECTOR_SIZE
    bpl DUPLICATE_INSERT
DUPLICATE_INCOMPATIBLE:
    lda #<INCOMPATIBLE_TEXT
    ldx #>INCOMPATIBLE_TEXT
    jsr PRINT_MESSAGE
    jmp MENU
DUPLICATE_SMALL_SECTORS:
    bit SECTOR_SIZE
    bpl DUPLICATE_INCOMPATIBLE
DUPLICATE_INSERT:
    lda SOURCE_DRIVE
    cmp DESTINATION_DRIVE
    beq DUPLICATE_INSERT_SOURCE
    ldx #>INSERT_BOTH_TEXT
    lda #<INSERT_BOTH_TEXT
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
    dec TWO_DRIVES
    bmi DUPLICATE_BUFFER            ; always

;; <DUPLICATE_DISK_OPTION>'s request, with two drives.
INSERT_BOTH_TEXT:
    .byte "INSERT BOTH DISKS, TYPE RETURN", EOL

;; <DUPLICATE_DISK_OPTION>'s message for drives whose sectors differ in size.
INCOMPATIBLE_TEXT:
    .byte "ERROR - DRIVES INCOMPATIBLE.", EOL

DUPLICATE_INSERT_SOURCE:
    lda #<INSERT_SOURCE_TEXT
    ldx #>INSERT_SOURCE_TEXT
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
DUPLICATE_BUFFER:
    ; The buffer is all the memory from DUP.SYS's end to the screen: DUPLICATE_LIMIT is the last place a sector fits.
    lda #<DUP_END
    sta BUFFER_START
    lda #>DUP_END
    sta BUFFER_START+1
    lda MEMTOP
    sec
    sbc SECTOR_SIZE
    sta DUPLICATE_LIMIT
    lda MEMTOP+1
    sbc SECTOR_SIZE+1
    sta DUPLICATE_LIMIT+1
    lda DUPLICATE_LIMIT
    cmp BUFFER_START
    lda DUPLICATE_LIMIT+1
    sbc BUFFER_START+1
    bcs DUPLICATE_START
    lda #<NOT_ENOUGH_ROOM_TEXT
    ldx #>NOT_ENOUGH_ROOM_TEXT
    jsr PRINT_MESSAGE
    jmp MENU
DUPLICATE_START:
    ; Both passes start at the start.
    jsr TAKE_PROGRAM_AREA
    lda #0
    sta WRITING                     ; reading
    jsr READ_VTOC
    lda DAUX1
    sta OTHER_PASS
    lda DAUX2
    sta OTHER_PASS+1
    lda MAP_PLACE
    sta OTHER_PASS+2
    lda MAP_BITS
    sta OTHER_PASS+3
    lda MAP_BYTE
    sta OTHER_PASS+4
    jmp DUPLICATE_PASS
DUPLICATE_READ_PASS:
    lda #0
    sta WRITING
    bit TWO_DRIVES
    bmi DUPLICATE_PASS
    lda #<INSERT_SOURCE_TEXT
    ldx #>INSERT_SOURCE_TEXT
DUPLICATE_ASK_FOR_DISK:
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
DUPLICATE_PASS:
    jsr SWAP_PASSES
DUPLICATE_SECTOR:
    jsr NEXT_IN_MAP
    bmi DUPLICATE_NEXT              ; free: nothing to copy
    bit WRITING
    bmi DUPLICATE_WRITE
    jsr READ_SECTOR
    jmp DUPLICATE_ADVANCE
DUPLICATE_WRITE:
    jsr WRITE_SECTOR
DUPLICATE_ADVANCE:
    lda DBUFLO
    clc
    adc SECTOR_SIZE
    sta DBUFLO
    lda DBUFHI
    adc SECTOR_SIZE+1
    sta DBUFHI
DUPLICATE_NEXT:
    jsr NEXT_SECTOR
    beq DUPLICATE_LAST_SECTOR
    lda DUPLICATE_LIMIT
    cmp DBUFLO
    lda DUPLICATE_LIMIT+1
    sbc DBUFHI
    bcs DUPLICATE_SECTOR
    lda WRITING
    bmi DUPLICATE_READ_PASS
DUPLICATE_WRITE_PASS:
    dec WRITING
    bit TWO_DRIVES
    bmi DUPLICATE_PASS
    lda #<INSERT_DESTINATION_TEXT
    ldx #>INSERT_DESTINATION_TEXT
    jmp DUPLICATE_ASK_FOR_DISK
DUPLICATE_LAST_SECTOR:
    lda WRITING
    bpl DUPLICATE_WRITE_PASS        ; the last sectors read are still to be written
    jmp MENU

;; Changes from reading to writing or back: exchanges the pass's place in the map with the other's, and starts the
;; buffer again.
;; Out: DBUFLO/DBUFHI = the buffer's start
;; Uses: A, X, Y, DSKUTL
SWAP_PASSES:
    ldy #PASS_SIZE-1
SWAP_PASSES_BYTE:
    lda PASS_ADDRESS_LOW,y
    sta DSKUTL
    lda PASS_ADDRESS_HIGH,y
    sta DSKUTL+1
    ldx #0
    lda (DSKUTL,x)
    pha
    lda OTHER_PASS,y
    sta (DSKUTL,x)
    pla
    sta OTHER_PASS,y
    dey
    bpl SWAP_PASSES_BYTE
    lda BUFFER_START
    sta DBUFLO
    lda BUFFER_START+1
    sta DBUFHI
    rts

;; The addresses of the bytes <SWAP_PASSES> exchanges with <OTHER_PASS>, their low bytes first.
PASS_ADDRESS_LOW:
    .byte <DAUX1, <DAUX2, <MAP_PLACE, <MAP_BITS, <MAP_BYTE

;; Their high bytes.
PASS_ADDRESS_HIGH:
    .byte >DAUX1, >DAUX2, >MAP_PLACE, >MAP_BITS, >MAP_BYTE

;; <DUPLICATE_DISK_OPTION>'s message when not one sector fits.
NOT_ENOUGH_ROOM_TEXT:
    .byte "NOT ENOUGH ROOM", EOL

;; The request for the disk to read, with one drive.
INSERT_SOURCE_TEXT:
    .byte "INSERT SOURCE DISK,TYPE RETURN", EOL

;; The request for the disk to write, with one drive.
INSERT_DESTINATION_TEXT:
    .byte "INSERT DESTINATION DISK,TYPE RETURN", EOL

;; Moves on in the map of free sectors, to the next sector's bit.
;; Out: A = the bit in bit 7, negative = set when the sector is free
;; Uses: X, MAP_BYTE, MAP_BITS, MAP_PLACE
NEXT_IN_MAP:
    asl MAP_BYTE
    dec MAP_BITS
    bne NEXT_IN_MAP_BIT
    inc MAP_PLACE
    ldx MAP_PLACE
    lda COPY_BUFFER+DVDSMP,x
    sta MAP_BYTE
    lda #8
    sta MAP_BITS
NEXT_IN_MAP_BIT:
    lda MAP_BYTE
    rts

;; Moves on to the next sector, up to the disk's last, 720.
;; Out: zero = set when there are no more, DAUX1/DAUX2 = the sector
;; Uses: A
NEXT_SECTOR:
    lda DAUX1
    cmp #<LAST_SECTOR
    bne NEXT_SECTOR_ADD
    lda DAUX2
    cmp #>LAST_SECTOR
    beq NEXT_SECTOR_RETURN
NEXT_SECTOR_ADD:
    inc DAUX1
    bne NEXT_SECTOR_RETURN
    inc DAUX2
NEXT_SECTOR_RETURN:
    rts

;; Reads a sector of the source disk.
;; In: DAUX1/DAUX2 = the sector, DBUFLO/DBUFHI = the buffer, SOURCE_DRIVE = the drive, SECTOR_SIZE = its sectors' size
;; Uses: A, X, Y, COUNTER, DUNIT
READ_SECTOR:
    lda SOURCE_DRIVE
    sta DUNIT
    clc
    php
    jmp MOVE_SECTOR

;; Writes a sector of the destination disk.
;; In: DAUX1/DAUX2 = the sector, DBUFLO/DBUFHI = the buffer, DESTINATION_DRIVE = the drive, SECTOR_SIZE = its sectors'
;;   size
;; Uses: A, X, Y, COUNTER, DUNIT
WRITE_SECTOR:
    lda DESTINATION_DRIVE
    sta DUNIT
    sec
    php
MOVE_SECTOR:
    ; Three tries, each with four of the file manager's own.
    lda #DISK_TRIES-1
    sta COUNTER
MOVE_SECTOR_TRY:
    ldx #DRIVE_128
    bit SECTOR_SIZE
    bmi MOVE_SECTOR_TYPE
    inx
MOVE_SECTOR_TYPE:
    plp
    php
    jsr BSIOR
    bpl MOVE_SECTOR_DONE
    dec COUNTER
    bpl MOVE_SECTOR_TRY
    jmp SHOW_ERROR_Y
MOVE_SECTOR_DONE:
    plp
    rts

;; Asks if the user's program may be overwritten, unless WARMST is 0: then it is lost already, as there was no
;; MEM.SAV (<DOS_ENTRY>) or the answer was yes before. The answer yes gives MEM.SAV up too. Any other goes back to the
;; menu.
;; Uses: A, X, Y
;; See: <CHOOSE_BUFFER>
TAKE_PROGRAM_AREA:
    lda WARMST
    beq TAKE_PROGRAM_AREA_RETURN
    lda #<PROGRAM_AREA_TEXT
    ldx #>PROGRAM_AREA_TEXT
    jsr PRINT_MESSAGE
    lda #<INVALIDATES_TEXT
    ldx #>INVALIDATES_TEXT
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
    cmp #'Y'
    bne TAKE_PROGRAM_AREA_REFUSED
    lda #0
    sta WARMST
    sta MEMORY_SAVED
TAKE_PROGRAM_AREA_RETURN:
    rts
TAKE_PROGRAM_AREA_REFUSED:
    pla
    pla
    jmp MENU

;; Gets a drive's status, with three tries.
;; In: A = the drive
;; Out: carry = set for 256-byte sectors, DVSTAT = the status
;; Uses: A, X, Y, COUNTER, DUNIT, DCOMND
DRIVE_STATUS:
    sta DUNIT
    lda #DISK_STATUS
    sta DCOMND
    lda #DISK_TRIES-1
    sta COUNTER
DRIVE_STATUS_TRY:
    jsr DSKINV
    bpl DRIVE_STATUS_READ
    dec COUNTER
    bpl DRIVE_STATUS_TRY
    jmp SHOW_ERROR_Y
DRIVE_STATUS_READ:
    clc
    lda DVSTAT
    and #STATUS_256
    beq DRIVE_STATUS_RETURN
    sec
DRIVE_STATUS_RETURN:
    rts

;; <DUPLICATE_FILE_OPTION>'s prompt.
DUPLICATE_FILE_TEXT:
    .byte "NAME OF FILE TO MOVE?", EOL

;; Option O: copies files from one disk to another in one drive, changing disks for each buffer.
;; See: <COPY_WILD_CARDS>, <SWAP_COPY>
DUPLICATE_FILE_OPTION:
    .word DUPLICATE_FILE_TEXT

    jsr READ_NAME
    jsr TEST_INPUT
    lda NAMES
    cmp #'D'
    beq DUPLICATE_FILE_ON_DISK
    jmp COPY_NOT_ALLOWED
DUPLICATE_FILE_ON_DISK:
    jsr CHOOSE_BUFFER
    ldx #>INSERT_SOURCE_TEXT
    lda #<INSERT_SOURCE_TEXT
    jsr PRINT_MESSAGE
    jsr READ_LINE
    jsr TEST_INPUT
    jsr FIND_WILD_CARD
    bne DUPLICATE_ONE_FILE
    lda #COPY_SWAPPING
    jmp COPY_WILD_CARDS
DUPLICATE_ONE_FILE:
    ldx #0
    jsr REFUSE_DOS_SYS

;; Copies a file with one drive, asking for the disks in turn. The source stays open while the other disk is in, and
;; each buffer is added to the destination by opening it again.
;; In: IOCB 1 = the name's address, COPY_FLAGS = <COPY_SWAPPING> for a file of several, (DSKUTL) = the buffer,
;;   BUFFER_SIZE = its size
SWAP_COPY:
    ldx #IOCB_SIZE
    lda #COPN
    sta ICCOM,x
    lda #OREAD
    sta ICAX1,x
    jsr DO_IOCB
    lda #0
    sta FILE_ENDED
    sta FILE_STARTED
SWAP_COPY_READ:
    ldx #IOCB_SIZE
    lda DSKUTL
    sta ICBAL,x
    lda DSKUTL+1
    sta ICBAH,x
    lda BUFFER_SIZE
    sta ICBLL,x
    lda BUFFER_SIZE+1
    sta ICBLH,x
    lda #CGBINR
    sta ICCOM,x
    jsr CIOV
    bpl SWAP_COPY_WRITE
    cpy #EOFERR
    beq SWAP_COPY_LAST
    jmp SHOW_ERROR_Y
SWAP_COPY_LAST:
    dec FILE_ENDED
SWAP_COPY_WRITE:
    ldx #>INSERT_DESTINATION_TEXT
    lda #<INSERT_DESTINATION_TEXT
    jsr PRINT_MESSAGE
    jsr READ_LINE
    bit INPUT_FAILED
    bpl SWAP_COPY_OPEN
    jmp SWAP_COPY_DONE
SWAP_COPY_OPEN:
    ldx #2*IOCB_SIZE
    ldy #OWRIT+OPAPND
    lda FILE_STARTED
    bne SWAP_COPY_MODE
    ldy #OWRIT
    inc FILE_STARTED
SWAP_COPY_MODE:
    tya
    sta ICAX1,x
    lda #COPN
    sta ICCOM,x
    lda #<NAMES
    ldy #>NAMES
    bit COPY_FLAGS
    bvc SWAP_COPY_NAME
    lda #<COPY_NAME
    ldy #>COPY_NAME
SWAP_COPY_NAME:
    sta ICBAL,x
    tya
    sta ICBAH,x
    jsr DO_IOCB
    ldy #IOCB_SIZE
    ldx #2*IOCB_SIZE
    lda #0
    cmp ICBLL,y
    bne SWAP_COPY_PUT
    cmp ICBLH,y
    beq SWAP_COPY_CLOSE
SWAP_COPY_PUT:
    lda #CPBINR
    sta ICCOM,x
    lda DSKUTL
    sta ICBAL,x
    lda DSKUTL+1
    sta ICBAH,x
    lda ICBLL,y
    sta ICBLL,x
    lda ICBLH,y
    sta ICBLH,x
    jsr DO_IOCB
SWAP_COPY_CLOSE:
    lda #CCLOSE
    sta ICCOM,x
    jsr DO_IOCB
    lda FILE_ENDED
    bne SWAP_COPY_DONE
    ldx #>INSERT_SOURCE_TEXT
    lda #<INSERT_SOURCE_TEXT
    jsr PRINT_MESSAGE
    jsr READ_LINE
    bit INPUT_FAILED
    bmi SWAP_COPY_DONE
    jmp SWAP_COPY_READ
SWAP_COPY_DONE:
    ldx #IOCB_SIZE
    lda #CCLOSE
    sta ICCOM,x
    jsr CIOV
    bit COPY_FLAGS
    bvc SWAP_COPY_TO_MENU
    ldx #>INSERT_SOURCE_TEXT
    lda #<INSERT_SOURCE_TEXT
    jsr PRINT_MESSAGE
    jsr READ_LINE
    jsr TEST_INPUT
    jmp COPY_NEXT
SWAP_COPY_TO_MENU:
    jmp MENU

;; Chooses the buffer for a copy. If the user lets it have the program's memory, or the program is lost, that is all
;; from DUP.SYS's end to the screen, and otherwise a small one in DUP.SYS.
;; Out: DSKUTL = the buffer, BUFFER_SIZE = its size: for the large one a multiple of DATA_128, a 128-byte sector's data,
;;   unless it is less than that
;; Uses: A, X, Y, ROUNDED_SIZE
;; See: <TAKE_PROGRAM_AREA>
CHOOSE_BUFFER:
    lda WARMST
    beq CHOOSE_LARGE_BUFFER
    lda #<PROGRAM_AREA_TEXT
    ldx #>PROGRAM_AREA_TEXT
    jsr PRINT_MESSAGE
    lda #<INVALIDATES_TEXT
    ldx #>INVALIDATES_TEXT
    jsr PRINT_MESSAGE
    jsr READ_ANSWER
    cmp #'Y'
    bne USE_SMALL_BUFFER
CHOOSE_LARGE_BUFFER:
    lda #0
    sta WARMST
    sta MEMORY_SAVED
    lda #<DUP_END
    sta DSKUTL
    lda #>DUP_END
    sta DSKUTL+1
    lda MEMTOP
    sec
    sbc #<DUP_END
    sta BUFFER_SIZE
    lda MEMTOP+1
    sbc #>DUP_END
    sta BUFFER_SIZE+1

    ; Count up in 128-byte sectors' data until it is more than the size, and take the last off.
    lda #0
    sta ROUNDED_SIZE
    sta ROUNDED_SIZE+1
CHOOSE_BUFFER_COUNT:
    lda #DATA_128
    clc
    adc ROUNDED_SIZE
    sta ROUNDED_SIZE
    lda #0
    adc ROUNDED_SIZE+1
    sta ROUNDED_SIZE+1
    lda BUFFER_SIZE+1
    cmp ROUNDED_SIZE+1
    bcc CHOOSE_BUFFER_COUNTED
    bne CHOOSE_BUFFER_COUNT
    lda BUFFER_SIZE
    cmp ROUNDED_SIZE
    bcs CHOOSE_BUFFER_COUNT
CHOOSE_BUFFER_COUNTED:
    lda ROUNDED_SIZE+1
    bne CHOOSE_BUFFER_ROUND
    lda #DATA_128
    cmp ROUNDED_SIZE
    bcc CHOOSE_BUFFER_ROUND
    rts
CHOOSE_BUFFER_ROUND:
    lda ROUNDED_SIZE
    sec
    sbc #DATA_128
    sta BUFFER_SIZE
    lda ROUNDED_SIZE+1
    sbc #0
    sta BUFFER_SIZE+1
    rts

;; Chooses the small buffer in DUP.SYS.
;; Out: DSKUTL = the buffer, BUFFER_SIZE = its size
;; Uses: A
USE_SMALL_BUFFER:
    lda #<COPY_BUFFER
    sta DSKUTL
    lda #>COPY_BUFFER
    sta DSKUTL+1
    lda #<COPY_BUFFER_SIZE
    sta BUFFER_SIZE
    lda #>COPY_BUFFER_SIZE
    sta BUFFER_SIZE+1
    rts

;; Looks for a wild card in a name.
;; In: X = the name's place in <NAMES>
;; Out: zero = set when there is one
;; Uses: A, X
FIND_WILD_CARD:
    lda NAMES,x
    inx
    cmp #'*'
    beq FIND_WILD_CARD_RETURN
    cmp #'?'
    beq FIND_WILD_CARD_RETURN
    cmp #EOL
    beq FIND_WILD_CARD_NONE
    cmp #','
    bne FIND_WILD_CARD
FIND_WILD_CARD_NONE:
    inx
FIND_WILD_CARD_RETURN:
    rts

;; Goes back to the menu if a name is DOS.SYS, which a copy to it wouldn't write as DOS needs.
;; In: X = the name's place in <NAMES>
;; Uses: A, X, Y
REFUSE_DOS_SYS:
    inx
    lda NAMES,x
    cmp #':'
    beq REFUSE_DOS_SYS_NAME
    inx
REFUSE_DOS_SYS_NAME:
    inx
    ldy #0
REFUSE_DOS_SYS_CHARACTER:
    lda DOS_NAME_FILE,y
    cmp NAMES,x
    bne REFUSE_DOS_SYS_RETURN
    iny
    inx
    cpy #DOS_NAME_SIZE
    bne REFUSE_DOS_SYS_CHARACTER
    lda #<CANT_BE_DOS_TEXT
    ldx #>CANT_BE_DOS_TEXT
    jsr PRINT_MESSAGE
    jmp MENU
REFUSE_DOS_SYS_RETURN:
    rts

;; <REFUSE_DOS_SYS>'s message.
CANT_BE_DOS_TEXT:
    .byte "DESTINATION CANT BE DOS.SYS", EOL
