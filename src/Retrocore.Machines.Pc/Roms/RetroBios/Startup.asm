; retrocore: style=strict
;; The start, from the processor's reset to INT 19h.

;; The bit of the keyboard controller's status that is off only after the power comes on.
SYSTEM_FLAG = $04

;; What <ResetFlag> holds to ask for a start without tests.
WARM_START = $1234

; What the battery's byte CMOS_RESUME says after a reset of the processor alone.

;; Ends the interrupt, and goes on at <ResumeAddress>.
RESUME_WITH_END = $05
;; Goes back to <MoveBlock>'s caller.
RESUME_BLOCK_MOVE = $09
;; Goes on at <ResumeAddress>.
RESUME_JUMP = $0A

;; Starts the machine, or goes on with a program that reset the processor to leave protected mode.
.proc Start
    cli
    cld
    in al,KEYBOARD_COMMAND
    test al,SYSTEM_FLAG
    jz PowerOn

    ; The processor alone was reset, and the program's stack isn't known yet. The battery's memory says why, once.
    ReadCmos CMOS_RESUME | $80
    mov ah,al
    mov al,CMOS_RESUME | $80
    out CMOS_ADDRESS,al
    mov al,0
    out CMOS_DATA,al
    mov al,CMOS_CONTROL
    out CMOS_ADDRESS,al
    mov bx,DATA_SEGMENT
    mov ds,bx
    cmp ah,RESUME_BLOCK_MOVE
    jne NotBlockMove
    jmp FinishBlockMove
    NotBlockMove:
    cmp ah,RESUME_JUMP
    je Resume
    cmp ah,RESUME_WITH_END
    jne PowerOn
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    Resume:
    jmpf [ResumeAddress]

    ; Ctrl, Alt and Del come here too.
    PowerOn:
    cli
    cld
    sub ax,ax
    mov ss,ax
    mov sp,BOOT_ADDRESS

    ; Clear the variables.
    mov ax,DATA_SEGMENT
    mov ds,ax
    mov es,ax
    sub ax,ax
    sub di,di
    mov cx,(PrintScreenState + 2) / 2
    rep
    stosw

    call StartChips
    call SetVectors
    call FindMemory
    call FindPorts
    call StartKeyboard
    sti
    call ResetKeyboard
    sti

    ; The display adapter's ROM comes first, so that the others can write. It leaves its tests out after a warm start.
    mov word [ResetFlag],WARM_START
    mov dx,$C000
    mov bx,$C800
    call StartAdapterRoms
    call SetFirstMode
    call SetTicks
    call StartFixedDisks
    mov dx,$C800
    mov bx,$E000
    call StartAdapterRoms
    mov word [ResetFlag],0
    call ShowTitle
    int $19
.endproc

;; Sets the DMA and interrupt controllers and the timer.
.proc StartChips
    ; A restart can come in the middle of a transfer. Then clear both DMA controllers. The second one's channel 0
    ; passes on the first.
    sub al,al
    out DISK_SHORTCUT,al
    out $0D,al
    out $DA,al
    out $08,al
    out $D0,al
    mov al,$C0
    out $D6,al
    sub al,al
    out $D4,al

    ; The tick at 18.2 a second, the refresh each 15 microseconds, and the speaker.
    mov al,$36
    out TIMER + 3,al
    sub al,al
    out TIMER,al
    out TIMER,al
    mov al,$54
    out TIMER + 3,al
    mov al,18
    out TIMER + 1,al
    mov al,$B6
    out TIMER + 3,al

    ; Interrupts 8 to 15 from the first controller, and 70h to 77h from the second, on the first one's line 2.
    mov al,$11
    out MASTER_PIC,al
    out SLAVE_PIC,al
    mov al,$08
    out MASTER_PIC + 1,al
    mov al,$70
    out SLAVE_PIC + 1,al
    mov al,$04
    out MASTER_PIC + 1,al
    mov al,$02
    out SLAVE_PIC + 1,al
    mov al,$01
    out MASTER_PIC + 1,al
    out SLAVE_PIC + 1,al

    ; The timer, the keyboard, the second controller and the diskettes, and there the coprocessor and the fixed disk.
    mov al,$B8
    out MASTER_PIC + 1,al
    mov al,$9F
    out SLAVE_PIC + 1,al

    ; The clock has no interrupts, its periods are 1,024 a second, and the NMI can come.
    mov al,CMOS_RATE
    out CMOS_ADDRESS,al
    mov al,$26
    out CMOS_DATA,al
    mov al,CMOS_CONTROL
    out CMOS_ADDRESS,al
    mov al,$02
    out CMOS_DATA,al
    sub al,al
    out PORT_B,al
    ret
