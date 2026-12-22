; retrocore: style=strict
;; Unit I/O: messages, the standard procedures UNITREAD, UNITWRITE, UNITCLEAR, UNITSTATUS, UNITBUSY and UNITWAIT,
;; IORESULT and the I/O check, and the character units' reading and writing.
;;
;; A unit is a disk, which <UnitDrives> gives the drive of; a character unit, whose routines <UnitWriters> and
;; <UnitReaders> give; or, from <ATTACHED_UNIT> up, an attached one, which the BIOS reads and writes itself.

; Characters.

;; A DLE's count byte is this plus the number of blanks.
DLE_BIAS = $20

;; One entry of <UnitWriters>: the routine that writes a character to a character unit.
;; Parameters:
;;   unit = the unit; the entries go in unit order
;;   routine = the routine, or 0 when the unit cannot write a character
.macro UnitWriter unit, routine
    .assert * = UnitWriters + 2 * unit, "UnitWriters' entries are in unit order."
    .word routine
.endmacro

;; One entry of <UnitReaders>: the BIOS routine that reads a character from a character unit.
;; Parameters:
;;   unit = the unit; the entries go in unit order
;;   routine = the routine, or 0 when the unit cannot read a character
.macro UnitReader unit, routine
    .assert * = UnitReaders + 2 * unit, "UnitReaders' entries are in unit order."
    .word routine
.endmacro

;; Writes a message on the console without waiting for Return: see <ShowMessage>. Nothing calls it.
;; In: Stack = as for <ShowMessage>
ShowMessageOnly:
    ; LDX leaves Z set, so this always branches.
    ldx #0
    beq ShowMessage::Write

;; Writes a message on the console, and waits for Return.
;; In: Stack = under the return address: the address of the message, a length byte and then its characters, in the
;;   interpreter's bank
.proc ShowMessage

    ;; The return address.
    Caller = $B9

    ;; The message: its length, and then its characters.
    Message = $BB

    ;; The data's X-byte, put back at the end.
    SavedXByte = $BD

    ;; The message's length.
    Length = $BE

    ldx #1

    ;; Where <ShowMessageOnly> comes in.
    ;; In: X = 0 not to wait for Return
    Write:
    stx WaitsForReturn
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta Message
    pla
    sta Message+1

    ; ConsoleWrite finds the characters through the data's X-byte: have it reach the interpreter's bank.
    lda XBytes+DataBase+1
    sta SavedXByte
    lda #0
    sta XBytes+DataBase+1
    sta XBytes+Message+1

    ; Take the length off the front.
    ldy #0
    lda (Message),y
    sta Length
    inc Message
    bne Repeat
    inc Message+1

    ; Write it, and again for any key but Return.
    Repeat:
    lda Message+1
    pha
    lda Message
    pha
    lda #0
    pha
    lda Length
    pha
    jsr Bios::ConsoleWrite
    ldx WaitsForReturn
    beq Done
    jsr Bios::ConsoleRead
    cmp #ASCII_CR
    bne Repeat

    Done:
    lda SavedXByte
    sta XBytes+DataBase+1
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

    ; The address of ExecutionError::Interrupted, which nothing reads.
    .word ExecutionError::Interrupted

;; Each unit's drive, for the BIOS's disk routines, a byte a unit from unit 0; $FF for a unit that is not a disk.
UnitDrives:
    .byte $FF, $FF, $FF, $FF
    .assert * - UnitDrives = UNIT_BOOT_DISK, "The first drive is the boot disk's."
    .byte 0, 1
    .byte $FF, $FF, $FF
    .assert * - UnitDrives = UNIT_REMOTE_OUT + 1, "The other drives follow the remote line."
    .byte 2, 3, 4, 5

; Before 1.0 the graphics screen, the printer and unit 8 can only write, and unit 7 can only read.

