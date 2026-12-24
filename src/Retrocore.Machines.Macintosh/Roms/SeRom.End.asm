; retrocore: style=strict
;; Macintosh SE ROMs: the end ($43CBA8-$43FFFF, or $43DD36-$43FFFF in the SE FDHD's)

.if FDHD_ROM
;; Reads a long in each of the first four megabytes, before the self-test first tries the memory. That may be for chips
;; that need some accesses before they work. Then goes to a routine near the caller's return address.
;; In: a6 = the address of a word, the distance to the routine from after the word
;; Out: a6 = after that word, for the routine to return to, d7 = <SelfTest::DATA_LINES>, a word, d1-d2, a0-a1 = changed
;; Keeps: d0, d3-d6, a2-a5, a7
.proc WakeMemory
    movea.w [a6]+,a0
    adda.l a6,a0
    suba.l a1,a1
    .if CLASSIC_ROM
    moveq #3,d1
    .else
    move.w #3,d1
    .endif
    NextMegabyte:
    move.l [a1],d2
    adda.l #$100000,a1
    dbf d1,NextMegabyte
    move.w #SelfTest::DATA_LINES,d7
    jmp [a0]
.endproc

.if CLASSIC_ROM
    ; Nothing is here.
    .res $43E000 - *
.else
;; After the driver's second part the chips have the initials of the people who made it, over and over, and then the
;; day.
FinalInitials:
    .byte "D "
    .repeat 738
    .byte "SWC JSP GGD "
    .endrepeat
    .byte "SW"

;; The day of this ROM, and the length of that text, after it.
RomDate:
    .byte "Tue, Oct 11, 1988", * - RomDate
.endif
.else
;; The end of the ROM's resources. After it the chips have the initials of the people who made the ROM, over and over,
;; and then the day.
ResourcesEnd:
    .repeat 278
    .byte "LWRLBBMABOEMTDAHJTCFJLMBKCRCLAKEHBRDCDAFSHFT JCS"
    .endrepeat
    .byte "LWRLBBMABOEMTDAHJTCFJLMBKCRCLAKEHBRDCD"

;; The day of this ROM, and the length of that text, after it.
RomDate:
    .byte "Thu, Nov 20, 1986", * - RomDate
.endif
