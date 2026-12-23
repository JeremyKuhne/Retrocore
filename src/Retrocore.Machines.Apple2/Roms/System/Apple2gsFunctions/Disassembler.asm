; retrocore: style=strict
;; The disassembler, $AAD0-$AF28: an instruction's length, the L command, and an instruction decoded and printed, for
;; the 65C816.

;; Packs the operand lengths of the 16 opcodes of one row of the opcode matrix into <OperandLengths6502>, two bits
;; each.
;; Parameters:
;;   l0 = the length of the operand of the row's opcode $x0
;;   l1 = $x1's
;;   l2 = $x2's
;;   l3 = $x3's
;;   l4 = $x4's
;;   l5 = $x5's
;;   l6 = $x6's
;;   l7 = $x7's
;;   l8 = $x8's
;;   l9 = $x9's
;;   lA = $xA's
;;   lB = $xB's
;;   lC = $xC's
;;   lD = $xD's
;;   lE = $xE's
;;   lF = $xF's
.macro LengthRow l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, lA, lB, lC, lD, lE, lF
    .byte l0 | l1 << 2 | l2 << 4 | l3 << 6, l4 | l5 << 2 | l6 << 4 | l7 << 6
    .byte l8 | l9 << 2 | lA << 4 | lB << 6, lC | lD << 2 | lE << 4 | lF << 6
.endmacro

;; Gets the length of a 6502 instruction (function $9F).
;; In: A = the opcode
;; Out: A = the operand's bytes, 0 to 2, OperandLength = the same
.proc GetLength6502
    pha
    and #%00000011
    tay
    pla
    lsr a
    lsr a
    tax
    lda l:FIRMWARE_BANK + OperandLengths6502,x

    ;; Shifts the opcode's two bits down.
    NextOpcode:
    dey
    bmi Store
    lsr a
    lsr a
    bra NextOpcode

    ;; Stores the length.
    Store:
    and #%00000011
    sta OperandLength
    rts
.endproc

;; The bytes of each 6502 instruction's operand, two bits for each opcode, with the lowest opcode of a byte in bits 0-1.
;; An opcode the 6502 does not have is 0, but for $34 and $57, which are 1, and $3C, which is 2. ROM 03 has 0
;; for those too.
OperandLengths6502:
    LengthRow 0, 1, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 2, 2, 0  ; $00-$0F
    LengthRow 1, 1, 0, 0, 0, 1, 1, 0, 0, 2, 0, 0, 0, 2, 2, 0  ; $10-$1F
    LengthRow 2, 1, 0, 0, 1, 1, 1, 0, 0, 1, 0, 0, 2, 2, 2, 0  ; $20-$2F
.if ROM_VERSION = 3
    LengthRow 1, 1, 0, 0, 0, 1, 1, 0, 0, 2, 0, 0, 0, 2, 2, 0  ; $30-$3F
.else
    LengthRow 1, 1, 0, 0, 1, 1, 1, 0, 0, 2, 0, 0, 2, 2, 2, 0  ; $30-$3F
.endif
    LengthRow 0, 1, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 2, 2, 2, 0  ; $40-$4F
.if ROM_VERSION = 3
    LengthRow 1, 1, 0, 0, 0, 1, 1, 0, 0, 2, 0, 0, 0, 2, 2, 0  ; $50-$5F
.else
    LengthRow 1, 1, 0, 0, 0, 1, 1, 1, 0, 2, 0, 0, 0, 2, 2, 0  ; $50-$5F
.endif
    LengthRow 0, 1, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 2, 2, 2, 0  ; $60-$6F
    LengthRow 1, 1, 0, 0, 0, 1, 1, 0, 0, 2, 0, 0, 0, 2, 2, 0  ; $70-$7F
    LengthRow 0, 1, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 2, 2, 2, 0  ; $80-$8F
    LengthRow 1, 1, 0, 0, 1, 1, 1, 0, 0, 2, 0, 0, 0, 2, 0, 0  ; $90-$9F
    LengthRow 1, 1, 1, 0, 1, 1, 1, 0, 0, 1, 0, 0, 2, 2, 2, 0  ; $A0-$AF
    LengthRow 1, 1, 0, 0, 1, 1, 1, 0, 0, 2, 0, 0, 2, 2, 2, 0  ; $B0-$BF
    LengthRow 1, 1, 0, 0, 1, 1, 1, 0, 0, 1, 0, 0, 2, 2, 2, 0  ; $C0-$CF
    LengthRow 1, 1, 0, 0, 0, 1, 1, 0, 0, 2, 0, 0, 0, 2, 2, 0  ; $D0-$DF
    LengthRow 1, 1, 0, 0, 1, 1, 1, 0, 0, 1, 0, 0, 2, 2, 2, 0  ; $E0-$EF
    LengthRow 1, 1, 0, 0, 0, 1, 1, 0, 0, 2, 0, 0, 0, 2, 2, 0  ; $F0-$FF

;; The ProDOS 8 call's address, whose bytes after a jsr are the call's number and its parameters' address.
PRODOS_ENTRY = $BF00

