; retrocore: style=strict
;; Macintosh SCSI disk driver: its start, its calls and its icons ($0000-$03D3)
;;
;; The two places where the Start Manager enters the driver, the header that the Device Manager looks at, and the short
;; routines between the Device Manager and the driver's own, which are in C. Those keep D3 to D7 and A2 to A7, take
;; their parameters on the stack, each a long, and leave it to the caller to take them off.

;; The driver's first byte, where the ROMs that don't know the SCSI Manager 4.3 enter it, and that manager for a driver
;; that it takes for an old one.
;; In: d5 = the disk's SCSI ID
DriverStart:
    bra.w StartByNumber
    Long 1 ; nothing that the documents tell of reads this

;; Where the SCSI Manager 4.3 enters the driver, 8 bytes from <DriverStart>.
;; In: d5 = the disk, a <DeviceIdentity>
IdentityStart:
    bra.w StartByIdentity
.assert IdentityStart - DriverStart = 8, "The SCSI Manager 4.3 enters a driver 8 bytes after its start."

    ; Nothing that the documents tell of reads these.
    .dbyt $2324, $0001, $002C, $0001, $0001

;; How many bytes the driver has.
DriverBytes:
    Long DriverEnd - DriverStart

;; A long that <StartDriver> compares with D3 to know a copy of itself. No document has it.
DriverIdentity:
    Long $0000095E

;; What the Device Manager needs to know of the driver: its flags, for reads, writes, control and status calls, time and
;; to stay locked, how often it wants time, no events and no menu, its routines' places from here, and its name.
;; Also: drvrFlags (INSIDEMAC3), drvrDelay (INSIDEMAC3), drvrEMask (INSIDEMAC3), drvrMenu (INSIDEMAC3)
DriverHeader:
    .dbyt $6F00, 0, 0, 0
    .dbyt OpenRequest - DriverHeader, ReadWriteRequest - DriverHeader, ControlRequest - DriverHeader
    .dbyt StatusRequest - DriverHeader, CloseRequest - DriverHeader
    .byte 7, ".ASYC00"

;; What a driver of this kind has after its name, by which <StartDriver> knows it.
DriverMark:
    Long DRIVER_MARK

;; What <SetKeptWord> keeps. Nothing reads it.
KeptWord:
    Long 0

    ; The version, as a resource of the type 'vers' has it: the number 7.3.5 of a finished program, for the United
    ; States, and the version's text, short and long.
    .byte "vers"
    .byte $07, $35, FINISHED_PROGRAM, $00
    .dbyt 0
    .byte 5, "7.3.5"
    .byte 39, "7.3.5, ", $A9, " Apple Computer, Inc. 1988-1995"

;; Goes on in this driver, which is in memory from before, in the place of a copy of it that has just been loaded.
;; <StartDriver> of the copy comes here.
;; In: a0 = the copy, which goes, and the rest as for <StartDriver::Install>
.proc TakeOver
    Trap DisposPtr, IN_SYSTEM
    bra.w StartDriver::Install
.endproc

;; Makes other globals the ones in use.
;; In: 4(a7) = the new A5
;; Out: a5 = the same, d0 = the old one
;; Keeps: d1-d7, a0-a4, a6-a7
.proc SwapGlobals
    move.l a5,d0
    movea.l [4,a7],a5
    rts
.endproc

;; Puts a word in <KeptWord>. Nothing calls it.
;; In: 4(a7) = the word, in a long
;; Out: a0 = changed
;; Keeps: d0-d7, a1-a7
.proc SetKeptWord
    lea [KeptWord,pc],a0
    move.w [6,a7],[a0]
    rts
.endproc

;; Gets the address of <DiskIcon>.
;; Out: d0 = the address
;; Keeps: d1-d7, a0-a7
.proc GetDiskIcon
    pea [DiskIcon,pc]
    move.l [a7]+,d0
    rts
.endproc

;; Gets the address of <ProDosIcon>.
;; Out: d0 = the address
;; Keeps: d1-d7, a0-a7
.proc GetProDosIcon
    pea [ProDosIcon,pc]
    move.l [a7]+,d0
    rts
.endproc

;; Takes a program's call that opens the driver: there is nothing to do.
;; In: a0 = the <IoParam>, a1 = the <DeviceEntry>
.proc OpenRequest
    moveq #0,d0
    move.w d0,[IoParam::RESULT,a0]
    bra EndRequest::Answer
.endproc

;; Takes the call that closes the driver.
;; In: a0 = the <IoParam>, a1 = the <DeviceEntry>
.proc CloseRequest
    move.l a5,-[a7]
    movea.l [DeviceEntry::STORAGE,a1],a5
    move.l a0,-[a7]
    move.l a1,-[a7]
    jsr [CloseDisk,pc]
    bra EndRequest
.endproc

;; Takes a control call.
;; In: a0 = the <IoParam>, a1 = the <DeviceEntry>
.proc ControlRequest
    move.l a5,-[a7]
    movea.l [DeviceEntry::STORAGE,a1],a5
    move.l a0,-[a7]
    move.l a1,-[a7]
    jsr [ControlDisk,pc]
    bra EndRequest
.endproc

;; Takes a status call.
;; In: a0 = the <IoParam>, a1 = the <DeviceEntry>
.proc StatusRequest
    move.l a5,-[a7]
    movea.l [DeviceEntry::STORAGE,a1],a5
    move.l a0,-[a7]
    move.l a1,-[a7]
    jsr [GetStatus,pc]
    bra EndRequest
.endproc

;; Takes a read or a write.
;; In: a0 = the <IoParam>, a1 = the <DeviceEntry>
.proc ReadWriteRequest
    move.l a5,-[a7]
    movea.l [DeviceEntry::STORAGE,a1],a5
    move.l a0,-[a7]
    move.l a1,-[a7]
    jsr [ReadWriteDisk,pc]
