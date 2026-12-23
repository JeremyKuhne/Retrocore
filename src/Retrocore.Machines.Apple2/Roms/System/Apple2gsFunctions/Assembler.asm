; retrocore: style=strict
;; The mini-assembler, $AF29-$B146: the "!" command, and the quotation mark command, which stores text.
;;
;; A line is assembled at PC. It may begin with an address and a colon, then a blank and an instruction, a colon and
;; numbers to store, or a quotation mark and text to store. The mini-assembler finds the opcode by trying them all: it
;; decodes each with <GetLength>, and compares the mnemonic, the format and the operand's length with what was typed.

; What the mini-assembler borrows, while it assembles a line.

;; The packed mnemonic typed, two bytes: the bits of <Opcodes::MnemonicsHigh> and <Opcodes::MnemonicsLow>.
TypedMnemonic = Address4

;; The format typed, in the bits of <Opcodes::Formats>.
TypedFormat = HorizontalLineEnd

;; The opcode to try, and then the one to store; before that, the letters or the format positions left to read.
TriedOpcode = Address1High

;; Set to <Opcodes::BRACKETS> when the operand has a bracket.
TypedBrackets = Address2

;; The operand's length, with <Opcodes::BRACKETS>: what an entry of <Opcodes::Lengths> must be.
TypedLength = NumberDigits

; The codes that <ReadNumber> gives characters: the character EOR "0", plus $89.

;; What <ReadNumber> adds to a character EOR "0".
KEY_CODE_OFFSET = $89

;; A colon's code.
COLON_CODE = <((':' ^ '0') + KEY_CODE_OFFSET)

;; A carriage return's code.
RETURN_CODE = <((KEY_RETURN ^ '0') + KEY_CODE_OFFSET)

; Mnemonics.

;; The letters of a mnemonic.
MNEMONIC_LETTERS = 3

;; What takes a letter shifted left to its code, counted from <Opcodes::LETTER_BASE>, in bits 1-5, below bits 6 and 7
;; set.
LETTER_OFFSET = <(('?' << 1) - $C0)

;; What a letter becomes for "@", the first character that may be one.
FIRST_LETTER_CODE = $C2

;; Makes a branch's operand the offset to the address typed.
;;
;; brl and per have an offset of two bytes. The other branches have one, and the address must be in its range.
;; In: Address3/Address3High = the address typed
;; Out: Address3 = the offset, Address3High = its high byte for brl and per
.proc EncodeBranch
    lda TypedLength
    cmp #3
    bcs Reject
    lda TriedOpcode
    cmp #BRL_OPCODE
    beq Long
    cmp #PER_OPCODE
    beq Long

    ; The address, less 1, 1 for the borrow, and PC.
    ldy Address3High
    ldx Address3
    bne LowLessOne
    dey

    ;; Takes 1 from the low byte.
    LowLessOne:
    dex
    txa
    clc
    sbc ProgramCounter
    sta Address3
    bpl CheckHigh
    iny

    ;; The high byte must come to 0, with the 1 that a negative offset adds.
    CheckHigh:
    tya
    sbc ProgramCounterHigh
    beq StoreInstruction

    ;; The branch does not reach.
    Reject:
    jmp TryOpcode::NotFound

    ;; The address, less 2, 1 for the borrow, and PC.
    Long:
    rep #%00110000
    .a16
    .i16
    lda Address3
    dec a
    dec a
    clc
    sbc ProgramCounter
    sta Address3
    sep #%00110000
    .a8
    .i8
    ; Falls into StoreInstruction.
.endproc

;; Stores the instruction at PC, shows it on the line that was typed, goes past it, and reads the next line.
.proc StoreInstruction
    jsr StoreBytes
    jsr PrintTabBlanks
    jsr CallCursorUp
    jsr CallCursorUp
    jsr PrintInstruction
    jsr AdvancePc
    bra ReadLine
.endproc