; UnitDrives, UnitWriters and UnitReaders overlap: unit 0 has no slot of its own in the last two, whose first entry is
; unit 1's.

;; Each character unit's routine that writes a character, a word a unit, or 0 for none. Unit 1's is the first.
UnitWriters = * - 2
    UnitWriter UNIT_CONSOLE, UnitIo::BufferCharacter
    UnitWriter UNIT_SYSTERM, UnitIo::BufferCharacter
    UnitWriter UNIT_GRAPHICS, Bios::GraphicsWrite
    ; The disks are not character units.
    UnitWriter UNIT_BOOT_DISK, 0
    UnitWriter UNIT_SECOND_DISK, 0
    UnitWriter UNIT_PRINTER, Bios::PrinterWrite
.if VERSION >= 100
    UnitWriter UNIT_REMOTE_IN, Bios::RemoteWrite
.else
    UnitWriter UNIT_REMOTE_IN, 0
.endif
    UnitWriter UNIT_REMOTE_OUT, Bios::RemoteWrite
    .res 2 * (LAST_UNIT - UNIT_REMOTE_OUT)

;; Each character unit's BIOS routine that reads a character, a word a unit, or 0 for none. Unit 1's is the first.
UnitReaders = * - 2
    UnitReader UNIT_CONSOLE, Bios::ConsoleRead
    UnitReader UNIT_SYSTERM, Bios::ConsoleRead
.if VERSION >= 100
    UnitReader UNIT_GRAPHICS, Bios::GraphicsRead
.else
    UnitReader UNIT_GRAPHICS, 0
.endif
    ; The disks are not character units.
    UnitReader UNIT_BOOT_DISK, 0
    UnitReader UNIT_SECOND_DISK, 0
.if VERSION >= 100
    UnitReader UNIT_PRINTER, Bios::PrinterRead
.else
    UnitReader UNIT_PRINTER, 0
.endif
    UnitReader UNIT_REMOTE_IN, Bios::RemoteRead
.if VERSION >= 100
    UnitReader UNIT_REMOTE_OUT, Bios::RemoteRead
.else
    UnitReader UNIT_REMOTE_OUT, 0
.endif
    .res 2 * (LAST_UNIT - UNIT_REMOTE_OUT)

;; The unit calls' shared state and helpers, for <StandardProcedures>' unit calls and I/O results.
.scope UnitIo

;; What a UNITREAD or UNITWRITE does: 0 to read, or 1 to write.
IsWrite = Procedure

;; Not 0 when the control word has <CONTROL_KEEP_DLE>.
KeepsDle = Mark

;; Not 0 when the control word has <CONTROL_NO_LINE_FEED>.
NoLineFeed = Result

;; The control word.
;; Also: CONTROL (UCSD20IO)
Control = Work4

;; The call's unit number, its low byte.
;; Also: UNITNUMBER (UCSD20IO)
Unit = Result + 4

;; A UNITREAD or UNITWRITE's block number.
;; Also: LOGICALBLOCK (UCSD20IO)
Block = Pointer2

;; A UNITREAD or UNITWRITE's byte count, counted down.
;; Also: BYTESTOTRANSFER (UCSD20IO)
Count = ProcedureNumber

;; 0 when a character unit's read echoes what it reads, as <UNIT_CONSOLE>'s does, or 1.
NoEcho = Pointer

;; The character unit's BIOS routine that reads, from <UnitReaders>.
Reader = Work1

;; The character unit's routine that writes, from <UnitWriters>.
Writer = Work3

;; Where <BufferCharacter> puts the next character for the console, on the heap from <HeapTop> up.
BufferEnd = $AB

;; Checks a unit number: 1 to <LAST_UNIT>. A bad one ends the call, with <IO_BAD_UNIT>, and runs the next p-code.
;; In: A = the unit number
;; Keeps: A, X
.proc CheckUnit
    cmp #LAST_UNIT + 1
    bcs Bad
    cmp #1
    bcc Bad
    rts

    ; Record IO_BAD_UNIT, drop the return address, and end the call.
    Bad:
    lda #IO_BAD_UNIT
    ldy #SyscomRecord::IO_RESULT
    sta (SyscomPointer),y
    pla
    pla
    jmp Fetch::Skip2
