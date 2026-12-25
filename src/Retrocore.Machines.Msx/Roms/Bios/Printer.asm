; retrocore: style=strict

; The printer.

;; Prints a character, waiting for the printer.
;; In: A = the character
;; Out: carry = set if CTRL+STOP ended the wait
;; Keeps: A, BC, DE, HL
.proc PrinterOut
    CALL HookPrinterOut
    PUSH AF
    Wait:
    CALL BreakPressed
    JR C,SendToPrinter::Broken
    CALL PrinterReady
    JR Z,Wait
    POP AF
.endproc

; retrocore: ignore=keeps:A -- the AND A at the end leaves it as it is
;; Sends a character to the printer, with a pulse of its strobe.
;; In: A = the character
;; Out: carry = clear
;; Keeps: A, BC, DE, HL
.proc SendToPrinter
    PUSH AF
    OUT [PrinterData],A
    XOR A
    OUT [PrinterStrobe],A
    DEC A
    OUT [PrinterStrobe],A
    POP AF
    AND A
    RET

    ; End the line, whether the printer is ready or not.
    Broken:
    XOR A
    LD [PrinterColumn],A
    LD A,$0D
    CALL SendToPrinter
    POP AF
    SCF
    RET
.endproc

;; Asks whether the printer is ready.
;; Out: A = 255 if it is, 0 if not; zero = set if not
.proc PrinterReady
    CALL HookPrinterStatus
    IN A,[PrinterStrobe]
    RRCA                                ; bit 1: busy
    RRCA
    CCF
    SBC A,A
    RET
.endproc
