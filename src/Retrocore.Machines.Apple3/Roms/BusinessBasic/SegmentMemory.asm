; retrocore: style=strict
; Giving BASIC's free memory back to SOS and taking it again.

; ---------------------------------------------------------------------------------------------------------------------
; Giving memory back to SOS and taking it again
; ---------------------------------------------------------------------------------------------------------------------

; Segments: shrinking and growing BASIC's segment.
.scope Segments continued

;; Gives free memory back to SOS: moves the strings and buffers, from <StringsBottom> to <MemoryTop>, down by A pages,
;; or by all the free space when A is 0, and shrinks BASIC's segment by as much.
;;
;; The strings' garbage is collected first, so the free space runs from <VariablesEnd> to <StringsBottom>.
;; <MoveDistance> is zero, so the move adjusts no pointers. With no free page it is an out-of-memory error, and a
;; CHANGE_SEG that fails ends the statement with SOS's error.
;; In: A = the pages, 0 for all the free space; more than there are gives all of it
;; Errors: <ERROR_OUT_OF_MEMORY> = no free page; SOS's error from CHANGE_SEG
;; See: <Segments::Grow>, <Segments::ShrinkBasicList>
;; Also: SCRUNCH (BB13)
.proc Shrink
    pha
    jsr Strings::CollectGarbage
    pla
    tax
    lda StringsBottom                       ; the free space, in pages and banks
    cmp VariablesEnd
    lda StringsBottom+1
    sbc VariablesEnd+1
    sta Pointer2
    lda StringsBottomXByte
    sbc VariablesEndXByte
    sta Pointer2+1
    asl Pointer2                            ; banks are 128 pages: make it a count of pages
    lsr Pointer2+1
    ror Pointer2
    txa
    beq Move                                ; all of it
    ldx Pointer2+1
    bne Fewer                               ; 256 pages or more: A is fewer
    cmp Pointer2
    bcs Move                                ; A is more: all of it

    ;; Takes A pages.
    ;; Also: SCRUN0 (BB13)
    Fewer:
    sta Pointer2
    lda #0
    sta Pointer2+1

    ;; Moves the strings and buffers down by <Pointer2> pages and gives the pages to SOS.
    ;; Also: SCRUN1 (BB13)
    Move:
    lda Pointer2
    ora Pointer2+1
    bne *+5
    jmp ReportOutOfMemory                   ; no free page
    lda Pointer2
    asl                                     ; StringInformationPointer = the count as pages and banks
    tax
    lda Pointer2+1
    rol
    sta StringInformationPointer+1
    txa
    lsr
    sta StringInformationPointer
    lda StringsBottom
    sta Pointer1
    sta SourceStart
    lda StringsBottom+1
    sta Pointer1+1
    ldy StringsBottomXByte
    sty Pointer1XByte
    sec
    sbc StringInformationPointer
    jsr Memory::NormalizeAfterSubtract
    sta SourceStart+1                       ; SourceStart = where the strings go
    tya
    sbc StringInformationPointer+1
    sta SourceStartXByte
    lda VariablesEnd
    pha
    lda VariablesEnd+1
    pha
    lda VariablesEndXByte
    pha
    lda MemoryTop                           ; CloseGap moves up to VariablesEnd: here, MemoryTop
    sta VariablesEnd
    lda MemoryTop+1
    sta VariablesEnd+1
    lda MemoryTopXByte
    sta VariablesEndXByte
    lda #0
    sta MoveDistance
    sta MoveDistance+1
    sta MoveDistanceXByte
    jsr CloseGap
    pla
    sta VariablesEndXByte
    pla
    sta VariablesEnd+1
    pla
    sta VariablesEnd
    lda SourceStart
    sta StringsBottom
    lda SourceStart+1
    sta StringsBottom+1
    lda SourceStartXByte
    sta StringsBottomXByte
    lda MemoryTop+1
    ldy MemoryTopXByte
    sec
    sbc StringInformationPointer
    jsr Memory::NormalizeAfterSubtract
    sta MemoryTop+1
    tya
    sbc StringInformationPointer+1
    sta MemoryTopXByte
    lda Pointer2
    sta ShrinkBasicPages
    lda Pointer2+1
    sta ShrinkBasicPages+1
    brk
    .byte SOS_CHANGE_SEGMENT
    .word ShrinkBasicList
    beq *+5
    jmp ReportSosError
    rts
.endproc

;; Takes memory back from SOS: grows BASIC's segment by A pages, or by as many as SOS gives when A is 0, and moves the
;; strings and buffers up to the new top.
;;
;; When SOS can't give the pages asked for, the call is made again for the count SOS leaves in
;; <Segments::GrowBasicPages>, until it works, so fewer pages than A may be taken. When SOS gives none, it is an
;; out-of-memory error if A was not 0.
;; In: A = the pages, 0 for as many as SOS gives
;; Errors: <ERROR_OUT_OF_MEMORY> = no page given, when A was not 0
;; See: <Segments::Shrink>, <Segments::GrowBasicList>
;; Also: EXPAND (BB13)
.proc Grow
    ldy #0
    tax
    bne SetCount
    ldy #>GROW_ALL                          ; A is 0: ask for $FFF pages
    lda #<GROW_ALL

    ;; Asks for A pages plus Y times 256.
    ;; Also: EXPAN0 (BB13)
    SetCount:
    sta GrowBasicPages
    sty GrowBasicPages+1

    ;; Grows BASIC's segment by <GrowBasicPages> pages, trying again with SOS's count until it works.
    ;; Also: EXPAN1 (BB13)
    Ask:
    brk
    .byte SOS_CHANGE_SEGMENT
    .word GrowBasicList
    bne Ask
    .if VERSION = 100
    tya                                     ; Y is nonzero when A was 0
    ora GrowBasicPages
    ora GrowBasicPages+1
    bne MoveUp
    jmp ReportOutOfMemory                   ; none
    .else
    lda GrowBasicPages
    ora GrowBasicPages+1
    bne MoveUp
    tya                                     ; none: Y is nonzero when A was 0
    bne *+5
    jmp ReportOutOfMemory
    rts
    .endif

    ;; Moves the strings and buffers up by the pages SOS gave, to the new <MemoryTop>.
    ;; Also: EXPAN2 (BB13)
    MoveUp:
    lda MemoryTop
    sta SourceEnd
    sta DestinationEnd
    clc
    lda MemoryTop+1
    sta SourceEnd+1
    ldy MemoryTopXByte
    sty SourceEndXByte
    adc GrowBasicPages
    jsr Memory::NormalizeAfterAdd
    sta MemoryTop+1
    sta DestinationEnd+1
    tya
    adc GrowBasicPages+1
    adc GrowBasicPages+1                    ; twice: each 256 pages is two banks
    sta MemoryTopXByte
    sta DestinationEndXByte
    lda StringsBottom
    sta SourceStart
    lda StringsBottom+1
    sta SourceStart+1
    lda StringsBottomXByte
    sta SourceStartXByte
    jsr MoveRangeUp::Unchecked
    lda DestinationEnd
    sta StringsBottom
    lda DestinationEnd+1
    sta StringsBottom+1
    lda DestinationEndXByte
    sta StringsBottomXByte
    rts
.endproc

;; The pages <Segments::Grow> asks for when it is to take all SOS gives: more than there are.
GROW_ALL = $0FFF

.endscope