;; Tries the opcode in <TriedOpcode>, and then the ones below it, until one has the mnemonic, the format and the length
;; that were typed.
;;
;; <ParseInstruction> starts it at 0, which goes on with $FF. When none fits an operand whose number has 0 in
;; bits 8 to 15, it tries them all once more, in vain. An immediate operand for a register may have one byte or two,
;; whatever m and x say.
;; In: TriedOpcode = the first opcode, TypedMnemonic = the mnemonic, TypedFormat = the format, TypedLength = the length
;; Out: OperandLength = the operand's bytes, for the opcode that fits
;; Entry:
;;   NotFound = shows an error below the character before <CommandPosition>
.proc TryOpcode
    lda TriedOpcode
    jsr GetLength
    phx
    pha
    ldx PlotMask
    lda l:FIRMWARE_BANK + Opcodes::Formats,x
    sta PlotMask
    pla
    tax
    lda l:FIRMWARE_BANK + Opcodes::MnemonicsLow,x
    cmp TypedMnemonic
    bne DropMode
    lda l:FIRMWARE_BANK + Opcodes::MnemonicsHigh,x
    cmp TypedMnemonic + 1
    bne DropMode
    ldy PlotMask
    cpy #Opcodes::RELATIVE_FORMAT
    bne CompareFormat
    plx
    jmp EncodeBranch

    ;; Goes to <ParseInstruction>.
    ToInstruction:
    jmp ParseInstruction

    ;; Goes to <ParseAddress>.
    ToAddress:
    jmp ParseAddress

    ;; The mnemonic fits: the format and the length.
    CompareFormat:
    plx
    lda TypedFormat
    cmp PlotMask
    bne NextOpcode
    lda TypedLength
    cmp Address2High

    ;; It fits.
    Found:
    beq StoreInstruction
    cpx #Opcodes::Mode::IMMEDIATE
    bne NextOpcode
    cmp #1
    beq Found
    cmp #2
    beq Found
    bne NextOpcode

    ;; Takes the mode off the stack.
    DropMode:
    plx

    ;; Goes to the opcode below, until all 256 have been tried, or tried twice when <SavedOutputY> is 1.
    NextOpcode:
    dec TriedOpcode
    bne TryOpcode
    dec SavedOutputY
    beq TryOpcode

    ;; Shows an error below the character before <CommandPosition>.
    ;; In: CommandPosition = the index in <InputBuffer>
    NotFound:
    ldy CommandPosition
    ; Falls into ShowError.
.endproc

;; Prints a caret below the character before Y, rings the bell, and reads another line.
;;
;; The prompt takes the screen's first column, so the caret in column Y is below that character. For the line that
;; <AssembleLine> moved down, it is one more to the left.
;; In: Y = the index in <InputBuffer> after it
.proc ShowError
    tya
    tax
    jsr PrintTabBlanks::XBlanks
    lda #'^'
    jsr CallCharacterOut
    jsr RingBell
    ; Falls into ReadLine.
.endproc

;; Reads a line and assembles it. A carriage return alone goes back to the Monitor.
;; Entry:
;;   Parse = assembles the line in <InputBuffer>
.proc ReadLine
    jsr CallGetLine

    ;; Assembles the line in <InputBuffer>.
    Parse:
    lda #0
    sta CommandMode
    tay
    lda InputBuffer
    cmp #' '
    beq TryOpcode::ToInstruction
    cmp #':'
    beq StoreNumbers
    cmp #'"'
    beq StoreLineText
    cmp #KEY_RETURN
    bne TryOpcode::ToAddress

    ; Back to the Monitor, with the m and x that <AssembleLine> pushed.
    rep #%00110000
    .a16
    .i16
    pla
    sta SavedAccumulatorWidth
    sep #%00110000
    .a8
    .i8
    jmp SetValue::Leave
.endproc

;; How many characters of the line <AssembleLine> moves down over the "!".
MOVED_CHARACTERS = 32

