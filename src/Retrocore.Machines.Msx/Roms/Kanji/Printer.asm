; retrocore: style=strict

;; THE PRINTER ($6BCF-$6CAC)
;;
;; A Japanese printer has a kanji mode: `ESC K` starts it, and each character is then two bytes, its JIS code. `ESC H`
;; ends it. The driver starts the mode at the first character of a line and ends it before a carriage return. In it, a
;; character of one byte is sent after a 0.

;; What <HookPrinterOut> calls: prints a character. The first byte of a kanji waits in <DRIVER_PRINTER_LEAD> for the
;; second. While <RawPrinter> isn't 0, the BIOS prints everything as it is.
;; In:    A = the character
;; Out:   carry = set if the printing was stopped with CTRL+STOP, A = as it was
.proc PrinterHandler
    EI
    PUSH HL
    LD HL,RawPrinter
    INC [HL]
    DEC [HL]
    POP HL
    RET NZ
    PUSH AF
    PUSH AF
    CALL GetDriverWork

    ; Whether it is the second byte of a kanji.
    LD A,[IX + DRIVER_PRINTER_LEAD]
    AND A
    LD [IX + DRIVER_PRINTER_LEAD],0
    JR NZ,SecondByte
    POP AF
    CP CHAR_RETURN
    JR Z,EndLine
    CP $20
    CCF                                 ; carry clear for a control code
    JR NC,SendOne
    CALL IsSingleByte
    JR C,Single
    LD [IX + DRIVER_PRINTER_LEAD],A
    JR Return
    EndLine:
    CALL EndKanjiMode
    SendOne:
    CALL NC,SendByte
    JR Return
    Single:
    PUSH HL
    PUSH BC
    LD C,A
    XOR A
    JR SendPair
    SecondByte:
    EX [SP],HL
    PUSH BC
    LD B,A
    LD C,H

    ; The row and the place in it, from $21 on, are the JIS code.
    CALL GetRowAndPlace
    LD B,A
    LD A,C
    ADD A,$20
    LD C,A
    LD A,B
    ADD A,$20
    SendPair:
    CALL StartKanjiMode
    CALL NC,SendByte
    LD A,C
    CALL NC,SendByte
    POP BC
    POP HL

    ; A as it was, with the carry flag that says how it went, returns to the caller of the BIOS.
    Return:
    EX [SP],HL
    LD A,H
    POP HL
    CALL ReturnPastBios
    RET
.endproc

; retrocore: ignore=keeps:A -- `AND A` leaves A as it was
;; Sends `ESC K`, if the printer isn't in kanji mode.
;; In:    IX = the driver's work
;; Out:   carry = set if the printing was stopped
;; Keeps: A, BC
.proc StartKanjiMode
    AND A
    BIT 4,[IX + DRIVER_SCREEN]          ; bit 4 of <DRIVER_SCREEN>: the printer is in kanji mode
    RET NZ
    PUSH BC
    LD B,A
    LD A,CHAR_ESCAPE
    CALL SendByte
    LD A,$4B                            ; K
    CALL NC,SendByte
    LD A,B
    POP BC
    RET C
    SET 4,[IX + DRIVER_SCREEN]
    RET
.endproc

; retrocore: ignore=keeps:A -- `AND A` leaves A as it was
;; Sends `ESC H`, if the printer is in kanji mode.
;; In:    IX = the driver's work
;; Out:   carry = set if the printing was stopped
;; Keeps: A, BC
.proc EndKanjiMode
    AND A
    BIT 4,[IX + DRIVER_SCREEN]
    RET Z
    PUSH BC
    LD B,A
    LD A,CHAR_ESCAPE
    CALL SendByte
    LD A,$48                            ; H
    CALL NC,SendByte
    LD A,B
    POP BC
    RET C
    RES 4,[IX + DRIVER_SCREEN]
    RET
.endproc

;; Prints a byte with the BIOS, with <HookPrinterOut> closed meanwhile. If CTRL+STOP was pressed, the printer goes back
;; to its normal mode.
;; In:    A = the byte, IX = the driver's work
;; Out:   carry = set if the printing was stopped, A = the code of `RST $30`
.proc SendByte
    PUSH AF
    LD A,$C9                            ; the code of `RET`
    LD [HookPrinterOut],A
    POP AF
    CALL Bios::PrinterOut
    CALL C,ResetPrinter
    LD A,$F7                            ; the code of `RST $30`
    LD [HookPrinterOut],A
    RET
.endproc

;; Ends the printer's line and its kanji mode, if it is in it and is ready.
;; In:    IX = the driver's work
;; Out:   carry = set
.proc ResetPrinter
    BIT 4,[IX + DRIVER_SCREEN]
    SCF
    RET Z

    ; CTRL+STOP must be up first, or it would stop this as well.
    Wait:
    LD IX,Bios::BreakPressed
    CALL PrintWithBios::Call
    JR C,Wait
    LD IX,Bios::PrinterReady
    CALL PrintWithBios::Call
    SCF
    RET Z
    LD A,CHAR_RETURN
    CALL PrintWithBios
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    JR C,Wait
    LD A,CHAR_ESCAPE
    CALL PrintWithBios
    JR C,Wait
    LD A,$48                            ; H
    CALL PrintWithBios
    JR C,Wait

    ; IX is no longer the driver's work, but the address of <Bios::PrinterOut>, so the flag of the kanji mode stays
    ; set.
    RES 4,[IX + DRIVER_SCREEN]
    SCF
    RET
.endproc

;; Prints a byte with the BIOS alone.
;; In:    A = the byte
;; Out:   carry = set if CTRL+STOP was pressed
.proc PrintWithBios
    LD IX,Bios::PrinterOut
    Call:
    JP CallMainRom
.endproc
