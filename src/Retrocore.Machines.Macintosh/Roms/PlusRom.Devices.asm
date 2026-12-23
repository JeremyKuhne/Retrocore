; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Device Manager ($402030-$402567 and $402DB4-$403305)
;;
;; Drivers, such as the disk's and the serial ports', and the requests that programs make of them. Each open driver has
;; a device control entry (<DeviceEntry>), whose handle is in the unit table, <UTableBase>, and a queue of requests,
;; which are the callers' parameter blocks (<IoParam>). The driver works on the first, and says when it is done with
;; <FinishRequest>, which starts the next. A driver's number is -1 for the table's first entry, -2 for the second and so
;; on, and a file's is above 0, by which the traps for both tell them apart.
;;
;; *Inside Macintosh* (INSIDEMAC3) has the layouts of the entry and of a driver. The entry's first long,
;; <DeviceEntry::DRIVER>, is read as `[a1]`, which is shorter than with an offset of 0.

;; A device control entry, as offsets.
.enum DeviceEntry
    ;; The driver: its address when it is in the ROM, or else its handle.
    ;; Also: dCtlDriver (INSIDEMAC3)
    DRIVER = 0
    ;; The driver's flags, the high byte of <DriverHeader::FLAGS>: a byte.
    ;; Also: dCtlFlags (INSIDEMAC3)
    FLAGS = 4
    ;; What state the driver is in, a byte: <OPENED_BIT>, <IN_HEAP_BIT> and <ACTIVE_BIT>.
    STATE = 5
    ;; The queue's header.
    ;; Also: dCtlQueue (INSIDEMAC3)
    REQUESTS = 6
    ;; The first request, which the driver works on, or 0.
    ;; Also: dCtlQHead (INSIDEMAC3)
    FIRST_REQUEST = 8
    ;; The last request, or 0.
    ;; Also: dCtlQTail (INSIDEMAC3)
    LAST_REQUEST = 12
    ;; Where a read or a write starts.
    ;; Also: dCtlPosition (INSIDEMAC3)
    POSITION = 16
    ;; A handle to memory of the driver's own, or 0.
    ;; Also: dCtlStorage (INSIDEMAC3)
    STORAGE = 20
    ;; The driver's number.
    ;; Also: dCtlRefNum (INSIDEMAC3)
    REFERENCE = 24
    ;; The <Ticks> when a driver with a <DeviceEntry::DELAY> last got its time: a long.
    ;; Also: dCtlCurTicks (INSIDEMAC3)
    TICKS = 26
    ;; The desk accessory's window, or 0.
    ;; Also: dCtlWindow (INSIDEMAC3)
    WINDOW = 30
    ;; How often a driver that asks for time gets it, in ticks: a word.
    ;; Also: dCtlDelay (INSIDEMAC3)
    DELAY = 34
    ;; The events that a desk accessory takes, a bit each by <EventRecord::KIND>: a word.
    ;; Also: dCtlEMask (INSIDEMAC3)
    EVENTS = 36
    ;; The number of the driver's menu: a word.
    ;; Also: dCtlMenu (INSIDEMAC3)
    MENU = 38
.endenum

;; The bytes of a device control entry. The Macintosh SE has ten more, which its ROM clears and doesn't use.
DEVICE_ENTRY_BYTES = 40 + SE_ROM * 10

;; Of <DeviceEntry::FLAGS>, set for a driver that stays locked in memory while it is open.
;; Also: dNeedLock (INSIDEMAC3)
STAYS_LOCKED_BIT = 6

;; Of <DeviceEntry::STATE>, set while the driver is open.
;; Also: dOpened (INSIDEMAC3)
OPENED_BIT = 5

;; Of <DeviceEntry::STATE>, set for a driver that isn't in the ROM: <DeviceEntry::DRIVER> is a handle.
;; Also: dRAMBased (INSIDEMAC3)
IN_HEAP_BIT = 6

;; Of <DeviceEntry::STATE>, set while the driver works on a request.
;; Also: drvrActive (INSIDEMAC3)
ACTIVE_BIT = 7

;; Of a handle's master pointer, whose high byte has flags, set while its block is locked.
LOCKED_BIT = 7

;; The bits of <DeviceEntry::FLAGS> for the calls that a driver takes.
.enum Takes
    ;; Reads.
    ;; Also: dReadEnable (INSIDEMAC3)
    READ_BIT = 0
    ;; Writes.
    ;; Also: dWritEnable (INSIDEMAC3)
    WRITE_BIT = 1
    ;; Control calls.
    ;; Also: dCtlEnable (INSIDEMAC3)
    CONTROL_BIT = 2
    ;; Status calls.
    ;; Also: dStatEnable (INSIDEMAC3)
    STATUS_BIT = 3
    ;; A control call before a program's heap is made anew.
    ;; Also: dNeedGoodBye (INSIDEMAC2, INSIDEMAC3)
    GOODBYE_BIT = 4
.endenum

;; The start of a driver, as offsets. The routines are words, offsets from the driver's start.
.enum DriverHeader
    ;; The driver's flags, for <DeviceEntry::FLAGS>, in the high byte.
    ;; Also: drvrFlags (INSIDEMAC3)
    FLAGS = 0
    ;; The routine that opens the driver.
    ;; Also: drvrOpen (INSIDEMAC3)
    OPEN = 8
    ;; The routine that reads and writes.
    ;; Also: drvrPrime (INSIDEMAC3)
    PRIME = 10
    ;; The routine for control calls.
    ;; Also: drvrCtl (INSIDEMAC3)
    CONTROL = 12
    ;; The routine for status calls.
    ;; Also: drvrStatus (INSIDEMAC3)
    STATUS = 14
    ;; The routine that closes the driver.
    ;; Also: drvrClose (INSIDEMAC3)
    CLOSE = 16
    ;; The driver's name, after a byte with its length.
    ;; Also: drvrName (INSIDEMAC3)
    NAME = 18
.endenum

;; What <IoParam::PERMISSION> has to open a desk accessory, whose name doesn't start with a period.
OPEN_ACCESSORY = $40

;; The status code that <GetDriverStatus> answers itself, with the driver's device control entry.
STATUS_ENTRY = 1

;; Of a trap word, set for a call that doesn't wait in the queue.
;; Also: noQueueBit (INSIDEMAC3)
IMMEDIATE_BIT = 9

;; In <FetchByte>'s and <StashByte>'s results, set for the last byte of the request.
LAST_BYTE_BIT = 15

;; The result for a control call that the driver doesn't take.
;; Also: controlErr (INSIDEMAC3)
ERROR_CONTROL = -17

;; The result for a status call that the driver doesn't take.
;; Also: statusErr (INSIDEMAC3)
ERROR_STATUS = -18

;; The result for a read that the driver doesn't take.
;; Also: readErr (INSIDEMAC3)
ERROR_READ = -19

;; The result for a write that the driver doesn't take.
;; Also: writErr (INSIDEMAC3)
ERROR_WRITE = -20

;; The result for a driver's number that the unit table has no entry for.
;; Also: badUnitErr (INSIDEMAC3)
ERROR_BAD_UNIT = -21

;; The result for a device control entry with no driver.
;; Also: unitEmptyErr (INSIDEMAC3)
ERROR_NO_DRIVER = -22

;; The result for a driver that can't be opened as asked.
;; Also: openErr (INSIDEMAC3)
ERROR_OPEN = -23

;; The result of a driver that won't be closed.
;; Also: closErr (INSIDEMAC3)
ERROR_CLOSE = -24

;; The result for removing a driver that is open.
;; Also: dRemovErr (INSIDEMAC3)
ERROR_REMOVE = -25

;; The result of a request that <KillRequests> took back.
;; Also: abortErr (INSIDEMAC3)
ERROR_TAKEN_BACK = -27

;; The result for a driver that isn't open.
;; Also: notOpenErr (INSIDEMAC3)
ERROR_NOT_OPEN = -28

;; The Resource Manager's result for a resource that isn't there.
;; Also: resNotFound (INSIDEMAC3)
ERROR_NO_RESOURCE = -192

;; What <RomMapInsert> and the byte after it are set to for the next call of the Resource Manager to look in the ROM's
;; resources too, and to load what it finds.
LOOK_IN_ROM = $FFFF

;; Entries in <DriverVectors>.
;; Parameters:
;;   name = the routine
.macro DriverVector name
    .dbyt name - DriverVectors
.endmacro

;; Where the three routines for drivers are that they call by <JFetch>, <JStash> and <JIODone>, as <SetVectors> takes
;; them.
DriverVectors:
    DriverVector FetchByte
    DriverVector StashByte
    DriverVector FinishRequest

