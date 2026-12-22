;; DOS 2.0S: THE RESIDENT PART OF DUP.SYS
;;
;; What stays in memory of the menu: the start-up with AUTORUN.SYS, the loader of binary files, and MEM.SAV, the file
;; that keeps the user's memory while DUP.SYS, at MEMSAV_START to DUP_END, is in its place. DUP.SYS calls these
;; routines at their addresses, so they can't move without it.

;; Starts DOS: the OS calls it through DOSINI once DOS has booted, and on SYSTEM RESET.
;;
;; At the boot it loads and runs AUTORUN.SYS, if the disk has one. On a RESET with DUP.SYS in memory it puts the user's
;; memory back from MEM.SAV and starts RESET again, so that BASIC or the cartridge finds its program; without
;; MEM.SAV it clears WARMST, and BASIC starts afresh.
;; In: WARMST = 0 at a boot
;; Uses: A, X, Y
;; See: <DINIT>, <LOAD_FILE_WITH>
DUPINIT:
    lda #0
    sta LOAD_ONLY
    lda #<DOS_ENTRY
    sta DOSVEC
    lda #>DOS_ENTRY
    sta DOSVEC+1

    ; DOS's own handlers for two of the serial port's interrupts take the place of the OS's.
    lda #<SERIAL_INPUT_READY
    sta VSERIN
    lda #>SERIAL_INPUT_READY
    sta VSERIN+1
    lda #<SERIAL_OUTPUT_NEEDED
    sta VSEROR
    lda #>SERIAL_OUTPUT_NEEDED
    sta VSEROR+1
    jsr DINIT
    lda WARMST
    bne DUPINIT_RESET
    lda #<AUTORUN_NAME
    sta ICBAL+IOCB_SIZE
    lda #>AUTORUN_NAME
    sta ICBAH+IOCB_SIZE
    jsr FORGET_DUP
    lda #LOAD_KEEPS_DUP|$40         ; nothing looks at bit 6
    jsr LOAD_FILE_WITH
    jmp CLOSE_FILES
DUPINIT_RESET:
    lda DUP_IN_MEMORY
    beq FORGET_DUP
    lda MEMORY_SAVED
    beq DUPINIT_LOST
    jsr RESTORE_MEMORY
    jsr RESTORE_DOSINI
    jsr FORGET_DUP
    jsr WARMSV

;; Marks DUP.SYS as out of memory.
;; Out: A = 0
;; Keeps: X, Y
FORGET_DUP:
    lda #0
    sta DUP_IN_MEMORY
    rts
DUPINIT_LOST:
    sta WARMST
    beq FORGET_DUP                  ; always

;; $FF from when DUP.SYS starts to load, 0 once <FORGET_DUP>, a load that puts the user's memory back or a program's
;; start has marked it gone. A segment loaded over it under <LOAD_KEEPS_DUP> leaves it as it was.
DUP_IN_MEMORY:
    .byte $FF

;; Bit 7 set to load a file without calling its INITAD and RUNAD routines.
LOAD_ONLY:
    .byte 0

;; Bit 7, <LOAD_KEEPS_DUP>, set while a load leaves DUP.SYS alone: it neither puts the user's memory back nor loads the
;; menu again.
LOAD_FLAGS:
    .byte 0

;; The address of the segment being loaded; a file's first two bytes, $FFFF, may come before any segment's.
SEGMENT_START:
    .word RUNAD

;; The segment's last address.
SEGMENT_END:
    .word RUNAD+1

;; Loads a binary file without a thought for DUP.SYS: <LOAD_FILE_WITH> for DUP.SYS itself.
;; In: ICBAL+IOCB_SIZE, ICBAH+IOCB_SIZE = the name's address
LOAD_FILE_ALONE:
    lda #LOAD_KEEPS_DUP

;; Loads a binary file with flags.
;; In: A = LOAD_FLAGS, ICBAL+IOCB_SIZE, ICBAH+IOCB_SIZE = the name's address
;; Out: A = the result, X = A, as <LOAD_FILE>'s
LOAD_FILE_WITH:
    sta LOAD_FLAGS

