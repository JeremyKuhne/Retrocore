; retrocore: style=strict
; The program's length.

; ---------------------------------------------------------------------------------------------------------------------
; The program's length
; ---------------------------------------------------------------------------------------------------------------------

; Files: the program's length, a record length, and records.
.scope Files continued

;; Works out the program's length, <ArraysStart> less <ProgramStart>, as a 32-bit number in <LengthLeft>.
;;
;; Each bank the program crosses adds $80 pages (32K), as a pointer's page runs from <POINTER_PAGE_FIRST> to
;; <POINTER_PAGE_LIMIT> in each bank.
;; Out: ProgramHeader = two zeros, TransferDirection = 0 (to write), LengthLeft = the length
;; Uses: A, Y
;; Keeps: X
;; See: <Statements::Save>
;; Also: PGMLEN (BB13)
.proc ProgramLength
    ldy #PROGRAM_HEADER_SIZE+POSITION_SIZE-1 ; clear all six bytes
    lda #0

    ;; Clears the next byte.
    ;; Also: PGMLEN1 (BB13)
    Clear:
    sta UsingDigits,Y
    dey
    bpl Clear
    lda ArraysStart
    sec
    sbc ProgramStart
    sta LengthLeft
    lda ArraysStart+1
    sbc ProgramStart+1
    ldy ArraysStartXByte
    cpy ProgramStartXByte                   ; in another bank?
    beq StorePages
    clc
    adc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST ; yes: one bank's pages
    dey

    ;; Stores the pages' count.
    ;; Also: PGMLEN2 (BB13)
    StorePages:
    sta LengthLeft+1

    ;; Adds a bank's pages for each bank more.
    ;; Also: PGMLEN3 (BB13)
    NextBank:
    cpy ProgramStartXByte
    beq Done
    lda LengthLeft+1
    clc
    adc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    sta LengthLeft+1
    lda LengthLeft+2
    adc #$0
    sta LengthLeft+2
    dey
    jmp NextBank

    ;; Returns.
    ;; Also: SZRTS (BB13)
    Done:
    rts
.endproc

;; Takes <ProgramPartSize> from the length in <LengthLeft>, after a part of the program has been moved.
;;
;; The borrow is kept on the stack across the loop's compare.
;; Uses: A, Y
;; Keeps: X
;; See: <TransferProgram>
;; Also: DOSUB (BB13)
.proc SubtractPart
    ldy #0
    sec
    php

    ;; Subtracts the next byte.
    ;; Also: LOOP (BB13)
    NextByte:
    plp
    lda LengthLeft,Y
    sbc ProgramPartSize,Y
    sta LengthLeft,Y
    php
    iny
    cpy #POSITION_SIZE
    bne NextByte
    plp
    rts
.endproc

.endscope
