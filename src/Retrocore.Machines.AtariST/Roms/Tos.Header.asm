; retrocore: style=strict
;; TOS: THE ROM'S START
;;
;; The first bytes of the ROM. Tos.asm describes the system as a whole.

;; The start of the ROM, whose first eight bytes the 68000 also sees at address 0 as it is reset: the long at 4 is where
;; it starts, <Restart>. The first is no useful stack pointer, so <SetUpSystem> sets one. The rest is the header that
;; <_sysbase> leads programs to.
.proc RomStart
    bra Restart
.endproc

;; The header after its first instruction: the version, and where things are.
Header:
    .dbyt TOS_VERSION
    Long Restart
    Long RomStart
    Long SystemEnd
    Long Restart
    Long GemBlock
    ; The date, as its digits: the month, the day and the year.
    Long VERSION_DATE
    .dbyt VERSION_COUNTRY ; twice the country's number, and in bit 0 whether its television has 50 pictures a second
    ; The date as GEMDOS keeps it.
    .dbyt VERSION_DAY
    .if TOS_VERSION >= $102
    Long OwnMemoryRoot
    Long ShiftKeys
    Long CurrentProgram
    Long 0
    .endif
