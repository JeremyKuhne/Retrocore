; retrocore: style=strict
;; Standard procedures: <CSP at Pcodes::CallStandardProcedure>'s dispatch, and the standard procedures not grouped
;; elsewhere, with <BPT at Pcodes::Breakpoint>.

;; The address of <ReadSegment::Address>, for <ReadSegment> to give SOS as the pointer to where a segment goes.
SegmentPointerAddress:
    .word ReadSegment::Address

; Pcodes: CallStandardProcedure.
.scope Pcodes continued

;; <CSP at Pcodes::CallStandardProcedure>: runs the standard procedure its operand numbers, through
;; <CspTable>.
;; Also: CSP (A3PTRM, UCSD20)
.proc CallStandardProcedure
    ldy #1
    lda (InstructionPointer),y
    asl a
    sta Jump+1
    
    ;; The jump to the procedure's routine, whose address <Pcodes::CallStandardProcedure> sets.
    Jump:
    jmp (CspTable)
.endproc
.endscope

; StandardProcedures: ExitProcedure.
.scope StandardProcedures continued

;; <EXIT at StandardProcedures::ExitProcedure>: leaves a procedure, by having it, the current procedure and those
;; between them go on at their exit code. Its parameters, from the top of the stack: the procedure and its segment.
;;
;; In the system's outer block, at a negative lexical level, it leaves the system, as <XIT at Pcodes::ExitSystem> does.
;; Reaching that block without finding the procedure is <ExecutionError::ExitFromUncalledProc>.
;; Also: EXIT (A3PTRM, UCSD20)
.proc ExitProcedure

    ;; The procedure to leave.
    ExitProcedure = ProcedureNumber

    ;; Its segment.
    ExitSegment = Work1

    ;; A frame on the way back through the dynamic links, whose <JumpTable>, <ProcedureDictionary> and dynamic link are
    ;; its caller's.
    CallerFrame = Work2

    ;; The <JumpTable> of <CallerFrame>'s caller, then its exit word.
    CallerJtab = Pointer2

    ;; The current procedure's exit word, then <CallerFrame>'s caller's <ProcedureDictionary>.
    Word = Pointer

    ; Pull the parameters.
    pla
    sta ExitProcedure
    pla
    pla
    sta ExitSegment
    pla

    ; Leave the system from its outer block.
    ldy #ATTR_LEXICAL_LEVEL
    lda (JumpTable),y
    bpl ExitCurrent
    jmp Restart

    ; Send the current procedure to its exit code, which is less than 256 bytes below its word: the high byte takes only
    ; the borrow.
    ExitCurrent:
    lda XBytes+JumpTable+1
    sta XBytes+Word+1
    lda JumpTable
    sec
    sbc #ATTR_PROCEDURE_NUMBER - ATTR_EXIT
    sta Word
    lda JumpTable+1
    sbc #0
    sta Word+1
    ldy #0
    lda Word
    sec
    sbc (Word),y
    sta InstructionPointer
    iny
    lda Word+1
    sbc #0
    sta InstructionPointer+1

    ; Is it the one to leave?
    dey
    lda ExitProcedure
    cmp (JumpTable),y
    bne FindCaller
    lda ExitSegment
    cmp (ProcedureDictionary),y
    bne FindCaller
    jmp Fetch::Next

    ; Go back from the current frame through the dynamic links.
    FindCaller:
    lda XBytes+LocalFrame+1
    sta XBytes+CallerFrame+1
    lda LocalFrame
    sta CallerFrame
    lda LocalFrame+1
    sta CallerFrame+1
    jmp CheckCaller
    NextFrame:
    ldy #MarkStack::DYNAMIC_LINK
    lda (CallerFrame),y
    tax
    iny
    lda (CallerFrame),y
    sta CallerFrame+1
    stx CallerFrame

    ; The frame's caller: an error when it is the system's outer block.
    CheckCaller:
    ldy #MarkStack::INSTRUCTION_X_BYTE
    lda (CallerFrame),y
    sta XBytes+CallerJtab+1
    ldy #MarkStack::JUMP_TABLE
    lda (CallerFrame),y
    sta CallerJtab
    iny
    lda (CallerFrame),y
    sta CallerJtab+1
    ldy #ATTR_LEXICAL_LEVEL
    lda (CallerJtab),y
    bpl ExitCaller
    jmp ExecutionError::ExitFromUncalledProc

    ; Return into the caller's exit code.
    ExitCaller:
    lda CallerJtab
    sec
    sbc #ATTR_PROCEDURE_NUMBER - ATTR_EXIT
    sta CallerJtab
    bcs SetIpc
    dec CallerJtab+1
    SetIpc:
    ldy #0
    lda CallerJtab
    sec
    sbc (CallerJtab),y
    ldy #MarkStack::INSTRUCTION_POINTER
    sta (CallerFrame),y
    ldy #1
    lda CallerJtab+1
    sbc (CallerJtab),y
    ldy #MarkStack::INSTRUCTION_POINTER + 1
    sta (CallerFrame),y

    ; Is the caller the one to leave?
    ldy #ATTR_PROCEDURE_NUMBER - ATTR_EXIT
    lda ExitProcedure
    cmp (CallerJtab),y
    bne NextFrame
    ldy #MarkStack::INSTRUCTION_X_BYTE
    lda (CallerFrame),y
    sta XBytes+Word+1
    ldy #MarkStack::PROCEDURE_DICTIONARY
    lda (CallerFrame),y
    sta Word
    iny
    lda (CallerFrame),y
    sta Word+1
    lda ExitSegment
    ldy #SEG_SEGMENT_NUMBER
    cmp (Word),y
    bne NextFrame
    jmp Fetch::Next
