; retrocore: style=strict
;; Memory in any bank, $B363-$B4F1: reading and writing it for the other functions, and the Z, M, V, "\" and P commands.

;; Reads the byte after the one at PC and Y more, for the disassembler.
;; In: Y = the offset, less one
;; Out: A = the byte, Y = the offset, Address3 = its address
;; Keeps: X, carry, overflow
.proc ReadNextAtPc
    iny
    ; Falls into ReadAtPc.
.endproc

;; Reads the byte at PC and Y more, for the disassembler. The flags are the caller's, not the byte's.
;; In: Y = the offset
;; Out: A = the byte, Address3/Address3High = its address
;; Keeps: X, Y, carry, zero, negative, overflow
;; Entry:
;;   Done = only returns
.proc ReadAtPc
    php
    phy
    phx
    jsr AddToAddress3
    jsr ReadMemory
    plx
    ply
    plp

    ;; Only returns.
    Done:
    rts
.endproc

;; Shows the cursor (function $0B) while the 80-column firmware is on, but only in 40 columns.
.proc ShowCursor40
    ldy CursorColumn
    lda (TextBase),y
    bit Columns80State
    bmi ReadAtPc::Done
    jmp InvertCursor
.endproc

;; Runs the Z command (function $8C): fills memory from A1 to A2 with a byte.
;;
;; It stores the byte at A1, and has <MoveMemory> copy each byte to the one after it. For a range of one byte the last
;; address comes out below the first, and <MoveMemory> fills the whole bank.
;; In: Address1 = the first address, Address2 = the last, TypedBank = the bank, Address4 = the byte
.proc FillMemory
    lda TypedBank
    sta DestinationBank
    ldy Address4
    rep #%00110000
    .a16
    .i16
    lda Address1
    sta Address4
    dec Address2
    sep #%00110000
    .a8
    .i8
    tya
    ldx #Address4
    jsr ReadMemory::Write
    rep #%00110000
    .a16
    .i16
    inc Address4
    sep #%00110000
    .a8
    .i8
    ; Falls into MoveMemory.
.endproc

;; Runs the M command (function $82): copies the bytes from A1 to A2 to A4 on, in any banks, upward.
;;
;; mvn has its banks in the instruction, so the code that copies is built on the stack, in bank $00, and an rtl goes to
;; it. In memory's order it is ldx, ldy, lda, mvn and a jmp back to <MoveMemory::Copied>.
;; The language card's area shows RAM meanwhile, with the bank that L gives.
;;
;; The count is A2 less A1, in 16 bits: an A2 just below A1 copies a whole bank.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank, Address4 = the destination,
;;     DestinationBank = its bank
.proc MoveMemory
    lda StateRegister
    cmp LanguageCardBank2ReadWrite
    cmp LanguageCardBank2ReadWrite
    pha
    phb
    and #KEPT_STATE
    pha
    lda SavedLanguageBank
    asl a
    asl a
    ora 1,s
    sta StateRegister
    pla

    ; The stack pointer to come back with, the high byte first.
    tsc
    xba
    pha
    xba
    pha

    ; jmp to Copied, in this bank.
    phk
    pea Copied
    lda #JML_OPCODE
    pha

    ; mvn.
    lda TypedBank
    pha
    lda DestinationBank
    pha
    lda #MVN_OPCODE
    pha

    ; lda with the count less one.
    rep #%00100000
    .a16
    sec
    lda Address2
    sbc Address1
    pha
    ldx #LDA_IMMEDIATE_OPCODE
    phx

    ; ldy with the destination.
    lda Address4
    pha
    ldx #LDY_IMMEDIATE_OPCODE
    phx

    ; ldx with the source.
    lda Address1
    pha
    ldx #LDX_IMMEDIATE_OPCODE
    phx

    ; The code's address less one, for the rtl.
    tsc
    ldx #0
    phx
    rep #%00110000
    .i16
    pha
    rtl

    ;; Comes back from the code: takes it off the stack.
    Copied:
    lda BUILT_CODE_SIZE + 1,s
    tcs
    sep #%00110000
    .a8
    .i8
    bra ReadMemory::Return
.endproc

;; The bytes of the code that <MoveMemory> builds: three loads, mvn and a jmp.
BUILT_CODE_SIZE = 3 * 3 + 3 + 4

;; The bits of <StateRegister> that stay while a command reads or writes memory: the others show RAM in the language
;; card's area and the slots' ROMs, and leave the language card's bank to L.
KEPT_STATE = <~(STATE_LANGUAGE_CARD_ROM | STATE_LANGUAGE_CARD_BANK | STATE_INTERNAL_ROM)

;; Runs the V command (function $83): compares the bytes from A1 to A2 with those from A4 on, and prints each one that
;; differs, with its address, and the other one in parentheses.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank, Address4 = the other ones,
;;     DestinationBank = their bank
.proc VerifyMemory
    jsr ReadAddress1
    pha
    ldx #Address4
    jsr ReadMemory
    sta Address3
    pla
    cmp Address3
    beq Below
    pha
    jsr PrintAddress1
    pla
    jsr CallHexByte
    jsr PrintBlank
    lda #'('
    jsr CallCharacterOut
    lda Address3
    jsr CallHexByte
    lda #')'
    jsr CallCharacterOut

    ;; Goes on to the end of the range.
    Below:
    jsr NextInRangeAndTarget
    bcc VerifyMemory
    rts
