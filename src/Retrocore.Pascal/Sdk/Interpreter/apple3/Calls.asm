; retrocore: style=strict
;; Procedure calls and returns: finding a procedure's attributes, building its mark stack frame, and the call and
;; return handlers.

; Procedure dictionaries.

;; Where a segment's procedure dictionary, at <ProcedureDictionary>, keeps the segment's number, a byte.
SEG_SEGMENT_NUMBER = 0

;; <FindProcedure::Segment>'s value for a procedure in the current segment, which <FindProcedure> tests by bit 7.
NO_SEGMENT = $FF

;; Where in <Mark> the frame starts. Before 1.2 a call builds the frame there, and then the <FRAME_BELOW> bytes below
;; it; 1.2 builds them all at once.
.if VERSION >= 120
FRAME_START = FRAME_BELOW
.else
FRAME_START = 0
.endif

;; The new frame, once <FindProcedure> returns: <LocalFrame> from 1.2, and before it <Mark>, which then
;; holds the same.
.if VERSION >= 120
NewFrame = LocalFrame
.else
NewFrame = Mark
.endif

;; Finds a procedure of a segment in memory, and enters it as <FindProcedure> does.
;; In: ProcedureNumber = the procedure, FindProcedure::Segment = its segment, which <Pcodes::CallExternalProcedure> or
;;     <LoadSegment> sets
;; Out:
;;   Procedure = its attributes, from <ATTR_DATA_SIZE>, for a p-code procedure
;;   LocalFrame = its frame, with its static link still to set
.proc FindProcedureIn
    ; Keep the return address, from over the parameters.
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1

    ; Take the segment's dictionary.
    ldy FindProcedure::Segment
    lda SegmentXBytes,y
    sta XBytes+FindProcedure::NewSeg+1
    sta XBytes+FindProcedure::DictionaryWord+1
.if VERSION >= 110
    sta XBytes+Procedure+1
.endif
    tya
    asl a
    tay
    lda SegmentAddresses,y
    sta FindProcedure::NewSeg
    sta FindProcedure::DictionaryWord
    lda SegmentAddresses+1,y
    sta FindProcedure::NewSeg+1
    sta FindProcedure::DictionaryWord+1
    jmp FindProcedure::Search
.endproc

;; Finds a procedure of the current segment, steps <InstructionPointer> past the call, and enters the procedure.
;;
;; An assembled procedure is jumped to, with <FindProcedure::NativeReturn> as its return address, and FindProcedure does
;; not return. For a p-code procedure, FindProcedure builds its mark stack frame below <ProgramStackTop>, pulls its
;; parameters from the stack into the frame's locals, makes it the current procedure (<LocalFrame>, <JumpTable>,
;; <ProcedureDictionary>, <InstructionPointer> and <ProgramStackTop>) and returns.
;; In: ProcedureNumber = the procedure, InstructionPointer = the 2-byte call (or a 3-byte <CXP at
;;     Pcodes::CallExternalProcedure>, already stepped once)
;; Out:
;;   Procedure = its attributes, from <ATTR_DATA_SIZE>
;;   LocalFrame = its frame, with its static link still to set
.proc FindProcedure

    ;; The procedure's segment, or <NO_SEGMENT> for the current one.
    Segment = Work1

    ;; The dictionary of the procedure's segment, for <ProcedureDictionary> once the frame is built.
    NewSeg = Result + 2

    ;; The procedure's word in the dictionary, then the attributes' enter word: each a self-relative pointer.
    DictionaryWord = Pointer

.if VERSION < 120
    ;; <ProgramStackTop>, where the frame goes below.
    FrameTop = Buffer

    ;; The words below the frame, which keep the caller's <StringList> and <ProgramStackTop>.
    BelowFrame = Pointer2
.endif

    ;; Where an assembled procedure starts.
    NativeEntry = Dictionary

    ;; Where the next parameter goes.
    Parameter = Target

    ;; The bank to switch back in when an assembled procedure returns.
    CallerBank = $A9

    ;; The assembled procedure's segment, for giving it back.
    NativeSegment = $C5

    ; Keep the return address, from over the parameters.
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1

    ; The current segment's dictionary.
    lda XBytes+ProcedureDictionary+1
    sta XBytes+NewSeg+1
    sta XBytes+DictionaryWord+1