;; The GS/OS and ProDOS 16 call's address, whose bytes after a jsl are the call's number, a word, and its parameters'
;; address, a long.
SYSTEM_ENTRY = $E100A8

;; The lines of the window that <ListInstructions> leaves for its heading and the next prompt.
LIST_MARGIN = 4

.if ROM_VERSION = 3
;; Waits for another key when Control-S has been pressed.
;; Keeps: A, X, Y
.proc PauseList
    pha
    jsr TakeKey
    bpl Done
    and #%01111111
    cmp #Ascii::DC3
    bne Done

    ;; Waits.
    Wait:
    jsr TakeKey
    bpl Wait

    ;; Returns.
    Done:
    pla
    rts
.endproc
.endif

;; Runs the L command (function $8A): prints m, x and L, then disassembles instructions from A1, or from PC, for as many
;; lines as the window has, less <LIST_MARGIN>.
;;
;; A call to ProDOS 8 or GS/OS takes three lines: the instruction, the call's number, and its parameters' address. The
;; list ends before one when there are fewer than three lines left.
;; In: X = 1 when an address was typed, Address1 = the address
;; Out: ProgramCounter = the address after the last instruction
.proc ListInstructions
    jsr SetPcFromA1
    lda SavedAccumulatorWidth
    ldx #'m'
    jsr PrintFlag
    lda SavedIndexWidth
    ldx #'x'
.if ROM_VERSION = 3
    jsr PrintFlag
    lda KeepListWidths
    ldx #'d'
.endif
    jsr PrintFlag
    lda SavedLanguageBank
    ldx #'L'
    jsr PrintFlag
    lda #MESSAGE_LANGUAGE_BANK
    jsr PrintMessage
.if ROM_VERSION = 3
    jsr EndListLine
.else
    jsr PrintReturnBlank
.endif
    sec
    lda WindowBottom
    sbc WindowTop
    sec
    sbc #LIST_MARGIN
.if ROM_VERSION = 3
    bpl NextLine
    bne NextLine
    jmp EndListLine

    ;; Control-S stops it for a while.
    NextLine:
    jsr PauseList
.else
    bmi PrintReturnBlank
    beq PrintReturnBlank
.endif

    ;; Disassembles an instruction, with the lines left on the stack.
    NextInstruction:
    pha
    ldy #0
    jsr ReadAtPc
.if ROM_VERSION = 3

    ; With d at 0, a sep and a rep set m and x for what follows.
    pha
    lda KeepListWidths
    bne CheckCalls
    pla
    cmp #REP_OPCODE
    beq ClearWidths
    cmp #SEP_OPCODE
    bne CheckLongCall
    jsr ReadNextAtPc
    asl a
    asl a
    asl a
    bpl CheckAccumulator
    lda #1
    sta SavedIndexWidth

    ;; The carry has m's bit.
    CheckAccumulator:
    bcc ToPlain
    lda #1
    sta SavedAccumulatorWidth
    bra ToPlain

    ;; Looks for the calls.
    CheckCalls:
    pla

    ;; Looks for a jsl.
    CheckLongCall:
.endif
    cmp #JSL_OPCODE
    beq CheckSystem
    cmp #JSR_OPCODE
    bne NoCall
    jsr ReadNextAtPc
    ora TypedBank
    bne NoCall
    .assert <PRODOS_ENTRY = 0, "The low byte is only tested for 0."
    jsr ReadNextAtPc
    cmp #>PRODOS_ENTRY
    bne NoCall

    ; ProDOS 8: a byte, then a word.
    lda 1,s
    cmp #3
.if ROM_VERSION = 3
    bcc ToStop
.else
    bcc Stop
.endif
    jsr PrintInstruction
    jsr AdvancePc
    pla
    dec a
    pha
    jsr PrintDataAtPc
    ldy #1

    ;; Prints the parameters' address, whose last byte is at PC and Y more.
    PrintParameters:
    jsr PrintDataAtPc::Bytes
    pla
    dec a
.if ROM_VERSION = 3
    bra CountLine

    ;; A rep: clears m and x.
    ClearWidths:
    jsr ReadNextAtPc
    asl a
    asl a
    asl a
    bpl ClearAccumulator
    lda #0
    sta SavedIndexWidth

    ;; The carry has m's bit.
    ClearAccumulator:
    bcc Plain
    lda #0
    sta SavedAccumulatorWidth

    ;; Goes on as for any other instruction.
    ToPlain:
    bra Plain
.else
    bra CountLine
.endif

    ;; A jsl: to GS/OS or ProDOS 16?
    CheckSystem:
    jsr ReadNextAtPc
    cmp #<SYSTEM_ENTRY
    bne Plain
    jsr ReadNextAtPc
    cmp #>.loword(SYSTEM_ENTRY)
    bne Plain
    jsr ReadNextAtPc
    cmp #.bankbyte(SYSTEM_ENTRY)
    bne Plain

    ; A word, then a long.
    lda 1,s
    cmp #3
.if ROM_VERSION = 3

    ;; Too few lines left.
    ToStop:
