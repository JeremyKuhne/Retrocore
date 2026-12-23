; retrocore: style=strict
;; Macintosh Plus ROM: the printer's driver ($417844-$4179B7)
;;
;; The driver .Print, resource 'DRVR' 2. It only stands for the chosen printer's own driver, which is in that printer's
;; file in the System Folder. At its first call it gets that driver, puts it in its own place, and has it do the call.

;; The number of the resource with the name of the chosen printer's file, a string, and of the driver in that file.
PRINTER_RESOURCE = $E000

;; The number of <PrinterDriver>.
PRINTER_DRIVER = 2

;; The calls that <PrinterDriver> takes: all.
PRINTER_CALLS = RomDriver::READS | RomDriver::WRITES | RomDriver::CONTROLS | RomDriver::ANSWERS

;; The type of a driver's resource, 'DRVR'.
DRIVER_RESOURCE = $44525652

;; The bytes of the parameter block that <UseVolume> makes.
VOLUME_BLOCK_BYTES = $40

    RomBlock 0, PrinterDriver, SoundDriver

;; The driver .Print, from its <DriverHeader> on.
PrinterDriver:
    DriverStart PrinterDriver, PRINTER_CALLS, OpenPrinter, PrimePrinter, ControlPrinter, PrinterStatus, ClosePrinter
    .byte 6, ".Print", $20
    .byte 0, 0

    ; The resource's type and number, and another number, which nothing uses.
    .byte "DRVR"
    .dbyt PRINTER_DRIVER, 25

;; Opens the printer's driver, with the chosen printer's.
;; In: a0 = the request, a1 = the driver's <DeviceEntry>
.proc OpenPrinter
    moveq #DriverHeader::OPEN,d1
    bra CallPrinter
.endproc

;; Reads or writes, as <OpenPrinter> opens.
;; In: a0 = the request, a1 = the driver's <DeviceEntry>
.proc PrimePrinter
    moveq #DriverHeader::PRIME,d1
    bra CallPrinter
.endproc

;; Does a control call, as <OpenPrinter> opens.
;; In: a0 = the request, a1 = the driver's <DeviceEntry>
.proc ControlPrinter
    moveq #DriverHeader::CONTROL,d1
    bra CallPrinter
.endproc

;; Does a status call, as <OpenPrinter> opens.
;; In: a0 = the request, a1 = the driver's <DeviceEntry>
.proc PrinterStatus
    moveq #DriverHeader::STATUS,d1
    bra CallPrinter
.endproc

;; Closes the driver, as <OpenPrinter> opens.
;; In: a0 = the request, a1 = the driver's <DeviceEntry>
.proc ClosePrinter
    moveq #DriverHeader::CLOSE,d1
    nop
.endproc