.if VERSION >= 110
    sta XBytes+Procedure+1
.endif
    lda ProcedureDictionary
    sta NewSeg
    sta DictionaryWord
    lda ProcedureDictionary+1
    sta NewSeg+1
    sta DictionaryWord+1
    lda #NO_SEGMENT
    sta Segment

    ;; Where <FindProcedureIn> comes in.
    Search:
.if VERSION < 120
    lda XBytes+ProgramStackTop+1
    sta XBytes+FrameTop+1
    lda ProgramStackTop
    sta FrameTop
    lda ProgramStackTop+1
    sta FrameTop+1

    ; Step InstructionPointer past the call.
    lda InstructionPointer
    clc
    adc #2
    sta InstructionPointer
    bcc FindWord
    inc InstructionPointer+1
.endif

    ; The procedure's word is 2 bytes a procedure below the dictionary's last word.
    FindWord:
    lda DictionaryWord
    sec
    sbc ProcedureNumber
    sta DictionaryWord
    bcs SecondTime
    dec DictionaryWord+1
    SecondTime:
    lda DictionaryWord
    sec
    sbc ProcedureNumber
    sta DictionaryWord
    bcs FollowWord
    dec DictionaryWord+1

    ; Follow it to the procedure's JumpTable.
    FollowWord:
.if VERSION < 110
    lda XBytes+NewSeg+1
    sta XBytes+Procedure+1
.endif
    ldy #0
    sec
    lda DictionaryWord
    sbc (DictionaryWord),y
    sta Procedure
    lda DictionaryWord+1
    iny
    sbc (DictionaryWord),y
    sta Procedure+1

    ; A p-code procedure has a number other than 0: build its frame.
    ldy #ATTR_PROCEDURE_NUMBER
    lda (Procedure),y
    bne BuildFrame

    ; An assembled procedure.
.if VERSION >= 120
    lda InstructionPointer
    clc
    adc #2
    sta InstructionPointer
    bcc KeepSegment
    inc InstructionPointer+1
    KeepSegment:
.endif
.if VERSION >= 100
    lda Segment
    sta NativeSegment
.else
    ; Count its segment's use down already, when it was called by its segment's number. After the last use,
    ; memory that SOS gave for the segment stays taken, and the next use reads the segment again into more.
    lda Segment
    bmi FollowEnter
    asl a
    tax
    sec
    lda SegmentUses,x
    sbc #1
    sta SegmentUses,x
    bcs FollowEnter
    dec SegmentUses+1,x
    FollowEnter:
.endif

    ; Follow the enter word to its code.
    lda Procedure
    sec
    sbc #ATTR_PROCEDURE_NUMBER - ATTR_ENTER
    sta Procedure
    bcs FollowEntry
    dec Procedure+1
    FollowEntry:
    sec
    lda Procedure
    sbc (Procedure),y
    sta NativeEntry
    iny
    lda Procedure+1
    sbc (Procedure),y
    sta NativeEntry+1

    ; Turn that into its bank and the address there: an address of $8000 or more is in the next bank.
    lda XBytes+Procedure+1
    and #BANK_MASK
    sta XBytes+NativeEntry+1
    lda NativeEntry+1
    bpl SwitchBank
    and #$7F
    inc XBytes+NativeEntry+1
    SwitchBank:
    clc
    adc #BANK_PAGE
    sta NativeEntry+1
    lda BANK_REGISTER
    and #BANK_MASK
    sta CallerBank
    lda XBytes+NativeEntry+1
    sta BANK_REGISTER

    ; Jump to it, with NativeReturn as its return address.
    lda NativeReturnAddress+1
    pha
    lda NativeReturnAddress
    pha
    jmp (NativeEntry)

    ;; Where an assembled procedure returns: from 1.0 gives its segment back, when it was called by its segment's
    ;; number, as <CXP at Pcodes::CallExternalProcedure> does, and runs the next p-code.
    NativeReturn:
    lda CallerBank
    sta BANK_REGISTER