;; Loads a binary file through IOCB 1 and runs it: DUP.SYS's option L, and what <DUPINIT> does for AUTORUN.SYS.
;;
;; The file is $FF, $FF, then segments, each its first and last address and the bytes. A segment that loads into
;; INITAD has the routine there called once it is in, and RUNAD's is called after the last, unless LOAD_ONLY is set. A
;; segment that starts or ends in DUP.SYS's memory (<IN_DUP_AREA>) needs it for itself, so if MEM.SAV has the user's
;; memory, that is put back first. When the program returns, DUP.SYS is loaded again.
;;
;; A segment outside DUP.SYS's memory sets <LOAD_KEEPS_DUP>, if none before it was inside, and that stays for the rest
;; of the file: a later segment in DUP.SYS's memory then neither puts the user's memory back nor has DUP.SYS loaded
;; again.
;; In: LOAD_FLAGS, LOAD_ONLY = how, ICBAL+IOCB_SIZE, ICBAH+IOCB_SIZE = the name's address
;; Out: A, X = 0 when it was loaded, 1 when it couldn't be opened, 3 when it isn't a binary file, or the status of an
;;   error in reading it, Y = the same status after that error
;; Uses: INITAD, RUNAD, ICCOM, ICAX1
LOAD_FILE:
    lda #<DEFAULT_ROUTINE
    sta RUNAD
    lda #>DEFAULT_ROUTINE
    sta RUNAD+1
    ldx #IOCB_SIZE
    lda #COPN
    sta ICCOM,x
    lda #OREAD
    sta ICAX1,x
    jsr CIOV
    bpl LOAD_CHECK_HEADER
    lda #LOAD_NOT_OPENED
    bne LOAD_RETURN
LOAD_CHECK_HEADER:
    ; The header goes in the buffer DUP.SYS copies files through.
    ldx #IOCB_SIZE
    lda #<BINARY_HEADER
    sta ICBAL,x
    lda #>BINARY_HEADER
    sta ICBAH,x
    lda #2
    sta ICBLL,x
    lda #0
    sta ICBLH,x
    sta SEGMENT_IN_DUP
    lda #CGBINR
    sta ICCOM,x
    jsr CIOV
    bmi LOAD_FAILED
    lda #$FF
    cmp BINARY_HEADER
    bne LOAD_NOT_BINARY
    cmp BINARY_HEADER+1
    bne LOAD_NOT_BINARY
LOAD_NEXT_SEGMENT:
    ldx #IOCB_SIZE
    lda #<SEGMENT_START
    sta ICBAL,x
    lda #>SEGMENT_START
    sta ICBAH,x
    lda #4
LOAD_READ_ADDRESSES:
    sta ICBLL,x
    lda #0
    sta ICBLH,x
    jsr CIOV
    bpl LOAD_ADDRESSES_READ
    cpy #EOFERR
    bne LOAD_FAILED

    ; The end of the file.
    jsr CLOSE_FILES
    bit LOAD_ONLY
    bmi LOAD_FINISHED
    jsr CALL_RUN
LOAD_FINISHED:
    lda #0
    bit LOAD_FLAGS                  ; leaves bit 7 in N
    sta LOAD_FLAGS
    bmi LOAD_RETURN

    ; DUP.SYS's memory was used: save the program's, if there is a MEM.SAV, and bring DUP.SYS back.
    jsr FIND_MEMSAV
    bmi LOAD_WITHOUT_MEMSAV
    pla
    pla                             ; not back to DUP.SYS
    jmp SAVE_AND_LOAD_DUP
LOAD_WITHOUT_MEMSAV:
    lda DUP_IN_MEMORY
    bne LOAD_DONE
    lda #<NEED_MEMSAV_TEXT
    ldx #>NEED_MEMSAV_TEXT
    jsr PRINT_TEXT
    jmp LOAD_DUP_AGAIN
LOAD_DONE:
    lda #0
LOAD_RETURN:
    tax                             ; the flags too

;; What INITAD and RUNAD call when a file doesn't set them: nothing.
DEFAULT_ROUTINE:
    rts
LOAD_NOT_BINARY:
    jsr CLOSE_FILES
    lda #LOAD_NOT_BINARY_FILE
    bne LOAD_RETURN
LOAD_FAILED:
    tya
    pha
    jsr CLOSE_FILES
    pla
    tay
    bne LOAD_RETURN
