; retrocore: style=strict

;; The copies of ROMs in RAM, which the R800 reads faster.

;; Copies this ROM to the memory mapper's segment $FE, and page 1 of slot 3-1, the Kanji driver, to the segment $FF: the
;; last two of the RAM, where the turbo R can show them in the ROMs' place.
;;
;; Segment 1 is in page 2 when it returns.
.proc CopyRomsToRam
    LD A,$FE
    OUT [MapperPage2],A
    LD HL,$0000
    LD DE,$8000
    LD BC,$4000
    LDIR

    ; Slot 3 goes into page 1, and with it page 3 to reach its register, which chooses the slot 3-1 for page 1.
    IN A,[SlotSelect]
    LD B,A
    OR %11001100
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD C,A
    AND %11110011
    OR %00000100
    LD [SecondarySlotRegister],A
    EXX
    LD A,$FF
    OUT [MapperPage2],A
    LD HL,$4000
    LD DE,$8000
    LD BC,$4000
    LDIR
    LD A,1
    OUT [MapperPage2],A
    EXX
    LD A,C
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    RET
    .res 165, $FF
.endproc