.if VERSION >= 100
    lda NativeSegment
    bmi NativeDone
    jsr ReleaseSegmentUse
    NativeDone:
.endif
    jmp Fetch::Next

    ;; <NativeReturn> less 1, as RTS takes it, which <FindProcedure> pushes before jumping into an assembled procedure.
    NativeReturnAddress:
    .word NativeReturn - 1

    ; Move Procedure down to the data size.
    BuildFrame:
    lda Procedure
    sec
    sbc #ATTR_PROCEDURE_NUMBER - ATTR_DATA_SIZE
    sta Procedure
    bcs PlaceFrame
    dec Procedure+1

    ; The frame goes below the data and the parameters.
    PlaceFrame:
.if VERSION >= 120
    lda XBytes+ProgramStackTop+1
    sta XBytes+Mark+1
    sta XBytes+Parameter+1
    ldy #0
    sec
    lda ProgramStackTop
    sbc (Procedure),y
    sta Mark
    lda ProgramStackTop+1
    iny
    sbc (Procedure),y
    sta Mark+1
.else
    lda XBytes+FrameTop+1
    sta XBytes+Mark+1
    sec
    ldy #0
    lda FrameTop
    sbc (Procedure),y
    sta Mark
    lda FrameTop+1
    iny
    sbc (Procedure),y
    sta Mark+1
.endif
.if VERSION >= 100
    bcs CheckParameters
    jmp ExecutionError::StackOverflow
.endif

    ; There can be no more than 255 bytes of parameters.
    CheckParameters:
    ldy #ATTR_PARAMETER_SIZE - ATTR_DATA_SIZE + 1
    lda (Procedure),y
    beq BelowParameters
    jmp ExecutionError::StackOverflow
    BelowParameters:
.if VERSION >= 120
    ldy #ATTR_PARAMETER_SIZE - ATTR_DATA_SIZE
    sec
    lda Mark
.else
    dey
    lda Mark
    sec
.endif
    sbc (Procedure),y
    sta Mark
.if VERSION >= 110
    sta Parameter
    lda Mark+1
    sbc #0
    sta Mark+1
    sta Parameter+1
.else
    bcs BelowLocals
    dec Mark+1
    BelowLocals:
.endif
    lda Mark
    sec
    sbc #.sizeof(MarkStack) + FRAME_START
    sta Mark
    bcs KeepCaller
    dec Mark+1

    ; Keep the caller's LocalFrame, JumpTable, ProcedureDictionary and InstructionPointer in the frame.
    KeepCaller:
    ldy #MarkStack::DYNAMIC_LINK + FRAME_START
.if VERSION >= 120
    ; InstructionPointer is still at the call: step it past.
    lda LocalFrame
    sta (Mark),y
    iny
    lda LocalFrame+1
    sta (Mark),y
    iny
    lda JumpTable
    sta (Mark),y
    iny
    lda JumpTable+1
    sta (Mark),y
    iny
    lda ProcedureDictionary
    sta (Mark),y
    iny
    lda ProcedureDictionary+1
    sta (Mark),y
    iny
    clc
    lda InstructionPointer
    adc #2
    sta (Mark),y
    iny
    lda InstructionPointer+1
    adc #0
    sta (Mark),y
.else
    .assert LocalFrame = GlobalFrame + MarkStack::DYNAMIC_LINK, "The frame keeps LocalFrame as zero page does."
    .assert JumpTable = GlobalFrame + MarkStack::JUMP_TABLE, "The frame keeps JumpTable as zero page does."
    .assert ProcedureDictionary = GlobalFrame + MarkStack::PROCEDURE_DICTIONARY, "Frames keep it as zero page does."
    .assert InstructionPointer = GlobalFrame + MarkStack::INSTRUCTION_POINTER, "Frames keep it as zero page does."
.if VERSION >= 110
    .repeat MarkStack::STACK_POINTER - MarkStack::DYNAMIC_LINK - 1
    lda a:GlobalFrame,y
    sta (Mark),y
    iny
    .endrepeat
    lda a:GlobalFrame,y
    sta (Mark),y