LOAD_ADDRESSES_READ:
    ldx #IOCB_SIZE
    lda SEGMENT_START
    sta ICBAL,x
    pha
    lda SEGMENT_START+1
    sta ICBAH,x
    tay
    pla
    iny                             ; $FF for both bytes: another $FF, $FF header
    bne LOAD_SEGMENT
    tay
    iny
    bne LOAD_SEGMENT
    lda SEGMENT_END
    sta SEGMENT_START
    lda SEGMENT_END+1
    sta SEGMENT_START+1
    lda #<SEGMENT_END
    sta ICBAL,x
    lda #>SEGMENT_END
    sta ICBAH,x
    lda #2
    jmp LOAD_READ_ADDRESSES
LOAD_SEGMENT:
    ; The segment's length, less 1 until the INC below.
    lda SEGMENT_END
    sec
    sbc SEGMENT_START
    sta ICBLL,x
    lda SEGMENT_END+1
    sbc SEGMENT_START+1
    sta ICBLH,x
    lda SEGMENT_START+1
    jsr IN_DUP_AREA
    bcs LOAD_SEGMENT_LENGTH
    lda SEGMENT_END+1
    jsr IN_DUP_AREA
    bcs LOAD_SEGMENT_LENGTH
    lda SEGMENT_IN_DUP
    bmi LOAD_SEGMENT_LENGTH
    lda #LOAD_KEEPS_DUP
    ora LOAD_FLAGS
    sta LOAD_FLAGS
LOAD_SEGMENT_LENGTH:
    inc ICBLL,x
    bne LOAD_SEGMENT_MEMORY
    inc ICBLH,x
LOAD_SEGMENT_MEMORY:
    bit LOAD_FLAGS
    bmi LOAD_SEGMENT_READ
    lda SEGMENT_IN_DUP
    bmi LOAD_SEGMENT_READ

    ; The first segment in DUP.SYS's memory: DUP.SYS goes, and the user's memory comes back.
    dec SEGMENT_IN_DUP
    jsr RESTORE_IF_SAVED
    lda #0
    sta DUP_IN_MEMORY
    jsr RESTORE_DOSINI
LOAD_SEGMENT_READ:
    ldx #IOCB_SIZE
    lda #<DEFAULT_ROUTINE
    sta INITAD
    lda #>DEFAULT_ROUTINE
    sta INITAD+1
    jsr CIOV
    bpl LOAD_SEGMENT_INIT
    jmp LOAD_FAILED
LOAD_SEGMENT_INIT:
    bit LOAD_ONLY
    bmi LOAD_SEGMENT_DONE
    jsr CALL_INIT
LOAD_SEGMENT_DONE:
    jmp LOAD_NEXT_SEGMENT

;; Tells whether a page is in the memory that DUP.SYS and its buffer take, $1D00-$33FF.
;; In: A = the page
;; Out: carry = set when it is
;; Keeps: X, Y
IN_DUP_AREA:
    cmp #>MEMSAV_START
    bcc IN_DUP_AREA_RETURN
    cmp #>DUP_END+1
    rol a                           ; carry, turned over
    eor #1
    lsr a
IN_DUP_AREA_RETURN:
    rts

;; Calls the routine at INITAD.
CALL_INIT:
    jmp (INITAD)

;; Calls the routine at RUNAD.
CALL_RUN:
    jmp (RUNAD)

;; 0 as a file starts to load, $FF once a segment has taken DUP.SYS's memory in a load without <LOAD_KEEPS_DUP>.
SEGMENT_IN_DUP:
    .byte 0

;; The file <DUPINIT> runs at the boot.
AUTORUN_NAME:
    .byte "D1:AUTORUN.SYS", EOL

;; The message when a program that used DUP.SYS's memory returns and there is no MEM.SAV.
NEED_MEMSAV_TEXT:
    .byte "NEED MEM.SAV TO LOAD THIS FILE.", EOL

;; The file that keeps the user's memory while DUP.SYS is in it.
MEMSAV_NAME:
    .byte "D1:MEM.SAV", EOL

