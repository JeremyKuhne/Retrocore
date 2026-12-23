; retrocore: style=strict
;; Macintosh SE ROM: the Printing Manager's trap ($4127DA-$4129D5)
;;
;; <PrGlueRoutine>, the one trap for all of the Printing Manager's calls. A long says which. The ROM does the calls that
;; open and close the printer's file and those to its driver, .Print. For the rest it loads code from the chosen
;; printer's file: resources 'PDEF'.

;; The type of a resource with a printer's code, 'PDEF'.
PRINTER_CODE = $50444546

;; How many of the low bits of <PrintCall::CALL> aren't its number.
CALL_SHIFT = 3

;; The bit of a call's number, once shifted, that <PrintCall::CALL>'s <DRIVER_CALL_BIT> becomes.
DRIVER_CALL_NUMBER_BIT = 4

;; The bit of <PrintCall::CALL> that says that the ROM does the call.
DRIVER_CALL_BIT = 7

;; The bits of <PrintCall::CALL> that say how many bytes the result has.
RESULT_BYTES_BITS = 7

;; The bits of <PrintRecord::METHOD> and of <PrintMethod> that say how to print.
METHOD_BITS = 3

;; The bits of <PrintCall::ROUTINE> that say where the routine is.
ROUTINE_BITS = $7F

;; What <PrGlueRoutine> takes: a long that says what to do, and before it on the stack the call's parameters and the
;; room for its result.
.enum PrintCall
    ;; What to do, a byte: the call's number from bit 3 up, and in the low bits how many bytes its result has.
    ;; <DRIVER_CALL_BIT> is set when the ROM does it.
    CALL = 8
    ;; The number of the <PRINTER_CODE> with the routine, a byte, or 0 for the one that prints by <PrintMethod>.
    CODE = 9
    ;; How many bytes of parameters the call has: a byte.
    PARAMETER_BYTES = 10
    ;; Where the routine is from the start of the <PRINTER_CODE>, a byte. Bit 7 is set to unlock the code after the
    ;; call.
    ROUTINE = 11
    ;; The parameters: the last one comes first.
    PARAMETERS = 12
    ;; When the call opens a document, a handle to its <PrintRecord>, which is the first of three longs.
    RECORD = 20
.endenum

;; The part of a print record that the ROM uses.
.enum PrintRecord
    ;; How to print, a byte: 0 is a draft, 1 is to a file, and 2 and 3 are up to the printer.
    ;; Also: bJDocLoop (INSIDEMAC3)
    METHOD = 68
.endenum

;; The parameters of a control call to the printer's driver, in <PrintCall::PARAMETERS>.
.enum PrinterControl
    ;; The third parameter: a long.
    THIRD = 12
    ;; The second one: a long.
    SECOND = 16
    ;; The first one: a long.
    FIRST = 20
    ;; What to do: a word.
    CODE = 24
.endenum

;; The bytes of the parameter block that <PrGlueRoutine> makes for the driver.
PRINTER_BLOCK_BYTES = $32

;; The number of the printer's driver, as an open driver.
PRINTER_REFERENCE = -3

;; The status call that asks for a handle to the driver's <DeviceEntry>.
GET_DEVICE_ENTRY = 1

;; What <PrGlueRoutine> takes to open the driver, as <PrintCall> has it.
OPEN_PRINTER_DRIVER = $80000000

;; What <PrGlueRoutine> takes to close the driver, as <PrintCall> has it.
CLOSE_PRINTER_DRIVER = $88000000