.else
    KeepRegister:
    lda a:GlobalFrame,y
    sta (Mark),y
    iny
    cpy #MarkStack::STACK_POINTER
    bne KeepRegister
.endif
.endif
    ldy #MarkStack::INSTRUCTION_X_BYTE + FRAME_START
    lda XBytes+InstructionPointer+1
    sta (Mark),y

    ; Pull the parameters into the start of the locals, after the frame.
.if VERSION < 120
    lda XBytes+Mark+1
    sta XBytes+Parameter+1
.endif
.if VERSION < 110
    clc
    lda Mark
    adc #.sizeof(MarkStack)
    sta Parameter
    lda Mark+1
    adc #0
    sta Parameter+1
.endif
    ldy #ATTR_PARAMETER_SIZE - ATTR_DATA_SIZE
    lda (Procedure),y
    ldy #0
    tax
    jmp CountParameter
    PullParameter:
    pla
    sta (Parameter),y
    iny
    dex
    CountParameter:
    bne PullParameter

    ; Keep the stack pointer they leave.
    tsx
    txa
    ldy #MarkStack::STACK_POINTER + FRAME_START
    sta (Mark),y

    ; Start at the procedure's first p-code, from its enter word.
.if VERSION >= 120
    lda XBytes+NewSeg+1
    sta XBytes+InstructionPointer+1
    sta XBytes+JumpTable+1
    sta XBytes+ProcedureDictionary+1
    clc
    lda Procedure
.else
    lda XBytes+Procedure+1
    sta XBytes+DictionaryWord+1
    lda Procedure
    clc
.endif
    adc #ATTR_ENTER - ATTR_DATA_SIZE
    sta DictionaryWord
    lda Procedure+1
    adc #0
    sta DictionaryWord+1
.if VERSION < 120
    lda XBytes+NewSeg+1
    sta XBytes+InstructionPointer+1
.endif
    ldy #0
    sec
    lda DictionaryWord
    sbc (DictionaryWord),y
    sta InstructionPointer
    lda DictionaryWord+1
    iny
    sbc (DictionaryWord),y
    sta InstructionPointer+1

    ; Make it the current procedure.
.if VERSION >= 120
    clc
    lda Procedure
.else
    lda XBytes+NewSeg+1
    sta XBytes+JumpTable+1
    lda Procedure
    clc
.endif
    adc #ATTR_PROCEDURE_NUMBER - ATTR_DATA_SIZE
    sta JumpTable
    lda Procedure+1
    adc #0
    sta JumpTable+1

    ; Keep the caller's StringList and ProgramStackTop in the words below the frame, take ProgramStackTop down to them,
    ; and start with no strings.
.if VERSION >= 120
    clc
    lda Mark
    adc #FRAME_START
    sta LocalFrame
    lda Mark+1
    adc #0
    sta LocalFrame+1
    ldy #0
    lda StringList
    sta (Mark),y
    iny
    lda StringList+1
    sta (Mark),y
    iny
    lda ProgramStackTop
    sta (Mark),y
    iny
    lda ProgramStackTop+1
    sta (Mark),y
    lda Mark
    sta ProgramStackTop
    lda Mark+1
    sta ProgramStackTop+1
.else
    lda Mark
    sta LocalFrame
    lda Mark+1
    sta LocalFrame+1
    lda XBytes+Mark+1
    sta XBytes+BelowFrame+1
    lda Mark
    sec
    sbc #FRAME_BELOW
    sta BelowFrame
    lda Mark+1
    sbc #0
    sta BelowFrame+1
    ldy #0
    lda StringList
    sta (BelowFrame),y
    iny
    lda StringList+1
    sta (BelowFrame),y
    iny
    lda ProgramStackTop
    sta (BelowFrame),y
    iny
    lda ProgramStackTop+1
    sta (BelowFrame),y
    lda BelowFrame
    sta ProgramStackTop
    lda BelowFrame+1
    sta ProgramStackTop+1
.endif
    lda #0
    sta StringList
    sta StringList+1
.if VERSION < 120
    lda XBytes+NewSeg+1
    sta XBytes+ProcedureDictionary+1
