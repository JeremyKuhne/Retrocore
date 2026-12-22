; retrocore: style=strict
;; Filling and scanning bytes, <FLC at StandardProcedures::FillCharacters> and <SCN at StandardProcedures::Scan>, and
;; the Compiler's tree search.

.if SYSTEM_UTILITIES = 0

; The Compiler's identifier tree, which TRS searches.

;; How many bytes of a name a tree node holds, from its start.
TREE_NAME_LENGTH = 8

;; Where a tree node keeps its link to the names greater than its own.
TREE_GREATER_LINK = 8

;; Where a tree node keeps its link to the names less than its own.
TREE_LESS_LINK = 10

;; What <TRS at StandardProcedures::TreeSearch> returns when it finds the name.
TREE_FOUND = 0

;; What <TRS at StandardProcedures::TreeSearch> returns, as both bytes, when the name is not there and would go on a
;; node's <TREE_LESS_LINK>: -1.
TREE_LESS = $FF

;; What <TRS at StandardProcedures::TreeSearch> returns when the name is not there and would go on a node's
;; <TREE_GREATER_LINK>.
TREE_GREATER = 1
.endif

; StandardProcedures: FillCharacters, Scan and TreeSearch.
.scope StandardProcedures continued

;; <FLC at StandardProcedures::FillCharacters>: fills bytes with a character. Its parameters, from the top of the stack:
;; the character, the count, and two words that add to the first byte's address, an address and an offset. A negative
;; count fills nothing.
;; Also: FILLCHAR (UCSD20), FLC (A3PTRM, UCSD20)
.proc FillCharacters

    ;; How many bytes to fill.
    Count = Offset

    ; Pull the character, in X, and the count.
    pla
    tax
    pla
    pla
    sta Count
    pla
    sta Count+1
    bpl Fill
    pla
    pla
    pla
    pla
    jmp Fetch::Skip2

    ; Target = the sum of the two words.
    Fill:
    pla
    sta Target
    pla
    sta Target+1
    clc
    pla
    adc Target
    sta Target
    pla
    adc Target+1
    sta Target+1
    lda XBytes+DataBase+1
    sta XBytes+Target+1

    ; Fill the whole pages.
    txa
    ldx Count+1
    ldy #0
    NextPage:
    cpx #0
    beq LastPart
    dex
    FillPage:
    sta (Target),y
    iny
    bne FillPage
    inc Target+1
    jmp NextPage

    ; Then the bytes left.
    LastPart:
    ldx Count
    jmp CountByte
    FillByte:
    sta (Target),y
    iny
    dex
    CountByte:
    bne FillByte
    jmp Fetch::Skip2
.endproc

;; <SCN at StandardProcedures::Scan>: scans bytes for one that is, or is not, a character, and pushes how far it went
;; from the start.
;;
;; Its parameters, from the top of the stack: a word it ignores, two words that add to the start's address, the
;; character, the mode, and the limit, how far to go. A negative limit scans down. The byte at the limit is checked
;; too, so the result is the limit when no byte stops the scan.
;; Also: SCAN (A3PTRM, UCSD20), SCN (A3PTRM, UCSD20)
.proc Scan

    ;; The byte being checked.
    Cursor = Procedure

    ;; Where the scan stops, the start plus the limit.
    Limit = Result

    ;; Where the scan starts.
    Start = Result + 4

    ;; The character the bytes are compared with.
    Wanted = Work2

    ;; 0 to stop at a byte that is the character, or else at one that is not.
    Mode = Work3

    ;; The limit's high byte: negative to scan down.
    Direction = Work1

    ;; The limit. When the scan's end address is $8000 or above, the low byte is replaced by its two's complement, and
    ;; the high byte by the end address's high byte's complement plus that carry. Nothing reads it.
    Distance = Offset

    ; Pull the parameters.
    pla
    pla
    pla
    sta Cursor
    pla
    sta Cursor+1
    clc
    pla
    adc Cursor
    sta Cursor
    sta Start
    pla
    adc Cursor+1
    sta Cursor+1
    sta Start+1
    pla
    sta Wanted
    pla
    pla
    sta Mode
    pla
    pla
    sta Distance
    clc
    adc Start
    sta Limit
    pla
    sta Distance+1
    sta Direction
    adc Start+1
    sta Limit+1
    bpl SetXByte
    tax
    lda Distance
    eor #$FF
    clc
    adc #1
    sta Distance
    txa
    eor #$FF
    adc #0
    sta Distance+1
    SetXByte:
    lda XBytes+DataBase+1
    sta XBytes+Cursor+1

    ; Does this byte stop the scan?
    ldy #0
    CheckByte:
    lda (Cursor),y
    cmp Wanted
    bne NotCharacter
    lda Mode
    beq Done
    jmp CheckLimit
    NotCharacter:
    lda Mode
    bne Done

    ; Or is it the last?
    CheckLimit:
    lda Limit
    cmp Cursor
    bne Step
    lda Limit+1
    cmp Cursor+1
    beq Done

    ; On to the next byte, up or down.
    Step:
    lda Direction
    bmi StepDown
    inc Cursor
    bne CheckByte
    inc Cursor+1
    jmp CheckByte
    StepDown:
    lda Cursor
    sec
    sbc #1
    sta Cursor
    bcs CheckByte
    dec Cursor+1
    jmp CheckByte

    ; Push how far it went.
    Done:
    lda Cursor
    sec
    sbc Start
    tax
    lda Cursor+1
    sbc Start+1
    pha
    txa
    pha
    jmp Fetch::Skip2