.endproc
.endscope

; Pcodes: Breakpoint.
.scope Pcodes continued

;; <BPT at Pcodes::Breakpoint>: a breakpoint, which the interpreter steps over with its big operand.
;; Also: BPT (A3PTRM, UCSD20)
.proc Breakpoint
    ldy #1
    jsr GetBig
    jmp Fetch::Skip2
.endproc
.endscope

; StandardProcedures: Halt and Time.
.scope StandardProcedures continued

;; <HLT at StandardProcedures::Halt>: steps <InstructionPointer> past the <CSP at Pcodes::CallStandardProcedure> and
;; reports <ExecutionError::Interrupted>.
;; Also: HALT (UCSD20)
.proc Halt
    lda InstructionPointer
    clc
    adc #2
    sta InstructionPointer
    bcc Report
    inc InstructionPointer+1
    Report:
    jmp ExecutionError::Interrupted
.endproc

;; <TIM at StandardProcedures::Time>: sets both of its variables, the time's two words, to 0, though an
;; Apple III can have a clock. Its parameters, from the top of the stack: the two variables' addresses.
;; Also: TIM (A3PTRM, UCSD20), TIME (A3PTRM, UCSD20)
.proc Time

    ;; The variable on top.
    First = Pointer

    ;; The variable below it.
    Second = Pointer2

    ; Pull the variables.
    pla
    sta First
    pla
    sta First+1
    pla
    sta Second
    pla
    sta Second+1
    lda XBytes+DataBase+1
    sta XBytes+First+1
    sta XBytes+Second+1

    ; Clear them.
    ldy #0
    lda #0
    sta (First),y
    sta (Second),y
    iny
    sta (First),y
    sta (Second),y
    jmp Fetch::Skip2
.endproc
.endscope

;; MVR's move: copies bytes from <Source> to <Target>, the last byte first, so a move up in memory does not overwrite
;; bytes before it copies them.
;; In: <Source>, Target = the first bytes, MoveBytesBackward::Count = how many
.proc MoveBytesBackward

    ;; How many bytes to copy.
    Count = Offset

    ; Point past the last bytes.
    lda Source
    clc
    adc Count
    sta Source
    lda Source+1
    adc Count+1
    sta Source+1
    lda Target
    clc
    adc Count
    sta Target
    lda Target+1
    adc Count+1
    sta Target+1

    ; Copy the whole pages, each from its byte $FF down, the page below the pointers.
    ldy #$FF
    ldx Count+1
    NextPage:
    dec Source+1
    dec Target+1
    cpx #0
    beq LastPart
    dex
    CopyPage:
    lda (Source),y
    sta (Target),y
    dey
    cpy #$FF
    bne CopyPage
    jmp NextPage

    ; Then the bytes left.
    LastPart:
    ldx Count
    jmp CountByte
    CopyByte:
    lda (Source),y
    sta (Target),y
    dey
    dex
    CountByte:
    bne CopyByte
    jmp Fetch::Skip2