.endif
    bcc Stop
    jsr PrintInstruction
    jsr AdvancePc
    pla
    dec a
    pha
    ldy #1
    jsr PrintDataAtPc::Bytes
    ldy #3
    bra PrintParameters

    ;; Any other instruction: one line.
    Plain:
    jsr PrintInstruction
    jsr AdvancePc
    pla

.if ROM_VERSION = 3
    ;; Where all but a jsl goes that is not a call to ProDOS 8.
    NoCall = ToPlain
.else
    ;; Where all but a jsl goes that is not a call to ProDOS 8.
    NoCall = Plain
.endif

    ;; Counts a line.
    CountLine:
    dec a
.if ROM_VERSION = 3
    beq EndListLine
    bmi EndListLine
    jmp NextLine
.endproc

;; Ends a line of the list: <PauseList>, then <PrintReturnBlank>.
.proc EndListLine
    jsr PauseList
.else
    beq PrintReturnBlank
    bpl NextInstruction
    ; Falls into PrintReturnBlank.
.endif
.endproc

;; Prints a carriage return and a blank.
.proc PrintReturnBlank
    jsr CallReturn
    bra PrintBlank
.endproc

; ListInstructions: too few lines left.

;; Drops <ListInstructions>'s count, and ends the list.
Stop:
    pla
.if ROM_VERSION = 3
    bra EndListLine
.else
    bra PrintReturnBlank
.endif

;; Prints a line with the byte at PC, for a call's number, and goes past it.
;; Entry:
;;   Bytes = prints Y + 1 bytes
.proc PrintDataAtPc
    ldy #0

    ;; Prints a line with PC, the Y + 1 bytes there, and the number that they make, and goes past them.
    ;; In: Y = the count less one
    Bytes:
    phy
    jsr PrintPc
    ply
    sty OperandLength
    jsr PrintBytesAtPc
    ldx #5
    jsr PrintTabBlanks::XBlanks
    ldy OperandLength

    ;; Prints a byte of the number, the highest first.
    NextByte:
    jsr ReadAtPc
    phy
    jsr CallHexByte
    ply
    dey
    bpl NextByte
    ; Falls into AdvancePc.
.endproc

;; Sets PC and <Address3> to the address after the instruction.
;; In: OperandLength = the operand's bytes
.proc AdvancePc
    jsr GetNextAddress
    sta ProgramCounter
    sty ProgramCounterHigh
    sta Address3
    sty Address3High
    rts
.endproc

;; Prints PC on a new line, with its bank, a colon and a blank.
;; Out: Y = 0
.proc PrintPc
    jsr PrintBank
    ldx ProgramCounter
    ldy ProgramCounterHigh
    jsr PrintAddress1::YX
    ; Falls into PrintBlank.
.endproc

;; Prints a blank.
.proc PrintBlank
    lda #' '
    jmp CallCharacterOut
.endproc

;; Prints the address in PC, then decodes the instruction there (function $97).
;; Inherit: <GetLength> Out
.proc PrintPcAndDecode
    jsr PrintPc
    jsr ReadAtPc
    ; Falls into GetLength.
.endproc

;; Decodes an opcode of the 65C816 (function $9A): the operand's length and mode, and the mnemonic.
;;
;; An immediate operand that m or x sets the size of has two bytes when <SavedAccumulatorWidth> or <SavedIndexWidth> is
;; 0.
;; In: A = the opcode
;; Out: A = the index of its mnemonic in <Opcodes::MnemonicsHigh> and <Opcodes::MnemonicsLow>, X = its mode, a member of
;;     <Opcodes::Mode>, OperandLength = the operand's bytes, 0 to 3, PlotMask = the mode, Address2High = the mode's
;;     entry of <Opcodes::Lengths>, or half the opcode for an immediate operand of two bytes
.proc GetLength
    lsr a
    sta Address2High
    tay
    php
    php

    ; An odd opcode's mode is by its bits 1-4, in the table's last rows.
    bcc ReadMode
    and #%00001111
    ora #EVEN_OPCODES

    ;; Reads the mode, half a byte.
    ReadMode:
    lsr a
    tax
    lda l:FIRMWARE_BANK + Opcodes::Modes,x
    jsr PickNibble
    plp
    bcc StoreMode
    ; The carry is set.
    adc #Opcodes::ODD_MODE - 1

    ;; Stores it, and finds the operand's length.
    StoreMode:
    sta PlotMask
    tax
    cpx #Opcodes::Mode::IMMEDIATE
    bne ReadLength

    ; The opcodes for A have bit 3 set, as the ones for X and Y have it clear.
    lda Address2High
    and #%00001000 >> 1
    beq IndexWidth
    lda SavedAccumulatorWidth
    bra CheckWidth

    ;; An immediate for X or Y.
    IndexWidth:
    lda SavedIndexWidth

    ;; Two bytes for a 16-bit register.
    CheckWidth:
    bne ReadLength
    lda #2
    bra StoreLength

    ;; The mode's own length.
    ReadLength:
    lda l:FIRMWARE_BANK + Opcodes::Lengths,x
    sta Address2High
    and #Opcodes::LENGTH_BITS

    ;; Stores it, and finds the mnemonic.
    StoreLength:
    sta OperandLength
    tya
    plp
    bcc EvenOpcode

    ; $xB has the entry of $x6, and $89 the one of $24, bit; the others have that of $x2 in the odd row of their pair.
    and #%00000111
    cmp #$0B >> 1
    bne OddOpcode
    dey
    bra OneBelow

    ;; The odd opcodes but $xB: eight mnemonics, each for a pair of rows.
    OddOpcode:
    tya
    cmp #$89 >> 1
    beq BitImmediate
    and #%01110000
    ora #$12 >> 1
    bra Done

    ;; $89 is bit with an immediate operand.
    BitImmediate:
    lda #$24 >> 1
    bra Done

    ;; An even one has half the opcode as its index, but $x6 and $xE have $xE's, in the even row of a pair.
    EvenOpcode:
    and #%00000011
    cmp #$06 >> 1
    bne HalfOpcode
    tya
    cmp #$9E >> 1
    beq OneBelow
    and #%01110000
    ora #$0E >> 1
    bra Done

    ;; $9E, stz, has $9C's.
    OneBelow:
    dey

    ;; Half the opcode.
    HalfOpcode:
    tya

    ;; The index is in A.
    Done:
    rts