.endproc
.endscope

; StandardProcedures: IoResult, IoCheck, UnitBusy, UnitWait, UnitClear, UnitRead and UnitWrite.
.scope StandardProcedures continued

;; <IOR at StandardProcedures::IoResult>, the standard procedure IORESULT: pushes the last I/O call's result.
;; Also: IORESULT (UCSD20, UCSD20IO)
.proc IoResult
    ldy #SyscomRecord::IO_RESULT + 1
    lda (SyscomPointer),y
    pha
    dey
    lda (SyscomPointer),y
    pha
    jmp Fetch::Skip2
.endproc

;; <IOC at StandardProcedures::IoCheck>, the I/O check the compiler puts after I/O: reports <ERROR_USER_IO> when the
;; last I/O call's result was not <IO_OK>.
;; Also: IOC (UCSD20)
.proc IoCheck
    ldy #SyscomRecord::IO_RESULT
    lda (SyscomPointer),y
    beq Done
    jmp ExecutionError::UserIo
    Done:
    jmp Fetch::Skip2
.endproc

;; <UBUSY at StandardProcedures::UnitBusy>, the standard procedure UNITBUSY: pops a unit number, checks it, and pushes
;; FALSE, as no unit is ever busy. An attached unit is <IO_BAD_UNIT>, and pushes nothing.
;; Also: UNITBUSY (UCSD20, UCSD20IO)
.proc UnitBusy
    pla
    tax
    pla
    txa
    jsr UnitIo::CheckUnit
    lda #0
    pha
    pha
    jmp Fetch::Skip2
.endproc

;; <UWAIT at StandardProcedures::UnitWait>, the standard procedure UNITWAIT: pops a unit number and checks it. Every
;; transfer is done before its call returns, so there is nothing to wait for.
;; Also: UNITWAIT (UCSD20, UCSD20IO)
.proc UnitWait
    pla
    tax
    pla
    txa
    jsr UnitIo::CheckUnit
    jmp Fetch::Skip2
.endproc

;; <UCLEAR at StandardProcedures::UnitClear>, the standard procedure UNITCLEAR: pops a unit number and has the BIOS
;; reset it.
;; Also: UNITCLEAR (UCSD20, UCSD20IO)
.proc UnitClear
    pla
    tax
    pla
    txa

    ; An attached unit?
    cmp #ATTACHED_UNIT
    bcc NotAttached
    ldx #IO_NO_DEVICE
    jsr Bios::AttachedInit
    jmp Finish

    ; The remote units are one device: unit 7 is unit 8.
    NotAttached:
    jsr UnitIo::CheckUnit
    cmp #UNIT_REMOTE_IN
    bne FindDevice
    lda #UNIT_REMOTE_OUT
    FindDevice:
    tax

    ; A disk?
    ldy UnitDrives,x
    bmi NotDisk
    tya
    jsr Bios::DiskInit
    jmp Finish

    ; The console: clear both its units' DLE states, and set it up again.
    NotDisk:
    cpx #UNIT_SYSTERM + 1
    bcs NotConsole
    lda #0
    sta DleFlags+UNIT_CONSOLE
    sta DleFlags+UNIT_SYSTERM
    lda SyscomPointer+1
    pha
    lda SyscomPointer
    pha
    lda BreakFlagPointer+1
    pha
    lda BreakFlagPointer
    pha
    jsr Bios::ConsoleInit
    jmp Finish

    ; The graphics screen.
    NotConsole:
    cpx #UNIT_GRAPHICS
    bne NotGraphics
    jsr Bios::GraphicsInit
    jmp Finish

    ; The printer: clear its DLE state too.
    NotGraphics:
    cpx #UNIT_PRINTER
    bne NotPrinter
    lda #0
    sta DleFlags+UNIT_PRINTER
    jsr Bios::PrinterInit
    jmp Finish

    ; The remote line.
    NotPrinter:
    cpx #UNIT_REMOTE_OUT
    bne NoDevice
    jsr Bios::RemoteInit
    jmp Finish

    NoDevice:
    ldx #IO_NO_DEVICE

    ; Record the result, which is in X.
    Finish:
    txa
    ldy #SyscomRecord::IO_RESULT
    sta (SyscomPointer),y
    jmp Fetch::Skip2