.endproc

; StandardProcedures: MoveLeftOrRight.
.scope StandardProcedures continued

;; MVL and MVR: copy bytes, MVL with <MoveBytes> and MVR with <MoveBytesBackward>. Their parameters, from the top of the
;; stack: the count, two words that add to the target's address, and two that add to the source's. A negative count
;; copies nothing.
;; Also: MOVELEFT (A3PTRM, UCSD20), MOVERIGHT (A3PTRM, UCSD20), MVL (A3PTRM, UCSD20), MVR (A3PTRM, UCSD20)
.proc MoveLeftOrRight

    ;; How many bytes to copy.
    Count = Offset

    ; Pull the count.
    pla
    sta Count
    pla
    sta Count+1
    bpl Move
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    jmp Fetch::Skip2

    ; Target and Source, each the sum of its two words.
    Move:
    lda XBytes+DataBase+1
    sta XBytes+Source+1
    sta XBytes+Target+1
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
    pla
    sta Source
    pla
    sta Source+1
    clc
    pla
    adc Source
    sta Source
    pla
    adc Source+1
    sta Source+1

    ; MVR copies from the last byte. MVL goes on into MoveBytes.
    ldy #1
    lda (InstructionPointer),y
    cmp #CSP::MVL
    beq MoveBytes
    jmp MoveBytesBackward
.endproc
.endscope

;; Copies bytes from <Source> to <Target>, the first byte first, and runs the next p-code after a 2-byte one. MVL comes
;; to it from <StandardProcedures::MoveLeftOrRight>, and <MOV at Pcodes::MoveWords> jumps to it.
;; In: <Source>, Target = the first bytes, MoveBytes::Count = how many
.proc MoveBytes

    ;; How many bytes to copy.
    Count = Offset

    ; Copy the whole pages.
    ldx Count+1
    ldy #0
    NextPage:
    cpx #0
    beq LastPart
    dex
    CopyPage:
    lda (Source),y
    sta (Target),y
    iny
    bne CopyPage
    inc Target+1
    inc Source+1
    jmp NextPage

    ; Then the bytes left.
    LastPart:
    ldx Count
    jmp CountByte
    CopyByte:
    lda (Source),y
    sta (Target),y
    iny
    dex
    CountByte:
    bne CopyByte
    jmp Fetch::Skip2
.endproc

; StandardProcedures: MemoryAvailable, and each release's own.
.scope StandardProcedures continued

;; <MEMA at StandardProcedures::MemoryAvailable>: pushes how many words are free between the heap and <ProgramStackTop>.
;; Before 1.0 the heap's directory counts as free.
;; Also: MEMAVAIL (UCSD20)
.proc MemoryAvailable
    sec
.if VERSION < 100
    ; With a directory on the heap, count from where it starts.
    ldy #SyscomRecord::DIRECTORY + 1
    lda (SyscomPointer),y
    beq NoDirectory
    lda ProgramStackTop
    dey
    sbc (SyscomPointer),y
    tax
    lda ProgramStackTop+1
    iny
    sbc (SyscomPointer),y
    jmp Push

    NoDirectory:
.endif
    lda ProgramStackTop
    sbc HeapTop
    tax
    lda ProgramStackTop+1
    sbc HeapTop+1

    ; Push it in words.
    Push:
    lsr a
    pha
    txa
    ror a
    pha
    jmp Fetch::Skip2
.endproc

