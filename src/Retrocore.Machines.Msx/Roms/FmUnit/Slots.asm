; retrocore: style=strict

;; Reaching the other slots. The routines from <ReadSlot> on are the MSX BIOS's own, whose page 0 this ROM takes.

;; Finds the slot that is selected in a page.
;; Interrupts are off when it returns.
;; In: HL = an address in the page
;; Out: A = the slot, as <ReadSlot> takes it
;; Keeps: HL
.proc ReadPageSlot
    DI

    ; The page's primary slot goes to D.
    IN A,[SlotSelect]
    LD C,A
    LD D,A
    LD A,H
    RLCA
    RLCA
    AND 3
    JR Z,GotPrimary
    LD B,A
    LD A,D
    NextPrimary:
    RRCA
    RRCA
    DJNZ NextPrimary
    LD D,A
    GotPrimary:
    LD A,D
    AND 3
    LD D,A

    ; For an expanded slot, put it in page 3 a moment to read its secondary slots.
    PUSH HL
    LD HL,ExpandedSlots
    ADD A,L
    LD L,A
    JR NC,GotEntry
    INC H                               ; retrocore: ignore=unreachable -- never: the four bytes are in one page
    GotEntry:
    LD A,[HL]
    POP HL
    BIT 7,A                             ; bit 7 is set for an expanded slot
    JR Z,Done
    LD A,D
    RRCA
    RRCA
    AND $C0
    LD E,A
    LD A,C
    AND $3F
    OR E
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    XOR $FF
    LD E,A
    LD A,C
    OUT [SlotSelect],A

    ; Take the page's.
    LD A,H
    RLCA
    RLCA
    DEC A
    AND 3
    JR Z,GotSecondary
    LD B,A
    LD A,E
    NextSecondary:
    RRCA
    RRCA
    DJNZ NextSecondary
    LD E,A
    GotSecondary:
    LD A,E
    AND $0C
    OR $80
    OR D
    LD D,A
    Done:
    LD A,D
    RET
.endproc

;; Reads a byte in any slot.
;;
;; An expanded slot's secondary slot is selected first, through its register at $FFFF. But the address is lost then:
;; the MSX BIOS saves HL before <SelectSecondary>, and this ROM AF, so the byte at the address in A and the flags is
;; read. Interrupts are off when it returns.
;; In: A = the slot: the primary slot in bits 0 and 1, and with bit 7 set the secondary one in bits 2 and 3; HL = the
;;   address
;; Out: A = the byte, E = the byte; HL = the address, but lost for an expanded slot
.proc ReadSlot
    CALL FindSlotBits
    JP M,Expanded
    IN A,[SlotSelect]
    LD D,A
    AND C
    OR B
    CALL ReadPrimary
    LD A,E
    RET
    Expanded:
    PUSH AF                             ; `PUSH HL` in the MSX BIOS
    CALL SelectSecondary
    EX [SP],HL                          ; HL = AF
    PUSH BC
    CALL ReadSlotEntry
    JR WriteSlot::Restore
.endproc

;; Writes a byte in any slot.
;; Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it; HL = the address; E = the byte
;; Keeps: HL
.proc WriteSlot
    PUSH DE
    CALL FindSlotBits
    JP M,Expanded
    POP DE
    IN A,[SlotSelect]
    LD D,A
    AND C
    OR B
    JP WritePrimary
    Expanded:
    EX [SP],HL
    PUSH HL
    CALL SelectSecondary
    POP DE
    EX [SP],HL
    PUSH BC
    CALL WriteSlotEntry
    ;; Puts the secondary slots back: B is <SlotSelect> as it was, C the slot's bits for page 3, and L, now on the
    ;; stack, the secondary slots before.
    Restore:
    POP BC
    EX [SP],HL
    PUSH AF
    LD A,B
    AND $3F
    OR C
    OUT [SlotSelect],A
    LD A,L
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    POP AF
    POP HL
    RET
.endproc

;; Calls a routine in any slot, as <CallSlot>: the slot's byte and the address's two follow the `RST`.
.proc CallSlotInline
    ; Take the slot and the address from after the call, and move the return past them.
    EX [SP],HL
    PUSH AF
    PUSH DE
    LD A,[HL]
    PUSH AF
    POP IY
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH DE
    POP IX
    POP DE
    POP AF
    EX [SP],HL
.endproc