.endproc

;; <UREAD at StandardProcedures::UnitRead>, the standard procedure UNITREAD, and
;; <UWRITE at StandardProcedures::UnitWrite>, UNITWRITE, once each has popped its arguments: the transfer.
;;
;; A character unit works a character at a time. The console's are put in a buffer on the heap, and written together.
.scope UnitTransfer

;; Reads or writes an attached unit: has the BIOS do it, with the arguments on the stack.
;; In: X = the unit
.proc AttachedUnit
    lda UnitIo::Control+1
    pha
    lda UnitIo::Control
    pha
    lda #0
    pha
    txa
    pha
    lda Buffer+1
    pha
    lda Buffer
    pha
    lda UnitIo::Count+1
    pha
    lda UnitIo::Count
    pha
    lda UnitIo::Block+1
    pha
    lda UnitIo::Block
    pha
    lda UnitIo::IsWrite
    bne Write
    jsr Bios::AttachedRead
    jmp Finish
    Write:
    jsr Bios::AttachedWrite

    Finish:
    ldy #SyscomRecord::IO_RESULT
    txa
    sta (SyscomPointer),y
    jmp Fetch::Skip2
.endproc

;; Reads or writes a disk: has the BIOS do it, with the arguments on the stack.
;; In: Y = the drive
.proc Disk
    lda UnitIo::Control+1
    pha
    lda UnitIo::Control
    pha
    lda #0
    pha
    tya
    pha
    lda Buffer+1
    pha
    lda Buffer
    pha
    lda UnitIo::Count+1
    pha
    lda UnitIo::Count
    pha
    lda UnitIo::Block+1
    pha
    lda UnitIo::Block
    pha
    lda UnitIo::IsWrite
    bne Write
    jsr Bios::DiskRead
    jmp Finish
    Write:
    jsr Bios::DiskWrite

    Finish:
    ldy #SyscomRecord::IO_RESULT
    txa
    sta (SyscomPointer),y
    jmp Fetch::Skip2
.endproc

;; Goes on after a character was read, or ends the call, dropping the return address, when there was an error, whose
;; result is recorded already.
;; In: X = the I/O result
;; Keeps: A
.proc CheckRead
    cpx #IO_OK
    bne EndCall
    rts
    EndCall:
    pla
    pla
    jmp Fetch::Skip2
.endproc

;; Goes on after <UnitIo::WriteExpanded> wrote a character, or ends the call, dropping two return addresses, when there
;; was an error, whose result is recorded already.
;; In: X = the I/O result
;; Keeps: A
.proc CheckWrite
    cpx #IO_OK
    bne EndCall
    rts
    EndCall:
    pla
    pla
    pla
    pla
    jmp Fetch::Skip2
.endproc

;; Ends a call with nothing to do: records <IO_OK>, and drops the buffer's address and the unit.
NothingToDo:
    ldy #SyscomRecord::IO_RESULT
    lda #IO_OK
    sta (SyscomPointer),y
    pla
    pla
    pla
    pla
    pla
    pla
    jmp Fetch::Skip2
.endscope

