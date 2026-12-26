; retrocore: style=strict
;; The later IIc ROMs' mini-assembler, $C91D-$CA42, which the Monitor's "!" command starts: the Enhanced IIe's, but for
;; how it goes from line to line. It assembles the 65C02's instructions, with the Monitor's tables.

;; The mini-assembler's internals: the operand's format, the search for the opcode, the branch offsets, and storing the
;; instruction.
.scope LineAssembler

;; The operand's format as it is built: <LineAssembler::ParseOperand>'s match bits, one for each format position, which
;; <LineAssembler::CheckFormat> combines with <LineAssembler::OperandBytes>. <Address5>'s byte.
Format = Address5

;; The operand's length in bytes, 0 to 2, as <LineAssembler::ParseOperand> reads it. <SavedOutputY>'s byte.
OperandBytes = SavedOutputY

;; The opcode being tried, and with <Address2> after it the instruction as assembled. It is <Address1High>'s byte.
Opcode = Address1High

;; The operand's format that <LineAssembler::CheckFormat> gives an operand of one byte with no other characters than
;; "$", or none: a branch takes it, or the two-byte one after it.
ADDRESS_FORMAT = Disassembler::OPERAND_DOLLAR | 1

;; The format position after which the operand's number comes.
OPERAND_POSITION = 3

;; The letters of a mnemonic.
MNEMONIC_LETTERS = 3

;; The bits of a packed mnemonic letter.
LETTER_BITS = 5

;; What <LineAssembler::Parse> takes from a letter shifted left: it leaves the letter's code, counted from "?" as the
;; Monitor's mnemonics count it, in bits 1-5, below bits 6 and 7 set.
LETTER_OFFSET = $BE

;; What <LineAssembler::LETTER_OFFSET> leaves for "@", the first character a mnemonic letter may be.
FIRST_LETTER_CODE = $C2

;; The code <ReadHexNumber> has for a ":" after the address: the character, exclusive-or "0", plus $89.
COLON_CODE = ((':' ^ '0') + $89) & $FF

;; What the prompt shows.
PROMPT = '!'

;; What shows where a line went wrong.
ERROR_MARK = '^'

;; Parses an instruction's operand: for each format position from X down to 0, shifts into <LineAssembler::Format>
;; whether the input has that position's characters, and reads the operand's number in between.
;;
;; A position matches when the input's next characters, blanks skipped, are its <FormatCharacter1> and
;; <FormatCharacter2>; a position whose second character is "$" or none matches the first alone. At
;; <LineAssembler::OPERAND_POSITION> it reads the number with <ReadHexNumber> into <Address2> and sets
;; <LineAssembler::OperandBytes>: 0 for none, 1, or 2 when the high byte is not 0.
;; In: X = the format position to start at, Y = the index in <InputBuffer>
;; Out: Format = the match bits, OperandBytes = the operand's length, Address2/Address2High = the number, Y = the index
;;   after the operand, X = $FF
;; Also: AMOD1 (IIETRM85)
.proc ParseOperand
    ; The position's first character, then its second.
    jsr SkipBlanks
    sty CommandPosition
    cmp FormatCharacter1,x
    bne NoMatch
    jsr SkipBlanks
    cmp FormatCharacter2,x
    beq ShiftBit

    ; A "$" or no second character: a match on the first, the second not taken.
    lda FormatCharacter2,x
    beq Back
    cmp #'$'
    beq Back
    ldy CommandPosition

    ;; No match: the input from before the first character again.
    ;; Also: AMOD2 (IIETRM85)
    NoMatch:
    clc

    ;; Also: AMOD4 (IIETRM85)
    Back:
    dey

    ;; Shifts the match into <LineAssembler::Format>; at <LineAssembler::OPERAND_POSITION>, reads the number.
    ;; Also: AMOD3 (IIETRM85)
    ShiftBit:
    rol Format
    cpx #OPERAND_POSITION
    bne NextMode
    jsr ReadHexNumber
    lda Address2High
    beq StoreCount
    inx

    ;; Also: AMOD5 (IIETRM85)
    StoreCount:
    stx OperandBytes
    ldx #OPERAND_POSITION
    dey

    ;; Also: AMOD6 (IIETRM85)
    NextMode:
    stx Opcode
    dex
    bpl ParseOperand
    rts