;; Does a call of the Printing Manager: the PrGlue trap. Most calls leave how they went in <PrintErr>.
;;
;; The ROM does those whose <DRIVER_CALL_BIT> is set. By their numbers:
;;
;; - 0 opens the driver and 1 closes it
;; - 2 gets a handle to the driver's <DeviceEntry>, and 3 its version
;; - 4 is a control call to it, with <PrinterControl>
;; - 5 allows a driver in the heap to be purged, and 6 doesn't
;; - 7 gets <PrintErr>, and 8 sets it
;; - 9 opens the driver and the printer's file, and 10 closes both
;;
;; Other numbers are an error. After that error A3 and A4 come back changed: the parameter block is still on the stack
;; when they are taken from it.
;;
;; The other calls are a routine's in a <PRINTER_CODE>. Without that resource the call does nothing.
;; In: a7 = the return address, before <PrintCall::CALL>
;; Out: a7 = the result, if the call has one, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2, a5-a6
.proc PrGlueRoutine
    link a6,#0
    movem.l a3-a4,-[a7]
    moveq #0,d1
    move.b [PrintCall::CALL,a6],d1
    lsr.b #CALL_SHIFT,d1
    beq OpenDocument
    tst.b [PrintCall::CALL,a6]
    bmi CallDriver
    moveq #0,d2
    move.b [PrintCall::CODE,a6],d2
    bne LoadCode
    moveq #METHOD_BITS,d2
    and.b [PrintMethod].w,d2
    bra LoadCode

    ; A new document: the calls until its end go by its method.
    OpenDocument:
    movea.l [PrintCall::RECORD,a6],a0
    movea.l [a0],a0
    moveq #METHOD_BITS,d2
    and.b [PrintRecord::METHOD,a0],d2
    andi.b #~METHOD_BITS & $FF,[PrintMethod].w
    or.b d2,[PrintMethod].w

    LoadCode:
    clr.l -[a7]
    move.l #PRINTER_CODE,-[a7]
    move.w d2,-[a7]
    Trap GetResource
    move.l [a7]+,d0
    bne CodeLoaded
    move.w #ERROR_NO_RESOURCE & $FFFF,[PrintErr].w
    bra.w SkipCall

    ; The routine gets a copy of the parameters and of the room for the result.
    CodeLoaded:
    movea.l d0,a4
    movea.l a4,a0
    Trap HLock
    lea [PrintCall::PARAMETERS,a6],a0
    moveq #RESULT_BYTES_BITS,d0
    and.b [PrintCall::CALL,a6],d0
    add.b [PrintCall::PARAMETER_BYTES,a6],d0
    suba.w d0,a7
    movea.l a7,a1
    Trap BlockMove
    move.b [PrintCall::ROUTINE,a6],d0
    andi.b #ROUTINE_BITS,d0
    movea.l [a4],a0
    jsr [0,a0,d0.w]
    move.b [PrintCall::ROUTINE,a6],d0
    bpl StaysLocked
    movea.l a4,a0
    Trap HUnlock
    StaysLocked:
    bra.w GiveResult

    ; The ROM's own calls, with a parameter block for the driver.
    CallDriver:
    suba.w #PRINTER_BLOCK_BYTES,a7
    lea [UseVolume::PrinterName,pc],a0
    move.l a0,[IoParam::NAME,a7]
    move.w #PRINTER_REFERENCE & $FFFF,[IoParam::REFERENCE,a7]
    clr.b [IoParam::PERMISSION,a7]
    movea.l a7,a0
    moveq #0,d0
    bclr #DRIVER_CALL_NUMBER_BIT,d1
    add.w d1,d1
    move.w [DriverCalls,pc,d1.w],d1
    jmp [DriverCalls,pc,d1.w]

    ; Where the call of each number is from here.
    DriverCalls:
    .dbyt OpenDriver - DriverCalls, CloseDriver - DriverCalls
    .dbyt GetEntry - DriverCalls, GetVersion - DriverCalls
    .dbyt ControlDriver - DriverCalls
    .dbyt AllowPurge - DriverCalls, PreventPurge - DriverCalls
    .dbyt GetError - DriverCalls, SetError - DriverCalls
    .dbyt OpenAll - DriverCalls, CloseAll - DriverCalls
    .repeat 5
    .dbyt UnknownCall - DriverCalls
    .endrepeat

    UnknownCall:
    move.w #ERROR_PARAMETERS & $FFFF,[PrintErr].w
    SkipCall:
    moveq #0,d1
    move.b [PrintCall::PARAMETER_BYTES,a6],d1
    bra.w Finish

    ; Opens the driver, and then the printer's file for its <PRINTER_CODE>. The test is no use: the call that opens the
    ; driver has no result, so it always comes back with the zero flag set.
    OpenAll:
    move.l #OPEN_PRINTER_DRIVER,-[a7]
    Trap PrGlue
    bne FileDone
    moveq #0,d1
    bra OpenPrinterFile

    ; Closes both. D1's high word says so below.
    CloseAll:
    move.l #CLOSE_PRINTER_DRIVER,-[a7]
    Trap PrGlue
    moveq #1,d1

    ; To close the file, the ROM opens it again: an open file only gives its number.
    OpenPrinterFile:
    subq.w #4,a7
    move.w #PRINTER_RESOURCE,-[a7]
    Trap GetString
    move.l [a7]+,d0
    bne NameKnown
    move.w #ERROR_NO_RESOURCE & $FFFF,d0
    bra FileDone
    NameKnown:
    movea.l d0,a1

    ; The default volume is only read and set again: nothing between the two changes it.
    bsr.w UseVolume
    swap d1
    move.w d0,d1
    subq.w #2,a7
    movea.l a1,a0
    Trap HLock
    move.l [a1],-[a7]
    clr.w -[a7]
    clr.b -[a7]
    Trap OpenRFPerm
    movea.l a1,a0
    Trap HUnlock
    move.w d1,d0
    swap d1
    bsr.w UseVolume::SetFirst
    move.w [a7]+,d0
    tst.w [ResErr].w
    bne TakeError
    tst.w d1
    beq TakeError
    move.w d0,-[a7]
    Trap CloseResFile
    TakeError:
    move.w [ResErr].w,d0
    FileDone:
    bra.w KeepError

    OpenDriver:
    Trap Open
    bra KeepError

    CloseDriver:
    Trap Close
    bra KeepError

    ; These two leave the result alone on the stack, in place of the parameter block.
    GetEntry:
    bsr FindEntry
    adda.w #PRINTER_BLOCK_BYTES - 4,a7
    move.l a0,[a7]
    bra GiveResult

    ; The version is the low byte of the flags of the driver's queue.
    GetVersion:
    bsr FindEntry
    movea.l [a0],a0
    moveq #0,d0
    move.b [DeviceEntry::REQUESTS + 1,a0],d0
    adda.w #PRINTER_BLOCK_BYTES - 2,a7
    move.w d0,[a7]
    bra GiveResult

    ControlDriver:
    move.l [PrinterControl::THIRD,a6],[IoParam::CONTROL_PARAMETERS + 8,a0]
    move.l [PrinterControl::SECOND,a6],[IoParam::CONTROL_PARAMETERS + 4,a0]
    move.l [PrinterControl::FIRST,a6],[IoParam::CONTROL_PARAMETERS,a0]
    move.w [PrinterControl::CODE,a6],[IoParam::CONTROL_CODE,a0]
    Trap Control
    bra KeepError

    AllowPurge:
    bsr FindEntry
    movea.l [a0],a0
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a0]
    beq KeepError
    movea.l [a0],a0
    Trap HPurge
    bra KeepError

    PreventPurge:
    bsr FindEntry
    movea.l [a0],a0
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a0]
    beq KeepError
    movea.l [a0],a0
    Trap HNoPurge
    bra KeepError

    ;; Asks the printer's driver for its <DeviceEntry>.
    ;; In: a0 = the parameter block
    ;; Out: a0 = a handle to the entry, d0 = 0 or an error
    ;; Keeps: d1-d7, a1-a7
    FindEntry:
    move.w #GET_DEVICE_ENTRY,[IoParam::CONTROL_CODE,a0]
    Trap Status
    movea.l [IoParam::CONTROL_PARAMETERS,a0],a0
    rts

    GetError:
    adda.w #PRINTER_BLOCK_BYTES - 2,a7
    move.w [PrintErr].w,[a7]
    bra GiveResult

    SetError:
    move.w [PrintCall::PARAMETERS,a6],d0

    KeepError:
    adda.w #PRINTER_BLOCK_BYTES,a7
    move.w d0,[PrintErr].w

    ; Moves the result, which is on the stack's top, to the caller's room for it, after the parameters.
    GiveResult:
    moveq #0,d1
    move.b [PrintCall::PARAMETER_BYTES,a6],d1
    moveq #RESULT_BYTES_BITS,d0
    and.b [PrintCall::CALL,a6],d0
    beq Finish
    move.w d0,d2
    movea.l a7,a0
    lea [PrintCall::PARAMETERS,a6,d1.w],a1
    Trap BlockMove
    adda.w d2,a7

    ; Returns without the parameters and the long.
    Finish:
    movem.l [a7]+,a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.l d1,a7
    addq.w #4,a7
    jmp [a0]
.endproc
