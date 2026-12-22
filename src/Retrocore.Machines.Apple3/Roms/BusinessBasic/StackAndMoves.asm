; retrocore: style=strict
; Finding a `FOR` entry on the stack, moving blocks of memory, and arithmetic on zero-page pointers.

; ---------------------------------------------------------------------------------------------------------------------
; The stack
; ---------------------------------------------------------------------------------------------------------------------

;; The bytes a `FOR` entry takes on the stack.
;; Also: FORSIZ (BB13)
FOR_FRAME_SIZE = $14

;; The first bytes of a `FOR` entry on the stack, the ones <FindForFrame> reads; the rest are `FOR`'s.
.struct ForFrame
    TOKEN .byte                             ;; <TOKEN_FOR>
    TYPE .byte                              ;; the variable's type
    VARIABLE .word                          ;; the variable's address
.endstruct

;; Finds the `FOR` entry for the variable in <AssignedVariable> on the stack, or the topmost `FOR` entry when
;; <AssignedVariable> is zero.
;;
;; It starts above its caller's and the statement fetcher's return addresses. A `FOR` entry starts with <TOKEN_FOR>,
;; then the variable's type and its address (<ForFrame>); the search stops at the first entry that isn't a `FOR` (a
;; `GOSUB` entry, or the byte at the bottom, which <ResetStack> tells of). When <AssignedVariable> is zero, it takes the
;; top entry's variable into <AssignedVariable>, <ForVariableType>, <IntegerType> and <ArrayElementFound>.
;; In: AssignedVariable = the variable's address, or zero, ForVariableType = its type
;; Out: zero = set when found, X = the entry's offset from the stack's page, less 1 (its <TOKEN_FOR> is at $0101,X)
;; Keeps: Y
;; See: <FOR_FRAME_SIZE>
;; Also: FNDFOR (BB13)
.proc FindForFrame
    tsx
    inx
    inx
    inx
    inx                                     ; Above the two return addresses

    ;; Checks the stack entry at X: stops at one that isn't a `FOR`.
    ;; Also: FFLOOP (BB13)
    NextFrame:
    lda Stack+1+ForFrame::TOKEN,X
    cmp #TOKEN_FOR
    bne Done                                ; Not a FOR: no more to look at
    lda AssignedVariable+1
    ora AssignedVariable
    bne Compare
    lda Stack+1+ForFrame::VARIABLE,X        ; No variable given: take this one's
    sta AssignedVariable
    lda Stack+1+ForFrame::VARIABLE+1,X
    sta AssignedVariable+1
    lda Stack+1+ForFrame::TYPE,X
    sta ForVariableType
    sta IntegerType
    ror
    ror ArrayElementFound

    ;; Compares the entry's variable and type with <AssignedVariable> and <ForVariableType>.
    ;; Also: CMPFOR (BB13)
    Compare:
    lda AssignedVariable+1
    cmp Stack+1+ForFrame::VARIABLE+1,X
    bne SkipFrame
    lda AssignedVariable
    cmp Stack+1+ForFrame::VARIABLE,X
    bne SkipFrame
    lda ForVariableType
    cmp Stack+1+ForFrame::TYPE,X
    beq Done                                ; Found

    ;; Steps to the next entry down the stack.
    ;; Also: ADDFRS (BB13)
    SkipFrame:
    txa
    clc
    adc #FOR_FRAME_SIZE
    tax
    bne NextFrame

    ;; Returns.
    ;; Also: FFRTS (BB13)
    Done:
    rts
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Moving memory
;
; BASIC's pointers into its memory are three bytes: an address whose page stays in POINTER_PAGE_FIRST to
; POINTER_PAGE_LIMIT-1 ($02-$81), and an X-byte at X_BYTE_OFFSET beside it. Memory::NormalizeAfterAdd and
; Memory::NormalizeAfterSubtract keep the page in range as they add and subtract.
; ---------------------------------------------------------------------------------------------------------------------

