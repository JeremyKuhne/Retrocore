; retrocore: style=strict
;; The fixed disks' services: INT 13h for drives 80h and 81h.

; The adapter's registers.

;; The data, a word at a time. The registers of a command follow it.
FIXED_DATA = $1F0
;; Why a command failed.
FIXED_ERROR = $1F1
;; The sectors to move, and after it the sector, the cylinder's two bytes, and the drive and head.
FIXED_COUNT = $1F2
;; The status, and written, the command.
FIXED_STATUS = $1F7
;; Bit 2 resets the adapter, and bit 3 is for a drive with more than 8 heads.
FIXED_CONTROL = $3F6

; The adapter's commands.

;; Moves the heads to cylinder 0.
FIXED_RECALIBRATE = $10
;; Reads sectors.
FIXED_READ = $20
;; Writes sectors.
FIXED_WRITE = $30
;; Reads sectors, and gives no data.
FIXED_VERIFY = $40
;; Formats a track.
FIXED_FORMAT = $50
;; Moves the heads.
FIXED_SEEK = $70
;; Tests the adapter.
FIXED_DIAGNOSE = $90
;; Takes a drive's heads and sectors.
FIXED_PARAMETERS = $91

;; The status's bit for a busy adapter.
FIXED_BUSY = $80
;; The status's bit for data.
FIXED_HAS_DATA = $08

; The offsets in a drive's table.

;; The heads. The cylinders are before them.
TABLE_HEADS = 2
;; What goes to <FIXED_CONTROL>.
TABLE_CONTROL = 8
;; The sectors of a track.
TABLE_SECTORS = 14

;; The type of a drive that is of no type in the table, and whose shape is in the battery's memory. Other makers' BIOSes
;; came to use 47 for that.
OWN_FIXED_TYPE = 47
;; The bytes of such a shape.
SHAPE_BYTES = 9
;; The most heads that the drive and head register can name.
MOST_HEADS = 16
;; The bit of that register for a drive that takes a sector's number in the whole disk, which the four registers hold.
;; Retrocore's drives of any shape do.
LINEAR_BIT = $40

; What a fixed disk call returns in AH, beside the diskettes' errors.

;; The drive didn't take its parameters.
ERROR_PARAMETERS = $07
;; The sector is marked as bad.
ERROR_BAD_SECTOR = $0A
;; An error was corrected.
ERROR_CORRECTED = $11
;; The drive isn't ready.
ERROR_NOT_READY = $AA
;; Something else.
ERROR_UNKNOWN = $BB
;; The drive can't write.
ERROR_WRITE_FAULT = $CC

;; A drive's table.
;; Parameters:
;;   cylinders = its cylinders
;;   heads = its heads
;;   compensation = the cylinder from which writes are compensated, or FFFFh
;;   landing = where the heads are parked
.macro FixedDiskType cylinders, heads, compensation, landing
    .word cylinders
    .byte heads
    .word 0, compensation
    .byte 0, (heads > 8) * 8
    .byte 0, 0, 0
    .word landing
    .byte 17, 0
.endmacro

;; The drives by their types, from 1, as figure 3-24 of the BIOS Interface Technical Reference lists them.
FixedDiskTypes:
    FixedDiskType 306, 4, 128, 305
    FixedDiskType 615, 4, 300, 615
    FixedDiskType 615, 6, 300, 615
    FixedDiskType 940, 8, 512, 940
    FixedDiskType 940, 6, 512, 940
    FixedDiskType 615, 4, $FFFF, 615
    FixedDiskType 462, 8, 256, 511
    FixedDiskType 733, 5, $FFFF, 733
    FixedDiskType 900, 15, $FFFF, 901
    FixedDiskType 820, 3, $FFFF, 820
    FixedDiskType 855, 5, $FFFF, 855
    FixedDiskType 855, 7, $FFFF, 855
    FixedDiskType 306, 8, 128, 319
    FixedDiskType 733, 7, $FFFF, 733
    FixedDiskType 0, 0, 0, 0
    FixedDiskType 612, 4, 0, 663
    FixedDiskType 977, 5, 300, 977
    FixedDiskType 977, 7, $FFFF, 977
    FixedDiskType 1024, 7, 512, 1023
    FixedDiskType 733, 5, 300, 732
    FixedDiskType 733, 7, 300, 732
    FixedDiskType 733, 5, 300, 733
    FixedDiskType 306, 4, 0, 336