.endproc
; Falls into <EndRequest>.

;; Takes the <DeviceEntry>, the <IoParam> and the caller's A5 off the stack again, and tells the system the result.
;; In: d0 = the result, a word: <GOES_ON> for a transfer that ends later, 0, or an error, (a7) = the <DeviceEntry>,
;;   4(a7) = the <IoParam>, 8(a7) = A5
.proc EndRequest
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    movea.l [a7]+,a5

    ;; The same without anything on the stack.
    Answer:
    cmpi.w #GOES_ON,d0
    bne IsDone
    moveq #0,d0
    bra Done

    IsDone:
    tst.w d0
    beq Finish
    move.w d0,[DriverError].w

    Finish:
    ; A call that didn't wait in the queue just returns. The end of the others is <JIODone>'s, which takes them off the
    ; queue and starts the next.
    btst #IMMEDIATE_BIT,[IoParam::TRAP,a0]
    bne Done
    move.l [JIODone].w,-[a7]

    Done:
    rts
.endproc

;; Goes on after a transfer: the SCSI Manager 4.3 calls it. If the request is done, it tells the system.
;; In: 4(a7) = the <TransferBlock>
;; Out: a7 = without the parameter
.proc FinishTransfer
    move.l [4,a7],-[a7]
    jsr [ContinueTransfer,pc]
    addq.l #4,a7
    tst.w d0
    bgt GoesOn
    beq TellSystem
    move.w d0,[DriverError].w

    TellSystem:
    ; <JIODone> takes the <DeviceEntry> in A1 and the result in D0.
    movem.l d2-d3/a2-a3,-[a7]
    move.l d0,-[a7]
    bsr.w GetDevice
    movea.l d0,a1
    move.l [a7]+,d0
    movea.l [JIODone].w,a2
    jsr [a2]
    movem.l [a7]+,d2-d3/a2-a3

    GoesOn:
    movea.l [a7]+,a0
    addq.l #4,a7
    jmp [a0]
.endproc

;; Appends a text to another. Each ends with a 0.
;; In: 4(a7) = the text that grows, 8(a7) = the other one
;; Out: d0 = 4(a7), a0-a1 = changed
;; Keeps: d1-d7, a2-a7
.proc AppendText
    movea.l [4,a7],a0
    move.l a0,d0

    FindEnd:
    tst.b [a0]+
    bne FindEnd
    movea.l [8,a7],a1
    subq.l #1,a0

    Copy:
    move.b [a1]+,[a0]+
    bne Copy
    rts
.endproc

;; The icon that the Finder has for the disks, with its mask, 32 by 32 points each, and then room for the text that
;; tells where the disk is, which <ControlDisk> makes.
DiskIcon:
    ; The picture.
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0111111111111111, %1111111111111110
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000100000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %0111111111111111, %1111111111111110
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    ; Its mask.
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0111111111111111, %1111111111111110
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %0111111111111111, %1111111111111110
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
DiskPlace:
    .res ICON_TEXT_BYTES

;; The icon for the disks of ProDOS, as <DiskIcon>.
ProDosIcon:
    ; The picture.
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000001111111110, %0111111111000000
    .dbyt %0000001000000010, %0100000001000000
    .dbyt %0000001110001110, %0111000111000000
    .dbyt %0000000010001000, %0001000100000000
    .dbyt %0000000010001000, %0001000100000000
    .dbyt %0000000010001000, %0001011000000000
    .dbyt %0000000010001000, %0001011000000000
    .dbyt %0000000010000000, %0001011000000000
    .dbyt %0000111101111001, %1110011001110000
    .dbyt %0001101101101101, %1011011011011000
    .dbyt %0001101101101101, %1011011011111000
    .dbyt %0001101101101101, %1011011011000000
    .dbyt %0000111101111001, %1110011001110000
    .dbyt %0000000001100001, %1001000100000000
    .dbyt %0111111101101001, %1001000101111110
    .dbyt %1000000001101001, %1001000100000001
    .dbyt %1000000010001000, %0001000100000001
    .dbyt %1000000010001000, %0001000100000001
    .dbyt %1000001110001110, %0111000111000001
    .dbyt %1000001000000010, %0100000001000001
    .dbyt %1000001111111110, %0111111111000001
    .dbyt %1000100000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %1000000000000000, %0000000000000001
    .dbyt %0111111111111111, %1111111111111110
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    ; Its mask.
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000011111111111, %1111111111100000
    .dbyt %0000011111111111, %1111111111100000
    .dbyt %0000011111111111, %1111111111100000
    .dbyt %0000011111111111, %1111111111100000
    .dbyt %0000011111111111, %1111111111100000
    .dbyt %0000000111111100, %0011111110000000
    .dbyt %0000000111111100, %0011111110000000
    .dbyt %0000000111111100, %0011111110000000
    .dbyt %0001111111111111, %1111111111111000
    .dbyt %0011111111111111, %1111111111111100
    .dbyt %0011111111111111, %1111111111111100
    .dbyt %0011111111111111, %1111111111111100
    .dbyt %0011111111111111, %1111111111111100
    .dbyt %0011111111111111, %1111111111111100
    .dbyt %0001111111111111, %1111111111111000
    .dbyt %0111111111111111, %1111111111111110
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %1111111111111111, %1111111111111111
    .dbyt %0111111111111111, %1111111111111110
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
    .dbyt %0000000000000000, %0000000000000000
ProDosPlace:
    .res ICON_TEXT_BYTES
.assert DiskPlace - DiskIcon = ICON_BYTES && ProDosPlace - ProDosIcon = ICON_BYTES, "An icon and its mask."
