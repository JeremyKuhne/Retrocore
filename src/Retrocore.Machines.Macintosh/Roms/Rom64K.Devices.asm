; retrocore: style=strict
;; Macintosh 64K ROM: the Device Manager ($4010C4-$401521)
;;
;; What programs call drivers by: Open, Close, Read, Write, Control, Status and KillIO, all with a parameter block, and
;; the table of the drivers, <UTableBase>, whose entries are handles to device control entries. A driver's number is -1
;; for the first unit and counts down. The first four also work on files and go on to the File Manager for those, whose
;; numbers are above 0.
;;
;; *Inside Macintosh*, Volume II (INSIDEMAC2), describes the calls and the drivers.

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

;; The bytes of a device control entry.
DEVICE_ENTRY_BYTES = 40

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

;; The result for removing a driver that is open.
;; Also: dRemovErr (INSIDEMAC3)
ERROR_REMOVE = -25

;; The result of a request that <KillRequests> took back.
;; Also: abortErr (INSIDEMAC3)
ERROR_TAKEN_BACK = -27

;; The result for a driver that isn't open.
;; Also: notOpenErr (INSIDEMAC3)
ERROR_NOT_OPEN = -28

;; Entries in <DriverVectors>.
;; Parameters:
;;   name = the routine
.macro DriverVector name
    .dbyt name - DriverVectors
.endmacro

;; How many of the first units <OpenFileOrDriver> compares a name with.
SEARCHED_UNITS = 9

;; How many bytes it has a driver's place in the heap freed for before it is locked, $80000: all there are.
COMPACT_BYTES = $080000

;; What a driver's <DriverHeader> says it takes, in the first word: the bits of <Takes>, and whether it stays locked.
.enum RomDriver
    READS = 1 << (8 + Takes::READ_BIT)
    WRITES = 1 << (8 + Takes::WRITE_BIT)
    CONTROLS = 1 << (8 + Takes::CONTROL_BIT)
    ANSWERS = 1 << (8 + Takes::STATUS_BIT)
    LOCKED = 1 << (8 + STAYS_LOCKED_BIT)
.endenum

;; The start of a driver's <DriverHeader>, up to its name. None of them asks for time or has a menu.
;; Parameters:
;;   driver = the header's start
;;   flags = what it takes, of <RomDriver>
;;   open = the routine that opens the driver
;;   prime = the one that reads and writes
;;   control = the one for control calls
;;   status = the one for status calls
;;   close = the one that closes it
.macro DriverStart driver, flags, open, prime, control, status, close
    .dbyt RomDriver::LOCKED | (flags), 0, 0, 0
    .dbyt open - driver, prime - driver, control - driver, status - driver, close - driver
.endmacro

;; What <ResourceInfoFrame>'s routine has on the stack: what GetResInfo says of the driver's resource.
.enum ResourceInfoFrame
    ;; The driver's number, a word.
    NUMBER = -4
    ;; Its type, a long.
    TYPE = -8
    ;; Its name, up to 255 characters after their length.
    NAME = -$010E
    LOCALS = -$010E
.endenum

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
    blt Return
    bset #LAST_BYTE_BIT,d0
    Return:
    tst.w d0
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

;; A driver's end of its first request: gives the caller the result and goes on with the next request. If the
;; request's trap word has <IMMEDIATE_BIT>, it only unlocks the driver.
;; In: d0 = the result, a word, a1 = the device control entry
.proc FinishRequest
    movea.l [DeviceEntry::FIRST_REQUEST,a1],a0
    btst #IMMEDIATE_BIT - 8,[IoParam::TRAP,a0]
    bne UnlockDriver
    move sr,-[a7]
    move sr,d1 ; for <EndRequest>
    ori #INTERRUPTS_HELD,sr
    bsr StopDriver
    bsr EndRequest
    tst.l [DeviceEntry::FIRST_REQUEST,a1]
    bne QueueRequest::StartNext
    rte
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