;; <UREAD at StandardProcedures::UnitRead>, the standard procedure UNITREAD: reads, as
;; <UWRITE at StandardProcedures::UnitWrite> writes.
;; Also: UNITREAD (UCSD20, UCSD20IO), URD (UCSD20)
.proc UnitRead
    ; LDA leaves Z set, so this always branches.
    lda #0
    beq StandardProcedures::UnitWrite::Transfer
.endproc

;; <UWRITE at StandardProcedures::UnitWrite>, the standard procedure UNITWRITE: pops the control word, the block, the
;; byte count, the buffer's address (two words, added) and the unit, and writes the buffer to the unit. A count of 0 or
;; less does nothing.
;; Also: UNITWRITE (UCSD20, UCSD20IO), UWT (UCSD20)
.proc UnitWrite
    lda #1

    ;; The transfer UNITREAD and UNITWRITE share.
    ;; In: A = 0 to read, or 1 to write
    Transfer:
    sta UnitIo::IsWrite

    ; The console's buffer is empty.
    lda XBytes+HeapTop+1
    sta XBytes+UnitIo::BufferEnd+1
    lda HeapTop
    sta UnitIo::BufferEnd
    lda HeapTop+1
    sta UnitIo::BufferEnd+1

    ; Pop the control word, and take CONTROL_KEEP_DLE and CONTROL_NO_LINE_FEED.
    ldy #1
    sty UnitIo::KeepsDle
    sty UnitIo::NoLineFeed
    ldy #0
    pla
    sta UnitIo::Control
    tax
    and #CONTROL_KEEP_DLE
    bne TakeNoLineFeed
    sty UnitIo::KeepsDle
    TakeNoLineFeed:
    txa
    and #CONTROL_NO_LINE_FEED
    bne TakeHighByte
    sty UnitIo::NoLineFeed
    TakeHighByte:
    pla
    sta UnitIo::Control+1

    ; Pop the block.
    pla
    sta UnitIo::Block
    pla
    sta UnitIo::Block+1

    ; Pop the count, which must be above 0.
    pla
    sta UnitIo::Count
    beq LowByteZero
    pla
    sta UnitIo::Count+1
    bmi UnitTransfer::NothingToDo
    jmp TakeBuffer
    LowByteZero:
    pla
    beq UnitTransfer::NothingToDo
    bmi UnitTransfer::NothingToDo
    sta UnitIo::Count+1

    ; Pop the buffer's address: a word, plus a word.
    TakeBuffer:
    pla
    sta Buffer
    pla
    sta Buffer+1
    clc
    pla
    adc Buffer
    sta Buffer
    pla
    adc Buffer+1
    sta Buffer+1

    ; Pop the unit. Is it an attached one?
    pla
    sta UnitIo::Unit
    tax
    pla
    txa
    cmp #ATTACHED_UNIT
    bcc NotAttached
    jmp UnitTransfer::AttachedUnit

    ; A disk?
    NotAttached:
    jsr UnitIo::CheckUnit
    ldy UnitDrives,x
    bmi Characters
    jmp UnitTransfer::Disk

    ; A character unit: UNIT_CONSOLE echoes what it reads.
    Characters:
    lda #1
    cpx #UNIT_CONSOLE
    bne SetEcho
    lda #0
    SetEcho:
    sta UnitIo::NoEcho

    ; Take its write and read routines.
    txa
    asl a
    tax
    lda UnitWriters,x
    sta UnitIo::Writer
    lda UnitWriters+1,x
    sta UnitIo::Writer+1
    lda UnitReaders,x
    sta UnitIo::Reader
    lda UnitReaders+1,x
    sta UnitIo::Reader+1

    ; Without the routine the call needs, the result is IO_BAD_REQUEST. (Echoing needs no check: only the console
    ; echoes, and it writes.)
    lda UnitIo::IsWrite
    beq NeedReader
    lda UnitIo::Writer+1
    bne Start
    BadRequest:
    ldy #SyscomRecord::IO_RESULT
    lda #IO_BAD_REQUEST
    sta (SyscomPointer),y
    jmp Fetch::Skip2
    NeedReader:
    lda UnitIo::Reader+1
    beq BadRequest

    ; Transfer Count characters.
    Start:
    lda XBytes+DataBase+1
    sta XBytes+Buffer+1
    ldx UnitIo::Count
    jmp CountDown

    ; Read a character into the buffer.
    NextCharacter:
    lda UnitIo::IsWrite
    bne WriteNext
    jsr UnitIo::ReadCharacter
    jsr UnitTransfer::CheckRead
    ldx #0
    sta (Buffer,x)

    ; Unless the control word has CONTROL_KEEP_DLE, SyscomRecord::EOF_CHARACTER ends the read. UNIT_CONSOLE puts zeros
    ; in the rest of the buffer, from the end-of-file character on; any other unit leaves it there and stops.
    ldy UnitIo::KeepsDle
    bne Echo
    ldy #SyscomRecord::EOF_CHARACTER
    cmp (SyscomPointer),y
    bne Echo
    ldy #UNIT_CONSOLE
    cpy UnitIo::Unit
    beq FillZeros
    jmp Fetch::Skip2
    FillZeros:
    lda #0
    NextZero:
    sta (Buffer,x)
    inc Buffer
    bne CountZero
    inc Buffer+1
    CountZero:
    dec UnitIo::Count
    bne NextZero
    dec UnitIo::Count+1
    bpl NextZero
    jmp Fetch::Skip2

    ; Echo it, if the unit echoes.
    Echo:
    ldy UnitIo::NoEcho
    bne Advance
    jsr UnitIo::WriteExpanded
    jsr UnitIo::FlushBuffer
    jmp Advance

    ; Write a character from the buffer.
    WriteNext:
    ldx #0
    lda (Buffer,x)
    jsr UnitIo::WriteExpanded

    ; Step to the next, until Count is done.
    Advance:
    inc Buffer
    bne CountCharacter
    inc Buffer+1
    CountCharacter:
    dec UnitIo::Count
    CountDown:
    bne NextCharacter
    dec UnitIo::Count+1
    bpl NextCharacter

    ; Write what is left in the console's buffer.
    lda UnitIo::IsWrite
    beq Done
    lda UnitIo::Unit
    cmp #UNIT_SYSTERM + 1
    bcs Done
    jsr UnitIo::FlushBuffer
    Done:
    jmp Fetch::Skip2
