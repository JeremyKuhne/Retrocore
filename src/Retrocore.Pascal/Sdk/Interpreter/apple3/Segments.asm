; retrocore: style=strict
;; Segments: reading them in, relocating their assembled procedures, counting their uses, and giving them back.
;;
;; A code segment goes in a SOS memory segment of its own when there is room for one, or else below <ProgramStackTop>.
;; An assembled procedure runs with its bank switched in, so a segment that has one can't cross from a bank to the
;; next.

; Assembled procedures.

;; Where an assembled procedure's attributes, at these offsets from its <JumpTable> as <ATTR_ENTER> is, start its
;; relocation lists: the first list's count word, where a p-code procedure keeps <ATTR_EXIT>.
ATTR_RELOCATION = -4

; Procedure dictionaries.

;; Where a segment's procedure dictionary, at its last word, keeps how many procedures the segment has, a byte.
SEG_PROCEDURE_COUNT = 1

; SOS.

;; The SOS segment identification for segment 0's memory. Each segment has its own, by number, from this up.
SEGMENT_ID = $20

;; Follows a self-relative pointer: a word that holds how far below itself the address it means is.
;; In: Dictionary = the word's address
;; Out: Procedure = the address it means, Y = 1
;; Keeps: X
.proc FollowSelfRelative
    lda XBytes+Dictionary+1
    sta XBytes+Procedure+1
    ldy #0
    sec
    lda Dictionary
    sbc (Dictionary),y
    sta Procedure
    lda Dictionary+1
    iny
    sbc (Dictionary),y
    sta Procedure+1
    rts
.endproc

;; Relocates the words one of an assembled procedure's relocation lists names, by adding <Relocate::Amount> to each.
;;
;; A list is a count word, then that many self-relative pointers to the words, going down.
;; In: Procedure = the list's count word, Relocate::Amount = what to add
;; Out: Procedure = the word below the list, the next list's count
.proc Relocate

    ;; What <Relocate> adds to each word.
    Amount = Work2

    ;; The count's high byte, counted down.
    CountHigh = Result + 4

    ;; The word being relocated.
    Word = Pointer

    ; The count: its low byte in X, plus 1 for the DEX that ends each pass.
    ldy #0
    lda (Procedure),y
    tax
    inx
    iny
    lda (Procedure),y
    sta CountHigh
    lda XBytes+Procedure+1
    sta XBytes+Word+1
    jmp NextEntry

    ; Follow the entry to its word, and add Amount.
    RelocateWord:
    ldy #0
    sec
    lda Procedure
    sbc (Procedure),y
    sta Word
    iny
    lda Procedure+1
    sbc (Procedure),y
    sta Word+1
    clc
    dey
    lda (Word),y
    adc Amount
    sta (Word),y
    iny
    lda (Word),y
    adc Amount+1
    sta (Word),y

    ; Down to the next entry, while the count lasts.
    NextEntry:
    lda Procedure
    sec
    sbc #2
    sta Procedure
    bcs CountEntry
    dec Procedure+1
    CountEntry:
    dex
    bne RelocateWord
    dec CountHigh
    bpl RelocateWord
    rts
.endproc

.if VERSION < 100
; What ReadSegment writes at the bottom of the screen, before it waits for Return and tries again. The first three ask
; for the disk with a file of <SegmentFileNames>.

;; Asks for the disk with SYSTEM.PASCAL.
PutSystemDiskMessage:
    .byte PutSystemDiskMessageEnd - * - 1
    .byte SCREEN_MOVE_CURSOR, 0, 23, ASCII_CR, ASCII_LF, Ascii::BEL
    .byte "Put Pascal system disk in built-in drive.  Press RETURN.", ASCII_CR, ASCII_LF

;; The end of <PutSystemDiskMessage>.
PutSystemDiskMessageEnd:

;; Asks for the disk with the program.
PutProgramDiskMessage:
    .byte PutProgramDiskMessageEnd - * - 1
    .byte SCREEN_MOVE_CURSOR, 0, 23, ASCII_CR, ASCII_LF, Ascii::BEL
    .byte "Put disk containing executing program in original drive.  Press RETURN.", ASCII_CR, ASCII_LF

;; The end of <PutProgramDiskMessage>.
PutProgramDiskMessageEnd:

;; Asks for the disk with SYSTEM.LIBRARY.
PutLibraryDiskMessage:
    .byte PutLibraryDiskMessageEnd - * - 1
    .byte SCREEN_MOVE_CURSOR, 0, 23, ASCII_CR, ASCII_LF, Ascii::BEL
    .byte "Put library disk in built-in drive.  Press RETURN.", ASCII_CR, ASCII_LF

;; The end of <PutLibraryDiskMessage>.
PutLibraryDiskMessageEnd:

;; Says that SOS could not move in the file, read it or close it, or that a disk read failed.
LoadFailedMessage:
    .byte LoadFailedMessageEnd - * - 1
    .byte SCREEN_MOVE_CURSOR, 0, 23, ASCII_CR, ASCII_LF, Ascii::BEL
    .byte "Failure during attempt to load code.  Press RETURN to try again.", ASCII_CR, ASCII_LF

;; The end of <LoadFailedMessage>.
LoadFailedMessageEnd:

;; The message that asks for each of <SegmentFileNames>, a word a file. File 1's is the first.
PutDiskMessages = * - 2
    .word PutSystemDiskMessage
    .word PutProgramDiskMessage
    .word PutLibraryDiskMessage

;; The address of <LoadFailedMessage>.
LoadFailedMessageAddress:
    .word LoadFailedMessage

;; Shows <LoadFailedMessage>, and waits for Return.
.macro ShowLoadFailed
    lda LoadFailedMessageAddress+1
    pha
    lda LoadFailedMessageAddress
    pha
    jsr ShowMessage
.endmacro
.endif

;; Reads a segment's code, as its <SyscomRecord::SEGMENT_TABLE> entry places it, into memory of its own from SOS, or
;; else into memory taken below <ProgramStackTop>.
;;
;; It is read from SYSTEM.PASCAL or another open SOS file, or from a disk drive through <DiskReadToBank>. Before 1.0 the
;; file is one of `SegmentFileNames`, which it opens and closes itself. When the
;; memory runs on into the next bank and the segment has an assembled procedure, it gives the memory back and reads the
;; segment again into memory that does not. A read error is a system I/O error, and gives
;; the segment's use back, except segment 0's; before 1.0 it says so, waits for Return and tries again.
;; In: A = the segment, LoadSegment::TableEntry = its entry, LoadSegment::Index = the segment times 2
;; Out: Dictionary = the segment's last word, ReadSegment::Address = where it starts
.proc ReadSegment

    ;; The segment.
    Segment = $A9

    ;; Where its code goes.
    Address = $AF

    ;; Its size.
    Size = $B1

    ;; Where it ends.
    End = $B3

    ;; The high byte of <ProgramStackTop> before the segment went below it.
    OldTopHigh = $B8

    ;; Not 0 for the second time, when the memory must be all in one bank.
    InOneBank = $BF

    ;; How many banks the memory is in, 1 or 2.
    Banks = $C0

    ;; <Dictionary>, kept while the procedures are looked at.
    SavedDictionary = $C1

    sta Segment
    lda #0
    sta InOneBank

    ; Work out its size, in pages for SOS. No segment has 128 of them.
    PlaceSegment:
    ldy #SegmentEntry::SIZE
    lda (LoadSegment::TableEntry),y
    sta Size
    iny
    lda (LoadSegment::TableEntry),y
    sta Size+1
    sta CallParameter+2
    lda Size
    beq CheckPages
    inc CallParameter+2
    CheckPages:
    lda CallParameter+2
    bpl FindMemory
    jmp ExecutionError::StackOverflow

    ; Ask SOS for them: in one bank for the second time, or else in two at the most.
    FindMemory:
    lda #6
    sta CallParameters
    lda InOneBank
    bne OneBank
    lda #1
    bpl SetMode
    OneBank:
    lda #0
    SetMode:
    sta CallParameter
    lda Segment
    clc
    adc #SEGMENT_ID
    sta CallParameter+1
    lda #0
    sta CallParameter+3
    SosCall SOS_FIND_SEGMENT, CallParameters
    beq HasMemory
    jmp UseStack

    ; It starts at CallParameter+4 and ends at CallParameter+6, a bank and a page each.
    HasMemory:
    lda CallParameter+4
    cmp CallParameter+6
    bne TwoBanks
    lda #1
    bpl SetBanks
    TwoBanks:
    lda #2
    SetBanks:
    sta Banks
    lda CallParameter+4
    sta XBytes+Address+1
    lda CallParameter+5
    sec
    sbc #BANK_PAGE
    sta Address+1
    lda #0
    sta Address

    ; A pointer does not reach the first page of a bank as page 0: go through the bank before, where it is page $80.
    ; Bank 0 has none before it.
    lda CallParameter+5
    cmp #BANK_PAGE
    bne SetXByte
    dec XBytes+Address+1
    bmi GiveBack
    lda #$80
    sta Address+1
    SetXByte:
    lda XBytes+Address+1
    ora #$80
    sta XBytes+Address+1
    lda CallParameter+8
    ldy Segment
    sta SegmentSosNumbers,y
    jmp RecordPlace

    ; Give the memory back.
    GiveBack:
    lda #1
    sta CallParameters
    lda CallParameter+8
    sta CallParameter
    SosCall SOS_RELEASE_SEGMENT, CallParameters

    ; Take memory below ProgramStackTop instead.
    UseStack:
    lda XBytes+DataBase+1
    sta XBytes+Address+1
    lda ProgramStackTop
    sec
    sbc Size
    sta ProgramStackTop
    lda ProgramStackTop+1
    sta OldTopHigh
    sbc Size+1
    sta ProgramStackTop+1
