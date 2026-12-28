; retrocore: style=strict

;; The ZX Printer. Reading <PrinterPort> gives bit 6 as 0 if there is a printer, bit 7 as 1 when a line of the paper
;; starts, and bit 0 as 1 when the next dot is due. Writing it, bit 7 makes a dot, bit 2 stops the motor and bit 1 slows
;; it.

;; Puts a character into <PrinterBuffer>, and prints that if it is full or the character is a <NEWLINE>.
;; In: A = the character
;; Also: LPRINT_CH (ZX81ROM)
.proc PrintOnPrinter
    CP NEWLINE
    JR Z,PrintBuffer
    LD C,A
    LD A,[PrinterColumn]
    AND $7F
    CP <(PrinterBuffer+SCREEN_COLUMNS)
    LD L,A
    LD H,>PrinterBuffer
    CALL Z,PrintBuffer
    LD [HL],C
    INC L
    LD [IY+PrinterColumn-ErrorNumber],L
    RET
.endproc

;; The statement COPY: prints the screen.
;; Errors: BREAK
;; Also: COPY (ZX81ROM)
.proc CopyScreen
    LD D,SCREEN_LINES
    LD HL,[DisplayFile]
    INC HL
    JR PrintBuffer::PrintLines
.endproc

;; Prints <PrinterBuffer>, and empties it.
;; Errors: BREAK
;; Also: COPY_BUFF (ZX81ROM)
.proc PrintBuffer
    LD D,1
    LD HL,PrinterBuffer
    ;; Prints D lines of text from HL on.
    ;; Also: COPY_D (ZX81ROM)
    PrintLines:
    CALL SetFast
    PUSH BC
    ;; Also: COPY_LOOP (ZX81ROM)
    NextLine:
    PUSH HL
    XOR A
    LD E,A                              ; E = the line of dots
    ;; Also: COPY_TIME (ZX81ROM)
    NextRow:
    OUT [PrinterPort],A                 ; starts the motor
    POP HL                              ; the text again
    ;; Also: COPY_BRK (ZX81ROM)
    WaitForPaper:
    CALL TestBreak
    JR C,TestPrinter
    RRA                                 ; A was $FF: bit 2 stops the motor
    OUT [PrinterPort],A
    ;; Also: REPORT_D2 (ZX81ROM)
    Break:
    RST $08
    .byte ErrorCode::BREAK
    ;; Also: COPY_CONT (ZX81ROM)
    TestPrinter:
    IN A,[PrinterPort]
    ADD A,A
    JP M,Done                           ; there is no printer
    JR NC,WaitForPaper                  ; the line's start isn't there yet
    PUSH HL
    PUSH DE

    ; D = 2 for the last text line's row 3, 4 for its row 6, 6 for its row 7. A bit further right in <PrinterPort>, the
    ; last two slow the motor.
    LD A,D
    CP 2
    SBC A,A
    AND E
    RLCA
    AND E
    LD D,A
    ;; Also: COPY_NEXT (ZX81ROM)
    NextCharacter:
    LD C,[HL]
    LD A,C
    INC HL
    CP NEWLINE
    JR Z,WaitForEnd

    ; HL = the address of the row's dots, <Font> and 8 times the character's code without bit 7.
    PUSH HL
    SLA A
    ADD A,A
    ADD A,A
    LD H,(>Font)>>1
    RL H
    ADD A,E
    LD L,A
    RL C                                ; bit 7 makes it inverse
    SBC A,A
    XOR [HL]
    LD C,A
    LD B,8
    ;; Also: COPY_BITS (ZX81ROM)
    NextDot:
    LD A,D
    RLC C
    RRA
    LD H,A
    ;; Also: COPY_WAIT (ZX81ROM)
    WaitForDot:
    IN A,[PrinterPort]
    RRA
    JR NC,WaitForDot
    LD A,H
    OUT [PrinterPort],A
    DJNZ NextDot
    POP HL
    JR NextCharacter
    ;; Also: COPY_N_L (ZX81ROM)
    WaitForEnd:
    IN A,[PrinterPort]
    RRA
    JR NC,WaitForEnd
    LD A,D
    RRCA
    OUT [PrinterPort],A
    POP DE
    INC E
    BIT 3,E
    JR Z,NextRow
    POP BC
    DEC D
    JR NZ,NextLine
    LD A,PRINTER_STOP
    OUT [PrinterPort],A
    ;; Also: COPY_END (ZX81ROM)
    Done:
    CALL RestoreSpeed
    POP BC
.endproc

;; Empties <PrinterBuffer>.
;; Also: CLEAR_PRB (ZX81ROM)
.proc ClearPrinterBuffer
    LD HL,PrinterBuffer+SCREEN_COLUMNS
    LD [HL],NEWLINE
    LD B,SCREEN_COLUMNS
    ;; Also: PRB_BYTES (ZX81ROM)
    NextByte:
    DEC HL
    LD [HL],' '
    DJNZ NextByte
    LD A,L
    SET BUFFER_EMPTY,A
    LD [PrinterColumn],A
    RET
.endproc