.endproc
.endscope

; UnitIo: WriteExpanded, BufferCharacter, FlushBuffer, StoreIoResult, WriteCharacter and ReadCharacter.
.scope UnitIo continued

;; Writes a character to a character unit through <Writer>. Unless <KeepsDle>, a DLE is not written but noted in the
;; unit's <DleFlags> byte, and the count byte after it becomes its blanks; unless <NoLineFeed>, a carriage return
;; (<ASCII_CR>) is followed by a line feed (<ASCII_LF>). An error ends the unit call.
;; In: A = the character, Unit = the unit
.proc WriteExpanded

    ;; The blanks still to write, plus one.
    BlankCount = ReturnAddress

    ; Keeping DLEs, there is only a carriage return (ASCII_CR) to look at.
    ldy KeepsDle
    bne CheckReturn

    ; Is this the count byte after a DLE?
    ldy Unit
    ldx DleFlags,y
    beq CheckDle

    ; Yes: write its blanks.
    sec
    sbc #DLE_BIAS - 1
    sta BlankCount
    NextBlank:
    lda #ASCII_SPACE
    dec BlankCount
    beq BlanksDone
    jsr WriteCharacter
    jsr StandardProcedures::UnitTransfer::CheckWrite
    jmp NextBlank

    ; Forget the DLE.
    BlanksDone:
    ldx #0
    ldy Unit
    stx DleFlags,y
    rts

    ; A DLE: note it, for the count byte.
    CheckDle:
    cmp #ASCII_DLE
    bne CheckReturn
    lda #1
    sta DleFlags,y
    rts

    ; A carriage return: write it and a line feed, unless NoLineFeed.
    CheckReturn:
    ldy NoLineFeed
    bne WriteIt
    cmp #ASCII_CR
    bne WriteIt
    jsr WriteCharacter
    jsr StandardProcedures::UnitTransfer::CheckWrite
    lda #ASCII_LF
    jsr WriteCharacter
    jsr StandardProcedures::UnitTransfer::CheckWrite
    rts

    ; Anything else: write it.
    WriteIt:
    jsr WriteCharacter
    jsr StandardProcedures::UnitTransfer::CheckWrite
    rts