.if VERSION >= 100
    bcs CountBanks
    jmp ExecutionError::StackOverflow
.endif

    ; It is in two banks when it runs from below $8000 to above.
    CountBanks:
    eor OldTopHigh
    bmi StackTwoBanks
    lda #1
    bpl SetStackBanks
    StackTwoBanks:
    lda #2
    SetStackBanks:
    sta Banks

    ; For the second time, have it end at $8000 then.
    lda InOneBank
    beq CheckHeap
    lda Banks
    cmp #1
    beq CheckHeap
    lda #0
    sec
    sbc Size
    sta ProgramStackTop
    lda #$80
    sbc Size+1
    sta ProgramStackTop+1
.if VERSION >= 100
    bcs CheckHeap
    jmp ExecutionError::StackOverflow
.endif

    ; It must not go below the heap's top. From 1.0 the heap's directory is given back to make room; before, that is a
    ; stack overflow all the same.
    CheckHeap:
.if VERSION >= 100
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs HasRoom
    jsr FreeDirectory
.endif
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs HasRoom
    jmp ExecutionError::StackOverflow
    HasRoom:
    lda ProgramStackTop
    sta Address
    lda ProgramStackTop+1
    sta Address+1
    ldy Segment
    lda DataSegment
    sta SegmentSosNumbers,y

    ; Record where it is: its last word, for Dictionary.
    RecordPlace:
    lda XBytes+Address+1
    sta XBytes+Dictionary+1
    ldy Segment
    sta SegmentXBytes,y
    lda Address
    clc
    adc Size
    sta End
    lda Address+1
    adc Size+1
    sta End+1
    ldy LoadSegment::Index
    lda End
    sec
    sbc #2
    sta Dictionary
    sta SegmentAddresses,y
    lda End+1
    sbc #0
    sta Dictionary+1
    sta SegmentAddresses+1,y

    ; Is it in a SOS file?
    ldy #SegmentEntry::IS_FILE
    lda (LoadSegment::TableEntry),y
    and #1
    bne ReadFile

    ; No, on a disk drive. Push the read's arguments, the last first: the buffer's X-byte, the drive, the buffer, the
    ; count of bytes and the block.
    ReadDisk:
    lda XBytes+Address+1
    pha
    ldy #SegmentEntry::UNIT
    lda (LoadSegment::TableEntry),y
    tay
    lda UnitDrives,y
    pha
    lda Address+1
    pha
    lda Address
    pha
    lda Size+1
    pha
    lda Size
    pha
    ldy #SegmentEntry::BLOCK + 1
    lda (LoadSegment::TableEntry),y
    pha
    dey
    lda (LoadSegment::TableEntry),y
    pha
    jsr Bios::DiskReadToBank
    cpx #IO_OK
    beq DiskDone