;; Moves a block of memory up, after checking with <CheckFreeMemory> that its new top is below the strings, and
;; makes that top the new <VariablesEnd>.
;;
;; The block runs from <SourceStart> to just below <SourceEnd>, and moves to end just below <DestinationEnd>. It moves
;; from the top down, so the two may overlap.
;; In: A = the new end of the variables' low byte, Y = its high byte, X = its X-byte, SourceStart = the block's start,
;;   SourceEnd = its end, DestinationEnd = where its end goes
;; Out: DestinationEnd = where the block now starts, SourceStart = unchanged, SourceEnd = within a page of <SourceStart>
;; Errors: OUT OF MEMORY, from <CheckFreeMemory>
;; Entry: Unchecked = moves without the check or setting <VariablesEnd>; invokable modules can call it through
;;   <ModuleRoutines>
;; See: <OpenGap>, <CloseGap>
;; Also: BLTU (BB13)
.proc MoveRangeUp
    jsr CheckFreeMemory
    sta VariablesEnd
    sty VariablesEnd+1
    stx VariablesEndXByte

    ;; Moves the block: whole pages while a page or more is left, then the rest.
    ;; Also: BLTUC (BB13)
    Unchecked:
    .if VERSION = 100
    lda SourceEnd+1                         ; How many pages are left to move
    ldx SourceStartXByte
    cpx SourceEndXByte
    bcs SubtractStart                       ; The same X-byte
    adc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    bcs MovePage                            ; Over a page, whatever the start's page

    ;; Subtracts the start from the end, for less than a page left.
    SubtractStart:
    ldy SourceEnd
    cpy SourceStart
    sbc SourceStart+1
    beq MoveRest                            ; Less than a page
    bcc MoveRest
    .else
    ldy SourceEnd                           ; How much is left to move
    cpy SourceStart
    lda SourceEnd+1
    sbc SourceStart+1
    ldy SourceEndXByte
    ldx SourceStartXByte
    jsr Memory::PageDifference
    cpy #0
    bne MovePage
    cmp #1
    bcc MoveRest                            ; Less than a page
    .endif

    ;; Moves the top page of what is left down from <SourceEnd> to <DestinationEnd>, lowering both by a page.
    ;; Also: MV256 (BB13)
    MovePage:
    ldx #DestinationEnd
    jsr SubtractPage
    ldx #SourceEnd
    jsr SubtractPage
    ldy #$FF

    ;; Copies a page, from the top down.
    ;; Also: BLK2 (BB13)
    CopyPage:
    lda (SourceEnd),Y
    sta (DestinationEnd),Y
    dey
    bne CopyPage
    lda (SourceEnd),Y                       ; And its first byte
    sta (DestinationEnd),Y
    jmp Unchecked

    ;; Moves the last part of a page, from <SourceStart>, lowering <DestinationEnd> to its start.
    ;; Also: MVEND (BB13)
    MoveRest:
    lda SourceEnd
    sec
    sbc SourceStart
    beq Done                                ; Nothing left
    pha                                     ; The bytes left
    ldy DestinationEndXByte
    sta DestinationEndXByte                 ; Briefly holds the count
    lda DestinationEnd
    sec
    sbc DestinationEndXByte
    sta DestinationEnd
    lda DestinationEnd+1
    sbc #0
    cpy #XBYTE_BANK_PAIR_0                  ; A bank-pair pointer?
    bcc StoreDestinationPage
    jsr Memory::NormalizePage               ; Keep its page in range

    ;; Stores <DestinationEnd>'s page and X-byte, then copies the bytes.
    StoreDestinationPage:
    sta DestinationEnd+1
    sty DestinationEndXByte
    pla
    tay
    dey

    ;; Copies a byte, from the top down.
    CopyByte:
    lda (SourceStart),Y
    sta (DestinationEnd),Y
    dey
    cpy #$FF
    bne CopyByte

    ;; Returns.
    ;; Also: MVDONE (BB13)
    Done:
    rts
.endproc

;; Lowers the three-byte pointer at X by a page, keeping its page in range.
;; In: X = the pointer's zero-page address
;; Keeps: X
;; Also: SUB256 (BB13)
.proc SubtractPage
    lda 1,X
    ldy X_BYTE_OFFSET,X                     ; The X-byte
    sec
    sbc #1
    jsr Memory::NormalizeAfterSubtract
    sta 1,X
    tya                                     ; There's no STY abs,X
    sta X_BYTE_OFFSET,X
    rts
.endproc