.endproc

;; The first index of the odd opcodes in <Opcodes::Modes>, in nibbles: there are 128 even opcodes.
EVEN_OPCODES = $80

;; Prints the instruction's bytes, and blanks up to the column after four of them.
;; In: OperandLength = the operand's bytes
;; Out: X = 3
.proc PrintBytesAtPc
    ldy #0

    ;; Prints a byte and a blank.
    NextByte:
    jsr ReadAtPc
    inc Address3
    bne Print
    inc Address3High

    ;; Prints it.
    Print:
    jsr CallHexByte
    ldx #1

    ;; Prints X blanks: one after a byte, or three in place of a byte that the instruction does not have.
    Blanks:
    jsr PrintTabBlanks::XBlanks
    cpy OperandLength
    iny
    bcc NextByte
    ldx #3
    cpy #4
    bcc Blanks
    rts
.endproc

;; Disassembles the instruction at PC (function $99): its address, bytes, mnemonic and operand.
;;
;; A branch's operand is the address it goes to, then its offset with a sign, in braces. The operand has no "$".
;; Out: OperandLength = the operand's bytes, 0 to 3
.proc PrintInstruction
    jsr PrintPcAndDecode
    pha
    jsr PrintBytesAtPc
    ply

    ; The mnemonic: X is its three letters.
    phx
    tyx
    lda l:FIRMWARE_BANK + Opcodes::MnemonicsHigh,x
    sta HorizontalLineEnd
    lda l:FIRMWARE_BANK + Opcodes::MnemonicsLow,x
    sta VerticalLineEnd
    jsr PrintBlank
    plx

    ;; Prints a letter.
    NextLetter:
    lda #0
    ldy #Opcodes::LETTER_BITS

    ;; Shifts one bit of the packed mnemonic into A.
    ShiftLetter:
    asl VerticalLineEnd
    rol HorizontalLineEnd
    rol a
    dey
    bne ShiftLetter
    ; The carry is clear.
    adc #Opcodes::LETTER_BASE
    jsr CallCharacterOut
    dex
    bne NextLetter
    jsr PrintBlank

    ; The operand: negative on the stack for brackets, and the format shifted out of PlotMask.
    lda PlotMask
    tax
    lda l:FIRMWARE_BANK + Opcodes::Lengths,x
    asl a
    php
    lda l:FIRMWARE_BANK + Opcodes::Formats,x
    sta PlotMask
    ldx #Opcodes::FORMAT_POSITIONS
    ldy OperandLength

    ;; Goes on to the operand's bytes at their position, or to the format's next bit.
    NextFormatBit:
    cpx #Opcodes::OPERAND_POSITION
    beq Operand

    ;; Prints the characters of the format's next bit, when it is set.
    FormatCharacter:
    asl PlotMask
    bcc NextPosition
    lda l:FIRMWARE_BANK + Opcodes::FirstCharacters - 1,x
    plp
    php
    bpl PrintFirst
    lda l:FIRMWARE_BANK + Opcodes::BracketCharacters - 1,x

    ;; Prints the first, and the second when there is one.
    PrintFirst:
    jsr CallCharacterOut
    lda l:FIRMWARE_BANK + Opcodes::SecondCharacters - 1,x
    beq NextPosition
    jsr CallCharacterOut

    ;; Goes on.
    NextPosition:
    dex
    bne NextFormatBit
    plp
    rts

    ;; Prints a byte of the operand, the highest first, and then the rest of the format.
    PrintByte:
    dey
    bmi FormatCharacter
    jsr CallHexByte

    ;; Reads the operand's byte Y, from its last.
    Operand:
    lda PlotMask
    cmp #<(Opcodes::RELATIVE_FORMAT << 3)
    jsr ReadAtPc
    sta Address2High
    bcc PrintByte

    ; A branch: the flags off the stack, and 0 in their place for an offset of one byte, or 1 for two.
    plx
    dey
    phy
    beq ShortBranch

    ; Two bytes, from the address after the instruction. The carry is set.
    pha
    jsr ReadAtPc
    sta Address2
    adc ProgramCounter
    tax
    pla
    adc ProgramCounterHigh
    tay
    txa
    clc
    adc #2
    tax
    bcc PrintTarget
    bra CarryTarget

    ;; One byte.
    ShortBranch:
    sec
    jsr AddToPc
    tax
    inx
    bne PrintTarget

    ;; Carries into the target's high byte.
    CarryTarget:
    iny

    ;; Prints the address, then the offset.
    PrintTarget:
    jsr PrintHexYX
    jsr PrintBlank
    lda #'{'
    jsr CallCharacterOut
    lda Address2High
    bpl Forward

    ; Backward: "-" and the offset's magnitude. An offset of two bytes is negated from its low byte.
    lda #'-'
    jsr CallCharacterOut
    clc
    pla
    pha
    beq NegateShort
    lda Address2
    eor #$FF
    adc #1
    sta Address2
    bra NegateHigh

    ;; The one byte.
    NegateShort:
    sec

    ;; Negates the high byte, or the only one.
    NegateHigh:
    lda Address2High
    eor #$FF
    adc #0
    bra PrintOffset

    ;; Forward: "+".
    Forward:
    lda #'+'
    jsr CallCharacterOut
    lda Address2High

    ;; Prints the offset, one byte or two.
    PrintOffset:
    jsr CallHexByte
    pla
    beq PrintClosingBrace
    lda Address2
    jsr CallHexByte
    ; Falls into PrintClosingBrace.