.if VERSION >= 100
    jmp ReadFailed
.else
    ShowLoadFailed
    jmp ReadDisk
.endif
    DiskDone:
    jmp CheckBanks

.if VERSION < 100
    ; Open the file, asking for its disk until it is there, as Initialize opens SYSTEM.PASCAL.
    ReadFile:
    lda #4
    sta CallParameters
    ldy #SegmentEntry::UNIT
    lda (LoadSegment::TableEntry),y
    asl a
    tax
    lda SegmentFileNames,x
    sta CallParameter
    lda SegmentFileNames+1,x
    sta CallParameter+1
    lda OpenOptionsAddress
    sta CallParameter+3
    lda OpenOptionsAddress+1
    sta CallParameter+4
    lda #4
    sta CallParameter+5
    lda #ACCESS_READ
    sta OpenOptions
    lda #BUFFER_PAGES
    sta OpenOptions+1
    lda BufferPointerAddress
    sta OpenOptions+2
    lda BufferPointerAddress+1
    sta OpenOptions+3
    OpenFile:
    SosCall SOS_OPEN, CallParameters
    beq FindBlock
    ldy #SegmentEntry::UNIT
    lda (LoadSegment::TableEntry),y
    asl a
    tax
    lda PutDiskMessages+1,x
    pha
    lda PutDiskMessages,x
    pha
    jsr ShowMessage
    jmp OpenFile

    ; Move to its block in the file.
    FindBlock:
    lda #3
    sta CallParameters
    lda CallParameter+2
    sta CallParameter
    lda #0
    sta CallParameter+1
    sta CallParameter+2
    sta CallParameter+5
.else
    ; Move to its block in the file, and read it.
    ReadFile:
    ldy #SegmentEntry::UNIT
    lda (LoadSegment::TableEntry),y
    sta CallParameter
    lda #3
    sta CallParameters
    lda #0
    sta CallParameter+1
    sta CallParameter+2
    sta CallParameter+5
.endif
    ldy #SegmentEntry::BLOCK
    lda (LoadSegment::TableEntry),y
    asl a
    sta CallParameter+3
    iny
    lda (LoadSegment::TableEntry),y
    rol a
    sta CallParameter+4
    rol CallParameter+5
.if VERSION >= 100
    SosCall SOS_SET_MARK, CallParameters
    bne ReadFailed
.else
    SetMark:
    SosCall SOS_SET_MARK, CallParameters
    beq ReadFromFile
    ShowLoadFailed
    jmp SetMark

    ; Read it.
    ReadFromFile:
.endif
    lda #4
    sta CallParameters
    lda SegmentPointerAddress
    sta CallParameter+1
    lda SegmentPointerAddress+1
    sta CallParameter+2
    lda Size
    sta CallParameter+3
    lda Size+1
    sta CallParameter+4
.if VERSION < 100
    ReadCode:
    SosCall SOS_READ, CallParameters
    beq CloseFile
    ShowLoadFailed
    jmp ReadCode

    ; Close the file, whose number is still the first parameter.
    CloseFile:
    lda #1
    sta CallParameters
    CloseAgain:
    SosCall SOS_CLOSE, CallParameters
    beq CheckBanks
    ShowLoadFailed
    jmp CloseAgain