.endif
    lda NewSeg
    sta ProcedureDictionary
    lda NewSeg+1
    sta ProcedureDictionary+1

    ; Overflow when the frame goes below the heap's top.
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs GoBack
    jmp ExecutionError::StackOverflow

    ; Return past the caller's JSR.
    GoBack:
    inc ReturnAddress
    bne Return
    inc ReturnAddress+1
    Return:
    jmp (ReturnAddress)
.endproc

; Pcodes: the procedure calls and returns.
.scope Pcodes continued

;; <CIP at Pcodes::CallIntermediateProcedure>: calls an intermediate procedure, whose static link is the frame of the
;; latest active procedure one lexical level out.
;; Also: CIP (A3PTRM, UCSD20)
.proc CallIntermediateProcedure

    ;; The lexical level of the procedure whose frame the static link must be.
    OuterLevel = Result + 4

    ;; A frame on the way back through the dynamic links, whose <JumpTable> and dynamic link are its caller's.
    CallerFrame = Work2

    ;; The <JumpTable> of <CallerFrame>'s caller.
    CallerJtab = Work4

    ; Find the procedure and build its frame.
    ldy #1
    lda (InstructionPointer),y
    sta ProcedureNumber
    jsr FindProcedure

    ;; Where <Pcodes::CallExternalProcedure> goes for a procedure above lexical level 0.
    ;; In: Procedure = the attributes, from <ATTR_DATA_SIZE>, LocalFrame = the new frame
    FindStaticLink:
    ldy #ATTR_LEXICAL_LEVEL - ATTR_DATA_SIZE
    lda (Procedure),y
    sta OuterLevel
    dec OuterLevel
    lda XBytes+LocalFrame+1
    sta XBytes+CallerFrame+1

    ; Go back from the new frame through the dynamic links.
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

    ; Is this frame's caller at the outer level?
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
    cmp OuterLevel
    bne NextFrame

    ; Then the caller's frame is the static link.
    ldy #MarkStack::DYNAMIC_LINK
    lda (CallerFrame),y
    ldy #MarkStack::STATIC_LINK
    sta (LocalFrame),y
    ldy #MarkStack::DYNAMIC_LINK + 1
    lda (CallerFrame),y
    ldy #MarkStack::STATIC_LINK + 1
    sta (LocalFrame),y
    jmp Fetch::Next
.endproc

;; <CLP at Pcodes::CallLocalProcedure>: calls a procedure local to the current one, whose static link is the caller's
;; frame.
;; Also: CLP (A3PTRM, UCSD20)
.proc CallLocalProcedure
    ; Find the procedure and build its frame.
    ldy #1
    lda (InstructionPointer),y
    sta ProcedureNumber
    jsr FindProcedure

    ; Its static link is its dynamic link.
    ldy #MarkStack::DYNAMIC_LINK
    lda (NewFrame),y
    ldy #MarkStack::STATIC_LINK
    sta (NewFrame),y
    ldy #MarkStack::DYNAMIC_LINK + 1
    lda (NewFrame),y
    ldy #MarkStack::STATIC_LINK + 1
    sta (NewFrame),y
    jmp Fetch::Next
.endproc

;; <CGP at Pcodes::CallGlobalProcedure>: calls a global procedure, whose static link is <GlobalFrame>.
;; Also: CGP (A3PTRM, UCSD20)
.proc CallGlobalProcedure
    ; Find the procedure and build its frame.
    ldy #1
    lda (InstructionPointer),y
    sta ProcedureNumber
    jsr FindProcedure

    ; Its static link is GlobalFrame.
    ldy #MarkStack::STATIC_LINK
    lda GlobalFrame
    sta (NewFrame),y
    lda GlobalFrame+1
    iny
    sta (NewFrame),y
    jmp Fetch::Next
.endproc

