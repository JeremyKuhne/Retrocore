; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE TRAP OF GEMDOS
;;
;; The way from the trap to a call's routine, with the devices in place of files, and the clock. Tos.Gemdos.asm has the
;; later versions'. Tos.asm describes the system as a whole.

;; The routine of the numbers that are no GEMDOS call.
;; Out: d0 = <ERROR_NOT_A_CALL>
.proc RefuseCall
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    moveq #ERROR_NOT_A_CALL,d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Sversion`.
;; Out: d0 = <VERSION>
.proc GetVersion
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    move.l #VERSION,d0
    unlk a6
    rts
.endproc

;; Prepares GEMDOS's memory, the lists of the memory for programs, the first base page, and the characters typed ahead.
.proc PrepareGemdos
    link a6,#0
    movem.l d7/a5,-[a7]
    move.l #Memory,[a7]
    clr.w -[a7]
    jsr [CallBios]
    addq.l #2,a7
    .if TOS_VERSION < $102
    move.w #3000,[OwnMemoryLeft]
    .else
    move.w #8000,[OwnMemoryLeft]
    .endif
    move.w #BasePage::SIZE / 16,[a7]
    jsr [TakeRecord]
    move.l d0,[CurrentProgram]
    movea.l d0,a5

    ; The standard handles.
    move.b #-1 & $FFFF,[BasePage::HANDLES,a5]
    move.b #-1 & $FFFF,[BasePage::OUTPUT_HANDLE,a5]
    move.b #-2 & $FFFF,[BasePage::SERIAL_HANDLE,a5]
    move.b #-3 & $FFFF,[BasePage::PRINTER_HANDLE,a5]
    clr.w d0
    move.b d0,[TypedCounts + 2]
    move.b d0,[TypedCounts + 1]
    move.b d0,[TypedCounts]

    ; No key was typed ahead.
    move.l #TypedKeys,d0
    move.l d0,[TypedEnds]
    move.l d0,[TypedStarts]
    move.l #TypedKeys + TYPED_BYTES,d0
    move.l d0,[TypedEnds + 4]
    move.l d0,[TypedStarts + 4]
    move.l #TypedKeys + 2 * TYPED_BYTES,d0
    move.l d0,[TypedEnds + 8]
    move.l d0,[TypedStarts + 8]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Frees the records of a directory, of all in it and of all after it.