;; Gets the next byte that a write has for the driver.
;; In: a1 = the device control entry
;; Out: d0 = the byte, in the low byte, and <LAST_BYTE_BIT> set for the request's last
;; Keeps: d1-d7, a0-a7
.proc FetchByte
    bclr #LAST_BYTE_BIT,d0

    ; For both: moves the byte that <IoParam::ACTUAL> counts to.
    Next:
    movem.l d1/a2-a3,-[a7]
    move.l [DeviceEntry::FIRST_REQUEST,a1],d1
    beq NoRequest
    movea.l d1,a3
    move.l [IoParam::ACTUAL,a3],d1
    movea.l [IoParam::BUFFER,a3],a2
    bclr #LAST_BYTE_BIT,d0
    bne Stash
    move.b [0,a2,d1.l],d0
    bra Moved
    Stash:
    move.b d0,[0,a2,d1.l]
    Moved:
    addq.l #1,d1
    move.l d1,[IoParam::ACTUAL,a3]
    cmp.l [IoParam::COUNT,a3],d1
    blt Done
    bset #LAST_BYTE_BIT,d0
    Done:
    ext.l d0
    movem.l [a7]+,d1/a2-a3
    rts
.endproc

;; Shows a system error: there is no request, it isn't one, or a driver's entry was purged. The error isn't supposed to
;; return, and goes on into <StashByte> if it does.
.proc NoRequest
    moveq #SystemError::IO_SYSTEM,d0
    Trap SysError
.endproc

;; Puts the next byte that a read gets from the driver.
;; In: d0 = the byte, a1 = the device control entry
;; Out: d0 = <LAST_BYTE_BIT> set for the last byte that the request asks for
;; Keeps: d1-d7, a0-a7
.proc StashByte
    bset #LAST_BYTE_BIT,d0
    bra FetchByte::Next
.endproc

;; Finishes a request to read or write no bytes, without the driver. Goes on into <FinishRequest>.
;; In: a1 = the device control entry
.proc FinishEmptyRequest
    moveq #0,d0
.endproc

;; A driver's end of its first request: gives the caller the result and goes on with the next request.
;; In: d0 = the result, a word, a1 = the device control entry
.proc FinishRequest
    .if SE_ROM
    move.w d0,-[a7]
    bsr Finish
    move.w [a7]+,d0
    rts
    Finish:
    .endif
    move.l [DeviceEntry::FIRST_REQUEST,a1],d1
    beq UnlockDriver
    move sr,-[a7]
    move sr,d1 ; for <EndRequest>
    ori #INTERRUPTS_HELD,sr
    bsr StopDriver
    bsr EndRequest
    ori #INTERRUPTS_HELD,sr
    tst.l [DeviceEntry::FIRST_REQUEST,a1]
    bne QueueRequest::StartNext
    move [a7]+,sr
    rts
.endproc

;; Notes that a driver has nothing more to do. Goes on into <UnlockDriver>.
;; In: a1 = the device control entry
;; Keeps: d0-d7, a1-a7
.proc StopDriver
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
.endproc

;; Unlocks a driver and its device control entry, unless the driver has to stay locked. The entry's handle is found from
;; its block in the system heap: the long before a block is how far its master pointer is from the zone's start.
;; In: a1 = the device control entry
;; Keeps: d0-d7, a1-a7
.proc UnlockDriver
    btst #STAYS_LOCKED_BIT,[DeviceEntry::FLAGS,a1]
    bne Done
    movea.l [a1],a0
    bclr #LOCKED_BIT,[a0]
    movea.l [SysZone].w,a0
    adda.l [-4,a1],a0
    bclr #LOCKED_BIT,[a0]
    Done:
    rts
.endproc

;; Takes the first request out of the queue, gives it its result, and calls its completion routine.
;; In: d0 = the result, a word: one above 0 is kept as 0, d1 = what the status register is to be once the request is out
;; of the queue, a1 = the device control entry
;; Keeps: d3-d7, a1-a7
.proc EndRequest
    movea.l [DeviceEntry::FIRST_REQUEST,a1],a0
    cmpi.w #DRIVER_REQUEST,[IoParam::TYPE,a0]
    bne NoRequest
    move.l [a0],[DeviceEntry::FIRST_REQUEST,a1]
    bne Removed
    clr.l [DeviceEntry::LAST_REQUEST,a1]
    Removed:
    move d1,sr
    move.w d0,[IoParam::RESULT,a0]
    ble ResultSet
    clr.w [IoParam::RESULT,a0]
    ResultSet:
    move.l [IoParam::COMPLETION,a0],d1
    beq Done
    move.l a1,-[a7]
    movea.l d1,a1
    ext.l d0
    jsr [a1]
    movea.l [a7]+,a1
    Done:
    rts
