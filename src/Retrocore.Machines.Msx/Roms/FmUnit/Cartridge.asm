; retrocore: style=strict

;; The data cartridge: battery-backed memory of 4K or 8K behind an 8255 of its own.

;; Finds the size of the data cartridge and leaves its contents as they were.
;;
;; It writes a different word at $0000, $1000 and $2000 and looks which is at $0000 then. The third size it looks for
;; can't be found, as nothing writes that word.
;; In: IX = the <CartridgeProbe>
;; Out: Midb::CARTRIDGE_SIZE = the bytes, 0 without a cartridge
.proc TestCartridge
    LD HL,0
    CALL ReadCartridgeWord
    LD [IX+CartridgeProbe::FIRST],C
    LD [IX+CartridgeProbe::FIRST+1],B
    LD BC,$00FF
    CALL WriteCartridgeWord
    LD HL,$1000
    CALL ReadCartridgeWord
    LD [IX+CartridgeProbe::SECOND],C
    LD [IX+CartridgeProbe::SECOND+1],B
    LD BC,$20DF
    CALL WriteCartridgeWord
    LD HL,$2000
    CALL ReadCartridgeWord
    LD [IX+CartridgeProbe::THIRD],C
    LD [IX+CartridgeProbe::THIRD+1],B
    LD BC,$40BF
    CALL WriteCartridgeWord
    LD HL,0
    CALL ReadCartridgeWord
    LD HL,$40BF
    LD DE,$1000
    OR A
    SBC HL,BC
    JR Z,Store
    LD HL,$20DF
    LD DE,$2000
    OR A
    SBC HL,BC
    JR Z,Store
    LD HL,$10EF
    LD DE,$4000
    OR A
    SBC HL,BC
    JR Z,Store
    LD DE,0
    Store:
    LD A,Midb::CARTRIDGE_SIZE
    LD HL,[MidbPointer]
    CALL StoreField
    LD HL,$2000
    LD C,[IX+CartridgeProbe::THIRD]
    LD B,[IX+CartridgeProbe::THIRD+1]
    CALL WriteCartridgeWord
    LD HL,$1000
    LD C,[IX+CartridgeProbe::SECOND]
    LD B,[IX+CartridgeProbe::SECOND+1]
    CALL WriteCartridgeWord
    LD HL,0
    LD C,[IX+CartridgeProbe::FIRST]
    LD B,[IX+CartridgeProbe::FIRST+1]
    JP WriteCartridgeWord
.endproc

; retrocore: ignore=keeps:HL -- it goes up and down again
;; Reads a word of the data cartridge.
;; In: HL = the address
;; Out: BC = the word
;; Keeps: DE, HL
.proc ReadCartridgeWord
    CALL ReadCartridgeByte::Unchecked
    LD C,A
    INC HL
    CALL ReadCartridgeByte::Unchecked
    LD B,A
    DEC HL
    RET
.endproc

; retrocore: ignore=keeps:HL -- it goes up and down again
;; Writes a word to the data cartridge.
;; In: HL = the address; BC = the word
;; Keeps: BC, DE, HL
.proc WriteCartridgeWord
    LD A,C
    CALL WriteCartridgeByte::Unchecked
    INC HL
    LD A,B
    CALL WriteCartridgeByte::Unchecked
    DEC HL
    RET
.endproc

;; Reads a byte of the data cartridge.
;; In: HL = the address
;; Out: carry = set if it is past the end; otherwise A = the byte
;; Keeps: BC, DE, HL
.proc ReadCartridgeByte
    CALL CheckCartridgeAddress
    RET C
    Unchecked:
    PUSH HL
    PUSH DE
    PUSH BC
    CALL SwapCartridgeAddress
    LD A,CARTRIDGE_WRITE
    OUT [CartridgeMode],A
    OUT [CartridgeControl],A
    CALL SelectCartridgeBank
    LD A,CARTRIDGE_READ
    OUT [CartridgeMode],A
    LD A,CARTRIDGE_IDLE
    OUT [CartridgeControl],A
    LD A,L
    OUT [CartridgeAddress],A
    CALL SelectCartridgePage
    OR CARTRIDGE_IDLE|CARTRIDGE_READ_LINE
    OUT [CartridgeControl],A
    NOP                                 ; waits for the data
    IN A,[CartridgeData]
    LD B,A
    LD A,$80
    OUT [CartridgeControl],A
    LD A,B
    POP BC
    POP DE
    POP HL
    OR A
    RET
.endproc

;; Writes a byte to the data cartridge.
;; In: HL = the address; A = the byte
;; Out: carry = set if it is past the end
;; Keeps: BC, DE, HL
.proc WriteCartridgeByte
    PUSH AF
    CALL CheckCartridgeAddress
    JR C,PastEnd
    POP AF
    Unchecked:
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL SwapCartridgeAddress
    POP AF
    LD C,A
    LD A,CARTRIDGE_WRITE
    OUT [CartridgeMode],A
    OUT [CartridgeControl],A
    LD A,L
    OUT [CartridgeAddress],A
    CALL SelectCartridgeBank
    CALL SelectCartridgePage
    LD A,C
    OUT [CartridgeData],A
    LD A,B
    OR CARTRIDGE_WRITE_LINE
    OUT [CartridgeControl],A
    LD A,CARTRIDGE_IDLE
    OUT [CartridgeControl],A
    POP BC
    POP DE
    POP HL
    RET
    PastEnd:
    POP AF
    SCF
    RET
.endproc

;; Chooses the data cartridge's bank.
;; In: HL = the address, as <SwapCartridgeAddress> gives it
;; Keeps: BC, DE, HL
.proc SelectCartridgeBank
    LD A,H
    RRCA
    RRCA
    RRCA
    AND 3
    OUT [CartridgeData],A
    LD A,CARTRIDGE_BANK
    OUT [CartridgeControl],A
    RET
.endproc

;; Gives the data cartridge the high byte of an address.
;; In: HL = the address, as <SwapCartridgeAddress> gives it
;; Out: A = the byte for <CartridgeControl>; B = the same without bit 7
;; Keeps: C, DE, HL
.proc SelectCartridgePage
    LD A,H
    AND 7
    LD B,A
    LD A,H
    RRCA
    RRCA
    AND $18
    OR B
    LD B,A
    OR CARTRIDGE_IDLE
    OUT [CartridgeControl],A
    RET
.endproc

;; Moves bits 11 to 13 of an address to where the data cartridge has them.
;; In: HL = the address
;; Out: HL = bit 11 as bit 13, bit 13 as bit 12, and bit 12 as bit 11
;; Keeps: BC, DE
.proc SwapCartridgeAddress
    LD A,H
    AND %11000111
    BIT 3,H
    JR Z,TestBit13
    OR $20
    TestBit13:
    BIT 5,H
    JR Z,TestBit12
    OR $10
    TestBit12:
    BIT 4,H
    JR Z,Done
    OR 8
    Done:
    LD H,A
    RET
.endproc

;; Checks that an address is in the data cartridge.
;; In: HL = the address
;; Out: carry = set if it isn't
;; Keeps: BC, DE, HL
.proc CheckCartridgeAddress
    PUSH DE
    PUSH HL
    LD HL,[MidbPointer]
    LD E,Midb::CARTRIDGE_SIZE
    RST FetchField
    EX DE,HL
    POP DE
    SCF
    SBC HL,DE
    EX DE,HL
    POP DE
    RET
.endproc