.endproc

;; Prints a closing brace.
.proc PrintClosingBrace
    lda #'}'
    jmp CallCharacterOut
.endproc

;; Prints a flag for <ListInstructions>'s heading, as "1=m" and three blanks, but no blanks after L.
;; In: A = the flag, X = its name
.proc PrintFlag
    phx
    jsr CallHexDigit
    lda #'='
    jsr CallCharacterOut
    pla
    pha
    jsr CallCharacterOut
    pla
    cmp #'L'
    bne Blanks
    rts

    ;; Blanks after m and x.
    Blanks:
    jmp PrintTabBlanks
.endproc

;; The disassembler's tables, which the mini-assembler searches too: each opcode's mode, each mode's format and length,
;; and the mnemonics.
.scope Opcodes

; Letters.

;; The bits of a packed mnemonic letter.
LETTER_BITS = 5

;; The character a packed mnemonic letter counts from: 0 is "?", 2 is "A" and 27 is "Z".
LETTER_BASE = '?'

; Modes.

;; The addressing modes, each the index of its entries in <Opcodes::Formats> and <Opcodes::Lengths>.
;;
;; Members:
;;   IMMEDIATE_BYTE = #nn, always one byte: rep and sep
;;   DIRECT_Y = nn,Y
;;   RELATIVE = nnnn {+nn}
;;   RELATIVE_LONG = nnnn {+nnnn}
;;   INDIRECT = (nnnn)
;;   DIRECT_INDIRECT = (nn)
;;   INDEXED_INDIRECT = (nnnn,X)
;;   UNUSED = no opcode's
;;   IMMEDIATE = #nn, or #nnnn as m or x says
;;   ABSOLUTE = nnnn
;;   LONG = nnnnnn
;;   DIRECT = nn, also of BRK, COP and WDM, which take a byte after them
;;   IMPLIED = no operand
;;   DIRECT_X = nn,X
;;   ABSOLUTE_X = nnnn,X
;;   ABSOLUTE_Y = nnnn,Y
;;   INDIRECT_INDEXED = (nn),Y
;;   DIRECT_INDEXED_INDIRECT = (nn,X)
;;   LONG_X = nnnnnn,X
;;   STACK = nn,S
;;   STACK_INDIRECT_INDEXED = (nn,S),Y
;;   LONG_INDIRECT_INDEXED = [nn],Y
;;   LONG_INDIRECT = [nn]
.enum Mode
    IMMEDIATE_BYTE
    DIRECT_Y
    RELATIVE
    RELATIVE_LONG
    INDIRECT
    DIRECT_INDIRECT
    INDEXED_INDIRECT
    UNUSED
    IMMEDIATE
    ABSOLUTE
    LONG
    DIRECT
    IMPLIED
    DIRECT_X
    ABSOLUTE_X
    ABSOLUTE_Y
    INDIRECT_INDEXED
    DIRECT_INDEXED_INDIRECT
    LONG_X
    STACK
    STACK_INDIRECT_INDEXED
    LONG_INDIRECT_INDEXED
    LONG_INDIRECT
.endenum

;; What <GetLength> adds to an odd opcode's nibble of <Opcodes::Modes>: only modes from here up have odd opcodes.
ODD_MODE = Mode::IMMEDIATE

;; One row of <Opcodes::Modes>: eight modes, two to a byte, the first in the low nibble.
;; Parameters:
;;   m0 = the mode of the row's opcode $x0
;;   m2 = $x2's
;;   m4 = $x4's
;;   m6 = $x6's
;;   m8 = $x8's
;;   mA = $xA's
;;   mC = $xC's
;;   mE = $xE's
.macro ModeRow m0, m2, m4, m6, m8, mA, mC, mE
    .byte Mode::m0 | Mode::m2 << 4, Mode::m4 | Mode::m6 << 4
    .byte Mode::m8 | Mode::mA << 4, Mode::mC | Mode::mE << 4