;; Runs the "!" command (function $84): assembles the rest of its line, then the lines typed at the prompt "!".
;;
;; m and x are pushed, since each operand sets them, and put back at the end. Only <MOVED_CHARACTERS> of the line move:
;; in a longer one, the last of them is read twice. It does not return: the Monitor's command line starts again.
.proc AssembleLine
    rep #%00110000
    .a16
    .i16
    lda SavedAccumulatorWidth
    pha
    sep #%00110000
    .a8
    .i8
    lda #'!'
    sta PromptCharacter
    lda InputBuffer + 1
    cmp #KEY_RETURN
    beq ReadLine
    ldy #0

    ;; Moves a character.
    MoveCharacter:
    lda InputBuffer + 1,y
    sta InputBuffer,y
    iny
    cpy #MOVED_CHARACTERS
    bne MoveCharacter
    bra ReadLine::Parse
.endproc

;; Stores the numbers after a colon at PC, up to the end of the line.
;;
;; A blank with no number before it, as after the colon in ": 12", counts as a number of no bytes: <StoreNumber::AtPc>
;; then stores a byte 255 above PC, and PC stays.
;; In: Y = the colon's index in <InputBuffer>
.proc StoreNumbers
    iny
    sty CommandPosition

    ;; Reads a number, and stores it.
    NextNumber:
    ldy CommandPosition
    jsr ReadNumber
    sty CommandPosition
    jsr StoreNumber::AtPc
    bne NextNumber

    ;; Reads the next line.
    ToReadLine:
    bra ReadLine
.endproc

;; Runs the quotation mark command (function $8D): stores the text up to the next one, from <Address3> on.
;;
;; At the end of the line it does not return: the Monitor's command line starts again.
;; In: CommandPosition = the index of the first character
;; Out: CommandPosition = the index after the second quotation mark
.proc StoreText
    lda #':'
    sta CommandMode
    ldy CommandPosition
    lda Address3
    sta ProgramCounter
    lda Address3High
    sta ProgramCounterHigh
    dey
    jsr StoreCharacters
    cmp #KEY_RETURN
    beq Leave
    iny
    sty CommandPosition
    rts

    ;; Goes back to the Monitor's command line.
    Leave:
    jmp SetValue::Leave
.endproc

;; Stores the mini-assembler's text at PC, then reads the next line.
;; In: Y = the quotation mark's index in <InputBuffer>
.proc StoreLineText
    jsr StoreCharacters
    bra StoreNumbers::ToReadLine
.endproc

;; Stores characters at PC, each with the bits of <TextFilter>, up to a quotation mark or the end of the line, and goes
;; past them.
;; In: Y = the index in <InputBuffer> before the first
;; Out: A = the character that ended it, Y = its index
.proc StoreCharacters
    iny
    lda InputBuffer,y
    cmp #KEY_RETURN
    beq Done
    cmp #'"'
    beq Done
    phy
    and TextFilter
    pha
    ldy #0
    jsr AddToAddress3
    pla
    jsr ReadMemory::Write
    stz OperandLength
.if ROM_VERSION = 3

    ; In the bank's last page: with the next address in page 0, it is the next bank's.
    lda ProgramCounterHigh
    eor #$FF
    bne Advance
    lda ProgramCounter
    pha
    jsr AdvancePc
    pla
    cmp ProgramCounter
    bcc Advanced
    jsr NextTypedBank
    bra Advanced

    ;; Goes to the next address.
    Advance:
.endif
    jsr AdvancePc
.if ROM_VERSION = 3

    ;; Goes on.
    Advanced:
.endif
    ply
    bra StoreCharacters

    ;; The end.
    Done:
    rts
.endproc

;; Reads the address at the start of a line, which a colon must follow, into PC, then what is after the colon.
;; In: Y = 0
;; Entry:
;;   Reject = shows an error below the character before Y unless the zero flag is set
.proc ParseAddress
    jsr ReadCommandNumber::At
    cmp #COLON_CODE

    ;; Shows an error below the character before Y unless the zero flag is set.
    Reject:
    bne ParseInstruction::Error
    jsr SetPcFromA1
    beq ParseInstruction::Error
    lda InputBuffer,y
    cmp #'"'
    beq StoreLineText
    cmp #':'
.if ROM_VERSION = 3
    bne ParseInstruction
    jmp StoreNumbers
.else
    beq StoreNumbers
    ; Falls into ParseInstruction.