;; Takes the first request out of a driver's queue, and gives the caller the result and calls its completion routine.
;; In: d0 = the result, a word: one above 0 is kept as its negative, d1 = what the status register is to be once the
;; request is out of the queue, a1 = the device control entry
;; Out: d1, a0 = changed, d2-d7, a2-a6 = as the completion routine leaves them: the File Manager's go on with a call and
;; change them
;; Keeps: a1, a7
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

    ; The result is 0 or below: one above 0 was an error's number without its sign.
    neg.w [IoParam::RESULT,a0]
    ResultSet:
    move.l [IoParam::COMPLETION,a0],d1
    beq Done
    move.l a1,-[a7]
    movea.l d1,a1
    tst.w d0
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
    jsr [Enqueue,pc]
    movea.l d1,a1
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr

    ; With the status register to go back to on the stack.
    StartNext:
    bset #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    beq Start
    moveq #0,d0
    rte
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
;; Out: d0 = the driver's result, or an error, zero and negative = as the driver's routine leaves
;;   them, or as the error is
;; Keeps: d3-d7, a1-a7
.proc CallDriver
    move.l [a1],d0
    bne HasDriver
    moveq #ERROR_NO_DRIVER,d0
    move.w d0,[IoParam::RESULT,a0]
    rts
    HasDriver:
    movem.l d3-d7/a1-a6,-[a7]
    movea.l [a1],a2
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
    bset #LOCKED_BIT,[a2]
    move.l [a2],-[a7]
    clr.b [a7]
    movea.l [a7]+,a2
    HasAddress:
    move.w [0,a2,d1.w],d1
    moveq #0,d0
    jsr [0,a2,d1.w]
    bra Return
    LoadFailed:
    move.w d0,[IoParam::RESULT,a0]
    Return:
    movem.l [a7]+,d3-d7/a1-a6
    rts
.endproc

;; Finds a driver's device control entry. When there is no such driver this doesn't return to its caller, but
;; <ERROR_BAD_UNIT> to the call's caller.
;; In: d2 = the driver's number, (a7) = the return address and then the call's D3 to D5, A2 and A3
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
    movem.l [a7]+,d0/d3-d5/a2-a3
    moveq #ERROR_BAD_UNIT,d0
    rts
.endproc