.endproc

;; Reads the byte at <Address1>, in <TypedBank>.
;; Inherit: <ReadMemory> Out
.proc ReadAddress1
    ldx #Address1
    ; Falls into ReadMemory.
.endproc

;; Reads a byte in any bank, through a pointer in page zero.
;;
;; The pointers from <Address4> up are to <DestinationBank>, and the others to <TypedBank>. The language card's area
;; shows RAM meanwhile, with the bank that L gives, or whatever M says while <ShowingBreak> is not 0.
;; In: X = the address of a pointer in page zero
;; Out: A = the byte
;; Keeps: X, Y
;; Entry:
;;   Write = writes A
;;   Return = takes the data bank and the state off the stack, and returns
.proc ReadMemory
    clv
    bvc SetMemory

    ;; Writes a byte in any bank.
    ;; In: A = the byte, X = the address of a pointer in page zero
    ;; Out: A = the byte
    ;; Keeps: X, Y
    Write:
    sep #%01000000

    ;; Shows the memory: overflow is set to write. The two reads let the language card be written.
    SetMemory:
    xba
    lda StateRegister
    cmp LanguageCardBank2ReadWrite
    cmp LanguageCardBank2ReadWrite
    pha
    phb
    and #KEPT_STATE
    pha
    lda SavedLanguageBank
    asl a
    asl a
    ora 1,s
    sta 1,s
    lda ShowingBreak
    beq SetState
    lda SavedMachine
    sta 1,s

    ;; Sets the state, and then the bank.
    SetState:
    pla
    sta StateRegister
    cpx #Address4
    bcc SourceBank
    lda DestinationBank
    bcs SetBank

    ;; <Address1> or <Address3>.
    SourceBank:
    lda TypedBank

    ;; Reads or writes.
    SetBank:
    pha
    plb
    xba
    bvc Read
    sta (SlotPointer,x)
    bra Return

    ;; Reads the byte.
    Read:
    lda (SlotPointer,x)

    ;; Takes the data bank and the state off the stack, and returns.
    ;; In: A = the byte, the stack = the data bank and the state
    ;; Out: A = the byte
    Return:
    xba
    plb
    pla
    ; Falls into RestoreState.
.endproc

;; The bit of <StateRegister> for text page two.
STATE_PAGE_2 = %01000000

;; Puts back the state register, with the text page the screen shows now, and takes back the byte in the accumulator's
;; high half.
;; In: A = the state, with the byte in the high half
;; Out: A = the byte
.proc RestoreState
    and #<~STATE_PAGE_2
    bit Page2State
    bpl Store
    ora #STATE_PAGE_2

    ;; Stores it.
    Store:
    sta StateRegister
    xba
    rts
.endproc

;; Runs the "\" command (function $8B), which begins and ends the pattern for <FindPattern>.
;;
;; The first one makes the Monitor store what follows as after ":", from the second byte of <InputBuffer> on, over what
;; has been read of the line. The second one stores the last number, and then the pattern's length in the first byte.
;; The carriage return or character that the line begins with is not 0, which tells the first from the second.
.proc StartPattern
    lda InputBuffer
    beq End
    phb
    pla
    sta TypedBank
    stz InputBuffer
    lda #':'
    sta CommandMode
    lda #>InputBuffer
    sta Address3High
    dec a
    sta Address3
    rts

    ;; The second one: ends the pattern.
    End:
    lda NumberDigits
    beq StoreLength
    jsr StoreNumber

    ;; Stores its length.
    StoreLength:
    lda ProgramCounter
    dec a
    sta InputBuffer
    rts
.endproc

;; Runs the P command (function $81): finds the pattern that <StartPattern> stored in memory from A1 to A2, and prints
;; the address of each place that has it.
;;
;; The search goes on after a place it has found. One whose last byte is at A2 is not found: the range has ended before
;; the pattern has.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank
.proc FindPattern
    lda Address1
    pha
    lda Address1High
    pha
    ldy #1

    ;; Compares a byte.
    NextByte:
    jsr ReadAddress1
    cmp InputBuffer,y
    bne NotHere
    jsr NextInRange
    bcs Drop
    iny
    cpy InputBuffer
    bcc NextByte
    beq NextByte

    ; Found: prints where it began, and goes on after it. The carry is set.
    pla
    pla
    lda Address1High
    pha
    lda Address1
    pha
    sbc InputBuffer
    sta Address1
    bcs Print
    dec Address1High

    ;; Prints it.
    Print:
    jsr PrintAddress1
    pla
    sta Address1
    pla
    sta Address1High
    bra FindPattern

    ;; Goes on at the address after the one it tried.
    NotHere:
    pla
    sta Address1High
    pla
    sta Address1
    jsr NextInRange
    bcc FindPattern
    rts

    ;; The range has ended: takes the address off the stack.
    Drop:
    pla
    pla
    rts
.endproc