;; The last type.
LAST_FIXED_TYPE = (* - FixedDiskTypes) / 16

;; The fixed disks' interrupt, 14.
.proc FixedDiskInterrupt
    push ds
    push ax
    push DATA_SEGMENT
    pop ds
    mov byte [FixedDiskDone],$FF
    mov al,END_OF_INTERRUPT
    out SLAVE_PIC,al
    out MASTER_PIC,al
    mov ax,$9100
    int $15
    pop ax
    pop ds
    iret
.endproc

;; Looks for fixed disks in the battery's memory, and gives INT 13h their services.
.proc StartFixedDisks
    ReadCmos CMOS_FIXED_DISKS
    mov ah,al
    shr al,4
    mov di,$41 * 4
    call SetFixedDisk
    jc Done
    mov al,ah
    and al,$0F
    mov di,$46 * 4
    call SetFixedDisk

    ; The diskettes' services move to INT 40h.
    push es
    sub ax,ax
    mov es,ax
    cli
    es
    mov word [$13 * 4],FixedDiskService - ROM_BASE
    es
    mov [$13 * 4 + 2],cs
    sti
    pop es

    ; Wait for the end of the adapter's own test, and give it the drives' parameters.
    call WaitFixedReady
    mov dl,$80
    Next:
    mov ah,$09
    int $13
    inc dl
    mov al,dl
    sub al,$80
    cmp al,[FixedDiskCount]
    jb Next
    Done:
    ret
.endproc

;; Points a vector at a drive's table, and counts the drive.
;; In: AL = its type. 15 says that the byte 19h, or 1Ah for the second drive, has a greater one.
;;     DI = the vector's address
;; Out: carry = set when there is no drive
;; Keeps: AH
.proc SetFixedDisk
    push es
    push 0
    pop es
    or al,al
    stc
    jz Done
    cmp al,15
    jne Type
    mov al,CMOS_FIXED_TYPES
    add al,[FixedDiskCount]
    out CMOS_ADDRESS,al
    in al,CMOS_DATA
    cmp al,OWN_FIXED_TYPE
    jne Type
    call SetFixedTable
    jmps Count
    Type:
    sub al,1
    jc Done
    cmp al,LAST_FIXED_TYPE
    cmc
    jc Done
    push ax
    sub ah,ah
    shl ax,4
    add ax,FixedDiskTypes - ROM_BASE
    stosw
    mov ax,cs
    stosw
    pop ax
    Count:
    inc byte [FixedDiskCount]
    clc
    Done:
    pop es
    ret
.endproc

;; Makes a drive's table of its shape in the battery's memory, and points its vector there.
;; In: ES:DI = the vector
;;     <FixedDiskCount> = the drives before it
;; Keeps: AH
.proc SetFixedTable
    push ax
    mov al,[FixedDiskCount]
    mov ah,SHAPE_BYTES
    mul ah
    add al,CMOS_FIXED_SHAPES
    mov dl,al
    mov bl,[FixedDiskCount]
    sub bh,bh
    shl bx,4
    add bx,FixedDiskTables
    mov ax,bx
    stosw
    mov ax,ds
    stosw

    ; The bytes that the shape doesn't have are 0.
    push ds
    pop es
    mov di,bx
    sub ax,ax
    mov cx,8
    rep
    stosw
    mov si,ShapePlaces - ROM_BASE
    sub ah,ah
    Next:
    cs
    lodsb
    mov di,ax
    mov al,dl
    out CMOS_ADDRESS,al
    in al,CMOS_DATA
    mov [bx+di],al
    inc dl
    cmp si,ShapePlacesEnd - ROM_BASE
    jb Next
    pop ax
    ret

    ;; Where the shape's bytes go in the table.
    ShapePlaces:
    .byte 0, 1, TABLE_HEADS, 5, 6, TABLE_CONTROL, 12, 13, TABLE_SECTORS
    ;; The end of the list.
    ShapePlacesEnd:
.endproc