;; Opens a driver or a file: the Open trap. The name is looked for in the resources first, among the drivers, and then
;; in the first units of the table for a driver in the ROM. What is in neither is a file.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error
.proc OpenFileOrDriver
    movem.l d3-d5/a2-a3,-[a7]
    move.l a0,d5
    move.w d1,[IoParam::TRAP,a0]

    ; No resources before the System file is open.
    tst.w [SysMap].w
    bmi LookInUnits
    subq.w #4,a7
    move.l #'D' << 24 | 'R' << 16 | 'V' << 8 | 'R',-[a7]
    movea.l [IoParam::NAME,a0],a3
    move.l a3,-[a7]
    Trap GetNamedResource
    move.l [a7]+,d3
    beq LookInUnits
    move.w [ResErr].w,d0
    bne Installed

    ; Its number is that of its unit.
    link a6,#ResourceInfoFrame::LOCALS
    move.l d3,-[a7]
    pea [ResourceInfoFrame::NUMBER,a6]
    pea [ResourceInfoFrame::TYPE,a6]
    pea [ResourceInfoFrame::NAME,a6]
    Trap GetResInfo
    move.w [ResourceInfoFrame::NUMBER,a6],d4
    not.w d4
    unlk a6
    move.w d4,d0
    bsr.w FindUnit
    bne HasEntry

    ; The unit is free, and gets an entry.
    move.w d4,d0
    Trap DrvrInstall
    Installed:
    bne.w Return
    HasEntry:
    move.w d4,d2
    bsr.w FindEntry

    ; Fills the entry in from the driver's start, even when the driver is open. The flags' low byte goes over
    ; <DeviceEntry::STATE>.
    move.l d3,[a1]
    movea.l d3,a0
    movea.l [a0],a0
    move.w [a0]+,[DeviceEntry::FLAGS,a1]
    move.l [a0]+,[DeviceEntry::DELAY,a1]
    move.w [a0]+,[DeviceEntry::MENU,a1]
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    bset #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    bra Found

    ; D4 is the driver's number. Drivers in the heap have been looked for already.
    LookInUnits:
    movea.l d5,a0
    movea.l [UTableBase].w,a3
    moveq #SEARCHED_UNITS,d2
    moveq #-1,d4
    NextUnit:
    move.l [a3]+,d0
    beq NotThis
    movea.l d0,a2
    move.l [a2],d0
    beq NotThis
    movea.l d0,a1
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    bne NotThis
    movem.l a0-a1,-[a7]
    movea.l [IoParam::NAME,a0],a0
    movea.l [a1],a1
    lea [DriverHeader::NAME,a1],a1

    ; The names' lengths, as the trap takes them.
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.b [a1]+,d0
    Trap CmpString
    movem.l [a7]+,a0-a1
    beq Found
    NotThis:
    subq.w #1,d4
    subq.w #1,d2
    bgt NextUnit

    ; Not a driver.
    move.w [IoParam::TRAP,a0],d1
    movem.l [a7]+,d3-d5/a2-a3
    jmp [OpenFile,pc]

    ; Locks a driver that stays so, and its entry, once the heap is packed so that they are out of the way.
    Found:
    btst #STAYS_LOCKED_BIT,[DeviceEntry::FLAGS,a1]
    beq LockDone
    moveq #COMPACT_BYTES >> 16,d0
    swap d0
    Trap CompactMem
    movea.l [a1],a0
    bset #LOCKED_BIT,[a0]
    bset #LOCKED_BIT,[a2]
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
    bne Return

    ; A driver in the ROM that is open already isn't called. One from a resource is, as filling in its entry has cleared
    ; its <OPENED_BIT>.
    bset #OPENED_BIT,[DeviceEntry::STATE,a1]
    bne ReturnNoError
    moveq #DriverHeader::OPEN,d1
    bsr.w CallDriver
    btst #STAYS_LOCKED_BIT,[DeviceEntry::FLAGS,a1]
    bne ReturnNoError
    moveq #0,d0
    Unlock:
    movea.l [a1],a0
    bclr #LOCKED_BIT,[a0]
    bclr #LOCKED_BIT,[a2]
    Return:
    movem.l [a7]+,d3-d5/a2-a3
    rts
    ReturnNoError:
    moveq #0,d0
    bra Return
.endproc

;; Closes a file or a driver: the Close trap. A driver is let finish first.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too for a file
.proc CloseFileOrDriver
    move.w [IoParam::REFERENCE,a0],d2
    bmi IsDriver
    jmp [CloseFile,pc]
    IsDriver:
    movem.l d3-d5/a2-a3,-[a7]
    bsr.w FindEntry
    btst #OPENED_BIT,[DeviceEntry::STATE,a1]
    beq OpenFileOrDriver::ReturnNoError
    Wait:
    btst #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    bne Wait
    moveq #DriverHeader::CLOSE,d1
    bsr.w CallDriver
    bclr #OPENED_BIT,[DeviceEntry::STATE,a1]
    bra OpenFileOrDriver::Unlock
.endproc