.endproc

;; Puts a request in a driver's queue, and starts the driver if it isn't working.
;; In: a0 = the request, a1 = the device control entry
;; Out: d0 = 0 when the driver was at work already, or as <CallDriver> has it
.proc QueueRequest
    move.l a1,d1
    lea [DeviceEntry::REQUESTS,a1],a1
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    jsr [Enqueue,pc]
    movea.l d1,a1

    ; With the status register to go back to on the stack.
    StartNext:
    bset #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    beq Start
    moveq #0,d0
    move [a7]+,sr
    rts
    Start:
    move [a7]+,sr
    movea.l [DeviceEntry::FIRST_REQUEST,a1],a0
.endproc

;; Has a driver start on a request: finds which of its routines is for it, and for a read or a write also where it
;; starts. Goes on into <CallDriver>.
;; In: a0 = the request, a1 = the device control entry
.proc StartRequest
    moveq #DriverHeader::CONTROL,d1
    cmpi.b #Traps::Control & $FF,[IoParam::TRAP + 1,a0]
    beq CallDriver
    moveq #DriverHeader::STATUS,d1
    cmpi.b #Traps::Status & $FF,[IoParam::TRAP + 1,a0]
    beq CallDriver
    tst.l [IoParam::COUNT,a0]
    beq.w FinishEmptyRequest

    ; The mode's low two bits: 0 is where the driver is, 1 from the start, and 3 from where it is. The rotation leaves
    ; bit 0 as the sign and bit 1 as the carry.
    move.w [IoParam::POSITION_MODE,a0],d0
    move.l [IoParam::POSITION,a0],d1
    roxr.b #2,d0
    bpl PositionSet
    bcc SetPosition
    add.l [DeviceEntry::POSITION,a1],d1
    SetPosition:
    move.l d1,[DeviceEntry::POSITION,a1]
    PositionSet:
    moveq #DriverHeader::PRIME,d1
.endproc

;; Calls a routine of a driver. When the driver is in the heap, it and its device control entry are locked first, and it
;; is loaded again if it was purged.
;; In: d1 = where in <DriverHeader> the routine is, a0 = the parameter block, a1 = the device control entry
;; Out: d0 = the driver's result, or an error, zero and negative = as that is
;; Keeps: d3-d7, a1-a7
.proc CallDriver
    move.l [a1],d0
    bne HasDriver
    moveq #ERROR_NO_DRIVER,d0
    move.w d0,[IoParam::RESULT,a0]
    rts
    HasDriver:
    movem.l d3-d7/a1-a6,-[a7]
    movea.l d0,a2
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    beq HasAddress

    ; Its entry, as <UnlockDriver> finds it, and the driver.
    movea.l [SysZone].w,a3
    adda.l [-4,a1],a3
    bset #LOCKED_BIT,[a3]
    tst.l [a2]
    bne Loaded
    move.l a2,-[a7]
    Trap LoadResource
    move.w [ResErr].w,d0
    bne LoadFailed
    Loaded:
    .if SE_ROM
    exg a0,a2
    Trap HLock
    exg a0,a2
    .else
    bset #LOCKED_BIT,[a2]
    .endif
    move.l [a2],-[a7]
    clr.b [a7]
    movea.l [a7]+,a2
    HasAddress:
    move.w [0,a2,d1.w],d1
    moveq #0,d0
    jsr [0,a2,d1.w]
    bra Done
    LoadFailed:
    move.w d0,[IoParam::RESULT,a0]
    Done:
    ext.l d0
    movem.l [a7]+,d3-d7/a1-a6
    rts
.endproc