.endmacro

;; Two entries of <Opcodes::Modes> for the odd opcodes, each less <Opcodes::ODD_MODE>.
;; Parameters:
;;   first = the mode of the lower opcode
;;   second = the mode of the opcode two above it
.macro OddModes first, second
    .byte Mode::first - ODD_MODE | (Mode::second - ODD_MODE) << 4
.endmacro

;; Each opcode's mode, half a byte each: the 128 even opcodes', then the odd ones', which depend on their bits 1-4 only.
Modes:
    ; $00-$0E: BRK COP TSB ASL PHP ASL TSB ASL
    ModeRow DIRECT, DIRECT, DIRECT, DIRECT, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE
    ; $10-$1E: BPL ORA TRB ASL CLC INC TRB ASL
    ModeRow RELATIVE, DIRECT_INDIRECT, DIRECT, DIRECT_X, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE_X
    ; $20-$2E: JSR JSL BIT ROL PLP ROL BIT ROL
    ModeRow ABSOLUTE, LONG, DIRECT, DIRECT, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE
    ; $30-$3E: BMI AND BIT ROL SEC DEC BIT ROL
    ModeRow RELATIVE, DIRECT_INDIRECT, DIRECT_X, DIRECT_X, IMPLIED, IMPLIED, ABSOLUTE_X, ABSOLUTE_X
    ; $40-$4E: RTI WDM MVP LSR PHA LSR JMP LSR
    ModeRow IMPLIED, DIRECT, ABSOLUTE, DIRECT, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE
    ; $50-$5E: BVC EOR MVN LSR CLI PHY JMP LSR
    ModeRow RELATIVE, DIRECT_INDIRECT, ABSOLUTE, DIRECT_X, IMPLIED, IMPLIED, LONG, ABSOLUTE_X
    ; $60-$6E: RTS PER STZ ROR PLA ROR JMP ROR
    ModeRow IMPLIED, RELATIVE_LONG, DIRECT, DIRECT, IMPLIED, IMPLIED, INDIRECT, ABSOLUTE
    ; $70-$7E: BVS ADC STZ ROR SEI PLY JMP ROR
    ModeRow RELATIVE, DIRECT_INDIRECT, DIRECT_X, DIRECT_X, IMPLIED, IMPLIED, INDEXED_INDIRECT, ABSOLUTE_X
    ; $80-$8E: BRA BRL STY STX DEY TXA STY STX
    ModeRow RELATIVE, RELATIVE_LONG, DIRECT, DIRECT, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE
    ; $90-$9E: BCC STA STY STX TYA TXS STZ STZ
    ModeRow RELATIVE, DIRECT_INDIRECT, DIRECT_X, DIRECT_Y, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE_X
    ; $A0-$AE: LDY LDX LDY LDX TAY TAX LDY LDX
    ModeRow IMMEDIATE, IMMEDIATE, DIRECT, DIRECT, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE
    ; $B0-$BE: BCS LDA LDY LDX CLV TSX LDY LDX
    ModeRow RELATIVE, DIRECT_INDIRECT, DIRECT_X, DIRECT_Y, IMPLIED, IMPLIED, ABSOLUTE_X, ABSOLUTE_Y
    ; $C0-$CE: CPY REP CPY DEC INY DEX CPY DEC
    ModeRow IMMEDIATE, IMMEDIATE_BYTE, DIRECT, DIRECT, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE
    ; $D0-$DE: BNE CMP PEI DEC CLD PHX JML DEC
    ModeRow RELATIVE, DIRECT_INDIRECT, DIRECT, DIRECT_X, IMPLIED, IMPLIED, INDIRECT, ABSOLUTE_X
    ; $E0-$EE: CPX SEP CPX INC INX NOP CPX INC
    ModeRow IMMEDIATE, IMMEDIATE_BYTE, DIRECT, DIRECT, IMPLIED, IMPLIED, ABSOLUTE, ABSOLUTE
    ; $F0-$FE: BEQ SBC PEA INC SED PLX JSR INC
    ModeRow RELATIVE, DIRECT_INDIRECT, ABSOLUTE, DIRECT_X, IMPLIED, IMPLIED, INDEXED_INDIRECT, ABSOLUTE_X
    ; The odd opcodes: $x1-$xF with x even, then with x odd.
    OddModes DIRECT_INDEXED_INDIRECT, STACK
    OddModes DIRECT, LONG_INDIRECT
    OddModes IMMEDIATE, IMPLIED
    OddModes ABSOLUTE, LONG
    OddModes INDIRECT_INDEXED, STACK_INDIRECT_INDEXED
    OddModes DIRECT_X, LONG_INDIRECT_INDEXED
    OddModes ABSOLUTE_Y, IMPLIED
    OddModes ABSOLUTE_X, LONG_X
.assert * - Modes = 128 / 2 + 16 / 2, "A nibble for each even opcode, and 16 for the odd ones."