.endif
.endproc

;; Reads a mnemonic and an operand, and goes to <TryOpcode> for the opcode.
;;
;; The operand's characters are compared with each position of a format, as <PrintInstruction> prints them, and "$" is
;; skipped. m and x become 1 for an operand of one or three bytes, else 0, for the instruction to be shown as typed. A
;; semicolon ends the line.
;; In: Y = the index in <InputBuffer> of the first character
.proc ParseInstruction
    lda #MNEMONIC_LETTERS
    sta TriedOpcode

    ;; Reads a letter.
    NextLetter:
    jsr SkipBlanks
    asl a
    sbc #LETTER_OFFSET
    cmp #FIRST_LETTER_CODE
    bcs ShiftLetter

    ;; Shows an error below the character before Y.
    Error:
    jmp ShowError

    ;; Shifts the letter's five bits in, and one more after the last letter.
    ShiftLetter:
    asl a
    asl a
    ldx #Opcodes::LETTER_BITS - 1

    ;; Shifts a bit in.
    ShiftBit:
    asl a
    rol TypedMnemonic
    rol TypedMnemonic + 1
    dex
    bpl ShiftBit
    dec TriedOpcode
    beq ShiftBit
    bpl NextLetter

    ; The operand, from the format's first position: X is the position less one.
    ldx #Opcodes::FORMAT_POSITIONS - 1
    stz TypedBrackets

    ;; Compares the next characters with those of a position.
    NextPosition:
    jsr SkipBlanks
    sty CommandPosition
    cmp l:FIRMWARE_BANK + Opcodes::FirstCharacters,x
    beq CheckDollar
    cmp l:FIRMWARE_BANK + Opcodes::BracketCharacters,x
    bne NoMatch
    lda #Opcodes::BRACKETS
    sta TypedBrackets

    ;; A "$" is skipped, and does not count.
    CheckDollar:
    cmp #'$'
    bne CompareSecond
    iny
    bra NoMatch

    ;; The position's second character, when it has one.
    CompareSecond:
    jsr SkipBlanks
    cmp l:FIRMWARE_BANK + Opcodes::SecondCharacters,x
    beq ShiftMatch
    lda l:FIRMWARE_BANK + Opcodes::SecondCharacters,x
    beq StepBack
    ldy CommandPosition

    ;; The position does not match.
    NoMatch:
    clc

    ;; Goes back to the character that did not match, or after the first one, which did. The carry is set for a match.
    StepBack:
    dey

    ;; Shifts whether it matched into the format.
    ShiftMatch:
    rol TypedFormat
    cpx #Opcodes::OPERAND_POSITION
    bne Below

    ; The operand's number, and its bytes, from the digits.
    lda TypedBrackets
    pha
    jsr ReadNumber
    phb
    jsr SetFirmwareDataBank
    lsr a:NumberDigits
    plb
    bcc KeepBrackets
    jsr CountDigit

    ;; m and x for it, and the brackets back.
    KeepBrackets:
    pla
    sta TypedBrackets
    lda NumberDigits
    and #%00000001
    beq Even
    lda #1
    bra StoreWidths

    ;; Two bytes, or four, or none.
    Even:
    lda #0

    ;; Stores m and x.
    StoreWidths:
    sta SavedAccumulatorWidth
    sta SavedIndexWidth
    lda Address2High
    beq StoreCount
    inx

    ;; Stores 0 for no number, 1 for one, or 2 when its second byte is not 0.
    StoreCount:
    stx SavedOutputY
    ldx #Opcodes::OPERAND_POSITION
    dey

    ;; Goes to the position below. The last leaves 0, <TryOpcode>'s first opcode.
    Below:
    stx TriedOpcode
    dex
    bpl NextPosition
    lda TypedBrackets
    ora NumberDigits
    sta TypedLength
    sty CommandPosition
    lda InputBuffer,y
    cmp #';'
    beq Search
    cmp #KEY_RETURN
    beq Search
    jmp ParseAddress::Reject

    ;; Looks for the opcode.
    Search:
    jmp TryOpcode
.endproc
