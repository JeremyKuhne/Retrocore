; retrocore: style=strict
; Resetting BASIC's state for the cold start and `NEW`.

; ---------------------------------------------------------------------------------------------------------------------
; Resetting BASIC's state
; ---------------------------------------------------------------------------------------------------------------------

;; Resets BASIC's state for a new program: no files, an empty program, nothing to report.
;;
;; It sets <CurrentLine> direct (for any error message) and output to the console (<OutputFileNumber>), gives
;; <StoppedText> the X-byte of bank pair 0, stores the JMP opcodes of <ModuleCallJump> and <FunctionJump>, clears
;; <OnErrorActive> (no `ON ERR`), <StartupDone> and the high byte of <LastTemporary>, sets up the string temporaries
;; (<NextTemporary>, <CollectorStep>), sets the defaults `OUTREC` = 80 and `INDENT` = 2, takes all memory back with
;; <Segments::Grow>, clears the ten file control blocks at <FileControlBlocks>, and writes an empty program, three
;; zeros, at <ProgramStart>, with <ArraysStart> just after them.
;;
;; 1.0 has no `OUTREC` or `INDENT` to set. It also copies the character reader and the random seed to zero page, so
;; `NEW` starts `RND` over; clears <TraceMode>, <PendingEvents>, <ErrorLine> and <ErrorCode>; sets <StringsBottom> and
;; <ProgramStart> to memory's ends; and moves <ProgramStart> up one, so the first of the three zeros is before it.
;;
;; <ColdStart> calls it, and `NEW` through <EraseProgram>.
;; See: <EraseProgram>
;; Also: P1INIT (BB13)
.proc ResetInterpreter

    ;; The JMP opcode, before the addresses in <ModuleCallJump> and <FunctionJump>.
    OPCODE_JMP = $4C

    ;; `LIST`'s right margin at start, `OUTREC`'s default.
    DEFAULT_OUTREC = 80

    ;; The spaces `LIST` indents each `FOR` loop by at start, `INDENT`'s default.
    DEFAULT_INDENT = 2

    ;; The bytes of an empty program: a zero length, and the two bytes of its line number.
    EMPTY_PROGRAM_SIZE = 3

    ldx #DIRECT_LINE
    stx CurrentLine+1                       ; Direct
    stx OutputFileNumber                    ; Output to the console
    stx OutputFileNumber+1
    lda #XBYTE_BANK_PAIR_0
    sta StoppedTextXByte
    lda #OPCODE_JMP
    sta ModuleCallJump
    sta FunctionJump
    .if VERSION = 100
    ldx #.sizeof(CharacterReaderTemplate)+RANDOM_VALUE_SIZE

    ;; 1.0 only: copies <RandomSeed> and <CharacterReaderTemplate> to <RandomValue> and <GetNextCharacter>, last byte
    ;; first.
    CopyCharacterReader:
    lda RandomSeed-1,X
    sta RandomValue-1,X
    dex
    bne CopyCharacterReader
    stx TraceMode                           ; Trace off
    stx PendingEvents
    stx LastTemporary+1
    stx OnErrorActive
    stx ErrorLine                           ; ERRLIN
    stx ErrorLine+1
    stx ErrorCode                           ; ERR
    .else
    ldx #0
    stx LastTemporary+1
    stx OnErrorActive
    .endif
    lda #DESCRIPTOR_SIZE
    sta CollectorStep
    ldx #TemporaryDescriptors
    stx NextTemporary                       ; No string temporaries in use
    .if VERSION = 100
    ldy MemoryTop
    lda MemoryTop+1                         ; The strings start at the top of memory
    ldx MemoryTopXByte
    sty StringsBottom
    sta StringsBottom+1
    stx StringsBottomXByte
    ldx SegmentStart
    ldy SegmentStart+1                      ; The program starts at the bottom
    lda SegmentStartXByte
    stx ProgramStart
    sty ProgramStart+1
    sta ProgramStartXByte
    .else
    lda #DEFAULT_OUTREC
    sta OutputRecordLength                  ; LIST's right margin
    lda #DEFAULT_INDENT
    sta ListIndent                          ; LIST's indent for each FOR
    .endif
    lda #0
    jsr Segments::Grow                      ; All the memory there is
    ldy #0
    sty StartupDone
    tya
    sty OnErrorActive
    dey
    sty OutputFileNumber                    ; Output to the console again
    sty OutputFileNumber+1
    ldy #FILE_CONTROL_BLOCK_SIZE*FILE_COUNT ; The ten files' control blocks

    ;; Clears the control blocks, from the top.
    ClearControlBlocks:
    sta FileControlBlocks-1,Y
    dey
    bne ClearControlBlocks
    sta (ProgramStart),Y                    ; The empty program
    iny
    sta (ProgramStart),Y
    .if VERSION = 100
    inc ProgramStart                        ; The program starts after this zero
    .else
    iny
    .endif
    sta (ProgramStart),Y
    lda ProgramStart
    clc
    adc #EMPTY_PROGRAM_SIZE
    sta ArraysStart
    lda ProgramStart+1
    adc #0
    ldy ProgramStartXByte
    jsr Memory::NormalizeAfterAdd
    sta ArraysStart+1
    tya
    adc #0
    sta ArraysStartXByte
    rts
.endproc