;; Saves the user's memory, from MEMSAV_START to DUP.SYS's end, in MEM.SAV, through IOCB 2.
;;
;; When that fails it sets out to delete MEM.SAV, but calls <OPEN_MEMSAV>, which puts OPEN in the delete's place: the
;; file is opened once more to write and, if that works, is left empty when IOCB 2 is closed.
;; Out: Y = 0, negative = clear when it is saved; Y = the status, negative = set when not
;; Uses: A, X, ICCOM, ICAX1
;; See: <RESTORE_MEMORY>
SAVE_MEMORY:
    jsr CLOSE_FILES
    lda #OWRIT
    sta ICAX1,x                     ; X is IOCB 2's, from CLOSE_FILES
    jsr OPEN_MEMSAV
    bmi SAVE_MEMORY_FAILED
    lda #CPBINR
    sta ICCOM,x
    lda #<MEMSAV_START
    sta ICBAL,x
    lda #>MEMSAV_START
    sta ICBAH,x
    lda #<MEMSAV_SIZE
    sta ICBLL,x
    lda #>MEMSAV_SIZE
    sta ICBLH,x
    jsr CIOV
    bmi SAVE_MEMORY_FAILED
    jsr CLOSE_FILES
    bmi SAVE_MEMORY_FAILED
    ldy #0
    rts

;; Opens MEM.SAV.
;; In: X = the IOCB's offset, ICAX1 = the mode
;; Out: Y = the status, negative = set on an error
;; Uses: A
OPEN_MEMSAV:
    lda #COPN
    sta ICCOM,x
    lda #<MEMSAV_NAME
    sta ICBAL,x
    lda #>MEMSAV_NAME
    sta ICBAH,x
    jmp CIOV
SAVE_MEMORY_FAILED:
    sty SAVE_MEMORY_STATUS+1
    jsr CLOSE_FILES
    lda #DELETE_COMMAND
    sta ICCOM,x                     ; OPEN_MEMSAV writes over it
    jsr OPEN_MEMSAV
SAVE_MEMORY_STATUS:
    ldy #0                          ; the operand is the status
    rts

;; DOSINI as it was before <LOAD_DUP_AGAIN> pointed it at <DUPINIT>.
SAVED_DOSINI:
    .word DUPINIT

;; Nonzero once MEM.SAV has the user's memory, until <DOS_ENTRY> or DUP.SYS clears it.
MEMORY_SAVED:
    .byte 0

;; Goes to DOS's menu: what BASIC's DOS command and others jump to, through DOSVEC.
;;
;; It saves the memory DUP.SYS takes in MEM.SAV, if the disk in drive 1 has that file, then loads and runs DUP.SYS. If
;; the save fails, it asks first.
;; Uses: A, X, Y, WARMST
DOS_ENTRY:
    ldx #0
    stx MEMORY_SAVED
    stx LOAD_FLAGS
    dex
    stx WARMST
    jsr OPEN_EDITOR
    jsr FIND_MEMSAV
    bpl SAVE_AND_LOAD_DUP

    ; No MEM.SAV: the user's program will be lost, so BASIC is to start afresh.
    lda #0
    sta WARMST
    beq LOAD_DUP                    ; always

;; Saves memory in MEM.SAV, and loads and runs DUP.SYS.
SAVE_AND_LOAD_DUP:
    jsr SAVE_MEMORY
    bmi SAVE_ERROR
    dec MEMORY_SAVED
    bmi LOAD_DUP
SAVE_ERROR:
    lda #<SAVE_ERROR_TEXT
    ldx #>SAVE_ERROR_TEXT
    jsr PRINT_TEXT
    lda #<TYPE_Y_TEXT
    ldx #>TYPE_Y_TEXT
    jsr PRINT_TEXT
    lda #CGTXTR
    sta ICCOM
    lda #<ANSWER
    sta ICBAL
    lda #>ANSWER
    sta ICBAH
    lda #2
    sta ICBLL
    lda #0
    sta ICBLH
    jsr CIOV
    lda ANSWER
    cmp #'Y'
    bne LOAD_DUP_RETURN
    lda #0
    sta WARMST

;; Loads and runs DUP.SYS, from drive 1.
LOAD_DUP:
    ldx #2*IOCB_SIZE
    lda #CCLOSE
    sta ICCOM,x
    jsr CIOV

;; Loads and runs DUP.SYS, with IOCB 2 closed.
LOAD_DUP_AGAIN:
    lda DOSINI
    sta SAVED_DOSINI
    lda DOSINI+1
    sta SAVED_DOSINI+1
    lda #<DUPINIT
    sta DOSINI
    lda #>DUPINIT
    sta DOSINI+1

;; Loads and runs DUP.SYS, with DOSINI already saved.
LOAD_DUP_FILE:
    lda #<DUP_NAME
    ldx #IOCB_SIZE
    sta ICBAL,x
    lda #>DUP_NAME
    sta ICBAH,x
    ldy #0
    sty LOAD_ONLY
    dey
    sty DUP_IN_MEMORY
    jsr LOAD_FILE_ALONE