.else
    SosCall SOS_READ, CallParameters
    beq CheckBanks

    ; Give the use and the memory below ProgramStackTop back, but for segment 0's.
    ReadFailed:
    ldx LoadSegment::Index
    beq ReportFailed
    lda #0
    sta SegmentUses,x
    sta SegmentUses+1,x
    lda SegmentKp,x
    sta ProgramStackTop
    lda SegmentKp+1,x
    sta ProgramStackTop+1
    ReportFailed:
    jmp ExecutionError::SystemIo
.endif

    ; Done, unless the memory is in two banks.
    CheckBanks:
    lda InOneBank
    beq CheckTwoBanks
    rts

    CheckTwoBanks:
    lda Banks
    cmp #1
    bne FindAssembled
    rts

    ; Is there an assembled procedure, numbered 0?
    FindAssembled:
    lda Dictionary
    sta SavedDictionary
    lda Dictionary+1
    sta SavedDictionary+1
    lda XBytes+Dictionary+1
    sta XBytes+SavedDictionary+1
    ldy #SEG_PROCEDURE_COUNT
    lda (Dictionary),y
    tax
    NextProcedure:
    lda Dictionary
    sec
    sbc #2
    sta Dictionary
    bcs CheckProcedure
    dec Dictionary+1
    CheckProcedure:
    jsr FollowSelfRelative
    ldy #ATTR_PROCEDURE_NUMBER
    lda (Procedure),y
    beq ReadAgain
    dex
    bne NextProcedure

    ; No: it can stay.
    lda SavedDictionary
    sta Dictionary
    lda SavedDictionary+1
    sta Dictionary+1
    lda XBytes+SavedDictionary+1
    sta XBytes+Dictionary+1
    rts

    ; Yes: give the memory back, and read it again.
    ReadAgain:
    lda #1
    sta InOneBank
    ldy Segment
    lda SegmentSosNumbers,y
    cmp DataSegment
    beq GiveStackBack
    sta CallParameter
    lda #1
    sta CallParameters
    SosCall SOS_RELEASE_SEGMENT, CallParameters
    jmp PlaceSegment
    GiveStackBack:
    ldy LoadSegment::Index
    lda SegmentKp,y
    sta ProgramStackTop
    lda SegmentKp+1,y
    sta ProgramStackTop+1
    jmp PlaceSegment
.endproc

;; Counts a use of a segment, reading it in when it had none and relocating its assembled procedures.
;;
;; A data segment, with no block on disk, is given its size below <ProgramStackTop>. A code segment's assembled
;; procedures have four relocation lists, below their enter words: words relocated by the globals (the data segment the
;; procedure's <ATTR_LEXICAL_LEVEL> byte names, or else the globals' frame), by the segment's address, by the
;; procedure's own, and by <InterpAddress>, for .INTERP.
;; In: A = the segment
;; Out: LoadSegment::Segment = the segment, where <FindProcedureIn> takes it
.proc LoadSegment

    ;; The segment.
    Segment = Work1

    ;; The segment times 2, its place in the tables of words.
    Index = $AA

    ;; The segment times 6, its place in SYSCOM's segment table.
    TableOffset = $AB

    ;; The address of its <SegmentEntry>.
    TableEntry = $AD

    ;; The dictionary word being worked on, from the segment's last word down.
    DictionaryWord = Dictionary

    ;; Where the globals are: the frame a call to the segment's outer block will build, or else <GlobalFrame>.
    Globals = Work4

    ;; Where the assembled procedure being relocated starts.
    ProcedureStart = Work3

    ;; The procedures still to look at.
    ProceduresLeft = Buffer

    ; Is it in memory already?
    sta Segment
    asl a
    sta Index
    tay
    lda SegmentUses,y
    bne CountUse
    lda SegmentUses+1,y
    beq Load
    CountUse:
    tya
    tax
    inc SegmentUses,x
    bne Counted
    inc SegmentUses+1,x
    Counted:
    rts

    ; Keep ProgramStackTop for ReleaseSegmentUse, and count the use.
    Load:
    lda ProgramStackTop
    sta SegmentKp,y
    lda ProgramStackTop+1
    sta SegmentKp+1,y
    lda #1
    sta SegmentUses,y

    ; Find its entry in SYSCOM's segment table.
    tya
    clc
    adc Segment
    sta TableOffset
    lda #0
    sta TableOffset+1
    asl TableOffset
    rol TableOffset+1
    lda SyscomPointer
    clc
    adc SegmentTableOffset
    sta TableEntry
    lda SyscomPointer+1
    adc SegmentTableOffset+1
    sta TableEntry+1
    lda TableEntry
    clc
    adc TableOffset
    sta TableEntry
    lda TableEntry+1
    adc TableOffset+1
    sta TableEntry+1
    lda XBytes+SyscomPointer+1
    sta XBytes+TableEntry+1

    ; A block other than 0 means a code segment.
    ldy #SegmentEntry::BLOCK
    lda (TableEntry),y
    bne ReadCode
    iny
    lda (TableEntry),y
    bne ReadCode

    ; A data segment: take its size below ProgramStackTop, clear of the heap. From 1.0 the heap's directory is
    ; given back to make room.
    ldy #SegmentEntry::SIZE
    sec
    lda ProgramStackTop
    sbc (TableEntry),y
    sta ProgramStackTop
    lda ProgramStackTop+1
    iny
    sbc (TableEntry),y
    sta ProgramStackTop+1
