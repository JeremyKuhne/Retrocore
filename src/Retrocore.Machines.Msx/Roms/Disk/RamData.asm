; retrocore: style=strict

;; What the start copies to RAM, and the formats of disks ($7397-$7404).

;; Prints a text up to a dollar sign, for a program that may have the text in any page. It runs at <PrintTextInRam>, and
;; all to <RamRoutinesEnd> is copied with it.
;; In: DE = the text
.proc RamPrintText
    CALL SelectRam
    NextCharacter:
    LD A,[DE]
    CALL SelectDiskRom
    INC DE
    CP '$'
    RET Z
    CALL ShowFunction::ConsoleOut
    JR RamPrintText
.endproc

;; Copies memory with all pages in RAM, at <CopyInRam>. The registers end as after LDIR.
;; In: HL = the source, DE = the target, BC = the number of bytes
.proc RamCopy
    CALL SelectRam
    LDIR
    SelectAndReturn:
    CALL SelectDiskRom
    RET
.endproc

;; Ends a program by a jump to address 0, at <EndProgramInRam>.
.proc RamEndProgram
    CALL SelectRam
    JP 0
.endproc

;; Runs a routine whose address is at HL, with all pages in RAM, at <JumpThroughInRam>.
;; In: HL = the address of the address
.proc RamJumpThrough
    LD DE,CopyInRam+RamCopy::SelectAndReturn-RamCopy
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    CALL SelectRam
    JP [HL]
    ;; <PutFileNameJump>.
    PutName:
    JP PutFileName
.endproc

;; The names of the devices, 4 bytes each: <DeviceNames>.
RamDeviceNames:
    .byte "PRN LST NUL AUX CON "

;; The directory entry of a device: <DeviceEntry>. Its last byte is the first of <RamMonthDays>.
RamDeviceEntry:
    .res 11, ' '
    .byte CONTROL_DEVICE
    .res 19, $00

;; The lengths of the months, and a 0 for no month: <MonthDays>.
RamMonthDays:
    .byte 0
    .byte 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31

;; The end of what <RamPrintText> starts.
RamRoutinesEnd = *