LOAD_DUP_RETURN:
    rts

;; The screen editor's name, for <OPEN_EDITOR>.
EDITOR_NAME:
    .byte "E:", EOL

;; The menu's file.
DUP_NAME:
    .byte "D1:DUP.SYS", EOL

;; The message when the user's memory can't be saved.
SAVE_ERROR_TEXT:
    .byte "ERROR-SAVING USER MEMORY ON DISK", EOL

;; The question after <SAVE_ERROR_TEXT>.
TYPE_Y_TEXT:
    .byte "TYPE Y TO STILL RUN DOS", EOL

;; Looks for MEM.SAV, by opening it to update and closing it.
;; Out: negative = clear when it is there and unlocked, X = IOCB 2's offset, ICAX1 = the mode, to update
;; Uses: A, Y
FIND_MEMSAV:
    jsr CLOSE_MEMSAV
    lda #COPN
    sta ICCOM,x
    lda #<MEMSAV_NAME
    sta ICBAL,x
    lda #>MEMSAV_NAME
    sta ICBAH,x
    lda #OREAD+OWRIT
    sta ICAX1,x
    jsr CIOV
    php
    jsr CLOSE_MEMSAV
    plp
    rts

;; Writes the binary file that DUP.SYS's option K, or H for DUP.SYS, has opened and started: its one segment, then a
;; segment each for INITAD and RUNAD, if the user gave them.
;;
;; DUP.SYS sets the three operands below. The first is nonzero after option K gets a segment that starts below $3200:
;; the user's memory is then put back before the segment is written, and DUP.SYS loaded again after, when MEM.SAV has
;; it. Only that case undoes the count here, so a save without MEM.SAV leaves the operand for the next save.
;; In: IOCB 1 = the file, with the segment's address and length, SAVE_NEEDS_MEMORY+1, SAVE_INIT+1, SAVE_RUN+1 = what to
;;   do, INITAD, RUNAD = the addresses
SAVE_FILE:
SAVE_NEEDS_MEMORY:
    lda #0                          ; the operand: nonzero to put the user's memory back
    beq SAVE_SEGMENT
    jsr RESTORE_IF_SAVED
SAVE_SEGMENT:
    ldx #IOCB_SIZE
    jsr CIOV
SAVE_INIT:
    lda #0                          ; the operand: $FF to save INITAD
    beq SAVE_RUN
    inc SAVE_INIT+1
    lda INITAD
    sta VECTOR_VALUE
    lda INITAD+1
    sta VECTOR_VALUE+1
    lda #<INITAD
    tax
    sta VECTOR_SEGMENT
    lda #>INITAD
    jsr PUT_VECTOR
SAVE_RUN:
    lda #0                          ; the operand: $FF to save RUNAD
    beq SAVE_CLOSE
    inc SAVE_RUN+1
    lda RUNAD
    sta VECTOR_VALUE
    lda RUNAD+1
    sta VECTOR_VALUE+1
    lda #<RUNAD
    tax
    sta VECTOR_SEGMENT
    lda #>RUNAD
    jsr PUT_VECTOR
SAVE_CLOSE:
    jsr CLOSE_FILES
    lda MEMORY_SAVED
    and SAVE_NEEDS_MEMORY+1
    beq SAVE_DONE
    inc SAVE_NEEDS_MEMORY+1
    jmp LOAD_DUP_FILE
SAVE_DONE:
    jmp DUP_START

;; Writes a two-byte segment that sets INITAD or RUNAD.
;; In: A = the vector's high byte, X = its low byte, VECTOR_SEGMENT = its low byte, VECTOR_VALUE = its value, IOCB 1 =
;;   the file, set to put bytes
;; Out: Y = the status, X = IOCB 1's offset
PUT_VECTOR:
    sta VECTOR_SEGMENT+1
    inx
    stx VECTOR_SEGMENT+2
    sta VECTOR_SEGMENT+3
    ldx #IOCB_SIZE
    lda #<VECTOR_SEGMENT
    sta ICBAL,x
    lda #>VECTOR_SEGMENT
    sta ICBAH,x
    lda #6
    sta ICBLL,x
    lda #0
    sta ICBLH,x
    jmp CIOV

;; Runs the left cartridge, DUP.SYS's option B, with the user's memory put back.
RUN_CARTRIDGE:
    jsr RESTORE_IF_SAVED
    lda #0
    sta DUP_IN_MEMORY
    jsr RESTORE_DOSINI
    jmp (CARTCS)

;; Runs the user's program at the address in DSKUTL, DUP.SYS's option M, with the user's memory put back.
RUN_AT_ADDRESS:
    jsr RESTORE_IF_SAVED
    lda #0
    sta DUP_IN_MEMORY
    jsr RESTORE_DOSINI
    jmp (DSKUTL)

;; Puts back DOSINI as it was before DUP.SYS came in.
;; Uses: A
;; Keeps: X, Y
RESTORE_DOSINI:
    lda SAVED_DOSINI
    sta DOSINI
    lda SAVED_DOSINI+1
    sta DOSINI+1
    rts

;; Puts the user's memory back, if MEM.SAV has it.
;; Uses: A, X, Y, ICCOM, ICAX1, WARMST
RESTORE_IF_SAVED:
    lda MEMORY_SAVED
    bne RESTORE_MEMORY
    rts

;; Puts the user's memory back from MEM.SAV, through IOCB 2, over DUP.SYS. Without the file, it clears WARMST, so that
;; BASIC starts afresh.
;; Uses: A, X, Y, ICCOM, ICAX1, WARMST
;; See: <SAVE_MEMORY>
RESTORE_MEMORY:
    jsr FIND_MEMSAV
    bpl RESTORE_MEMORY_READ
    lda #0
    sta WARMST
    beq RESTORE_MEMORY_CLOSE
RESTORE_MEMORY_READ:
    lda #COPN
    sta ICCOM,x
    jsr CIOV
    lda #CGBINR
    sta ICCOM,x
    lda #<MEMSAV_SIZE
    sta ICBLL,x
    lda #>MEMSAV_SIZE
    sta ICBLH,x
    lda #<MEMSAV_START
    sta ICBAL,x
    lda #>MEMSAV_START
    sta ICBAH,x
    jsr CIOV
RESTORE_MEMORY_CLOSE:
    lda #CCLOSE
    sta ICCOM,x
    jmp CIOV

;; Frees every IOCB, opens the screen editor on IOCB 0, and waits for the next vertical blank.
;; Uses: A, X, Y
OPEN_EDITOR:
    jsr CIOINV
    ldx #0
    lda #COPN
    sta ICCOM,x
    lda #<EDITOR_NAME
    sta ICBAL,x
    lda #>EDITOR_NAME
    sta ICBAH,x
    lda #OREAD+OWRIT
    sta ICAX1,x
    jsr CIOV

    ; System timer 3 counts one vertical blank, then clears its flag.
    ldx #0
    stx CDTMV3
    stx CDTMV3+1
    ldy #1
    lda #SYSTEM_TIMER_3
    sta CDTMF3                      ; not 0 until then
    jsr SETVBV
OPEN_EDITOR_WAIT:
    lda CDTMF3
    bne OPEN_EDITOR_WAIT
    rts

;; Closes IOCBs 1 and 2.
;; Out: Y = the status of IOCB 2's, X = IOCB 2's offset
;; Uses: A
CLOSE_FILES:
    lda #CCLOSE
    ldx #IOCB_SIZE
    sta ICCOM,x
    jsr CIOV

;; Closes IOCB 2.
;; Out: Y = the status, X = IOCB 2's offset
;; Uses: A
CLOSE_MEMSAV:
    ldx #2*IOCB_SIZE
    lda #CCLOSE
    sta ICCOM,x
    jmp CIOV

;; Shows a message, up to its end of line, on the screen: through DUP.SYS's own routine while it is in memory, so that
;; BREAK goes back to the menu, and otherwise straight through CIO.
;; In: A = its address's low byte, X = the high byte
;; Out: X = 0, Y = the status
;; Uses: A
PRINT_TEXT:
    sta ICBAL
    stx ICBAH
    lda #128
    sta ICBLL
    ldx #0
    stx ICBLH
    lda #CPTXTR
    sta ICCOM
    lda DUP_IN_MEMORY
    bne PRINT_TEXT_FROM_DUP
    jmp CIOV
PRINT_TEXT_FROM_DUP:
    jmp DUP_PRINT