; The bits of a format, from the top: what <PrintInstruction> prints, from <Opcodes::FirstCharacters> and
; <Opcodes::SecondCharacters>. The operand's bytes come after DOLLAR's place.

;; The format position of the operand's bytes.
OPERAND_POSITION = 5

;; The positions of a format's bits, from 8 for bit 7 down to 1.
FORMAT_POSITIONS = 8
.assert FORMAT_POSITIONS = SecondCharacters - FirstCharacters, "Each position has its characters."

;; Prints "#" before the operand.
HASH = $80

;; Prints "(", or "[" with <Opcodes::BRACKETS>, before the operand.
OPEN = $40

;; Would print "$" before the operand: no format has it.
DOLLAR = $20

;; Prints ",Y" after the operand.
COMMA_Y = $10

;; Prints ",X" after the operand.
COMMA_X = $08

;; Prints ",S" after the operand.
COMMA_S = $04

;; Prints ")", or "]" with <Opcodes::BRACKETS>, after the operand.
CLOSE = $02

;; Prints ",Y" at the end.
LAST_Y = $01

;; The format of a branch: its bits never print, because the target ends the line. Shifted left past the three bits
;; before the operand, it is $F8, which no other format reaches: that is how <PrintInstruction::Operand> tells a branch.
RELATIVE_FORMAT = COMMA_Y | COMMA_X | COMMA_S | CLOSE | LAST_Y

;; One entry of <Opcodes::Formats> or <Opcodes::Lengths>, checked to sit at its mode's index.
;; Parameters:
;;   table = the table
;;   mode = the addressing mode, a member of <Opcodes::Mode>
;;   value = its entry
.macro ModeEntry table, mode, value
    .assert * - table = Mode::mode, "Each entry sits at its mode's index."
    .byte value
.endmacro

;; Each mode's format.
Formats:
    ModeEntry Formats, IMMEDIATE_BYTE, HASH
    ModeEntry Formats, DIRECT_Y, COMMA_Y
    ModeEntry Formats, RELATIVE, RELATIVE_FORMAT
    ModeEntry Formats, RELATIVE_LONG, RELATIVE_FORMAT
    ModeEntry Formats, INDIRECT, OPEN | CLOSE
    ModeEntry Formats, DIRECT_INDIRECT, OPEN | CLOSE
    ModeEntry Formats, INDEXED_INDIRECT, OPEN | COMMA_X | CLOSE
    ModeEntry Formats, UNUSED, OPEN | CLOSE
    ModeEntry Formats, IMMEDIATE, HASH
    ModeEntry Formats, ABSOLUTE, 0
    ModeEntry Formats, LONG, 0
    ModeEntry Formats, DIRECT, 0
    ModeEntry Formats, IMPLIED, 0
    ModeEntry Formats, DIRECT_X, COMMA_X
    ModeEntry Formats, ABSOLUTE_X, COMMA_X
    ModeEntry Formats, ABSOLUTE_Y, COMMA_Y
    ModeEntry Formats, INDIRECT_INDEXED, OPEN | CLOSE | LAST_Y
    ModeEntry Formats, DIRECT_INDEXED_INDIRECT, OPEN | COMMA_X | CLOSE
    ModeEntry Formats, LONG_X, COMMA_X
    ModeEntry Formats, STACK, COMMA_S
    ModeEntry Formats, STACK_INDIRECT_INDEXED, OPEN | COMMA_S | CLOSE | LAST_Y
    ModeEntry Formats, LONG_INDIRECT_INDEXED, OPEN | CLOSE | LAST_Y
    ModeEntry Formats, LONG_INDIRECT, OPEN | CLOSE

; The bits of a mode's length.

;; The bits of an entry of <Opcodes::Lengths> that have the operand's bytes, 0 to 3.
LENGTH_BITS = %00000011

;; The bit of an entry of <Opcodes::Lengths> for "[" and "]" in place of "(" and ")".
BRACKETS = %01000000

;; Each mode's operand length, with <Opcodes::BRACKETS>.
Lengths:
    ModeEntry Lengths, IMMEDIATE_BYTE, 1
    ModeEntry Lengths, DIRECT_Y, 1
    ModeEntry Lengths, RELATIVE, 1
    ModeEntry Lengths, RELATIVE_LONG, 2
    ModeEntry Lengths, INDIRECT, 2
    ModeEntry Lengths, DIRECT_INDIRECT, 1
    ModeEntry Lengths, INDEXED_INDIRECT, 2
    ModeEntry Lengths, UNUSED, 2
    ModeEntry Lengths, IMMEDIATE, 1
    ModeEntry Lengths, ABSOLUTE, 2
    ModeEntry Lengths, LONG, 3
    ModeEntry Lengths, DIRECT, 1
    ModeEntry Lengths, IMPLIED, 0
    ModeEntry Lengths, DIRECT_X, 1
    ModeEntry Lengths, ABSOLUTE_X, 2
    ModeEntry Lengths, ABSOLUTE_Y, 2
    ModeEntry Lengths, INDIRECT_INDEXED, 1
    ModeEntry Lengths, DIRECT_INDEXED_INDIRECT, 1
    ModeEntry Lengths, LONG_X, 3
    ModeEntry Lengths, STACK, 1
    ModeEntry Lengths, STACK_INDIRECT_INDEXED, 1
    ModeEntry Lengths, LONG_INDIRECT_INDEXED, BRACKETS | 1
    ModeEntry Lengths, LONG_INDIRECT, BRACKETS | 1