.if VERSION >= 100
    bcs CheckHeap
    jmp ExecutionError::StackOverflow
    CheckHeap:
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs RecordData
    jsr FreeDirectory
.endif
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs RecordData
    jmp ExecutionError::StackOverflow

    ; Record where it is: the word before its first.
    RecordData:
    ldy Index
    lda ProgramStackTop
    sec
    sbc #2
    sta SegmentAddresses,y
    lda ProgramStackTop+1
    sbc #0
    sta SegmentAddresses+1,y
    ldy Segment
    lda XBytes+DataBase+1
    sta SegmentXBytes,y
    lda DataSegment
    sta SegmentSosNumbers,y
    rts

    ; A code segment: read it.
    ReadCode:
    lda Segment
    jsr ReadSegment

    ; How many procedures, and down to procedure 1's word.
    ldy #SEG_PROCEDURE_COUNT
    lda (DictionaryWord),y
    sta ProceduresLeft
    lda DictionaryWord
    sec
    sbc #2
    sta DictionaryWord
    bcs FindGlobals
    dec DictionaryWord+1

    ; When procedure 1 is at lexical level 0, the segment's outer block, the globals will be the frame a call to it
    ; builds below ProgramStackTop, as FindProcedure places it. Otherwise they are GlobalFrame's.
    FindGlobals:
    jsr FollowSelfRelative
    ldy #ATTR_LEXICAL_LEVEL
    lda (Procedure),y
    cmp #1
    bcs UseBase
    lda Procedure
    sec
    sbc #ATTR_PROCEDURE_NUMBER - ATTR_DATA_SIZE
    sta Procedure
    bcs BelowData
    dec Procedure+1
    BelowData:
    sec
    ldy #0
    lda ProgramStackTop
    sbc (Procedure),y
    sta Globals
    iny
    lda ProgramStackTop+1
    sbc (Procedure),y
    sta Globals+1
    iny
    sec
    lda Globals
    sbc (Procedure),y
    sta Globals
    bcs BelowParameters
    dec Globals+1
    BelowParameters:
    lda Globals
    sec
    sbc #.sizeof(MarkStack)
    sta Globals
    bcs NextProcedure
    dec Globals+1
    NextProcedure:
    jmp Procedures
    UseBase:
    lda GlobalFrame
    sta Globals
    lda GlobalFrame+1
    sta Globals+1

    ; Each procedure: only an assembled one, numbered 0, is relocated.
    Procedures:
    jsr FollowSelfRelative
    ldy #ATTR_PROCEDURE_NUMBER
    lda (Procedure),y
    bne Relocated

    ; Where it starts, from its enter word.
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
    sta ProcedureStart
    iny
    lda Procedure+1
    sbc (Procedure),y
    sta ProcedureStart+1

    ; Down to the first list.
    lda Procedure
    sec
    sbc #ATTR_ENTER - ATTR_RELOCATION
    sta Procedure
    bcs FindDataSegment
    dec Procedure+1

    ; The globals: a data segment's, 2 bytes past the address its SegmentAddresses entry holds, when the procedure names
    ; one.
    FindDataSegment:
    ldy #ATTR_LEXICAL_LEVEL - ATTR_RELOCATION
    lda (Procedure),y
    beq FrameGlobals
    asl a
    tay
    lda SegmentAddresses,y
    clc
    adc #2
    sta Relocate::Amount
    lda SegmentAddresses+1,y
    adc #0
    sta Relocate::Amount+1
    jmp RelocateGlobals
    FrameGlobals:
    lda Globals
    sta Relocate::Amount
    lda Globals+1
    sta Relocate::Amount+1
    RelocateGlobals:
    jsr Relocate

    ; The segment, where it is once its bank is switched in.
    lda ReadSegment::Address
    sta Relocate::Amount
    lda ReadSegment::Address+1
    and #$7F
    clc
    adc #BANK_PAGE
    sta Relocate::Amount+1
    jsr Relocate

    ; The procedure.
    lda ProcedureStart
    sta Relocate::Amount
    lda ProcedureStart+1
    and #$7F
    clc
    adc #BANK_PAGE
    sta Relocate::Amount+1
    jsr Relocate

    ; .INTERP.
    lda InterpAddress
    sta Relocate::Amount
    lda InterpAddress+1
    sta Relocate::Amount+1
    jsr Relocate

    ; Down to the next procedure's word.
    Relocated:
    lda DictionaryWord
    sec
    sbc #2
    sta DictionaryWord
    bcs CountProcedure
    dec DictionaryWord+1
    CountProcedure:
    dec ProceduresLeft
    beq Done
    jmp Procedures
    Done:
    rts
