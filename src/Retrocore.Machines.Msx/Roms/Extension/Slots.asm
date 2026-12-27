; retrocore: style=strict

;; The slots: reading, writing and calling in any of them, which this ROM does itself while it replaces the main ROM in
;; page 0. The BIOS has the same routines, with one difference: here the ROM in page 0 is not slot 0's.

;; Calls a routine in page 0 of slot 0, for <CallSlot>, when this ROM is in a slot inside slot 0 too.
;;
;; Selecting slot 0-0 takes this ROM away at once. What follows in the main ROM, at the same addresses, is its own
;; <Bios::CallSlot>'s copy of these instructions, so the program goes on in that one, and comes back here when the slots
;; are put back.
;; In: IX = the routine, B = <SlotSelect>, D = the pages that stay: $FC or $F0, AF', BC', DE', HL' = for the routine
.proc CallPage0
    ; The register of slot 0's slots is in page 3 while that shows slot 0.
    LD A,B
    AND $3F
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD C,A
    AND D
    LD E,A
    LD [SecondarySlotRegister],A
    LD A,B
    AND D
    OUT [SlotSelect],A
    LD A,E
    LD [SecondarySlots],A
    PUSH BC

    ; Call it, and put the slots back.
    EXX
    EX AF,AF'
    CALL CallPrimary+12                 ; its JP [IX]
    DI
    EX AF,AF'
    EXX
    POP BC
    LD A,B
    AND $3F
    OUT [SlotSelect],A
    LD A,C
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    LD A,C
    LD [SecondarySlots],A
    EX AF,AF'
    EXX
    RET
.endproc

.assert * = $01F5, "The clock chip's two entries have fixed addresses too."

;; Reads a register of the clock chip: <ReadClock>.
;; In: C = the register in bits 0 to 3, and its block in bits 4 and 5
;; Out: A = the value
;; Also: REDCLK (MSX2TH)
.proc ReadClockEntry
    EI
    JP ReadClock
.endproc

;; Writes a register of the clock chip: <WriteClock>.
;; In: C = the register in bits 0 to 3, and its block in bits 4 and 5, A = the value
;; Also: WRTCLK (MSX2TH)
.proc WriteClockEntry
    EI
    JP WriteClock
.endproc

;; Reads a byte in any slot.
;;
;; An expanded slot's secondary slot is selected first, through its register at $FFFF. Interrupts are off when it
;; returns.
;; In: A = the slot: the primary slot in bits 0 and 1, and with bit 7 set the secondary one in bits 2 and 3, HL = the
;;   address
;; Out: A = the byte, E = the byte
;; Keeps: HL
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
    PUSH HL
    CALL SelectSecondary
    EX [SP],HL
    PUSH BC
    CALL ReadSlot
    JR WriteSlot::Restore
.endproc

;; Writes a byte in any slot. Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it, HL = the address, E = the byte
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
    CALL WriteSlot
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

;; Calls a routine in page 0 of the main ROM, with a byte for the slot and the address after the `RST`.
;;
;; As in <CallSlot>, the slot is not used.
.proc CallSlotInline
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
    ;; Calls a routine of the BIOS, IX, with only page 0 changed.
    CallPage0Slot:
    EXX
    LD D,$FC                            ; the pages that stay
    JR CallSlot::Select

    ; Unused: the same with only page 1 changed.
    EXX
    LD D,$F3
    JR CallSlot::Select
.endproc

;; Calls a routine in the main ROM, in pages 0 and 1.
;;
;; Unlike the BIOS's, it ignores the slot it is given, as this ROM calls no other.
;; In: IX = the routine, AF, BC, DE, HL = for the routine
;; Out: AF, BC, DE, HL, IX, IY = as the routine leaves them
.proc CallSlot
    EXX
    LD D,$F0
    Select:
    EX AF,AF'
    DI
    LD A,[ExpandedSlots]
    AND A
    IN A,[SlotSelect]

    ; Slot 0 is not expanded: choose it for the pages, and go.
    JP M,Expanded
    PUSH AF
    AND D
    EXX
    JP CallPrimary

    ; It is.
    Expanded:
    LD B,A

    ; If this ROM is in slot 0 too, <CallPage0> does it.
    LD A,[ExtensionSlot]
    AND 3
    JR NZ,Secondary
    LD A,D
    CP $F3
    JP NZ,CallPage0

    ; Choose slot 0-0 for the pages, through the register that page 3 shows while it has slot 0.
    Secondary:
    LD A,B
    AND $3F
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD C,A
    AND D
    LD [SecondarySlotRegister],A
    LD E,A
    LD A,B
    OUT [SlotSelect],A
    LD A,E
    LD [SecondarySlots],A
    LD A,B
    PUSH BC
    LD HL,Restore
    PUSH HL
    PUSH AF
    AND D
    EXX
    JP CallPrimary

    ; Put the slots back.
    Restore:
    DI
    EXX
    EX AF,AF'
    POP BC
    LD A,B
    AND $3F
    OUT [SlotSelect],A
    LD A,C
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    LD A,C
    LD [SecondarySlots],A
    EX AF,AF'
    EXX
    RET
.endproc

;; Puts a slot in a page. Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it, H = the high byte of an address in the page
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

; retrocore: ignore=keeps:A -- the AND A at the end leaves it as it is
;; Finds the bits of <SlotSelect> for a slot in a page. Interrupts are off when it returns.
;; In: A = the slot, H = the high byte of the address
;; Out: B = the slot in the page's bits, C = the mask that keeps the other pages, D = the slot in every page's bits; E =
;;   the page's bits, negative = set for an expanded slot
;; Keeps: A, HL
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
    LD E,A
    CPL
    LD C,A
    POP AF
    PUSH AF
    AND 3
    INC A
    LD B,A
    LD A,$AB                            ; -$55, before the loop adds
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

;; Selects a secondary slot in a page, through the register that the slot's page 3 shows.
;; In: A = the slot, D, E = as <FindSlotBits> leaves them
;; Out: A = the primary slot, B = <SlotSelect> as it was, C = the slot's bits for page 3, D, E = the page's secondary
;;   slot bits and mask, H, L = the other pages' mask and the secondary slots before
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