;; Finds a driver's device control entry for a call. For a number that the unit table has no entry for, it returns
;; <ERROR_BAD_UNIT> to the call's caller.
;; In: d2 = the driver's number, d5 = the parameter block, (a7) = the return address and then the call's D3 to D5, A2
;;   and A3, and in the Macintosh SE A4
;; Out: a1 = the entry, a2 = its handle
;; Keeps: d0, d1, d3-d7, a0, a3-a7
.proc FindEntry
    not.w d2
    bmi BadUnit
    cmp.w [UnitCount].w,d2
    bge BadUnit
    asl.w #2,d2
    movea.l [UTableBase].w,a1
    move.l [0,a1,d2.w],d2
    beq BadUnit
    movea.l d2,a2
    move.l [a2],d2
    beq.w NoRequest
    movea.l d2,a1
    rts
    BadUnit:
    movea.l d5,a0
    .if SE_ROM
    movem.l [a7]+,d0/d3-d5/a2-a4
    .else
    movem.l [a7]+,d0/d3-d5/a2-a3
    .endif
    moveq #ERROR_BAD_UNIT,d0
    move.w d0,[IoParam::RESULT,a0]
    rts
.endproc

;; Goes on to open a file, as the name isn't a driver's, except for a desk accessory's, which gets an error.
;; In: d5 = the parameter block, (a7) = the call's D3 to D5, A2 and A3, and in the Macintosh SE A4
.proc OpenOther
    movea.l d5,a0
    move.w [IoParam::TRAP,a0],d1
    .if SE_ROM
    movem.l [a7]+,d3-d5/a2-a4
    .else
    movem.l [a7]+,d3-d5/a2-a3
    .endif
    cmpi.b #OPEN_ACCESSORY,[IoParam::PERMISSION,a0]
    beq NoAccessory
    jmp [OpenFile,pc]
    NoAccessory:
    moveq #ERROR_OPEN,d0
    bra.w OpenFileOrDriver::SetResult
.endproc