.endproc
.if SYSTEM_UTILITIES = 0

;; <TRS at StandardProcedures::TreeSearch>: searches the Compiler's identifier tree for a name, and pushes <TREE_FOUND>,
;; <TREE_LESS> or <TREE_GREATER>.
;;
;; Its parameters, from the top of the stack: the name's address, the variable to set to the last node it reached,
;; and the root node. The names compare a byte at a time, with BMI.
;; Also: TREESEARCH (UCSD20), TRS (A3PTRM, UCSD20)
.proc TreeSearch

    ;; The name to find.
    Name = ProcedureNumber

    ;; The variable <TRS at StandardProcedures::TreeSearch> sets to the last node it reached.
    FoundNode = Pointer

    ;; The node it is at.
    Node = Pointer2

    ; Pull the parameters.
    pla
    sta Name
    pla
    sta Name+1
    pla
    sta FoundNode
    pla
    sta FoundNode+1
    pla
    sta Node
    pla
    sta Node+1
    lda XBytes+DataBase+1
    sta XBytes+Name+1
    sta XBytes+FoundNode+1
    sta XBytes+Node+1

    ; Compare the names a byte at a time, Y starting one before the first.
    CompareNode:
    ldx #TREE_NAME_LENGTH
    ldy #$FF
    CompareByte:
    dex
    bmi Found
    iny
    lda (Name),y
    cmp (Node),y
    beq CompareByte
    bmi GoLess

    ; Greater: on along the greater link, unless it is NIL.
    ldy #TREE_GREATER_LINK
    lda (Node),y
    tax
    iny
    lda (Node),y
    cmp #0
    bne FollowGreater
    cpx #0
    beq Greater
    FollowGreater:
    stx Node
    sta Node+1
    jmp CompareNode

    ; Less: on along the less link, unless it is NIL.
    GoLess:
    ldy #TREE_LESS_LINK
    lda (Node),y
    tax
    iny
    lda (Node),y
    cmp #0
    bne FollowLess
    cpx #0
    beq Less
    FollowLess:
    stx Node
    sta Node+1
    jmp CompareNode

    ; Push the result.
    Found:
    lda #TREE_FOUND
    pha
    pha
    jmp SetFound
    Less:
    lda #TREE_LESS
    pha
    pha
    jmp SetFound
    Greater:
    lda #0
    pha
    lda #TREE_GREATER
    pha

    ; Set the variable to the node.
    SetFound:
    ldy #0
    lda Node
    sta (FoundNode),y
    iny
    lda Node+1
    sta (FoundNode),y
    jmp Fetch::Skip2
.endproc
.endif
.endscope

.if SYSTEM_UTILITIES
;; What <CspTable> has for the Compiler's tree search, which the later System Utilities do not have:
;; reports <ERROR_UNIMPLEMENTED>.
.if VERSION < 110
NoTreeSearch:
    jmp ExecutionError::Unimplemented
.else
NoTreeSearch = ExecutionError::Unimplemented
.endif
.endif