;; The fixed disks' services. Other drives go on to INT 40h.
;; In: AH = the service
;;     DL = the drive
;; Out: AH = the error, or 0
;;      carry = set on an error
.proc FixedDiskService
    test dl,$80
    jnz Fixed
    int $40
    sti
    retf 2

    ; A reset is for the diskettes too.
    Fixed:
    or ah,ah
    jnz NotReset
    push ax
    push dx
    sub dx,dx
    int $40
    pop dx
    pop ax
    NotReset:
    EnterService
    or byte [bp+Caller::FLAGS + 1],$02
    sti
    and dl,$7F
    mov al,1
    out DISK_SHORTCUT,al
    mov bl,ah
    mov ah,ERROR_INVALID
    cmp dl,[FixedDiskCount]
    jb Drive
    cmp bl,$15
    je None
    cmp bl,$08
    jne Return
    sub ax,ax
    mov [bp+Caller::CL_BYTE],ax
    mov [bp+Caller::DL_BYTE],ax
    mov ah,ERROR_PARAMETERS
    jmps Return
    None:
    sub ax,ax
    mov [bp+Caller::CL_BYTE],ax
    mov [bp+Caller::DL_BYTE],ax
    jmps Return

    ; ES:DI is the drive's table.
    Drive:
    cmp bl,$15
    ja Return
    push 0
    pop es
    mov di,$41 * 4
    or dl,dl
    jz First
    mov di,$46 * 4
    First:
    es
    les di,[di]
    sub bh,bh
    shl bx,1
    cs
    call [bx + Services - ROM_BASE]
    Return:
    mov [FixedDiskStatus],ah
    LeaveWithStatus:
    mov [bp+Caller::AH_BYTE],ah
    LeaveWithFlags:
    and byte [bp+Caller::FLAGS],~CARRY_FLAG & $FF
    cmp byte [FixedDiskStatus],0
    je Done
    or byte [bp+Caller::FLAGS],CARRY_FLAG
    Done:
    mov al,0
    out DISK_SHORTCUT,al
    LeaveService

    ;; The routines. Each returns the error in AH.
    Services:
    .word ResetFixedDisks - ROM_BASE, LastFixedStatus - ROM_BASE, ReadFixedDisk - ROM_BASE
    .word WriteFixedDisk - ROM_BASE, VerifyFixedDisk - ROM_BASE, FormatFixedDisk - ROM_BASE
    .word NoFixedService - ROM_BASE, NoFixedService - ROM_BASE, FixedParameters - ROM_BASE
    .word SetFixedParameters - ROM_BASE, NoFixedService - ROM_BASE, NoFixedService - ROM_BASE
    .word SeekFixedDisk - ROM_BASE, ResetFixedDisks - ROM_BASE, NoFixedService - ROM_BASE
    .word NoFixedService - ROM_BASE, TestFixedReady - ROM_BASE, RecalibrateFixedDisk - ROM_BASE
    .word NoFixedService - ROM_BASE, NoFixedService - ROM_BASE, DiagnoseFixedDisks - ROM_BASE
    .word FixedDiskSize - ROM_BASE
.endproc

;; A service that fixed disks don't have.
;; Out: AH = <ERROR_INVALID>
.proc NoFixedService
    mov ah,ERROR_INVALID
    ret
.endproc

;; Returns the last call's error, and forgets it: AH 1.
.proc LastFixedStatus
    mov ah,0
    xchg ah,[FixedDiskStatus]
    mov [bp+Caller::AL_BYTE],ah
    mov [bp+Caller::AH_BYTE],ah
    or ah,ah
    jz Good
    pop ax
    or byte [bp+Caller::FLAGS],CARRY_FLAG
    jmp FixedDiskService::Done
    Good:
    ret
.endproc

;; Waits until the adapter isn't busy, up to a second.
;; Out: AL = the status
;;      AH = the error, or 0
;;      carry = set when it stayed busy
;; Keeps: BX, SI, DI
.proc WaitFixedReady
    mov dx,FIXED_STATUS
    sub cx,cx
    Wait:
    in al,dx
    test al,FIXED_BUSY
    jz Ready
    call WaitRefresh
    loop Wait
    mov ah,ERROR_TIMEOUT
    stc
    ret
    Ready:
    mov ah,0
    clc
    ret
.endproc

;; Waits for the adapter's interrupt, up to 10 seconds, and looks at its status.
;; Out: AL = the status
;;      AH = the error, or 0
;;      carry = set on an error
;; Keeps: BX, SI, DI
.proc WaitFixedDisk
    push bx
    sti
    cmp byte [FixedDiskDone],0
    jne Came
    mov ax,$9000
    int $15
    jc Late
    mov bx,10
    sub cx,cx
    Wait:
    cmp byte [FixedDiskDone],0
    jne Came
    call WaitRefresh
    loop Wait
    dec bx
    jnz Wait
    Late:
    mov ah,ERROR_TIMEOUT
    stc
    pop bx
    ret
    Came:
    mov byte [FixedDiskDone],0
    pop bx
    ; Falls into CheckFixedDisk.