.endproc

;; Points the interrupts at their routines.
.proc SetVectors
    push ds
    push es
    push cs
    pop ds
    sub di,di
    mov es,di

    ; Each one does nothing at first. Those above 77h stay as they are.
    mov cx,$78
    Ignore:
    mov ax,IgnoredInterrupt - ROM_BASE
    stosw
    mov ax,cs
    stosw
    loop Ignore

    ; The ones that have a routine: a list of the vector's address and the offset.
    mov si,Vectors - ROM_BASE
    NextVector:
    lodsw
    cmp ax,$FFFF
    je Done
    mov di,ax
    movsw
    jmps NextVector

    ; 60h to 67h are a program's own.
    Done:
    sub ax,ax
    mov di,$60 * 4
    mov cx,8 * 2
    rep
    stosw

    ; Neither are there characters from 128 on for pictures.
    mov di,$1F * 4
    stosw
    stosw
    pop es
    pop ds
    ret
.endproc

;; A vector's address and its routine's offset, for <Vectors>.
;; Parameters:
;;   number = the interrupt
;;   routine = the routine or the table
.macro Vector number, routine
    .word number * 4, routine - ROM_BASE
.endmacro

;; The vectors, which end with FFFFh.
Vectors:
    Vector $02, NmiEntry
    Vector $05, PrintScreenEntry
    Vector $08, TickEntry
    Vector $09, KeyEntry
    Vector $0A, MasterInterrupt
    Vector $0B, MasterInterrupt
    Vector $0C, MasterInterrupt
    Vector $0D, MasterInterrupt
    Vector $0E, DisketteInterruptEntry
    Vector $0F, MasterInterrupt
    Vector $10, DisplayEntry
    Vector $11, EquipmentEntry
    Vector $12, MemoryEntry
    Vector $13, DisketteEntry
    Vector $14, SerialEntry
    Vector $15, SystemEntry
    Vector $16, KeyboardEntry
    Vector $17, PrinterEntry
    Vector $18, NoSystem
    Vector $19, BootEntry
    Vector $1A, ClockEntry
    Vector $1D, DisplayTable
    Vector $1E, DisketteTable
    Vector $40, DisketteEntry
    Vector $70, ClockInterrupt
    Vector $71, RedirectedInterrupt
    Vector $72, SlaveInterrupt
    Vector $73, SlaveInterrupt
    Vector $74, SlaveInterrupt
    Vector $75, CoprocessorInterrupt
    Vector $76, FixedDiskInterrupt
    Vector $77, SlaveInterrupt
    .word $FFFF

;; Takes the memory and the equipment from the battery's memory, and sets the variables that aren't 0.
.proc FindMemory
    ReadCmosWord CMOS_MEMORY
    mov [MemorySize],ax
    ReadCmos CMOS_EQUIPMENT

    ; Bit 1 would be a coprocessor, and the clone has none.
    and ax,$00FD
    mov [Equipment],ax
    mov ax,KeyBuffer
    mov [BufferHead],ax
    mov [BufferTail],ax
    mov [BufferStart],ax
    mov word [BufferEnd],KeyBuffer + 32
    mov ax,$1414
    mov [PrinterLimits],ax
    mov [PrinterLimits + 2],ax
    mov ax,$0101
    mov [SerialLimits],ax
    mov [SerialLimits + 2],ax
    ret
.endproc

;; Looks for the printer and the serial ports.
.proc FindPorts
    ; A printer port keeps what is written to its data.
    mov si,PrinterAddresses - ROM_BASE
    mov di,PrinterPorts
    mov cx,3
    sub bx,bx
    NextPrinter:
    cs
    lodsw
    mov dx,ax
    mov al,$AA
    out dx,al
    in al,$80
    in al,dx
    cmp al,$AA
    jne NoPrinter
    mov [di],dx
    inc di
    inc di
    add bh,$40
    NoPrinter:
    loop NextPrinter

    ; A serial port's interrupt register has 0 in its high bits.
    mov di,SerialPorts
    mov cx,2
    NextSerial:
    cs
    lodsw
    mov dx,ax
    inc dx
    inc dx
    in al,dx
    test al,$F8
    jnz NoSerial
    dec dx
    dec dx
    mov [di],dx
    inc di
    inc di
    add bh,$02
    NoSerial:
    loop NextSerial
    or [Equipment],bx
    ret
.endproc

;; The places that a printer port can have, and then a serial port's.
PrinterAddresses:
    .word $3BC, $378, $278
    .word $3F8, $2F8

