; retrocore: style=strict

;; The +2A's and +3's parallel printer port.

;; Sends a byte to the parallel printer, when it can take one. The strobe changes until it is 1: it goes
;; to 0 and back, or only to 1 if it was 0, as after the start or an error. The printer takes the byte as it goes to 1.
;; In: A = the byte
;; Out: carry = set
;; Errors: BREAK into program
.proc SendParallelByte
    PUSH AF
    Wait:
    CALL TestBreak
    LD BC,PrinterDataPort
    IN A,[C]
    BIT 0,A                             ; is it busy?
    JR NZ,Wait
    POP AF
    OUT [C],A
    DI
    TurnStrobe:
    LD BC,PlusPort
    LD A,[PlusSwitch]
    XOR PRINTER_STROBE
    LD [PlusSwitch],A
    OUT [C],A
    BIT PRINTER_STROBE_BIT,A
    JR Z,TurnStrobe
    EI
    SCF
    RET
    RET                                 ; nothing comes here
.endproc

;; COPY: prints the screen's dots, with <PrintScreen>.
.proc CopyToPrinter
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET Z
    LD A,[PlusSwitch]
    LD BC,PlusPort
    SET PRINTER_STROBE_BIT,A
    DI
    LD [PlusSwitch],A
    OUT [C],A
    EI
.endproc