.endproc

;; Writes a character to the console: puts it in the buffer on the heap, writing out the buffer first when it has
;; reached <ProgramStackTop>.
;; In: A = the character
;; Out: X = the I/O result
.proc BufferCharacter
    tay
    sec
    lda BufferEnd
    sbc ProgramStackTop
    lda BufferEnd+1
    sbc ProgramStackTop+1
    bcc HasRoom
    jsr FlushBuffer
    jmp Store
    HasRoom:
    ldx #IO_OK
    Store:
    tya
    ldy #0
    sta (BufferEnd),y
    inc BufferEnd
    bne Done
    inc BufferEnd+1
    Done:
    rts
.endproc

;; Writes out the console's buffer, from <HeapTop> to <BufferEnd>, and empties it.
;; Out: X = the I/O result, or <IO_OK> for an empty buffer
.proc FlushBuffer

    ;; How many characters are in it.
    Length = Dictionary

    sec
    lda BufferEnd
    sbc HeapTop
    sta Length
    lda BufferEnd+1
    sbc HeapTop+1
    sta Length+1
    lda Length+1
    bmi Empty
    bne Write
    lda Length
    beq Empty

    Write:
    lda HeapTop+1
    pha
    lda HeapTop
    pha
    lda Length+1
    pha
    lda Length
    pha
    jsr Bios::ConsoleWrite
    lda HeapTop
    sta BufferEnd
    lda HeapTop+1
    sta BufferEnd+1
    rts

    Empty:
    ldx #IO_OK
    rts
.endproc

;; The return address <WriteCharacter> and <ReadCharacter> push for the routine they jump to: <StoreIoResult>'s, less
;; one, as RTS takes it.
IoReturn:
    .word StoreIoResult - 1

;; Where a character routine returns: records its result as the I/O result, and returns to the caller of
;; <WriteCharacter> or <ReadCharacter>.
;; In: X = the routine's result
;; Keeps: A, X, Y
.proc StoreIoResult

    ;; A, kept.
    SavedA = $A9

    ;; Y, kept.
    SavedY = $AA

    sta SavedA
    sty SavedY
    ldy #SyscomRecord::IO_RESULT
    txa
    sta (SyscomPointer),y
    lda SavedA
    ldy SavedY
    rts
.endproc

;; Writes a character through <Writer>, the unit's routine, which returns through <StoreIoResult>.
;; In: A = the character
;; Out: X = the I/O result, also in <SyscomRecord::IO_RESULT>
.proc WriteCharacter
    tay
    lda IoReturn+1
    pha
    lda IoReturn
    pha
    tya
    jmp (Writer)
.endproc

;; Reads a character through <Reader>, the unit's BIOS routine, which returns through <StoreIoResult>.
;; Out: A = the character, X = the I/O result, also in <SyscomRecord::IO_RESULT>
.proc ReadCharacter
    tay
    lda IoReturn+1
    pha
    lda IoReturn
    pha
    tya
    jmp (Reader)
.endproc
.endscope

; StandardProcedures: UnitStatus.
.scope StandardProcedures continued