;; What a binary file starts with. <VECTOR_SEGMENT> follows it, for DUP.SYS to write the two at once.
FILE_HEADER:
    .byte $FF, $FF

;; A segment's addresses, and two bytes for one that sets INITAD or RUNAD.
VECTOR_SEGMENT:
    .word RUNAD, RUNAD+1

;; The two bytes: the address for INITAD or RUNAD.
VECTOR_VALUE:
    .word DUP_START

;; The serial output needed interrupt's handler, in the OS's place (VSEROR): sends the frame's next byte, or the
;; checksum after the last.
;;
;; It is the OS's but for the test for the frame's end. Rev. A's compares the two bytes of the addresses one after the
;; other, not as one number, so when the address after the frame is a page's last, it takes the count that runs on one
;; past it as the checksum goes for a byte still to send. Rev. B has this one's.
;; Keeps: X, Y
;; See: <VSEROR>, <SERIAL_INPUT_READY>
SERIAL_OUTPUT_NEEDED:
    tya
    pha
    inc BUFRLO
    bne SERIAL_OUTPUT_COMPARE
    inc BUFRHI
SERIAL_OUTPUT_COMPARE:
    lda BUFRLO
    cmp BFENLO
    lda BUFRHI
    sbc BFENHI
    bcc SERIAL_OUTPUT_BYTE
    lda CHKSNT
    bne SERIAL_OUTPUT_FINISH
    lda CHKSUM
    sta SEROUT
    dec CHKSNT
    bne SERIAL_OUTPUT_RETURN
SERIAL_OUTPUT_FINISH:
    lda POKMSK
    ora #IRQ_SERIAL_DONE
    sta POKMSK
    sta IRQEN
SERIAL_OUTPUT_RETURN:
    pla
    tay
    pla
    rti
SERIAL_OUTPUT_BYTE:
    ldy #0
    lda (BUFRLO),y
    sta SEROUT
    clc
    adc CHKSUM
    adc #0                          ; the end-around carry
    sta CHKSUM
    jmp SERIAL_OUTPUT_RETURN

;; The serial input ready interrupt's handler, in the OS's place (VSERIN): stores a byte received, or checks the
;; checksum after the last.
;;
;; As <SERIAL_OUTPUT_NEEDED> does, it tests for the frame's end with one comparison, where rev. A's OS has two.
;; Keeps: X, Y
;; Errors: STATUS = FRMERR, OVRRUN or CHKERR
;; See: <VSERIN>
SERIAL_INPUT_READY:
    tya
    pha
    lda SKSTAT
    sta SKREST                      ; clears the errors' bits for the next byte
    bmi SERIAL_INPUT_OVERRUN
    ldy #FRMERR
    sty STATUS
SERIAL_INPUT_OVERRUN:
    and #SKSTAT_OVERRUN
    bne SERIAL_INPUT_CHECK
    ldy #OVRRUN
    sty STATUS
SERIAL_INPUT_CHECK:
    lda BUFRFL
    beq SERIAL_INPUT_STORE

    ; The checksum.
    lda SERIN
    cmp CHKSUM
    beq SERIAL_INPUT_DONE
    ldy #CHKERR
    sty STATUS
SERIAL_INPUT_DONE:
    lda #$FF
    sta RECVDN
SERIAL_INPUT_RETURN:
    pla
    tay
    pla
    rti
SERIAL_INPUT_STORE:
    lda SERIN
    ldy #0
    sta (BUFRLO),y
    clc
    adc CHKSUM
    adc #0                          ; the end-around carry
    sta CHKSUM
    inc BUFRLO
    bne SERIAL_INPUT_END
    inc BUFRHI
SERIAL_INPUT_END:
    lda BUFRLO
    cmp BFENLO
    lda BUFRHI
    sbc BFENHI
    bcc SERIAL_INPUT_RETURN

    ; The last byte: the checksum is next, unless there is none.
    lda NOCKSM
    beq SERIAL_INPUT_FULL
    lda #0
    sta NOCKSM
    beq SERIAL_INPUT_DONE
SERIAL_INPUT_FULL:
    dec BUFRFL
    bne SERIAL_INPUT_RETURN

;; Where the buffers start: the first 90 bytes of drive 2's VTOC buffer, up to the end of DOS.SYS's last sector on the
;; disk.
DOS_END:
    .res $1AD6-*