.if VERSION < 100
;; Standard procedure 25, the number that UCSD's SIN has: sets the pathname of a file that <ReadSegment> reads segments
;; from. Its parameters, from the top of the stack: the pathname's address, and which file. Only
;; <SEGMENT_FILE_PROGRAM> can be set; for another it does nothing. 1.0 has none, as its segments' files are open.
.proc SetSegmentFile

    ;; The pathname, a Pascal string.
    Name = Pointer

    ;; Where it goes, <ProgramFileName>.
    FileName = Pointer2

    ; Pop the parameters.
    pla
    sta Name
    pla
    sta Name+1
    pla
    tax
    pla
    cpx #SEGMENT_FILE_PROGRAM
    bne Done

    ; Find the file's pathname.
    lda XBytes+DataBase+1
    sta XBytes+Name+1
    txa
    asl a
    tax
    lda SegmentFileNames,x
    sta FileName
    lda SegmentFileNames+1,x
    sta FileName+1
    lda #0
    sta XBytes+FileName+1

    ; Copy the length, and then the characters from the last.
    ldy #0
    lda (Name),y
    sta (FileName),y
    tay
    NextCharacter:
    lda (Name),y
    sta (FileName),y
    dey
    bne NextCharacter

    Done:
    jmp Fetch::Skip2
.endproc
.endif

.if VERSION >= 120
;; Standard procedure 15: pushes the word on top of the stack again. It came with 1.2.
.proc DuplicateWord
    pla
    tax
    pla
    tay
    pha
    txa
    pha
    tya
    pha
    txa
    pha
    jmp Fetch::Skip2
.endproc

;; Standard procedure 17: pushes the address of the mark stack frame that the byte after it counts out through the
;; static links, 0 for <LocalFrame>. With <StandardProcedures::CallWithStaticLink>, it lets a procedure be passed as a
;; parameter and still reach the variables of the procedures around it. It came with 1.2.
.proc PushStaticLink

    ;; The links still to follow.
    LinksLeft = Pointer

    lda LocalFrame
    sta Frame
    lda LocalFrame+1
    sta Frame+1
    ldy #2
    lda (InstructionPointer),y
    beq Push
    sta LinksLeft
    lda XBytes+LocalFrame+1
    sta XBytes+Frame+1

    ; Follow a static link.
    ldy #MarkStack::STATIC_LINK
    NextLink:
    lda (Frame),y
    tax
    iny
    lda (Frame),y
    sta Frame+1
    stx Frame
    dey
    dec LinksLeft
    bne NextLink

    Push:
    lda Frame+1
    pha
    lda Frame
    pha
    jmp Fetch::Skip3
.endproc

;; Standard procedure 18: calls a procedure it pops, with the static link it pops. It came with 1.2.
;;
;; Its parameters, from the top of the stack: the static link, the procedure's number, a byte, and its segment, a byte,
;; 0 for a procedure of the system's segment. The procedure's own parameters are below them.
.proc CallWithStaticLink
    pla
    sta StaticLink
    pla
    sta StaticLink+1
    pla
    sta ProcedureNumber
    pla
    sta FindProcedure::Segment

    ; Read the segment in, unless it is the current one or segment 0.
    beq Call
    ldy #SEG_SEGMENT_NUMBER
    cmp (ProcedureDictionary),y
    beq Call
    jsr LoadSegment
    Call:
    jsr FindProcedureIn
    ldy #MarkStack::STATIC_LINK
    lda StaticLink
    sta (LocalFrame),y
    iny
    lda StaticLink+1
    sta (LocalFrame),y
    jmp Fetch::Next

    ;; The static link, kept while the call is made.
    StaticLink:
    .word 0
.endproc

;; Standard procedure 16: pops a Boolean, and makes `CYCLE` and `LEAVE` reserved words for a true one, or identifiers
;; for a false one, by setting how many words <ReservedWords> has for C and L. It came with 1.2.
.proc SetLoopWords

    ;; A letter's first entry in <ReservedWords>.
    Entry = Work2

    ; Keep the Boolean, 0 or 1, on top of its high byte.
    lda #0
    sta XBytes+Entry+1
    pla
    and #1
    pha

    ; C has 2 words, or 3 with CYCLE.
    ldy #2 * ('C' - 'A')
    lda ReservedWords,y
    sta Entry
    iny
    lda ReservedWords,y
    sta Entry+1
    pla
    pha
    clc
    adc #2
    ldy #WORD_COUNT
    sta (Entry),y

    ; L has 1, or 2 with LEAVE. The carry is clear from adding C's.
    ldy #2 * ('L' - 'A')
    lda ReservedWords,y
    sta Entry
    iny
    lda ReservedWords,y
    sta Entry+1
    pla
    adc #1
    ldy #WORD_COUNT
    sta (Entry),y
    pla
    jmp Fetch::Skip2
.endproc
.endif
.endscope