.endproc

;; Turns the adapter's status into an error.
;; Out: AL = the status
;;      AH = the error, or 0
;;      carry = set on an error
;; Keeps: BX, CX, SI, DI
.proc CheckFixedDisk
    mov dx,FIXED_STATUS
    in al,dx
    mov ah,ERROR_WRITE_FAULT
    test al,$20
    jnz Failed
    mov ah,ERROR_NOT_READY
    test al,$40
    jz Failed
    mov ah,ERROR_SEEK
    test al,$10
    jz Failed
    test al,$01
    jnz Error
    mov ah,ERROR_CORRECTED
    test al,$04
    jnz Failed
    mov ah,0
    clc
    ret

    ; The error register says more, the highest bit first.
    Error:
    push bx
    mov dx,FIXED_ERROR
    in al,dx
    mov bx,Errors - ROM_BASE
    Next:
    cs
    mov ah,[bx]
    inc bx
    shl al,1
    jc Found
    cmp bx,ErrorsEnd - ROM_BASE
    jb Next
    mov ah,ERROR_UNKNOWN
    Found:
    pop bx
    Failed:
    stc
    ret

    ;; The errors for the register's bits, from bit 7. Bits 5 and 3 have no meaning.
    Errors:
    .byte ERROR_BAD_SECTOR, ERROR_DATA, ERROR_UNKNOWN, ERROR_NO_SECTOR
    .byte ERROR_UNKNOWN, ERROR_CONTROLLER, ERROR_SEEK, ERROR_NO_MARK
    ;; The end of the list.
    ErrorsEnd:
.endproc

;; Gives the adapter a command for the caller's drive, head, cylinder and sector.
;; In: AL = the command
;;     AH = the sectors
;;     ES:DI = the drive's table
;; Out: AH = the error, or 0
;;      carry = set on an error
;; Keeps: BX, SI, DI
.proc FixedCommand
    push ax
    call WaitFixedReady
    pop cx
    jc Done
    push cx
    es
    mov al,[di+TABLE_CONTROL]
    mov dx,FIXED_CONTROL
    out dx,al
    mov byte [FixedDiskDone],0

    ; The cylinder that writes are compensated from, in fours, and then the sectors.
    es
    mov ax,[di+5]
    shr ax,2
    mov dx,FIXED_ERROR
    out dx,al
    inc dx
    mov al,ch
    out dx,al
    es
    cmp byte [di+TABLE_HEADS],MOST_HEADS
    ja Linear

    ; The sector, and the cylinder, whose high bits come with the sector.
    inc dx
    mov cx,[bp+Caller::CL_BYTE]
    mov al,cl
    and al,$3F
    out dx,al
    inc dx
    mov al,ch
    out dx,al
    inc dx
    mov al,cl
    shr al,6
    out dx,al
    mov ah,[bp+Caller::DH_BYTE]
    and ah,$0F
    Drive:
    inc dx
    mov al,[bp+Caller::DL_BYTE]
    and al,1
    shl al,4
    or al,ah
    or al,$A0
    out dx,al
    pop ax
    inc dx
    out dx,al
    mov ah,0
    clc
    Done:
    ret

    ; The sector's number in the whole disk, for more heads than the register has.
    Linear:
    pop ax
    push ax
    call LinearSector
    mov cx,dx
    mov dx,FIXED_COUNT + 1
    out dx,al
    inc dx
    mov al,ah
    out dx,al
    inc dx
    mov al,cl
    out dx,al
    mov ah,ch
    and ah,$0F
    or ah,LINEAR_BIT
    jmps Drive
.endproc