;; Reads from a file or a driver: the Read trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too when the request has ended. It stays 1 for a driver that
;;   isn't open or doesn't take the call
.proc ReadFileOrDriver
    move.w [IoParam::REFERENCE,a0],d2
    bmi IsDriver
    jmp [ReadFile,pc]
    IsDriver:
    movem.l d3-d5/a2-a3,-[a7]
    moveq #ERROR_READ,d0
    moveq #Takes::READ_BIT,d4

    ; For the other calls too: D0 is the error when the driver doesn't take the call, and D4 the bit of <Takes> for it.
    Request:
    bsr.w FindEntry
    cmpi.b #Traps::Write & $FF,d1
    bgt CountCleared
    clr.l [IoParam::ACTUAL,a0]
    CountCleared:
    move.w #1,[IoParam::RESULT,a0]
    move.w d1,[IoParam::TRAP,a0]
    move.w #DRIVER_REQUEST,[IoParam::TYPE,a0]
    btst d4,[DeviceEntry::FLAGS,a1]
    movem.l [a7]+,d3-d5/a2-a3
    beq Return
    moveq #ERROR_NOT_OPEN,d0
    btst #OPENED_BIT,[DeviceEntry::STATE,a1]
    beq Return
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
    Return:
    rts
.endproc

;; Writes to a file or a driver: the Write trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too when the request has ended. It stays 1 for a driver that
;;   isn't open or doesn't take the call
.proc WriteFileOrDriver
    move.w [IoParam::REFERENCE,a0],d2
    bmi IsDriver
    jmp [WriteFile,pc]
    IsDriver:
    movem.l d3-d5/a2-a3,-[a7]
    moveq #ERROR_WRITE,d0
    moveq #Takes::WRITE_BIT,d4
    bra ReadFileOrDriver::Request
.endproc

;; Tells a driver something: the Control trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too when the request has ended. It stays 1 for a driver that
;;   isn't open or doesn't take the call
.proc ControlDriver
    movem.l d3-d5/a2-a3,-[a7]
    move.w [IoParam::REFERENCE,a0],d2
    moveq #ERROR_CONTROL,d0
    moveq #Takes::CONTROL_BIT,d4
    bra ReadFileOrDriver::Request
.endproc

;; Asks a driver something: the Status trap. The code <STATUS_ENTRY> gets the handle of the driver's device control
;; entry, which the driver isn't asked for.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too when the request has ended. It stays 1 for a driver that
;;   isn't open or doesn't take the call
.proc GetDriverStatus
    movem.l d3-d5/a2-a3,-[a7]
    move.w [IoParam::REFERENCE,a0],d2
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
;; Out: d0 = 0, or an error
.proc KillRequests
    movem.l d3-d5/a2-a3,-[a7]
    move.w [IoParam::REFERENCE,a0],d2
    bsr.w FindEntry
    move.w #CONTROL_KILL,[IoParam::CONTROL_CODE,a0]
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    moveq #DriverHeader::CONTROL,d1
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
;; In: d0 = the driver's number, a word, a0 = the driver, which isn't used
;; Out: d0 = 0, or an error, a0 = the entry's handle
;; Keeps: d3-d7, a2-a7
.proc DrvrInstall
    movem.l d3-d5/a2-a3,-[a7]
    movea.l a0,a3
    move.l d0,d3
    bsr FindUnit
    bne HasEntry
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
    movem.l [a7]+,d3-d5/a2-a3
    rts
.endproc

;; Finds a driver's place in the unit table. When there is none this returns <ERROR_BAD_UNIT> to the call's caller, as
;; <FindEntry> does.
;; In: d0 = the driver's number, a word, (a7) = the return address and then the call's D3 to D5, A2 and A3
;; Out: a2 = the place, a0 = the handle there, d0 = as a0, zero = set when there is no entry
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
    rts
    BadUnit:
    bra.w FindEntry::BadUnit
.endproc

;; Takes a driver that isn't open out of the unit table, with its device control entry and its resource: the DrvrRemove
;; trap.
;; In: d0 = the driver's number, a word
;; Out: d0 = 0, or an error
;; Keeps: d3-d7, a2-a7
.proc DrvrRemove
    movem.l d3-d5/a2-a3,-[a7]
    bsr FindUnit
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
    Trap DisposHandle
    clr.l [a3]
    bra DrvrInstall::ReturnNoError
    IsOpen:
    moveq #ERROR_REMOVE,d0
    bra DrvrInstall::Return
.endproc