;; The first character of each format bit, from bit 0 up.
FirstCharacters:
    .byte ",),,,$(#"

;; The second character of each format bit, from bit 0 up, or 0 for none.
SecondCharacters:
    .byte "Y", 0, "SXY", 0, 0, 0

;; The first character of each format bit, from bit 0 up, for the modes with <Opcodes::BRACKETS>.
BracketCharacters:
    .byte ",],,,$[#"

;; Packs one mnemonic into the 16-bit constant MNEMONIC_index, for <Opcodes::MnemonicsHigh> and
;; <Opcodes::MnemonicsLow>.
;;
;; Each letter is five bits, counted from <Opcodes::LETTER_BASE>, and the three are shifted left one.
;; Parameters:
;;   index = the mnemonic's index, 0-127
;;   name = the mnemonic, three letters, or "???"
.macro Mnemonic index, name
    MnemonicBits .set (.strat(name, 0) - LETTER_BASE) << 11
    MnemonicBits .set MnemonicBits | (.strat(name, 1) - LETTER_BASE) << 6
    .ident(.sprintf("MNEMONIC_%d", index)) = MnemonicBits | (.strat(name, 2) - LETTER_BASE) << 1
.endmacro

;; Packs eight mnemonics, at the indexes from first on, with the macro above.
;; Parameters:
;;   first = the first one's index
;;   n0 = the mnemonic at first
;;   n1 = at first + 1
;;   n2 = at first + 2
;;   n3 = at first + 3
;;   n4 = at first + 4
;;   n5 = at first + 5
;;   n6 = at first + 6
;;   n7 = at first + 7
.macro MnemonicRow first, n0, n1, n2, n3, n4, n5, n6, n7
    Mnemonic first, n0
    Mnemonic first + 1, n1
    Mnemonic first + 2, n2
    Mnemonic first + 3, n3
    Mnemonic first + 4, n4
    Mnemonic first + 5, n5
    Mnemonic first + 6, n6
    Mnemonic first + 7, n7
.endmacro

    MnemonicRow $00, "BRK", "COP", "TSB", "PHD", "PHP", "ASL", "TSB", "ASL"
    MnemonicRow $08, "BPL", "ORA", "TRB", "TCS", "CLC", "INC", "TRB", "???"
    MnemonicRow $10, "JSR", "JSL", "BIT", "PLD", "PLP", "ROL", "BIT", "ROL"
    MnemonicRow $18, "BMI", "AND", "BIT", "TSC", "SEC", "DEC", "BIT", "???"
    MnemonicRow $20, "RTI", "WDM", "MVP", "PHK", "PHA", "LSR", "JMP", "LSR"
    MnemonicRow $28, "BVC", "EOR", "MVN", "TCD", "CLI", "PHY", "JMP", "???"
    MnemonicRow $30, "RTS", "PER", "STZ", "RTL", "PLA", "ROR", "JMP", "ROR"
    MnemonicRow $38, "BVS", "ADC", "STZ", "TDC", "SEI", "PLY", "JMP", "???"
    MnemonicRow $40, "BRA", "BRL", "STY", "PHB", "DEY", "TXA", "STY", "STX"
    MnemonicRow $48, "BCC", "STA", "STY", "TXY", "TYA", "TXS", "STZ", "???"
    MnemonicRow $50, "LDY", "LDX", "LDY", "PLB", "TAY", "TAX", "LDY", "LDX"
    MnemonicRow $58, "BCS", "LDA", "LDY", "TYX", "CLV", "TSX", "LDY", "???"
    MnemonicRow $60, "CPY", "REP", "CPY", "WAI", "INY", "DEX", "CPY", "DEC"
    MnemonicRow $68, "BNE", "CMP", "PEI", "STP", "CLD", "PHX", "JML", "???"
    MnemonicRow $70, "CPX", "SEP", "CPX", "XBA", "INX", "NOP", "CPX", "INC"
    MnemonicRow $78, "BEQ", "SBC", "PEA", "XCE", "SED", "PLX", "JSR", "???"

;; The packed mnemonics' high bytes, by the index that <GetLength> gives an opcode.
;;
;; The index is half the opcode, but for these:
;;
;; - $x6 and $xE have the entry of $xE in the even row of their pair of rows, but $9E has $9C's;
;; - $xB has $x6's place, which leaves that free for it;
;; - the other odd opcodes have $x2's place in the odd row of their pair, and $89 has $24's.
;;
;; The entries that no opcode has are "???".
MnemonicsHigh:
.repeat 128, index
    .byte >.ident(.sprintf("MNEMONIC_%d", index))
.endrepeat

;; The packed mnemonics' low bytes, as <Opcodes::MnemonicsHigh> describes.
MnemonicsLow:
.repeat 128, index
    .byte <.ident(.sprintf("MNEMONIC_%d", index))
.endrepeat

.endscope