;; Counts the sectors before the caller's.
;; In: AL = the adapter's command
;;     ES:DI = the drive's table
;; Out: DX:AX = the sectors, or all ones when the drive has no such head or sector
;; Keeps: BX, SI, DI
.proc LinearSector
    push bx

    ; A format or a seek is of a whole track, and its caller need not say a sector.
    mov bx,[bp+Caller::CL_BYTE]
    mov cl,bl
    and cl,$3F
    cmp al,FIXED_FORMAT
    jb Check
    mov cl,1
    Check:
    dec cl
    es
    cmp cl,[di+TABLE_SECTORS]
    jae Missing
    mov ch,[bp+Caller::DH_BYTE]
    es
    cmp ch,[di+TABLE_HEADS]
    jae Missing

    ; The tracks: the cylinder by the heads, and the head.
    mov al,bh
    mov ah,bl
    shr ah,6
    es
    mov bl,[di+TABLE_HEADS]
    sub bh,bh
    mul bx
    add al,ch
    adc ah,0
    adc dx,0

    ; The sectors: those by a track's, and the sector.
    es
    mov bl,[di+TABLE_SECTORS]
    push ax
    mov ax,dx
    mul bx
    mov ch,al
    pop ax
    mul bx
    add dl,ch
    add al,cl
    adc ah,0
    adc dx,0
    pop bx
    ret
    Missing:
    mov ax,$FFFF
    mov dx,ax
    pop bx
    ret
.endproc

;; Checks the caller's sectors and makes the offset of its buffer less than 16.
;; Out: ES:BX = the buffer
;;      carry = set with AH = <ERROR_BOUNDARY> when the sectors don't fit in 64K
;; Keeps: SI, DI
.proc FixedBuffer
    mov bx,[bp+Caller::BL_BYTE]
    mov ax,bx
    shr ax,4
    add ax,[bp+Caller::ES_WORD]
    and bx,$0F
    mov cl,[bp+Caller::AL_BYTE]
    or cl,cl
    jz Failed
    cmp cl,128
    ja Failed
    jb Fits
    or bx,bx
    jnz Failed
    Fits:
    mov es,ax
    clc
    ret
    Failed:
    mov ah,ERROR_BOUNDARY
    stc
    ret
.endproc

;; Reads sectors: AH 2.
.proc ReadFixedDisk
    push es
    call FixedBuffer
    mov si,es
    pop es
    jc Done
    mov al,FIXED_READ
    mov ah,[bp+Caller::AL_BYTE]
    call FixedCommand
    jc Done
    mov es,si
    mov di,bx
    mov bl,[bp+Caller::AL_BYTE]
    Next:
    call WaitFixedDisk
    jnc Move

    ; A sector whose error was corrected has its data.
    cmp ah,ERROR_CORRECTED
    stc
    jne Done
    Move:
    mov bh,ah
    test al,FIXED_HAS_DATA
    mov ah,ERROR_UNKNOWN
    jz Done
    mov dx,FIXED_DATA
    mov cx,256
    rep
    insw
    mov ah,bh
    or ah,ah
    jnz Done
    dec bl
    jnz Next
    Done:
    ret
.endproc

;; Writes sectors: AH 3.
.proc WriteFixedDisk
    mov al,FIXED_WRITE
    mov ah,[bp+Caller::AL_BYTE]
    push es
    push ax
    call FixedBuffer
    pop cx
    mov si,es
    pop es
    jc Done
    mov ax,cx
    call FixedCommand
    jc Done
    mov es,si
    mov si,bx
    mov bl,[bp+Caller::AL_BYTE]
    Next:
    call WaitFixedReady
    jc Done
    test al,FIXED_HAS_DATA
    jnz Move
    call CheckFixedDisk
    jc Done
    mov ah,ERROR_UNKNOWN
    ret
    Move:
    mov dx,FIXED_DATA
    mov cx,256
    rep
    es
    outsw
    call WaitFixedDisk
    jc Done
    dec bl
    jnz Next
    Done:
    ret
.endproc

;; Verifies sectors: AH 4.
.proc VerifyFixedDisk
    mov al,FIXED_VERIFY
    mov ah,[bp+Caller::AL_BYTE]
    ; Falls into FixedCommandEnd.
.endproc

;; Gives the adapter a command, as <FixedCommand> does, and waits for its end.
;; In: AL = the command
;;     AH = the sectors
;;     ES:DI = the drive's table
;; Out: AH = the error, or 0
;;      carry = set on an error
.proc FixedCommandEnd
    call FixedCommand
    jc Done
    jmp WaitFixedDisk
    Done:
    ret
.endproc

;; Formats a track, with the caller's list of sectors: AH 5.
.proc FormatFixedDisk
    es
    mov ah,[di+TABLE_SECTORS]
    mov al,FIXED_FORMAT
    call FixedCommand
    jc Done
    call WaitFixedReady
    jc Done
    test al,FIXED_HAS_DATA
    jz Check
    mov es,[bp+Caller::ES_WORD]
    mov si,[bp+Caller::BL_BYTE]
    mov dx,FIXED_DATA
    mov cx,256
    rep
    es
    outsw
    jmp WaitFixedDisk
    Check:
    jmp CheckFixedDisk
    Done:
    ret