.endproc

;; Gives back a use of a segment: when its uses fall to 0, <ProgramStackTop> goes back to where it was before the
;; segment was read, and any memory of its own goes back to SOS. Segment 0, the system's, is never given back.
;; In: A = the segment
.proc ReleaseSegmentUse
    tay
    asl a
    tax
    beq Done

    ; Count the use down.
    sec
    lda SegmentUses,x
    sbc #1
    sta SegmentUses,x
    bcs CheckUnused
    dec SegmentUses+1,x
    rts

    ; None left? Give the memory back.
    CheckUnused:
    bne Done
    lda SegmentUses+1,x
    bne Done
    lda SegmentKp,x
    sta ProgramStackTop
    lda SegmentKp+1,x
    sta ProgramStackTop+1

    ; It has memory of its own: give that back to SOS.
    lda SegmentSosNumbers,y
    cmp DataSegment
    beq Done
    sta CallParameter
    lda #1
    sta CallParameters
    SosCall SOS_RELEASE_SEGMENT, CallParameters

    Done:
    rts
.endproc

; StandardProcedures: GetSegment and ReleaseSegment.
.scope StandardProcedures continued

;; <GSEG at StandardProcedures::GetSegment>: counts a use of the segment on the stack, reading it in if need be.
;; Also: GETSEG (UCSD20)
.proc GetSegment
    pla
    tax
    pla
    txa
    jsr LoadSegment
    jmp Fetch::Skip2
.endproc

;; <RSEG at StandardProcedures::ReleaseSegment>: gives back a use of the segment on the stack.
;; Also: RELSEG (UCSD20)
.proc ReleaseSegment
    pla
    tax
    pla
    txa
    jsr ReleaseSegmentUse
    jmp Fetch::Skip2
.endproc
.endscope