;; Opens a file, or a driver, whose name starts with a period: the Open trap. A driver that isn't in the unit table is
;; looked for in the resources.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too for a call that waits
.proc OpenFileOrDriver
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    move.l a0,d5
    move.w d1,[IoParam::TRAP,a0]
    move.w [IoParam::PERMISSION - 1,a0],d2
    movea.l [IoParam::NAME,a0],a0
    moveq #0,d1
    move.b [a0]+,d1
    cmpi.b #OPEN_ACCESSORY,d2
    .if SE_ROM
    beq.w IsDriver
    .else
    beq IsDriver
    .endif
    cmpi.b #'.',[a0]
    bne OpenOther

    ; Looks through the unit table for a driver of that name. D4 is the driver's number.
    IsDriver:
    movea.l [UTableBase].w,a3
    move.w [UnitCount].w,d2
    moveq #-1,d4
    NextUnit:
    move.l [a3]+,d0
    beq NotThis
    movea.l d0,a2
    move.l [a2],d0
    beq NotThis
    movea.l d0,a1
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    movea.l [a1],a1
    beq HasAddress
    move.l a1,d0
    beq NotThis
    movea.l [a1],a1
    HasAddress:
    move.l a1,d0
    beq NotThis
    lea [DriverHeader::NAME,a1],a1

    ; The names' lengths, as the trap takes them.
    move.l d1,d0
    swap d0
    move.b [a1]+,d0
    cmp.b d0,d1
    bne NotThis
    Trap CmpString
    beq.w Found
    NotThis:
    subq.w #1,d4
    subq.w #1,d2
    bgt NextUnit

    ; Not there: a resource of the type 'DRVR'.
    subq.w #4,a7
    move.l #'D' << 24 | 'R' << 16 | 'V' << 8 | 'R',-[a7]
    movea.l d5,a0
    move.l [IoParam::NAME,a0],-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetNamedResource
    move.l [a7]+,d3
    bne HasResource
    move.w [ResErr].w,d0
    beq.w OpenOther
    cmpi.w #ERROR_NO_RESOURCE,d0
    beq.w OpenOther
    bra.w Return

    ; Its number is that of its unit.
    HasResource:
    clr.w -[a7]
    move.l a7,d0
    move.l d3,-[a7]
    move.l d0,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResInfo
    move.w [a7]+,d4
    not.w d4
    move.w d4,d0
    bsr.w FindUnit
    bmi.w Return
    bne HasEntry

    ; The unit is free, and gets an entry, low in the heap for a driver that stays locked.
    move.w d4,d0
    movea.l d3,a0
    movea.l [a0],a0
    btst #STAYS_LOCKED_BIT,[a0]
    beq NotLocked
    Trap DrvrInstall, IN_SYSTEM
    bra Installed
    NotLocked:
    Trap DrvrInstall
    Installed:
    bne.w Return
    HasEntry:
    move.w d4,d2
    bsr.w FindEntry
    bset #OPENED_BIT,[DeviceEntry::STATE,a1]
    .if SE_ROM
    bne.w Found
    .else
    bne Found
    .endif

    ; Fills the entry in from the driver's start. A driver in the ROM has its address there, and not its handle.
    moveq #1 << IN_HEAP_BIT,d0
    move.l d3,[a1]
    movea.l d3,a0
    move.l [a0],d3
    and.l [Lo3Bytes].w,d3
    .if SE_ROM
    move.l [ROMBase].w,-[a7]
    clr.b [a7]
    cmp.l [a7]+,d3
    bcs KindFound
    .else
    cmp.l [ROMBase].w,d3
    blt KindFound
    .endif
    move.l d3,[a1]
    moveq #0,d0
    KindFound:
    movea.l d3,a0
    move.w [a0]+,[DeviceEntry::FLAGS,a1]
    move.b d0,[DeviceEntry::STATE,a1]
    move.l [a0]+,[DeviceEntry::DELAY,a1]
    move.w [a0]+,[DeviceEntry::MENU,a1]

    ; Locks a driver that stays so, and its entry.
    Found:
    movea.l [a2],a1
    btst #STAYS_LOCKED_BIT,[DeviceEntry::FLAGS,a1]
    beq LockDone
    movea.l [a1],a0
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    beq DriverLocked
    .if SE_ROM
    Trap HLock
    DriverLocked:
    movea.l a2,a0
    Trap HLock
    .else
    bset #LOCKED_BIT,[a0]
    DriverLocked:
    bset #LOCKED_BIT,[a2]
    .endif
    LockDone:
    movea.l d5,a0
    move.w d4,[IoParam::REFERENCE,a0]

    ; Does the driver take what it is opened for? The permission's bits are those of <Takes>.
    moveq #ERROR_OPEN,d0
    move.b [DeviceEntry::FLAGS,a1],d1
    move.w d1,d2
    or.b [IoParam::PERMISSION,a0],d1
    eor.b d2,d1
    andi.b #1 << Takes::READ_BIT | 1 << Takes::WRITE_BIT,d1
    .if SE_ROM
    bne.w Return
    .else
    bne Return
    .endif

    ; A driver that is open already isn't called, but a desk accessory is.
    bset #OPENED_BIT,[DeviceEntry::STATE,a1]
    beq CallIt
    cmpi.b #OPEN_ACCESSORY,[IoParam::PERMISSION,a0]
    bne ReturnNoError
    CallIt:
    moveq #DriverHeader::OPEN,d1
    bsr.w CallDriver
    .if SE_ROM
    bpl IsOpen
    .else
    bpl UnlockUnlessKept
    .endif
    movea.l d5,a0
    clr.w [IoParam::REFERENCE,a0]
    bclr #OPENED_BIT,[DeviceEntry::STATE,a1]
    bra Unlock
    .if SE_ROM
    IsOpen:
    nop
    .endif
    UnlockUnlessKept:
    btst #STAYS_LOCKED_BIT,[DeviceEntry::FLAGS,a1]
    bne Return
    Unlock:
    movea.l [a1],a0
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    beq Return
    .if SE_ROM
    exg d0,d3
    Trap HUnlock
    exg d0,d3
    .else
    bclr #LOCKED_BIT,[a0]
    .endif
    btst #STAYS_LOCKED_BIT,[DeviceEntry::FLAGS,a1]
    bne Return
    .if SE_ROM
    movea.l a2,a0
    exg d0,d3
    Trap HUnlock
    exg d0,d3
    .else
    bclr #LOCKED_BIT,[a2]
    .endif
    Return:
    movea.l d5,a0
    .if SE_ROM
    movem.l [a7]+,d3-d5/a2-a4
    .else
    movem.l [a7]+,d3-d5/a2-a3
    .endif
    SetResult:
    move.w d0,[IoParam::RESULT,a0]
    rts
    ReturnNoError:
    moveq #0,d0
    bra Return
.endproc

;; Closes a file or a driver: the Close trap. A driver is let finish first.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too for a call that waits
.proc CloseFileOrDriver
    move.w [IoParam::REFERENCE,a0],d2
    bmi IsDriver
    jmp [CloseFile,pc]
    IsDriver:
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    move.l a0,d5
    bsr.w FindEntry
    btst #OPENED_BIT,[DeviceEntry::STATE,a1]
    beq OpenFileOrDriver::ReturnNoError
    Wait:
    btst #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    bne Wait
    moveq #DriverHeader::CLOSE,d1
    bsr.w CallDriver
    cmpi.w #ERROR_CLOSE,d0
    beq OpenFileOrDriver::UnlockUnlessKept
    bclr #OPENED_BIT,[DeviceEntry::STATE,a1]
    bra OpenFileOrDriver::Unlock