.endproc

;; Assembles a relative branch: the offset from the instruction after it to the target in <Address2>, or
;; <LineAssembler::Error> when the target is out of reach.
;; In: A = the operand's format, carry = set, Address2/Address2High = the target
;; Out: Address2 = the offset
;; Also: REL (IIETRM85)
.proc Branch
    ; The operand must be a plain address: ADDRESS_FORMAT, or the two-byte one after it.
    sbc #ADDRESS_FORMAT
    lsr a
    bne ToError

    ; The target less the instruction's address and its 2 bytes.
    ldy Address2High
    ldx Address2
    bne Offset
    dey

    ;; Also: REL1 (IIETRM85)
    Offset:
    dex
    txa
    clc
    sbc ProgramCounter
    sta Address2
    bpl CheckPage
    iny

    ;; The high byte must say the offset fits in a signed byte.
    ;; Also: REL2 (IIETRM85)
    CheckPage:
    tya
    sbc ProgramCounterHigh

    ;; Also: GOERR (IIETRM85)
    ToError:
    bne Error
    ; Falls into StoreInstruction.
.endproc

;; Stores the assembled instruction at <ProgramCounter>, moves up the two lines the input left, shows the instruction
;; there, and goes on with the next line.
;; In: OperandLength = the operand's bytes, Address1High = the opcode, Address2/Address2High = the operand
;; Also: MOVINST (IIETRM85)
.proc StoreInstruction
    ldy OperandLength

    ;; Also: MOV1 (IIETRM85)
    NextByte:
    lda a:Opcode,y
    sta (ProgramCounter),y
    dey
    bpl NextByte
    jsr PrintThreeBlanks
    jsr CursorUp
    jsr CursorUp
    jsr ListInstruction
    ; Falls into MiniAssembler.
.endproc

.endscope

;; The mini-assembler: reads lines at a "!" prompt and assembles each, until an empty one.
;;
;; At $C986, where the Monitor's "!" command goes.
.proc MiniAssembler
    .assert * = $C986, "MiniAssembler must stay at $C986."
    lda #LineAssembler::PROMPT
    sta PromptCharacter
    jsr GetLineAfterReturn
    bra AssembleLine
.endproc

.scope LineAssembler continued

;; Finds the opcode whose mnemonic and format the parsed line has, trying $00 and then $FF down to $01, and assembles
;; it.
;;
;; When no opcode matches and the operand had one byte, it tries once more with the two-byte format, so that "JMP $12"
;; assembles as an absolute jump.
;; In: Address1High = 0, as <LineAssembler::ParseOperand> leaves it, Address4/Address4High = the packed mnemonic,
;;   Address5 = the operand's format, SavedOutputY = the operand's bytes
;; Entry:
;;   CheckLeft = goes on past Pascal 1.0's entry, with the mnemonic's other half in A
;; Also: GETOP (IIETRM85)
.proc FindOpcode
    lda Opcode
    jsr Disassembler::Decode::Opcode
    tax
    lda MnemonicsRight,x
    cmp Address4
    bne NextOpcode
    lda MnemonicsLeft,x
    bra CheckLeft

    ; Unused.
    .res $C9AA - *

    ; Pascal 1.0's write, at $C9AA.
    .assert * = $C9AA, "Pascal 1.0's write must stay at $C9AA."
    jmp Port1::PascalWrite

    ;; Goes on past Pascal 1.0's entry, with the mnemonic's other half in A.
    CheckLeft:
    cmp Address4High
    bne NextOpcode

    ; The format: a branch's operand is worked out, any other's must be the same.
    lda Format
    ldy PlotMask
    cpy #Disassembler::RELATIVE_FORMAT
    beq Branch
    cmp PlotMask
    beq StoreInstruction

    ;; The next opcode, then the two-byte format once.
    ;; Also: NXTOP (IIETRM85)
    NextOpcode:
    dec Opcode
    bne FindOpcode
    inc Format
    dec OperandBytes
    beq FindOpcode
    ; Falls into Error.
.endproc

;; Shows a "^" where the line went wrong, at the position in <CommandPosition>, beeps, and goes on with the next line.
;; Entry:
;;   AtY = at column Y
;; Also: MINIERR (IIETRM85)
.proc Error
    ldy CommandPosition

    ;; Shows where the line went wrong, at column Y.
    ;; In: Y = the column
    ;; Also: ERR2 (IIETRM85)
    AtY:
    tya
    tax
    jsr PrintBlanks
    lda #ERROR_MARK
    jsr CharacterOut
    jsr Beep
    bra MiniAssembler
.endproc

.endscope

;; Assembles the line in <InputBuffer>. A blank at the start means an instruction, a Return alone returns, and anything
;; else starts with an address, then an instruction.
;; Also: DOINST (IIETRM85)
.proc AssembleLine
    jsr ClearMode
    lda InputBuffer
    cmp #' '
    beq LineAssembler::Parse::Mnemonic
    cmp #KEY_RETURN
    bne LineAssembler::Parse
    rts
.endproc

.scope LineAssembler continued

;; Parses an address, which must end in ":" and becomes <ProgramCounter>, then the instruction: the mnemonic's letters
;; packed into <Address4>/<Address4High>, and the operand with <LineAssembler::ParseOperand>.
;; In: Y = the position in <InputBuffer>
;; Entry:
;;   ToError = <LineAssembler::Error::AtY> when the zero flag is clear
;;   Mnemonic = parses the instruction without the address
;; Also: GETI1 (IIETRM85)
.proc Parse

    ;; The mnemonic's letters left to parse.
    LettersLeft = Address1High

    jsr ReadHexNumber
    cmp #COLON_CODE

    ;; Shows the error at column Y unless the zero flag is set.
    ;; Also: GOERR2 (IIETRM85)
    ToError:
    bne Error::AtY
    txa
    beq Error::AtY
    jsr SetPcFromA1::Loop

    ;; Parses the instruction: its mnemonic's letters, then its operand.
    ;; Also: DOLIN (IIETRM85)
    Mnemonic:
    lda #MNEMONIC_LETTERS
    sta LettersLeft

    ;; Also: NXTCH (IIETRM85)
    NextLetter:
    jsr SkipBlanks
    asl a
    sbc #LETTER_OFFSET
    cmp #FIRST_LETTER_CODE
    bcc Error::AtY
    asl a
    asl a
    ldx #LETTER_BITS - 1

    ;; Shifts the letter's bits into the packed mnemonic; after the last letter, one bit more.
    ;; Also: NXTMN (IIETRM85)
    PackBits:
    asl a
    rol Address4
    rol Address4High
    dex
    bpl PackBits
    dec LettersLeft
    beq PackBits
    bpl NextLetter

    ; The operand.
    ldx #Disassembler::FORMAT_POSITIONS - 1
    jsr ParseOperand
    ; Falls into CheckFormat.
.endproc

;; Packs the operand's format: the characters <LineAssembler::ParseOperand> matched, and its bytes, with "$" taken for a
;; bare number. The line must then end, in ";" or a Return; then <LineAssembler::FindOpcode>.
;; In: Address5 = the characters matched, SavedOutputY = the operand's bytes, Y = the position in <InputBuffer>
;; Also: AMOD7 (IIETRM85)
.proc CheckFormat
    lda Format
    asl a
    asl a
    ora OperandBytes
    cmp #Disassembler::OPERAND_IMMEDIATE
    bcs StoreFormat
    ldx OperandBytes
    beq StoreFormat
    ora #Disassembler::OPERAND_DOLLAR

    ;; Also: AMOD8 (IIETRM85)
    StoreFormat:
    sta Format
    sty CommandPosition
    lda InputBuffer,y
    cmp #';'
    beq ToFind
    cmp #KEY_RETURN
    bne Parse::ToError

    ;; Goes to <LineAssembler::FindOpcode>.
    ToFind:
    jmp FindOpcode
.endproc

.endscope

;; Takes the next character of the input line that is no blank, made uppercase.
;; In: Y = its position in <InputBuffer>
;; Out: A = the character, Y = the position after it
;; Keeps: X
;; Also: NNBL (IIETRM85)
.proc SkipBlanks
    jsr NextInputCharacter
    cmp #' '
    beq SkipBlanks
    rts
.endproc
