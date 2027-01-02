; retrocore: style=strict
;; The names of the ports, the variables and the stack's layout that Retrocore's BIOS uses.

;; Where the ROM's segment starts. An offset in it is an address less this.
ROM_BASE = $F0000

;; The ROM's segment.
ROM_SEGMENT = $F000

;; The segment of the BIOS's variables.
DATA_SEGMENT = $40

;; Where the stack is until a system sets its own, and where the boot sector goes.
BOOT_ADDRESS = $7C00

; The variables, from figures 3-1 to 3-22 of the BIOS Interface Technical Reference.

;; The serial ports' addresses, a word each.
SerialPorts = $00
;; The printer ports' addresses, a word each.
PrinterPorts = $08
;; What the machine has, as INT 11h returns it.
Equipment = $10
;; The kilobytes of memory below the display adapter.
MemorySize = $13
;; The shift keys that are down, in bits 0 to 3, and the locks that are on.
ShiftState = $17
;; The shift and lock keys that are held.
HeldKeys = $18
;; The number that Alt and the keypad's digits make.
AltNumber = $19
;; The offset of the next key to read.
BufferHead = $1A
;; The offset after the last key.
BufferTail = $1C
;; The keyboard's buffer, 16 words.
KeyBuffer = $1E
;; A bit for each diskette drive that is calibrated, and bit 7 for the controller's interrupt.
SeekState = $3E
;; The motors that run, in bits 0 to 3, and the selected drive, in 4 and 5.
MotorState = $3F
;; The ticks until the motors stop.
MotorTicks = $40
;; What the last diskette call returned.
DisketteStatus = $41
;; The controller's seven result bytes.
DisketteResults = $42
;; The display's mode.
DisplayMode = $49
;; The columns, a word.
Columns = $4A
;; The bytes of a page, a word.
PageSize = $4C
;; The active page's first byte in the display's memory, a word.
PageStart = $4E
;; The cursor's column and row in each of eight pages.
CursorPlaces = $50
;; The cursor's last line, and then its first.
CursorLines = $60
;; The active page.
DisplayPage = $62
;; The address of the 6845, or of the CRT controller.
DisplayPort = $63
;; What was last written to the display's mode port.
ModeRegister = $65
;; What was last written to its color port.
ColorRegister = $66
;; Where the processor goes after a reset that a program asked for, an offset and a segment.
ResumeAddress = $67
;; The ticks since midnight, two words.
Ticks = $6C
;; Not zero when midnight has passed.
MidnightPassed = $70
;; Bit 7 is on after Ctrl and Break.
BreakState = $71
;; <WARM_START> asks for a start without tests.
ResetFlag = $72
;; What the last fixed disk call returned.
FixedDiskStatus = $74
;; The number of fixed disks.
FixedDiskCount = $75
;; The printers' time limits, a byte each.
PrinterLimits = $78
;; The serial ports' time limits, a byte each.
SerialLimits = $7C
;; The offset of the keyboard buffer's start.
BufferStart = $80
;; The offset of the keyboard buffer's end.
BufferEnd = $82
;; The diskettes' data rate that was last set, in bits 6 and 7.
LastRate = $8B
;; FFh after the fixed disk's interrupt.
FixedDiskDone = $8E
;; What is known of each drive's diskette, a byte each.
MediaState = $90
;; The cylinder that each drive's heads are on.
Cylinders = $94
;; The keyboard's lamps, in bits 0 to 2, and its answers.
LampState = $97
;; The address of the byte to change at the end of a wait, an offset and a segment.
WaitFlag = $98
;; The microseconds that are left of a wait, two words.
WaitCount = $9C
;; Bit 0 is on while a wait runs, and bit 7 at the end of one of the BIOS's own.
WaitActive = $A0
;; The tables of fixed disks with shapes of their own, 16 bytes for each drive, where the document has only reserved
;; bytes.
FixedDiskTables = $D0
;; The state of the screen's printing, which is 50:0.
PrintScreenState = $100

; The ports.