.endproc

;; Reads from a file or a driver: the Read trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too for a call that waits
.proc ReadFileOrDriver
    move.w [IoParam::REFERENCE,a0],d2
    bmi IsDriver
    jmp [ReadFile,pc]
    IsDriver:
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    moveq #ERROR_READ,d0
    moveq #Takes::READ_BIT,d4

    ; For the other calls too: D0 is the error when the driver doesn't take the call, and D4 the bit of <Takes> for it.
    Request:
    move.l a0,d5
    bsr.w FindEntry
    cmpi.b #Traps::Write & $FF,d1
    bgt CountCleared
    clr.l [IoParam::ACTUAL,a0]
    CountCleared:
    move.w #1,[IoParam::RESULT,a0]
    move.w d1,[IoParam::TRAP,a0]
    move.w #DRIVER_REQUEST,[IoParam::TYPE,a0]
    btst d4,[DeviceEntry::FLAGS,a1]
    .if SE_ROM
    movem.l [a7]+,d3-d5/a2-a4
    .else
    movem.l [a7]+,d3-d5/a2-a3
    .endif
    beq SetResult
    moveq #ERROR_NOT_OPEN,d0
    btst #OPENED_BIT,[DeviceEntry::STATE,a1]
    beq SetResult
    btst #IMMEDIATE_BIT,d1
    bne.w StartRequest
    btst #ASYNCHRONOUS_BIT,d1
    bne.w QueueRequest

    ; Waits for the driver, whose interrupts go on with the request.
    clr.l [IoParam::COMPLETION,a0]
    move.l a0,-[a7]
    bsr.w QueueRequest
    movea.l [a7]+,a0
    Wait:
    move.w [IoParam::RESULT,a0],d0
    bgt Wait
    ext.l d0
    SetResult:
    move.w d0,[IoParam::RESULT,a0]
    rts
.endproc

;; Writes to a file or a driver: the Write trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too for a call that waits
.proc WriteFileOrDriver
    move.w [IoParam::REFERENCE,a0],d2
    bmi IsDriver
    jmp [WriteFile,pc]
    IsDriver:
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    moveq #ERROR_WRITE,d0
    moveq #Takes::WRITE_BIT,d4
    bra ReadFileOrDriver::Request
.endproc

;; Tells a driver something: the Control trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too for a call that waits
.proc ControlDriver
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    move.w [IoParam::REFERENCE,a0],d2
    moveq #ERROR_CONTROL,d0
    moveq #Takes::CONTROL_BIT,d4
    bra ReadFileOrDriver::Request
.endproc

;; Asks a driver something: the Status trap. The code <STATUS_ENTRY> gets the handle of the driver's device control
;; entry, which the driver isn't asked for.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too for a call that waits
.proc GetDriverStatus
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    move.w [IoParam::REFERENCE,a0],d2
    move.l a0,d5
    cmpi.w #STATUS_ENTRY,[IoParam::CONTROL_CODE,a0]
    beq GetEntry
    moveq #ERROR_STATUS,d0
    moveq #Takes::STATUS_BIT,d4
    bra.w ReadFileOrDriver::Request
    GetEntry:
    bsr.w FindEntry
    move.l a2,[IoParam::CONTROL_PARAMETERS,a0]
    bra.w OpenFileOrDriver::ReturnNoError
.endproc

;; Takes back all the requests a driver has: the KillIO trap. The driver, which has a control code for it, stops at
;; once.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc KillRequests
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    move.w [IoParam::REFERENCE,a0],d2
    move.l a0,d5
    bsr.w FindEntry
    move.w #CONTROL_KILL,[IoParam::CONTROL_CODE,a0]
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    moveq #DriverHeader::CONTROL,d1
    moveq #ERROR_CONTROL,d0
    moveq #Takes::CONTROL_BIT,d4
    btst d4,[DeviceEntry::FLAGS,a1]
    beq Done
    moveq #ERROR_NOT_OPEN,d0
    btst #OPENED_BIT,[DeviceEntry::STATE,a1]
    beq Done
    bsr.w CallDriver
    bne Done
    NextRequest:
    tst.l [DeviceEntry::FIRST_REQUEST,a1]
    beq Stopped
    moveq #ERROR_TAKEN_BACK,d0
    move.w #INTERRUPTS_ON | INTERRUPTS_HELD,d1
    bsr.w EndRequest
    bra NextRequest
    Stopped:
    bsr.w StopDriver
    moveq #0,d0
    Done:
    move [a7]+,sr
    bra.w OpenFileOrDriver::Return