;; Turns the keyboard on, with its codes turned into the first PC's, and holds address line 20 low.
.proc StartKeyboard
    mov al,$60
    call WriteController
    call WaitController
    mov al,$45
    out KEYBOARD_DATA,al
    call WaitController

    ; A byte that waits keeps the interrupt's line high, and only its rise counts.
    in al,KEYBOARD_DATA
    mov ah,LINE_20_LOW
    ; Falls into SetLine20.
.endproc

;; Writes the keyboard controller's output port, which has the gate of address line 20.
;; In: AH = <LINE_20_LOW> or <LINE_20_ON>
.proc SetLine20
    mov al,$D1
    call WriteController
    call WaitController
    mov al,ah
    out KEYBOARD_DATA,al
    ; Falls into WaitController.
.endproc

;; Waits until the keyboard controller has taken what was written to it.
.proc WaitController
    in al,KEYBOARD_COMMAND
    test al,$02
    jnz WaitController
    ret
.endproc

;; Writes a command to the keyboard controller when it can take one.
;; In: AL = the command
.proc WriteController
    push ax
    call WaitController
    pop ax
    out KEYBOARD_COMMAND,al
    ret
.endproc

;; The output port with address line 20 held low, as the first PC has it.
LINE_20_LOW = $DD

;; The output port with address line 20 let through.
LINE_20_ON = $DF

;; Calls the adapters' ROMs in a part of memory.
;; In: DX = the first segment
;;     BX = the segment after the last
.proc StartAdapterRoms
    Next:
    mov ds,dx
    sub si,si
    cmp word [si],$AA55
    jne Skip

    ; Its bytes add up to 0. It has one for each 512 of them.
    sub cx,cx
    mov ch,[2]
    shl cx,1
    sub ah,ah
    Add:
    lodsb
    add ah,al
    loop Add
    jnz Skip

    ; Call its fourth byte, and go on after its end.
    push dx
    push bx
    mov ax,DATA_SEGMENT
    mov es,ax
    push cs
    push Called - ROM_BASE
    push dx
    push 3
    retf
    Called:
    cld
    pop bx
    pop dx
    mov ds,dx
    sub ax,ax
    mov ah,[2]
    shl ax,1
    shr ax,4
    add ax,$7F
    and ax,$FF80
    add dx,ax
    jmps More
    Skip:
    add dx,$80
    More:
    cmp dx,bx
    jb Next
    push DATA_SEGMENT
    pop ds
    ret
.endproc

;; Sets the display's first mode when the adapter has no ROM that did.
.proc SetFirstMode
    mov al,[Equipment]
    and al,$30
    jz Done
    mov ah,0
    cmp al,$30
    mov al,7
    je Set
    mov al,1
    test byte [Equipment],$20
    jz Set
    mov al,3
    Set:
    int $10
    Done:
    ret
.endproc

;; Shows the BIOS's name and the memory.
.proc ShowTitle
    mov si,Title - ROM_BASE
    call ShowText
    call ShowNewLine
    mov ax,[MemorySize]
    call ShowNumber
    mov si,BaseText - ROM_BASE
    call ShowText
    mov ah,$88
    int $15
    or ax,ax
    jz Done
    push ax
    mov si,PlusText - ROM_BASE
    call ShowText
    pop ax
    call ShowNumber
    mov si,ExtendedText - ROM_BASE
    call ShowText
    Done:
    call ShowNewLine
    ; Falls into ShowNewLine, for an empty line.
.endproc

;; Goes to the start of the next line.
.proc ShowNewLine
    mov si,NewLine - ROM_BASE
    ; Falls into ShowText.
.endproc

;; Shows a text.
;; In: SI = its offset in the ROM. It ends with a 0.
.proc ShowText
    cs
    lodsb
    or al,al
    jz Done
    mov ah,$0E
    mov bx,$0007
    int $10
    jmps ShowText
    Done:
    ret
.endproc

;; Shows a number in decimal.
;; In: AX = the number
.proc ShowNumber
    mov bx,10
    sub cx,cx
    Divide:
    sub dx,dx
    div bx
    push dx
    inc cx
    or ax,ax
    jnz Divide
    Show:
    pop ax
    add al,'0'
    mov ah,$0E
    mov bx,$0007
    int $10
    loop Show
    ret
.endproc

;; The texts that <ShowTitle> puts after the memory's sizes.
BaseText:
    .byte " KB", 0
;; What goes between the two sizes.
PlusText:
    .byte " + ", 0
;; What goes after the second size.
ExtendedText:
    .byte " KB extended", 0
;; A carriage return and a line feed.
NewLine:
    .byte 13, 10, 0