.proc ForgetDirectories
    .enum Frame
        DIRECTORY = 8
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a5
    tst.l [Directory::CHILD,a5]
    beq TestNext
    move.l [Directory::CHILD,a5],[a7]
    bsr ForgetDirectories
    TestNext:
    tst.l [Directory::NEXT,a5]
    beq TestFile
    move.l [Directory::NEXT,a5],[a7]
    bsr ForgetDirectories
    TestFile:
    tst.l [Directory::FILE,a5]
    beq HasNoFile
    move.l [Directory::FILE,a5],[a7]
    jsr [FreeRecord]

    ; No program has it as its current one any more.
    HasNoFile:
    clr.w d7
    bra TestEntry
    NextEntry:
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    cmpa.l [a0],a5
    bne StepEntry
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    move.l #0,[a0]
    StepEntry:
    addq.w #1,d7
    TestEntry:
    cmp.w #DIRECTORY_COUNT,d7
    blt NextEntry
    move.l a5,[a7]
    jsr [FreeRecord]
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Is to forget the open files of a disk that was changed.
;;
;; A fault: it compares the files' disks with register A4, which nothing has set to its argument. So it finds none as a
;; rule, and the files stay open.
;; In: a7 = the stack, with the return address and the <Disk>
.proc ForgetDisk
    .enum Frame
        DISK = 8
    .endenum
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]

    ; D7 counts the handles.
    clr.w d7
    bra TestHandle
    NextHandle:
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    movea.l [a0],a5
    move.l a5,d0
    ble StepHandle
    cmpa.l [OpenFile::DISK,a5],a4
    bne StepHandle
    move.l a5,[a7]
    jsr [FreeRecord]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[a0]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[Handle::OWNER,a0]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    clr.w [Handle::USES,a0]
    StepHandle:
    addq.w #1,d7
    TestHandle:
    cmp.w #HANDLE_COUNT,d7
    blt NextHandle
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Runs a GEMDOS call: a call for a character device whose standard handle stands for a file goes to its part from
;; <HandleCalls>, a call with a device's handle to the device, and all others to their routines from <GemdosCalls>, with
;; their arguments.
;; Out: d0 = the call's answer
.proc RunGemdosCall
    .enum Frame
        LOCALS = -$36
        CALL = -$32
        FILE = -$2E
        ANSWER = -$2A
        LEFT = -$26
        DEVICE = -$24
        NUMBER = -$22
        INDEX = -$20
        HANDLE = -$1E
        KIND = -$1C
        ROOT = -$1A
        BUFFER = -$16
        PARAMETERS = -$12
        CHARACTER = -$E
        NAME = -$C
        TEXT = -8
        MORE_ARGUMENTS = -4
        ARGUMENTS = 8
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Tries]
    Retry:
    addq.w #1,[Tries]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [a0],[Frame::NUMBER,a6]
    cmpi.w #LAST_CALL,[Frame::NUMBER,a6]
    ble IsCall
    moveq #ERROR_NOT_A_CALL,d0
    bra.w Return

    ; An error of a disk comes back here.
    IsCall:
    move.l #CallReturnPoint,[a7]
    jsr [SetReturnPoint]
    move.l d0,[Frame::ANSWER,a6]
    beq.w HasPlace
    cmpi.l #ERROR_DISK_CHANGED,[Frame::ANSWER,a6]
    bne.w IsOtherError
    movea.w [ErrorDrive],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    movea.l [0,a0,a1.l],a0
    move.l [Disk::ROOT,a0],[Frame::ROOT,a6]
    movea.w [ErrorDrive],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    move.l [0,a0,a1.l],[a7]
    bsr.w ForgetDisk
    movea.w [ErrorDrive],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    movea.l [0,a0,a1.l],a0
    tst.l [Disk::TABLE,a0]
    beq IsForgotten
    movea.w [ErrorDrive],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    movea.l [0,a0,a1.l],a0
    move.l [Disk::TABLE,a0],[a7]
    jsr [FreeRecord]
    IsForgotten:
    clr.w [Frame::INDEX,a6]
    bra TestDirectory
    NextDirectory:
    movea.w [Frame::INDEX,a6],a0
    movea.l #DirectoryUses,a1
    tst.b [0,a0,a1.l]
    beq StepDirectory
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Directories,a1
    movea.l [0,a0,a1.l],a0
    move.l [Directory::DISK,a0],d0
    movea.l [Frame::ROOT,a6],a1
    move.l [Directory::DISK,a1],d1
    cmp.l d1,d0
    bne StepDirectory
    movea.l #DirectoryUses,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    clr.b [a0]
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    move.l #0,[a0]
    StepDirectory:
    addq.w #1,[Frame::INDEX,a6]
    TestDirectory:
    cmpi.w #DIRECTORY_COUNT,[Frame::INDEX,a6]
    blt NextDirectory
    movea.w [ErrorDrive],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    move.l [0,a0,a1.l],[a7]
    jsr [FreeRecord]
    movea.w [ErrorDrive],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    move.l #0,[a0]
    tst.l [Frame::ROOT,a6]
    beq ForgetBuffers
    move.l [Frame::ROOT,a6],[a7]
    bsr.w ForgetDirectories
    ForgetBuffers:
    clr.w [Frame::INDEX,a6]
    bra TestForgottenList
    NextForgottenList:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    move.l [a0],[Frame::BUFFER,a6]
    bra TestForgotten
    NextForgotten:
    movea.l [Frame::BUFFER,a6],a0
    move.w [SectorBuffer::DRIVE,a0],d0
    cmp.w [ErrorDrive],d0
    bne StepForgotten
    movea.l [Frame::BUFFER,a6],a0
    move.w #NO_DRIVE,[SectorBuffer::DRIVE,a0]
    StepForgotten:
    movea.l [Frame::BUFFER,a6],a0
    move.l [a0],[Frame::BUFFER,a6]
    TestForgotten:
    tst.l [Frame::BUFFER,a6]
    bne NextForgotten
    addq.w #1,[Frame::INDEX,a6]

    TestForgottenList:
    cmpi.w #BUFFER_LISTS,[Frame::INDEX,a6]
    blt NextForgottenList
    move.w [ErrorDrive],[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    move.l d0,[Frame::PARAMETERS,a6]
    tst.l [Frame::PARAMETERS,a6]
    bne HasParameters
    moveq #1,d0
    move.w [ErrorDrive],d1
    asl.w d1,d0
    not.w d0
    and.w d0,[UsedDrives]
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    HasParameters:
    move.w [ErrorDrive],[a7]
    move.l [Frame::PARAMETERS,a6],-[a7]
    jsr [AddDisk]
    addq.l #4,a7
    tst.l d0
    beq IsAdded
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    IsAdded:
    clr.w [LastError]
    clr.w [ErrorDrive]
    bra.w Retry

    ; Another error: the drive's buffers are empty, and the error is the answer.
    IsOtherError:
    clr.w [Frame::INDEX,a6]
    bra TestList
    NextList:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    move.l [a0],[Frame::BUFFER,a6]
    bra TestBuffer
    NextBuffer:
    movea.l [Frame::BUFFER,a6],a0
    move.w [SectorBuffer::DRIVE,a0],d0
    cmp.w [ErrorDrive],d0
    bne StepBuffer
    movea.l [Frame::BUFFER,a6],a0
    move.w #NO_DRIVE,[SectorBuffer::DRIVE,a0]
    StepBuffer:
    movea.l [Frame::BUFFER,a6],a0
    move.l [a0],[Frame::BUFFER,a6]
    TestBuffer:
    tst.l [Frame::BUFFER,a6]
    bne NextBuffer
    addq.w #1,[Frame::INDEX,a6]
    TestList:
    cmpi.w #BUFFER_LISTS,[Frame::INDEX,a6]
    blt NextList
    move.l [Frame::ANSWER,a6],d0
    bra.w Return

    ; The call.
    HasPlace:
    move.w [Frame::NUMBER,a6],d0
    muls #GemdosCall::SIZE,d0
    add.l #GemdosCalls,d0
    move.l d0,[Frame::CALL,a6]
    movea.l [Frame::CALL,a6],a0
    move.w [4,a0],[Frame::KIND,a6]
    tst.w [Frame::KIND,a6]
    beq.w TestHandleCall
    tst.w [Frame::NUMBER,a6]
    beq.w TestHandleCall
    cmpi.w #$C,[Frame::NUMBER,a6]
    blt IsCharacterCall
    cmpi.w #CALL_OUTPUT_STATUS,[Frame::NUMBER,a6]
    blt.w TestHandleCall
    cmpi.w #CALL_SERIAL_STATUS,[Frame::NUMBER,a6]
    bgt.w TestHandleCall

    ; The character calls: the handle that the call's standard handle stands for. `Crawio` never comes here, as its kind
    ; is 0, so it always goes to the device.
    IsCharacterCall:
    movea.l [CurrentProgram],a0
    move.w [Frame::KIND,a6],d1
    and.w #KIND_BITS,d1
    move.b [BasePage::HANDLES,a0,d1.w],d0
    ext.w d0
    move.w d0,[Frame::HANDLE,a6]
    ble.w IsDevice
    move.w [Frame::NUMBER,a6],d0
    bra.w FindRoutine

    ; `Crawio`, which never gets here, as its kind is 0.
    DoRawIo:
    movea.l [Frame::ARGUMENTS,a6],a0
    cmpi.w #RAW_INPUT,[CallArguments::FIRST,a0]
    bne DoWrite
    DoRead:
    move.l a6,[a7]
    addi.l #Frame::CHARACTER,[a7]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    move.b [Frame::CHARACTER,a6],d0
    ext.w d0
    ext.l d0
    bra.w Return

    ; The calls that write a character.
    DoWrite:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [2,a0],[a7]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Write]
    addq.l #6,a7
    bra.w Return

    ; `Cconws`.
    DoWriteLine:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [2,a0],[Frame::TEXT,a6]
    bra TestCharacter
    NextOfText:
    move.l [Frame::TEXT,a6],[a7]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Write]
    addq.l #6,a7
    addq.l #1,[Frame::TEXT,a6]
    TestCharacter:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    bne NextOfText
    bra.w Return

    ; `Cconrs`: reads a line, and shows it.
    DoReadLine:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [2,a0],[Frame::TEXT,a6]
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[Frame::LEFT,a6]
    addq.l #1,[Frame::TEXT,a6]
    move.l [Frame::TEXT,a6],d0
    addq.l #1,d0
    move.l d0,[Frame::NAME,a6]
    clr.w [Frame::INDEX,a6]
    bra TestRead
    NextCharacter:
    move.l [Frame::NAME,a6],[a7]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    cmp.l #1,d0
    bne IsEndOfFile
    move.l [Frame::NAME,a6],[a7]
    move.l #1,-[a7]
    move.w #1,-[a7]
    move.w #CALL_WRITE,-[a7]
    jsr [CallGemdos]
    addq.l #8,a7
    movea.l [Frame::NAME,a6],a0
    cmpi.b #RETURN,[a0]
    bne IsNoReturn
    move.l a6,[a7]
    addi.l #Frame::CHARACTER,[a7]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    bra LineDone
    IsNoReturn:
    bra CountRead
    IsEndOfFile:
    bra LineDone
    CountRead:
    addq.w #1,[Frame::INDEX,a6]
    addq.l #1,[Frame::NAME,a6]
    TestRead:
    move.w [Frame::LEFT,a6],d0
    subq.w #1,[Frame::LEFT,a6]
    tst.w d0
    bne NextCharacter
    LineDone:
    move.w [Frame::INDEX,a6],d0
    movea.l [Frame::TEXT,a6],a1
    move.b d0,[a1]
    clr.l d0
    bra.w Return

    ; `Cconis`, `Cauxis`, `Cconos`, `Cprnos` and `Cauxos`: a file is always ready.
    DoInputStatus:
    DoOutputStatus:
    move.l #$FF,d0
    bra.w Return
    Unreached4:
    bra IsDevice
    FindRoutine:
    subq.w #1,d0
    cmp.w #LAST_HANDLE_CALL - 1,d0
    bhi IsDevice
    asl.w #2,d0
    movea.w d0,a0
    adda.l #HandleCalls,a0
    movea.l [a0],a0
    jmp [a0]

    ; The device itself. `Cconws` and `Cconrs` have an address, a long, as their argument.
    IsDevice:
    cmpi.w #$A,[Frame::NUMBER,a6]
    beq HasAddress
    cmpi.w #9,[Frame::NUMBER,a6]
    bne HasNoAddress
    HasAddress:
    move.w #1,[Frame::KIND,a6]
    bra TestHandleCall
    HasNoAddress:
    clr.w [Frame::KIND,a6]

    ; The calls with a handle, which may stand for a character device.
    TestHandleCall:
    btst #7,[Frame::KIND + 1,a6]
    beq.w TestName
    cmpi.w #HANDLE_AFTER_LONG,[Frame::KIND,a6]
    bne HandleIsFirst
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [6,a0],[Frame::HANDLE,a6]
    bra HasHandle
    HandleIsFirst:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [2,a0],[Frame::HANDLE,a6]
    HasHandle:
    cmpi.w #FIRST_HANDLE,[Frame::HANDLE,a6]
    blt IsStandard
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [a0],[Frame::FILE,a6]
    bra TestFile
    IsStandard:
    tst.w [Frame::HANDLE,a6]
    blt IsNegative
    movea.w [Frame::HANDLE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::HANDLES,a0,a1.l],d0
    ext.w d0
    move.w d0,[Frame::HANDLE,a6]
    ble IsNoFile
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [a0],[Frame::FILE,a6]
    bra HasStandard
    IsNoFile:
    movea.w [Frame::HANDLE,a6],a0
    move.l a0,[Frame::FILE,a6]
    HasStandard:
    bra TestFile
    IsNegative:
    movea.w [Frame::HANDLE,a6],a0
    move.l a0,[Frame::FILE,a6]
    TestFile:
    tst.l [Frame::FILE,a6]
    bne HasFile
    moveq #ERROR_BAD_HANDLE,d0
    bra.w Return

    ; A device: `Fread` from it reads one character or a line, and `Fwrite` writes to it. The other calls do nothing.
    HasFile:
    tst.l [Frame::FILE,a6]
    bge.w TestName
    move.l [Frame::FILE,a6],d0
    move.w d0,[Frame::DEVICE,a6]
    move.l [Frame::ARGUMENTS,a6],d0
    addq.l #CallArguments::FOURTH,d0
    move.l d0,[Frame::MORE_ARGUMENTS,a6]
    cmpi.w #CALL_READ,[Frame::NUMBER,a6]
    bne TestWrite
    movea.l [Frame::ARGUMENTS,a6],a0
    tst.w [CallArguments::SECOND,a0]
    beq ReadDevice
    clr.l d0
    bra.w Return
    ReadDevice:
    movea.l [Frame::ARGUMENTS,a6],a0
    cmpi.w #1,[CallArguments::THIRD,a0]
    bne ReadDeviceLine
    movea.l [Frame::MORE_ARGUMENTS,a6],a0
    move.l [a0],-[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    jsr [ReadAndShow]
    addq.l #2,a7
    movea.l [a7]+,a0
    move.b d0,[a0]
    moveq #1,d0
    bra.w Return
    ReadDeviceLine:
    movea.l [Frame::MORE_ARGUMENTS,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    jsr [EditLine]
    addq.l #4,a7
    ext.l d0
    bra.w Return
    TestWrite:
    cmpi.w #CALL_WRITE,[Frame::NUMBER,a6]
    bne.w IsOtherCall
    movea.l [Frame::ARGUMENTS,a6],a0
    tst.w [4,a0]
    beq WriteDevice
    clr.l d0
    bra.w Return
    WriteDevice:
    movea.l [Frame::MORE_ARGUMENTS,a6],a0
    move.l [a0],[Frame::TEXT,a6]
    addq.w #3,[Frame::DEVICE,a6]
    clr.w [Frame::INDEX,a6]
    bra TestIfWritten
    NextToDevice:
    cmpi.w #2,[Frame::DEVICE,a6]
    bne IsNotConsole
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    jsr [WriteExpanded]
    addq.l #2,a7
    addq.l #1,[Frame::TEXT,a6]
    bra CountWritten
    IsNotConsole:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    addq.l #1,[Frame::TEXT,a6]
    CountWritten:
    addq.w #1,[Frame::INDEX,a6]
    TestIfWritten:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [6,a0],d0
    cmp.w [Frame::INDEX,a6],d0
    bgt NextToDevice
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [6,a0],d0
    ext.l d0
    bra.w Return
    IsOtherCall:
    clr.l d0
    bra.w Return

    ; `Fcreate` and `Fopen` of a device's name give its negative number as a word: the high word is 0.
    TestName:
    clr.l [Frame::ANSWER,a6]
    cmpi.w #CALL_OPEN,[Frame::NUMBER,a6]
    beq HasName
    cmpi.w #CALL_CREATE,[Frame::NUMBER,a6]
    bne.w TestAnswer
    HasName:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [2,a0],[Frame::NAME,a6]
    move.l #ConsoleName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    bne IsConsole
    move.l #LowerConsoleName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    beq TestSerial
    IsConsole:
    move.l #$FFFF,[Frame::ANSWER,a6]
    bra.w TestAnswer
    TestSerial:
    move.l #SerialName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    bne IsSerial
    move.l #LowerSerialName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    beq TestPrinter
    IsSerial:
    move.l #$FFFE,[Frame::ANSWER,a6]
    bra TestAnswer
    TestPrinter:
    move.l #PrinterName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    bne IsPrinter
    move.l #LowerPrinterName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    beq TestAnswer
    IsPrinter:
    move.l #$FFFD,[Frame::ANSWER,a6]

    ; All others: with their arguments, as many as they may have.
    TestAnswer:
    tst.l [Frame::ANSWER,a6]
    bne.w GetAnswer
    andi.w #$7F,[Frame::KIND,a6]
    move.w [Frame::KIND,a6],d0
    bra.w FindArguments
    CallWithTwo:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    addq.l #4,a7
    move.l d0,[Frame::ANSWER,a6]
    bra.w GetAnswer
    CallWithFour:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FOURTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    bra.w GetAnswer
    CallWithSix:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SIXTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIFTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FOURTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    adda.l #12,a7
    move.l d0,[Frame::ANSWER,a6]
    bra GetAnswer
    CallWithSeven:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SEVENTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SIXTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIFTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FOURTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    adda.l #14,a7
    move.l d0,[Frame::ANSWER,a6]
    bra GetAnswer
    bra GetAnswer
    FindArguments:
    tst.w d0
    beq.w CallWithTwo
    cmp.w #1,d0
    beq.w CallWithFour
    cmp.w #2,d0
    beq.w CallWithSix
    cmp.w #3,d0
    beq CallWithSeven
    GetAnswer:
    move.l [Frame::ANSWER,a6],d0
    Return:
    unlk a6
    rts
.endproc

;; Counts <CurrentTime> on, and at midnight <CurrentDate>.
.proc CountTime
    .enum Frame
        MILLISECONDS = 8
    .endenum
    ; D7: the month.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::MILLISECONDS,a6],d0
    ext.l d0
    add.l d0,[TickedLong]
    move.w [Frame::MILLISECONDS,a6],d0
    add.w d0,[TickedTime]
    cmpi.w #TWO_SECONDS,[TickedTime]
    blt.w Return
    subi.w #TWO_SECONDS,[TickedTime]

    ; Two seconds.
    addq.w #1,[CurrentTime]
    clr.w d0
    move.w [CurrentTime],d0
    and.w #SECONDS_BITS,d0
    cmp.w #SECONDS_END,d0
    bne.w Return

    ; A minute.
    andi.w #~SECONDS_BITS,[CurrentTime]
    addi.w #MINUTE_STEP,[CurrentTime]
    clr.w d0
    move.w [CurrentTime],d0
    and.w #MINUTE_BITS,d0
    cmp.w #MINUTE_END,d0
    bne.w Return

    ; An hour.
    andi.w #~MINUTE_BITS,[CurrentTime]
    addi.w #HOUR_STEP,[CurrentTime]
    clr.w d0
    move.w [CurrentTime],d0
    and.w #HOUR_BITS,d0
    swap d0
    clr.w d0
    swap d0
    cmp.l #HOUR_END,d0
    bne.w Return

    ; A day. The 28th is the last only of a February.
    clr.w [CurrentTime]
    clr.w d0
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    cmp.w #31,d0
    beq NextMonth
    addq.w #1,[CurrentDate]
    clr.w d0
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    cmp.w #28,d0
    bls.w Return
    move.w [CurrentDate],d7
    asr.w #5,d7
    and.w #MONTH_BITS >> 5,d7
    cmp.w #2,d7
    bne TestDay
    clr.w d0
    move.w [CurrentDate],d0
    and.w #LEAP_YEAR_BITS,d0
    bne TestDay
    clr.w d0
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    cmp.w #29,d0
    bls Return
    bra NextMonth
    TestDay:
    clr.w d0
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #MonthDays,a1
    move.w [a1],d1
    cmp.w d1,d0
    bls Return

    ; A month.
    NextMonth:
    andi.w #~DAY_BITS,[CurrentDate]
    addi.w #MONTH_STEP + 1,[CurrentDate]
    clr.w d0
    move.w [CurrentDate],d0
    and.w #MONTH_BITS,d0
    cmp.w #DECEMBER,d0
    bls Return

    ; A year.
    andi.w #~(MONTH_BITS | DAY_BITS),[CurrentDate]
    addi.w #YEAR_STEP + MONTH_STEP + 1,[CurrentDate]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tgetdate`.
;; Out: d0 = <CurrentDate>
.proc GetSystemDate
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    move.w [CurrentDate],d0
    ext.l d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tsetdate`: sets the date, and from TOS 1.02 on the clock chip's or the keyboard's too.
;; Out: d0 = 0, or -1 for a month or a day that is too high. A day 0 is taken
.proc SetSystemDate
    .enum Frame
        DATE = 8
    .endenum
    ; D6: the day. D7: the month.
    link a6,#0
    movem.l d4-d7,-[a7]
    move.w [Frame::DATE,a6],d5
    move.w d5,d7
    asr.w #5,d7
    and.w #$F,d7
    move.w d5,d6
    and.w #DAY_BITS,d6
    move.w d5,d0
    moveq #9,d1
    asr.w d1,d0
    cmp.w #LAST_YEAR,d0
    ble IsYear
    moveq #-1,d0
    bra Return
    IsYear:
    cmp.w #12,d7
    ble IsMonth
    moveq #-1,d0
    bra Return
    IsMonth:
    cmp.w #2,d7
    bne IsNoLeapDay
    move.w d5,d0
    and.w #LEAP_YEAR_BITS,d0
    bne IsNoLeapDay
    cmp.w #29,d6
    ble IsLeapDay
    moveq #-1,d0
    bra Return
    IsLeapDay:
    bra IsDay
    IsNoLeapDay:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #MonthDays,a0
    cmp.w [a0],d6
    ble IsDay
    moveq #-1,d0
    bra Return
    IsDay:
    move.w d5,[CurrentDate]
    .if TOS_VERSION >= $102
    jsr [PassTimeOn]
    .endif
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tgettime`.
;; Out: d0 = <CurrentTime>
.proc GetSystemTime
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    move.w [CurrentTime],d0
    ext.l d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tsettime`: sets the time, and from TOS 1.02 on the clock chip's or the keyboard's too.
;; Out: d0 = 0, or -1 for no time
.proc SetSystemTime
    .enum Frame
        TIME = 8
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::TIME,a6],d7
    move.w d7,d0
    and.w #SECONDS_BITS,d0
    cmp.w #SECONDS_END,d0
    blt TestMinute
    moveq #-1,d0
    bra Return
    TestMinute:
    move.w d7,d0
    and.w #MINUTE_BITS,d0
    cmp.w #MINUTE_END,d0
    blt TestHour
    moveq #-1,d0
    bra Return
    TestHour:
    move.w d7,d0
    and.w #HOUR_BITS,d0
    ext.l d0
    move.l #HOUR_END,d1
    cmp.l d1,d0
    blt SetCurrentTime
    moveq #-1,d0
    bra Return
    SetCurrentTime:
    move.w d7,[CurrentTime]
    .if TOS_VERSION >= $102
    jsr [PassTimeOn]
    .endif
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc
