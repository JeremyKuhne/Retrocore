; retrocore: style=strict

;; The ZX Printer, which burns its paper a row of dots at a time. Its port, <PrinterPort>, is read for whether the next
;; dot can be written, whether the stylus is on the paper, and whether there is a printer; and written with the dot and
;; the motor's speed.

;; The statement COPY: prints the upper 22 lines of the screen.
;; Errors: BREAK - CONT repeats
;; Also: COPY (SPECROM)
.proc CopyScreen
    DI
    LD B,22*8                           ; rows
    LD HL,Screen
    ;; Also: COPY_1 (SPECROM)
    NextRow:
    PUSH HL
    PUSH BC
    CALL PrintRow
    POP BC
    POP HL

    ; The next row is 256 bytes on, but after eight it is the next line's first.
    INC H
    LD A,H
    AND 7
    JR NZ,CountRow
    LD A,L
    ADD A,COLUMNS
    LD L,A
    CCF
    SBC A,A                             ; $FF in the same part, or 0 to stay in the next
    AND %11111000
    ADD A,H
    LD H,A
    ;; Also: COPY_2 (SPECROM)
    CountRow:
    DJNZ NextRow
    JR StopPrinter
.endproc

;; Prints the printer's line, and clears it.
;; Out: C, HL = its start, the place for the next character
;; Errors: BREAK - CONT repeats
;; Also: COPY_BUFF (SPECROM)
.proc PrintBuffer
    DI
    LD HL,PrinterBuffer
    LD B,8
    ;; Also: COPY_3 (SPECROM)
    NextRow:
    PUSH BC
    CALL PrintRow
    POP BC
    DJNZ NextRow
.endproc

;; Stops the printer's motor, and clears its line.
;;
;; Interrupts are on when it returns.
;; Also: COPY_END (SPECROM)
.proc StopPrinter
    LD A,PRINTER_STOP
    OUT [PrinterPort],A
    EI
.endproc

;; Clears the printer's line, and starts at its first column.
;; Also: CLEAR_PRB (SPECROM)
.proc ClearPrinterBuffer
    LD HL,PrinterBuffer
    LD [IY+PrinterAddress-ErrorNumber],L ; its low byte
    XOR A
    LD B,A                              ; 256 bytes
    ;; Also: PRB_BYTES (SPECROM)
    NextByte:
    LD [HL],A
    INC HL
    DJNZ NextByte
    RES PRINTER_USED,[IY+MoreFlags-ErrorNumber]
    LD C,COLUMN_0
    JP SetPlace
.endproc

;; Prints a row of 256 dots.
;;
;; The motor goes slowly for the last two rows.
;; In: B = the rows left, with this one; HL = its 32 bytes
;; Out: HL = the byte after them, or as it was if there is no printer
;; Errors: BREAK - CONT repeats
;; Also: COPY_LINE (SPECROM)
.proc PrintRow
    LD A,B
    CP 3
    SBC A,A
    AND PRINTER_SLOW
    OUT [PrinterPort],A
    LD D,A                              ; D = what goes to the port, but for the dot in bit 7
    ;; Also: COPY_L_1 (SPECROM)
    WaitForPaper:
    CALL TestBreak
    JR C,TestPort
    LD A,PRINTER_STOP
    OUT [PrinterPort],A
    EI
    CALL ClearPrinterBuffer
    RST $08
    .byte ErrorCode::BREAK_CONT_REPEATS
    ;; Also: COPY_L_2 (SPECROM)
    TestPort:
    IN A,[PrinterPort]
    ADD A,A
    RET M                               ; there is no printer
    JR NC,WaitForPaper                  ; the stylus isn't on the paper yet
    LD C,COLUMNS
    ;; Also: COPY_L_3 (SPECROM)
    NextByte:
    LD E,[HL]
    INC HL
    LD B,8
    ;; Also: COPY_L_4 (SPECROM)
    NextDot:
    RL D                                ; the motor's bits, without the last dot
    RL E                                ; the dot, from the highest bit
    RR D                                ; goes to bit 7
    ;; Also: COPY_L_5 (SPECROM)
    WaitForDot:
    IN A,[PrinterPort]
    RRA
    JR NC,WaitForDot
    LD A,D
    OUT [PrinterPort],A
    DJNZ NextDot
    DEC C
    JR NZ,NextByte
    RET
.endproc