;; A port that only Retrocore has, where the user allows it: with 1 in it, the disks' turns and the heads' moves take
;; almost no time. Without the port, the drives work at their own speed, and nothing else differs.
DISK_SHORTCUT = $E0
;; The first interrupt controller's command port. Its mask is the next port.
MASTER_PIC = $20
;; The second interrupt controller's command port. Its mask is the next port.
SLAVE_PIC = $A0
;; What ends an interrupt.
END_OF_INTERRUPT = $20
;; The timer's first counter. Its mode port is the third after it.
TIMER = $40
;; The keyboard controller's data.
KEYBOARD_DATA = $60
;; The speaker, and in bit 4 the refresh, which turns over every 15 microseconds.
PORT_B = $61
;; The bit of <PORT_B> that turns over with each refresh.
REFRESH_BIT = $10
;; The keyboard controller's status and commands.
KEYBOARD_COMMAND = $64
;; The battery's memory's address. Bit 7 keeps the NMI away.
CMOS_ADDRESS = $70
;; The battery's memory's data.
CMOS_DATA = $71
;; A page register that no DMA channel uses, which holds a byte through a reset.
SCRATCH_PORT = $80

; The battery's memory.

; The clock's registers.

;; Register A: the rate of the clock's periods, and whether the time is changing.
CMOS_RATE = $0A
;; The clock's register B: its interrupts and whether it is being set.
CMOS_CONTROL = $0B
;; The clock's register C: the interrupts that came.
CMOS_INTERRUPTS = $0C
;; What the processor does after a reset.
CMOS_RESUME = $0F
;; The diskette drives' types, the first one's in the high half.
CMOS_DISKETTES = $10
;; The fixed disks' types, the first one's in the high half.
CMOS_FIXED_DISKS = $12
;; What the machine has.
CMOS_EQUIPMENT = $14
;; The kilobytes of memory below the display adapter, a word.
CMOS_MEMORY = $15
;; The first fixed disk's type when <CMOS_FIXED_DISKS> has 15 for it. The second one's is the next byte.
CMOS_FIXED_TYPES = $19
;; The shape of a first fixed disk of <OWN_FIXED_TYPE>, 9 bytes, and then the second one's: the cylinders, the heads,
;; the cylinder from which writes are compensated, the byte for <FIXED_CONTROL>, where the heads are parked, and the
;; sectors.
CMOS_FIXED_SHAPES = $1B
;; The kilobytes of memory above the first megabyte, a word.
CMOS_EXTENDED = $30
;; The century, in BCD.
CMOS_CENTURY = $32

;; The registers of a service's caller, which <EnterService> puts on the stack, from BP.
.struct Caller
    ;; The caller's DI.
    DI_WORD .word
    ;; The caller's SI.
    SI_WORD .word
    ;; The caller's BP.
    BP_WORD .word
    ;; Not used: SP as PUSHA leaves it.
    SP_WORD .word
    BL_BYTE .byte ;; The caller's BL.
    BH_BYTE .byte ;; The caller's BH.
    DL_BYTE .byte ;; The caller's DL.
    DH_BYTE .byte ;; The caller's DH.
    CL_BYTE .byte ;; The caller's CL.
    CH_BYTE .byte ;; The caller's CH.
    AL_BYTE .byte ;; The caller's AL.
    AH_BYTE .byte ;; The caller's AH.
    ;; The caller's ES.
    ES_WORD .word
    ;; The caller's DS.
    DS_WORD .word
    ;; The return address, an offset and a segment.
    RETURN .res 4
    ;; The flags that the caller gets back.
    FLAGS .word
.endstruct

;; The carry flag's bit in <Caller::FLAGS>.
CARRY_FLAG = $01
;; The zero flag's bit in <Caller::FLAGS>.
ZERO_FLAG = $40

;; Saves the caller's registers, as <Caller> has them, and points DS at the variables.
.macro EnterService
    push ds
    push es
    pusha
    mov bp,sp
    push DATA_SEGMENT
    pop ds
    cld
.endmacro

;; Goes back to the caller with the registers that <Caller> holds.
.macro LeaveService
    popa
    pop es
    pop ds
    iret
.endmacro

;; Reads a byte of the battery's memory to AL.
;; Parameters:
;;   address = the byte's address
.macro ReadCmos address
    mov al,address
    out CMOS_ADDRESS,al
    in al,CMOS_DATA
.endmacro

;; Reads a word of the battery's memory to AX.
;; Parameters:
;;   address = the low byte's address
.macro ReadCmosWord address
    ReadCmos address + 1
    mov ah,al
    ReadCmos address
.endmacro