;; Calls a routine in any slot.
;;
;; The registers reach the routine through the other set, which is lost, and come back as the routine left them.
;; In: IY = the slot in its high byte, as <ReadSlot> takes it; IX = the routine
.proc CallSlot
    EXX
    EX AF,AF'
    PUSH IY
    POP AF
    PUSH IX
    POP HL
    ;; Takes the slot in A and the address in HL, with the routine's registers in the other set already.
    Select:
    CALL FindSlotBits
    JP M,Expanded
    ;; Goes on with B and C from <FindSlotBits>.
    Primary:
    IN A,[SlotSelect]
    PUSH AF
    AND C
    OR B
    EXX
    JP CallPrimary

    ; Select the secondary slot, and note it for the interrupt handlers of other cartridges.
    Expanded:
    CALL SelectSecondary
    PUSH AF
    POP IY
    PUSH HL
    PUSH BC
    LD C,A
    LD B,0
    LD A,L
    AND H
    OR D
    LD HL,SecondarySlots
    ADD HL,BC
    LD [HL],A

    ; Call through the primary slot alone.
    PUSH HL
    EX AF,AF'
    EXX
    CALL CallSlotEntry

    ; Put the secondary slot back.
    EXX
    EX AF,AF'
    POP HL
    POP BC
    POP DE
    LD A,B
    AND $3F
    OR C
    DI
    OUT [SlotSelect],A
    LD A,E
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    LD [HL],E
    EX AF,AF'
    EXX
    RET
.endproc

;; Puts a slot in the page an address is in.
;; Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it; HL = an address in the page
.proc SelectSlot
    CALL FindSlotBits
    JP M,Expanded
    IN A,[SlotSelect]
    AND C
    OR B
    OUT [SlotSelect],A
    RET
    Expanded:
    PUSH HL
    CALL SelectSecondary
    LD C,A
    LD B,0
    LD A,L
    AND H
    OR D
    LD HL,SecondarySlots
    ADD HL,BC
    LD [HL],A
    POP HL
    LD A,C
    JR SelectSlot
.endproc

;; Works out the bits of <SlotSelect> for a slot in a page.
;; Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it; HL = an address in the page
;; Out: B = the slot's bits in the page's place; C = a mask of the other pages; D = the primary slot's number four
;;   times over; E = the page's mask; negative = set for an expanded slot
;; Keeps: HL
.proc FindSlotBits
    DI
    PUSH AF
    LD A,H
    RLCA
    RLCA
    AND 3
    LD E,A
    LD A,$C0
    NextPage:
    RLCA
    RLCA
    DEC E
    JP P,NextPage

    ; The slot times $55 has it in each page's place.
    LD E,A
    CPL
    LD C,A
    POP AF
    PUSH AF
    AND 3
    INC A
    LD B,A
    LD A,$AB
    NextSlot:
    ADD A,$55
    DJNZ NextSlot
    LD D,A
    AND E
    LD B,A
    POP AF
    AND A
    RET
.endproc

;; Selects a slot's secondary slot in a page.
;;
;; Page 3 shows the slot meanwhile, as its register is at $FFFF there; page 3 is put back at the end.
;; In: A, D, E = as <FindSlotBits> leaves them and the slot in A
;; Out: A = the primary slot; B = <SlotSelect> before; C = page 3's bits for the slot; D = the secondary slot's bits;
;;   H = the mask of the other pages; L = the secondary slots before
.proc SelectSecondary
    PUSH AF
    LD A,D
    AND $C0
    LD C,A
    POP AF
    PUSH AF
    LD D,A
    IN A,[SlotSelect]
    LD B,A
    AND $3F
    OR C
    OUT [SlotSelect],A
    LD A,D
    RRCA
    RRCA
    AND 3
    LD D,A
    LD A,$AB
    NextSlot:
    ADD A,$55
    DEC D
    JP P,NextSlot
    AND E
    LD D,A
    LD A,E
    CPL
    LD H,A
    LD A,[SecondarySlotRegister]
    CPL
    LD L,A
    AND H
    OR D
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    POP AF
    AND 3
    RET
.endproc

;; The version, which TAB shows on all screens but the file screen: a drawing program (see <RunDrawing>) of a text of 9
;; characters.
VersionProgram:
    .byte Drawing::TEXT, $10, $C1, $91, 9, "M5.00.013"