;; <USTAT at StandardProcedures::UnitStatus>, the standard procedure UNITSTATUS: pops the control word, the status
;; record's address (two words, added) and the unit, and has the BIOS fill the record, or take it as a control
;; request (see <UnitRequest>). Unit 0 is <DeviceTable>'s.
;;
;; Before 1.0 the record's address is one word, and a unit of the interpreter's own must be a character unit that can
;; do what the control word's bit 0 says, read for 1 or write for 0; for any other, a disk too, the result is
;; <IO_BAD_REQUEST>.
.proc UnitStatus
    ; Pop the control word.
    pla
    sta UnitIo::Control
    pla
    sta UnitIo::Control+1

    ; Pop the record's address: a word, plus a word from 1.0.
    pla
    sta Buffer
    pla
    sta Buffer+1
.if VERSION >= 100
    clc
    pla
    adc Buffer
    sta Buffer
    pla
    adc Buffer+1
    sta Buffer+1
.endif

    ; Pop the unit. Is it an attached one?
    pla
    tax
    sta UnitIo::Unit
    pla
    txa
    cmp #ATTACHED_UNIT
    bcc NotAttached
    ldx #IO_NO_DEVICE
    lda UnitIo::Control+1
    pha
    lda UnitIo::Control
    pha
    lda Buffer+1
    pha
    lda Buffer
    pha
    lda UnitIo::Unit
    jsr Bios::AttachedStatus
    jmp Finish

    ; Check it, unless it is unit 0. The remote units are one device: unit 7 is unit 8.
    NotAttached:
    cmp #0
    beq PushArguments
    jsr UnitIo::CheckUnit
.if VERSION < 100

    ; Can it read, or write? The high byte says: the low byte of a routine's address can be 0.
    asl a
    tax
    lda UnitIo::Control
    and #CONTROL_STATUS_INPUT
    beq CheckWriter
    lda UnitReaders+1,x
    bne IsSupported
    BadRequest:
    ldy #SyscomRecord::IO_RESULT
    lda #IO_BAD_REQUEST
    sta (SyscomPointer),y
    jmp Fetch::Skip2
    CheckWriter:
    lda UnitWriters+1,x
    beq BadRequest
    IsSupported:
.endif
    lda UnitIo::Unit
    cmp #UNIT_REMOTE_IN
    bne PushArguments
    lda #UNIT_REMOTE_OUT

    ; Push the control word and the record's address again, for the status routine.
    PushArguments:
    tax
    lda UnitIo::Control+1
    pha
    lda UnitIo::Control
    pha
    lda Buffer+1
    pha
    lda Buffer
    pha

    ; A disk?
    ldy UnitDrives,x
    bmi NotDisk
    tya
    jsr Bios::DiskStatus
    jmp Finish

    ; Unit 0.
    NotDisk:
    cpx #0
    bne NotDeviceTable
    jsr Bios::DeviceTable
    jmp Finish

    ; The console.
    NotDeviceTable:
    cpx #UNIT_SYSTERM + 1
    bcs NotConsole
    jsr Bios::ConsoleStatus
    jmp Finish

    ; The graphics screen.
    NotConsole:
    cpx #UNIT_GRAPHICS
    bne NotGraphics
    jsr Bios::GraphicsStatus
    jmp Finish

    ; The printer.
    NotGraphics:
    cpx #UNIT_PRINTER
    bne NotPrinter
    jsr Bios::PrinterStatus
    jmp Finish

    ; The remote line.
    NotPrinter:
    cpx #UNIT_REMOTE_OUT
    bne NoDevice
    jsr Bios::RemoteStatus
    jmp Finish

    ; None: drop the arguments pushed for it.
    NoDevice:
    ldx #IO_NO_DEVICE
    pla
    pla
    pla
    pla

    ; Record the result, which is in X.
    Finish:
    txa
    ldy #SyscomRecord::IO_RESULT
    sta (SyscomPointer),y
    jmp Fetch::Skip2
.endproc
.endscope
