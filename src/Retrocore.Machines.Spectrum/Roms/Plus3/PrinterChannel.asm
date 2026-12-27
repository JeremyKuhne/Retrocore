; retrocore: style=strict

;; The way from channel P in ROM 3 to its routines in ROM 1. ROM 1 has the same bytes at the same place, as the ROM
;; changes in the middle.

;; Reads a byte from the RS232 port, for the printer's channel, whose addresses <PrinterChannelInput> and
;; <PrinterChannelOutput> are. ROM 1 does both.
;; Out: carry = set if there is a character in A
.proc PrinterChannelInput
    LD HL,SyntaxRomInput
    JR CallSyntaxRom
.endproc

;; Prints a character on the printer or sends it through the RS232 port, as the printer's channel does.
;; In: A = the character
.proc PrinterChannelOutput
    LD HL,SyntaxRomOutput
    ; Falls into CallSyntaxRom.
.endproc

;; Calls a routine of ROM 1.
;; In: AF = what it takes; HL = its address
;; Out: AF = what it gives
.proc CallSyntaxRom
    EX AF,AF'
    LD BC,PlusPort
    LD A,[PlusSwitch]
    PUSH AF
    AND ~ROM_HIGH & $FF                 ; ROM 1 for ROM 3
    DI
    LD [PlusSwitch],A
    OUT [C],A
    JP SyntaxRomEntry
    ;; Where ROM 1 comes back to, still in place. This puts ROM 3 there again.
    Back:
    EX AF,AF'
    POP AF
    LD BC,PlusPort
    DI
    LD [PlusSwitch],A
    OUT [C],A
    EI
    EX AF,AF'
    RET
.endproc