.endproc

;; Makes a device control entry for a driver, empty but for its number and <IN_HEAP_BIT>, and puts it in the unit table:
;; the DrvrInstall trap. A unit that has an entry keeps it, emptied.
;; In: d0 = the driver's number, a word, a0 = the driver, which isn't used, d1 = the trap word, whose <ASYNCHRONOUS_BIT>
;; asks for a place low in the heap
;; Out: d0 = 0, or an error, a0 = the entry's handle
;; Keeps: d3-d7, a2-a7
.proc DrvrInstall
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    movea.l a0,a3
    move.l d0,d3
    bsr FindUnit
    bmi Return
    bne HasEntry
    btst #ASYNCHRONOUS_BIT,d1
    beq MakeEntry
    moveq #DEVICE_ENTRY_BYTES,d0
    Trap ResrvMem, IN_SYSTEM
    MakeEntry:
    moveq #DEVICE_ENTRY_BYTES,d0
    Trap NewHandle, IN_SYSTEM
    bne Return
    HasEntry:
    moveq #DEVICE_ENTRY_BYTES - 1,d0
    movea.l [a0],a1
    NextByte:
    clr.b [a1]+
    dbf d0,NextByte
    move.l a0,[a2]
    movea.l [a0],a3
    bset #IN_HEAP_BIT,[DeviceEntry::STATE,a3]
    move.w d3,[DeviceEntry::REFERENCE,a3]
    ReturnNoError:
    moveq #0,d0
    Return:
    .if SE_ROM
    movem.l [a7]+,d3-d5/a2-a4
    .else
    movem.l [a7]+,d3-d5/a2-a3
    .endif
    rts
.endproc

;; Finds a driver's place in the unit table.
;; In: d0 = the driver's number, a word
;; Out: a2 = the place, a0 = the entry's handle there, d0 = that without its flags, 0 for none, or <ERROR_BAD_UNIT>,
;; zero = set when there is no entry, negative = set for the error
;; Keeps: d1-d7, a1, a3-a7
.proc FindUnit
    not.w d0
    bmi BadUnit
    cmp.w [UnitCount].w,d0
    bge BadUnit
    asl.w #2,d0
    movea.l [UTableBase].w,a2
    adda.w d0,a2
    movea.l [a2],a0
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    rts
    BadUnit:
    moveq #ERROR_BAD_UNIT,d0
    rts
.endproc

;; Takes a driver that isn't open out of the unit table, with its device control entry and its resource: the DrvrRemove
;; trap.
;; In: d0 = the driver's number, a word
;; Out: d0 = 0, or an error
;; Keeps: d3-d7, a2-a7
.proc DrvrRemove
    .if SE_ROM
    movem.l d3-d5/a2-a4,-[a7]
    .else
    movem.l d3-d5/a2-a3,-[a7]
    .endif
    bsr FindUnit
    bmi DrvrInstall::Return
    beq DrvrInstall::ReturnNoError
    movea.l a2,a3
    movea.l d0,a2
    movea.l [a2],a1
    btst #OPENED_BIT,[DeviceEntry::STATE,a1]
    bne IsOpen
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    beq Released
    move.l [a1],-[a7]
    Trap ReleaseResource
    Released:
    movea.l a2,a0
    .if SE_ROM
    Trap DisposHandle, IN_SYSTEM
    .else
    Trap DisposHandle
    .endif
    clr.l [a3]
    bra DrvrInstall::ReturnNoError
    IsOpen:
    moveq #ERROR_REMOVE,d0
    bra DrvrInstall::Return
.endproc

;; Adds a drive to the drive queue: the AddDrive trap.
;; In: d0 = the drive's number, a word, and its driver's, a0 = the drive's entry (<Drive>)
;; Out: d0 = 0
;; Keeps: d1-d7, a0, a2-a7
.proc AddDrive
    move.l d0,[Drive::NUMBER,a0]
    lea [DrvQHdr].w,a1
    jsr [Enqueue,pc]
    moveq #0,d0
    rts
.endproc