;; Loads the chosen printer's driver, has it take the place of <PrinterDriver>, and goes to its routine for this call.
;; When it can't, the call ends with the error, which <PrintErr> gets too.
;;
;; A printer's file without the driver ends the call with 0, as if it had worked: <GetResourceRoutine> doesn't set an
;; error when there is no such resource, and the ROM only looks at <ResErr> when it has got one.
;; In: d1 = where the routine is in <DriverHeader>, a0 = the request, a1 = the driver's <DeviceEntry>
.proc CallPrinter
    ; Room for the address to go to, and what has to be kept.
    subq.w #4,a7
    movem.l a0-a1,-[a7]
    move.w d1,-[a7]
    move.w [CurMap].w,-[a7]
    move.l a1,-[a7]

    ; Of the open resource files, the one opened last is the current one.
    movea.l [TopMapHndl].w,a0
    movea.l [a0],a0
    move.w [ResourceMap::REFERENCE,a0],[CurMap].w
    subq.w #4,a7
    move.w #PRINTER_RESOURCE,-[a7]
    Trap GetString
    movea.l [a7]+,a2
    bset #LOCKED_BIT,[a2]
    movea.l [a2],a1

    ; The printer's file, which is on the startup volume.
    bsr.w UseVolume
    move.w d0,-[a7]
    move.w [BootDrive].w,d0
    bsr.w UseVolume::SetFirst
    subq.w #2,a7
    move.l a1,-[a7]
    Trap OpenResFile
    move.l a2,-[a7]
    Trap ReleaseResource

    ; The file's number stays on the stack only until here.
    tst.w [a7]+
    bmi.w NoFile
    move.w [a7]+,d0
    bsr.w UseVolume::SetFirst

    ; Its driver.
    subq.w #4,a7
    move.l #DRIVER_RESOURCE,-[a7]
    move.w #PRINTER_RESOURCE,-[a7]
    Trap GetResource
    move.l [a7]+,d0
    beq.w Failed
    movea.l d0,a2
    move.w [ResErr].w,d0
    bmi.w Failed

    ; Has it take the place of this one, both in the System file's map and in the device control entry.
    move.l a2,-[a7]
    Trap DetachResource
    bsr.w FindPrinterEntry
    bne EntryKnown
    move.w #ERROR_NO_RESOURCE & $FFFF,d0
    bra Failed
    EntryKnown:
    move.l a2,[ResourceEntry::HANDLE,a3]
    movea.l [a7]+,a0
    movea.l [a2],a1
    move.b [a1],[DeviceEntry::FLAGS,a0]
    bset #IN_HEAP_BIT,[DeviceEntry::STATE,a0]
    move.l a2,[a0]
    move.w [a7]+,[CurMap].w

    ; Goes to its routine, with the registers as they were.
    move.w [a7]+,d1
    bset #LOCKED_BIT,[a2]
    movea.l [a2],a0
    move.w [0,a0,d1.w],d1
    lea [0,a0,d1.w],a0
    move.l a0,[2 * 4,a7]
    movem.l [a7]+,a0-a1
    rts
    NoFile:
    move.w [a7]+,d0
    bsr.w UseVolume::SetFirst
    move.w #ERROR_NO_RESOURCE_FILE & $FFFF,d0
    Failed:
    move.w d0,[PrintErr].w
    movea.l [a7]+,a0
    move.w [a7]+,[CurMap].w
    move.w [a7]+,d1
    movem.l [a7]+,a0-a1
    addq.w #4,a7

    ; The request is over, unless it was one that doesn't wait in the queue.
    btst #IMMEDIATE_BIT,[IoParam::TRAP,a0]
    bne GoBack
    move.l [JIODone].w,-[a7]
    GoBack:
    rts
.endproc

;; Gets the default volume.
;; Out: d0 = its number, a word, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc UseVolume
    moveq #0,d0

    ;; Makes a volume the default one.
    ;; In: d0 = its number, a word, or 0 to leave it as it is
    ;; Out: d0 = the default volume's number then, a word, a0 = changed
    ;; Keeps: d1-d7, a1-a7
    SetFirst:
    suba.w #VOLUME_BLOCK_BYTES,a7
    movea.l a7,a0
    move.w d0,[IoParam::VOLUME,a0]
    clr.l [IoParam::NAME,a0]
    Trap SetVol
    Trap GetVol
    move.w [IoParam::VOLUME,a0],d0
    adda.w #VOLUME_BLOCK_BYTES,a7
    rts
.endproc

;; Finds <PrinterDriver>'s entry in the System file's map.
;; Out: a3 = its <ResourceEntry>, zero = set if there is none, a0 = changed
;; Keeps: d0-d7, a1-a2, a4-a7
.proc FindPrinterEntry
    movem.l d0-d1/a1-a2,-[a7]
    movea.w [ResLoad].w,a1

    ; Without loading it.
    clr.w [ResLoad].w
    subq.w #4,a7
    move.l #DRIVER_RESOURCE,-[a7]
    move.w #PRINTER_DRIVER,-[a7]
    Trap GetResource
    move.l [a7]+,d0
    beq Done
    subq.w #4,a7
    move.l d0,-[a7]
    Trap RsrcMapEntry
    move.l [a7]+,d0
    beq Done
    movea.l [SysMapHndl].w,a0
    move.l [a0],d1
    add.l d1,d0
    Done:
    movea.l d0,a3
    movem.w a1,[ResLoad].w
    movem.l [a7]+,d0-d1/a1-a2
    rts
.endproc