.endproc

;; Returns a drive's cylinders, heads and sectors, and how many drives there are: AH 8.
.proc FixedParameters
    es
    mov cx,[di]

    ; The last cylinder is the tests', so the greatest number is two less than the cylinders.
    dec cx
    dec cx
    xchg cl,ch
    shl cl,6
    es
    or cl,[di+TABLE_SECTORS]
    mov [bp+Caller::CL_BYTE],cx
    es
    mov dh,[di+TABLE_HEADS]
    dec dh
    mov dl,[FixedDiskCount]
    mov [bp+Caller::DL_BYTE],dx
    sub ax,ax
    mov [bp+Caller::AL_BYTE],al
    ret
.endproc

;; Gives the adapter a drive's heads and sectors: AH 9.
.proc SetFixedParameters
    ; It doesn't need them to count the sectors of a drive with more heads than it can take.
    mov ah,0
    es
    cmp byte [di+TABLE_HEADS],MOST_HEADS
    ja Done
    push word [bp+Caller::DL_BYTE]
    es
    mov al,[di+TABLE_HEADS]
    dec al
    mov [bp+Caller::DH_BYTE],al
    es
    mov ah,[di+TABLE_SECTORS]
    mov al,FIXED_PARAMETERS
    call FixedCommand
    pop word [bp+Caller::DL_BYTE]
    jc Done

    ; It says nothing of the drive itself.
    call WaitFixedDisk
    cmp ah,ERROR_TIMEOUT
    je Done
    mov ah,0
    Done:
    ret
.endproc

;; Moves the heads: AH 0Ch.
.proc SeekFixedDisk
    mov ax,$0100 | FIXED_SEEK
    jmp FixedCommandEnd
.endproc

;; Says whether a drive is ready: AH 10h.
.proc TestFixedReady
    call SelectFixedDrive
    jc Done
    jmp CheckFixedDisk
    Done:
    ret
.endproc

;; Selects the caller's drive.
;; Out: carry = set when the adapter stayed busy
.proc SelectFixedDrive
    call WaitFixedReady
    jc Done
    mov al,[bp+Caller::DL_BYTE]
    and al,1
    shl al,4
    or al,$A0
    dec dx
    out dx,al
    Done:
    ret
.endproc

;; Moves the heads to cylinder 0: AH 11h.
.proc RecalibrateFixedDisk
    mov ax,$0100 | FIXED_RECALIBRATE
    jmp FixedCommandEnd
.endproc

;; Has the adapter test itself: AH 14h.
.proc DiagnoseFixedDisks
    mov ax,$0100 | FIXED_DIAGNOSE
    call FixedCommand
    jc Done
    call WaitFixedDisk
    mov dx,FIXED_ERROR
    in al,dx
    mov ah,0
    cmp al,1
    je Done
    mov ah,ERROR_CONTROLLER
    Done:
    ret
.endproc

;; Resets the adapter, and gives it the drives' parameters again: AH 0 and 0Dh.
.proc ResetFixedDisks
    mov dx,FIXED_CONTROL
    mov al,$04
    out dx,al
    call WaitRefresh
    es
    mov al,[di+TABLE_CONTROL]
    and al,$08
    out dx,al
    call WaitFixedReady
    jc Done
    mov dx,FIXED_ERROR
    in al,dx
    cmp al,1
    mov ah,$05
    jne Done

    ; Each drive has its own.
    mov cl,[FixedDiskCount]
    mov dl,$80
    Next:
    push cx
    mov ah,$09
    int $13
    pop cx
    jc Done
    inc dl
    dec cl
    jnz Next
    mov ah,0
    Done:
    ret
.endproc

;; Returns a drive's number of sectors: AH 15h.
.proc FixedDiskSize
    es
    mov al,[di+TABLE_HEADS]
    es
    mul byte [di+TABLE_SECTORS]
    es
    mov cx,[di]
    dec cx
    mul cx
    mov [bp+Caller::CL_BYTE],dx
    mov [bp+Caller::DL_BYTE],ax
    pop ax
    mov byte [FixedDiskStatus],0
    mov ah,3
    jmp FixedDiskService::LeaveWithStatus
.endproc
