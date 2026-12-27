; retrocore: style=strict

; Calls from one slot to another in an MSX2 and after, whose slot 0 may be an expanded one too: this ROM is in slot 0-0
; then, and another of the slots inside slot 0 can't be put in page 0 by a routine that is in page 0 itself.

.if MODEL < MODEL_FSA1ST
;; Calls a routine in page 0 of a slot inside slot 0, for <CallSlot>.
;;
;; The call goes through <CallPrimary>'s last instruction in RAM, as this ROM is not there while the routine runs.
;; In: IX = the routine; H = the high byte of its address; the slot is on the stack
.proc CallPage0
    POP AF
    LD D,$FC                            ; the pages after 0
    AND $0C
    RRCA
    RRCA
    LD H,A

    ; The register of slot 0's slots is in page 3 while that shows slot 0.
    IN A,[SlotSelect]
    LD B,A
    AND $3F
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD C,A
    AND D
    OR H
    LD E,A
    LD [SecondarySlotRegister],A
    LD A,B
    AND D
    OUT [SlotSelect],A
    LD A,E
    LD [SecondarySlots],A
    PUSH BC
    EXX
    EX AF,AF'
    CALL CallPrimary+12                 ; its JP [IX]
    DI

    ; Put the slots back.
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
.else
;; Calls a routine in page 0 of slot 0, for <CallSlot>. The only slot inside slot 0 with a ROM there is this one's, so
;; it is there already.
;; In: IX = the routine; the slot is on the stack
.proc CallPage0
    POP AF
    EXX
    EX AF,AF'
    JP [IX]
.endproc

;; Prints a character of `PRINT USING`'s format that stands for itself, with a kanji's second byte, and goes on with
;; the format.
;; In: A = the character; HL = the format after it; B = the characters left in it
.proc PrintFormatCharacter
    CALL PrintPendingPlus
    CALL PrintWithSecond
    LD A,B
    OR A
    JP Z,EndFormat::CheckValues
    JP ScanFormat
.endproc

;; Prints a character, and if it is the first byte of a kanji and the kanji driver shows them, the next one too.
;; In: A = the character; HL = the text after it; B = the characters left
;; Out: HL, B = after what it printed
.proc PrintWithSecond
    RST $18                             ; OutputCharacter
    CP $81                              ; $81 to $9F and $E0 to $FC start a kanji
    RET C
    CP $A0
    JR C,AskDriver
    CP $E0
    RET C
    CP $FD
    RET NC
    AskDriver:
    LD A,[HooksReady]
    RRCA
    RET NC
    PUSH DE
    LD DE,EXTENDED_KANJI << 8           ; its function 0: the kanji mode
    XOR A
    CALL HookExtended
    POP DE
    OR A
    RET Z
    LD A,[HL]
    INC HL
    RST $18                             ; OutputCharacter
    DEC B
    RET P
    INC B
    RET
.endproc

;; Unused.
Unused1EE:
    .res 7, $00
.endif

;; Reads a byte in any slot.
;;
;; An expanded slot's secondary slot is selected first, through its register at $FFFF.
;; Interrupts are off when it returns.
;; In: A = the slot: the primary slot in bits 0 and 1, and with bit 7 set the secondary one in bits 2 and 3; HL = the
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

    ; For page 0 of a slot inside slot 0, a routine in page 1 does it.
    Expanded:
    CALL CheckPage0
    JR NZ,OtherPage
    PUSH HL
    CALL WriteSlot::SelectOwnPage1
    EX [SP],HL
    CALL ReadPage0
    JR WriteSlot::RestorePage1
    .byte 0, 0, 0                       ; unused

    ;; Goes on to <::CallSlot>, for what is too far from it for a JR.
    ToCallSlot:
    JP CallSlot
    OtherPage:
    PUSH HL
    CALL SelectSecondary
    EX [SP],HL
    PUSH BC
    CALL ReadSlot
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

    ; For page 0 of a slot inside slot 0, a routine in page 1 does it.
    Expanded:
    CALL CheckPage0
    JP NZ,OtherPage
    POP DE
    PUSH HL
    CALL WriteSlot::SelectOwnPage1
    EX [SP],HL
    CALL WritePage0

    ;; Puts page 1 back: L, now on the stack, is <SlotSelect> as it was, and H the secondary slots.
    RestorePage1:
    EX [SP],HL
    PUSH AF
    LD A,L
    AND $3F
    OUT [SlotSelect],A
    LD A,H
    LD [SecondarySlotRegister],A
    LD A,L
    OUT [SlotSelect],A
    POP AF
    POP HL
    RET

    ;; Puts this ROM's second half in page 1, where <ReadPage0> and <WritePage0> are. L gets <SlotSelect> as it was, and
    ;; H the secondary slots.
    SelectOwnPage1:
    PUSH AF
    IN A,[SlotSelect]
    LD L,A
    AND $3F
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD H,A
    AND $F3
    LD [SecondarySlotRegister],A
    LD A,L
    AND $F3
    OUT [SlotSelect],A
    POP AF
    RET
    OtherPage:
    EX [SP],HL
    PUSH HL
    CALL SelectSecondary
    POP DE
    EX [SP],HL
    PUSH BC
    CALL WriteSlot

    ;; Puts the secondary slots back: B is <SlotSelect> as it was, C the slot's bits for page 3, and L, now
    ;; on the stack, the secondary slots before.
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

; retrocore: ignore=keeps:DE -- INC D and DEC D
;; Asks whether an address is in page 0 of slot 0.
;; In: D, E = as <FindSlotBits> leaves them
;; Out: zero = set if it is
;; Keeps: A, C, DE, HL
.proc CheckPage0
    INC D
    DEC D
    RET NZ
    LD B,A
    LD A,E
    CP $03
    LD A,B
    RET
.endproc

;; Calls a routine of the extension ROM as <CallExtension> does, for one that is called with IX on the stack.
;; In: IX = the routine, of <Extension>'s; IX before on the stack
.proc GoToExtension
    CALL CallExtension                  ; retrocore: ignore=keeps -- the routine called decides
    POP IX
    RET
.endproc

; retrocore: ignore=keeps -- the other registers are on the stack while CallSlot uses them
;; Calls a routine of the extension ROM.
;; In: IX = the routine, of <Extension>'s
;; Keeps: IY, AF', BC', DE', HL'
.proc CallExtension
    EXX
    EX AF,AF'
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,I                              ; parity = set while interrupts are on
    PUSH AF
    EXX
    EX AF,AF'
    PUSH IY
    LD IY,[ExtensionSlot-1]             ; the slot in its high byte
    CALL ReadSlot::ToCallSlot
    POP IY
    EX AF,AF'
    EXX
    POP AF
    JP PO,InterruptsOff
    EI
    InterruptsOff:
    POP AF
    POP BC
    POP DE
    POP HL
    EXX
    EX AF,AF'
    RET
.endproc

;; Calls a routine of BASIC from another slot.
;; In: IX = the routine
.proc CallBasic
    LD IY,[ExpandedSlots-1]             ; the slot in its high byte is <ExpandedSlots>' first
    JP ReadSlot::ToCallSlot
.endproc