;; <CXP at Pcodes::CallExternalProcedure>: calls a procedure of another segment, loading the segment first unless it is
;; segment 0, the system's, which stays in memory. A procedure at lexical level 0 or below is called as
;; <CBP at Pcodes::CallBaseProcedure> calls one, and the others as <CIP at Pcodes::CallIntermediateProcedure> does.
;; Also: CXP (A3PTRM, UCSD20)
.proc CallExternalProcedure

    ;; The segment, for <LoadSegment> and <FindProcedureIn>.
    Segment = Work1

    ; The procedure and the segment.
    ldy #2
    lda (InstructionPointer),y
    sta ProcedureNumber
    ldy #1
    lda (InstructionPointer),y
    sta Segment
    beq StepIpc
    jsr LoadSegment

    ; Step InstructionPointer past the extra operand byte: FindProcedureIn steps it past the other two.
    StepIpc:
    inc InstructionPointer
    bne Find
    inc InstructionPointer+1
    Find:
    jsr FindProcedureIn

    ; Which call is it?
    ldy #ATTR_LEXICAL_LEVEL - ATTR_DATA_SIZE
    lda (Procedure),y
    beq Pcodes::CallBaseProcedure::NewBase
    bmi Pcodes::CallBaseProcedure::NewBase
    jmp Pcodes::CallIntermediateProcedure::FindStaticLink
.endproc

;; <CBP at Pcodes::CallBaseProcedure>: calls a base procedure, an outer block, which becomes <GlobalFrame>. The old
;; <GlobalFrame> is pushed before the frame keeps the stack pointer, so <RBP at Pcodes::ReturnFromBaseProcedure> finds
;; it on top once it puts the stack back.
;; Also: CBP (A3PTRM, UCSD20)
.proc CallBaseProcedure
    ; Find the procedure and build its frame.
    ldy #1
    lda (InstructionPointer),y
    sta ProcedureNumber
    jsr FindProcedure

    ;; Where <Pcodes::CallExternalProcedure> goes for a procedure at lexical level 0 or below.
    ;; In: NewFrame = the new frame
    NewBase:
    ; Push the old GlobalFrame, and keep the stack pointer that leaves.
    lda GlobalFrame+1
    pha
    lda GlobalFrame
    pha
    tsx
    txa
    ldy #MarkStack::STACK_POINTER
    sta (NewFrame),y

    ; Its static link is the old base procedure's.
    ldy #MarkStack::STATIC_LINK
    lda (GlobalFrame),y
    sta (NewFrame),y
    iny
    lda (GlobalFrame),y
    sta (NewFrame),y

    ; It becomes GlobalFrame.
    lda NewFrame
    sta GlobalFrame
    lda NewFrame+1
    sta GlobalFrame+1
    jmp Fetch::Next
.endproc

;; <RBP at Pcodes::ReturnFromBaseProcedure>: returns from a base procedure, giving back the old <GlobalFrame> that
;; <CBP at Pcodes::CallBaseProcedure> pushed, and then as <RNP at Pcodes::ReturnFromProcedure> does.
;; Also: RBP (A3PTRM, UCSD20)
.proc ReturnFromBaseProcedure
    ; Put the stack back, and pull the old GlobalFrame.
    ldy #MarkStack::STACK_POINTER
    lda (LocalFrame),y
    tax
    txs
    pla
    sta GlobalFrame
    pla
    sta GlobalFrame+1
    jmp ReturnFromProcedure::RestoreStack
.endproc

;; <RNP at Pcodes::ReturnFromProcedure>: returns from a procedure, pushing as many words of its result as the operand
;; says, and giving back its segment when the caller's differs.
;; Also: RNP (A3PTRM, UCSD20)
.proc ReturnFromProcedure

    ;; The words below the frame, which keep the caller's <StringList> and <ProgramStackTop>.
    BelowFrame = Pointer

    ;; The caller's <ProcedureDictionary>, from the frame.
    CallerSeg = Pointer

    ; Put the stack back as the call left it.
    ldy #MarkStack::STACK_POINTER
    lda (LocalFrame),y
    tax
    txs

    ;; Where <RBP at Pcodes::ReturnFromBaseProcedure> comes in: takes the caller's <StringList> and <ProgramStackTop>
    ;; back.
    RestoreStack:
    lda XBytes+LocalFrame+1
    sta XBytes+BelowFrame+1
    lda LocalFrame
    sec
    sbc #FRAME_BELOW
    sta BelowFrame
    lda LocalFrame+1
    sbc #0
    sta BelowFrame+1
    ldy #0
    lda (BelowFrame),y
    sta StringList
    iny
    lda (BelowFrame),y
    sta StringList+1
    iny
    lda (BelowFrame),y
    sta ProgramStackTop
    iny
    lda (BelowFrame),y
    sta ProgramStackTop+1

    ; Push the result's words, the first of the locals, from the last byte down.
    ldy #1
    lda (InstructionPointer),y
.if VERSION >= 120
    beq CheckSegment
.endif
    asl a
    clc
    adc #.sizeof(MarkStack) - 1
    tay
.if VERSION >= 120
    PushWord:
    lda (LocalFrame),y
    pha
    dey
    lda (LocalFrame),y
    pha
    dey
    cpy #.sizeof(MarkStack) - 1
    bne PushWord

    ; Is the caller's segment the same?
    CheckSegment:
    ldy #MarkStack::PROCEDURE_DICTIONARY
    lda (LocalFrame),y
    cmp ProcedureDictionary
    bne ReleaseSegment
    iny
    lda (LocalFrame),y
    cmp ProcedureDictionary+1
    bne ReleaseSegment
    ldy #MarkStack::INSTRUCTION_X_BYTE
    lda (LocalFrame),y
    cmp XBytes+ProcedureDictionary+1
    beq RestoreCaller

    ; No: give this one's back, and make the caller's current.
    ReleaseSegment:
    ldy #SEG_SEGMENT_NUMBER
    lda (ProcedureDictionary),y
    jsr ReleaseSegmentUse
    ldy #MarkStack::PROCEDURE_DICTIONARY
    lda (LocalFrame),y
    sta ProcedureDictionary
    iny
    lda (LocalFrame),y
    sta ProcedureDictionary+1
    ldy #MarkStack::INSTRUCTION_X_BYTE
    lda (LocalFrame),y
    sta XBytes+ProcedureDictionary+1
    sta XBytes+JumpTable+1
    sta XBytes+InstructionPointer+1
.else
    PushByte:
    cpy #.sizeof(MarkStack) - 1
    beq CheckSegment
    lda (LocalFrame),y
    pha
    dey
    jmp PushByte

    ; Is the caller's segment the same?
    CheckSegment:
    ldy #MarkStack::INSTRUCTION_X_BYTE
    lda (LocalFrame),y
    sta XBytes+CallerSeg+1
    ldy #MarkStack::PROCEDURE_DICTIONARY
    lda (LocalFrame),y
    sta CallerSeg
    iny
    lda (LocalFrame),y
    sta CallerSeg+1
    ldy #SEG_SEGMENT_NUMBER
    lda (ProcedureDictionary),y
    cmp (CallerSeg),y
    beq RestoreCaller

    ; No: give this one's back, and make the caller's current.
    jsr ReleaseSegmentUse
    lda XBytes+CallerSeg+1
    sta XBytes+ProcedureDictionary+1
    lda CallerSeg
    sta ProcedureDictionary
    lda CallerSeg+1
    sta ProcedureDictionary+1
.endif

    ; Make the caller current again.
    RestoreCaller:
.if VERSION < 120
    lda XBytes+ProcedureDictionary+1
    sta XBytes+JumpTable+1
.endif
    ldy #MarkStack::JUMP_TABLE
    lda (LocalFrame),y
    sta JumpTable
    iny
    lda (LocalFrame),y
    sta JumpTable+1
.if VERSION < 120
    lda XBytes+ProcedureDictionary+1
    sta XBytes+InstructionPointer+1
.endif
    ldy #MarkStack::INSTRUCTION_POINTER
    lda (LocalFrame),y
    sta InstructionPointer
    iny
    lda (LocalFrame),y
    sta InstructionPointer+1
    ldy #MarkStack::DYNAMIC_LINK + 1
    lda (LocalFrame),y
    tax
    dey
    lda (LocalFrame),y
    sta LocalFrame
    stx LocalFrame+1
    jmp Fetch::Next
.endproc
.endscope
