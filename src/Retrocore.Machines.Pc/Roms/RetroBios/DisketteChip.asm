; retrocore: style=strict
;; The diskette controller, a uPD765, and channel 2 of the DMA controller: commands, waits and results.

;; The motors, the selected drive, and in bits 2 and 3 no reset and the interrupt and DMA lines on.
DISKETTE_OUTPUT = $3F2
;; The controller's status.
DISKETTE_STATUS_PORT = $3F4
;; The controller's commands, results and data.
DISKETTE_DATA = $3F5
;; Written, the data rate. Read, the changed disk's line in bit 7.
DISKETTE_RATE = $3F7

; The controller's commands.

;; The times for the heads' steps and loads.
COMMAND_SPECIFY = $03
;; Moves the heads to cylinder 0.
COMMAND_RECALIBRATE = $07
;; Says why the last interrupt came.
COMMAND_SENSE = $08
;; Moves the heads.
COMMAND_SEEK = $0F
;; Reads the next sector's address.
COMMAND_READ_ID = $4A

; What a diskette call returns in AH.

;; The service isn't there, or the drive.
ERROR_INVALID = $01
;; There is no sector's mark.
ERROR_NO_MARK = $02
;; The diskette is write-protected.
ERROR_PROTECTED = $03
;; The sector isn't there.
ERROR_NO_SECTOR = $04
;; There is another diskette than before.
ERROR_CHANGED = $06
;; A byte was lost.
ERROR_OVERRUN = $08
;; The data would cross a 64K boundary.
ERROR_BOUNDARY = $09
;; The data has an error.
ERROR_DATA = $10
;; The controller failed.
ERROR_CONTROLLER = $20
;; The heads didn't get there.
ERROR_SEEK = $40
;; Nothing answered in time.
ERROR_TIMEOUT = $80

;; The refreshes in the time that the controller has to take or give a byte: 15 milliseconds.
BYTE_REFRESHES = 1000

;; The controller's interrupt, 6.
.proc DisketteInterrupt
    push ds
    push ax
    push DATA_SEGMENT
    pop ds
    or byte [SeekState],$80
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    mov ax,$9101
    int $15
    pop ax
    pop ds
    iret
.endproc

;; Sends the controller a byte.
;; In: AL = the byte
;; Out: carry = set when it didn't take the byte
;; Keeps: BX, SI, DI
.proc SendDiskette
    push ax
    mov ah,$80
    call WaitDisketteByte
    pop ax
    jc Done
    inc dx
    out dx,al
    Done:
    ret
.endproc

;; Waits until the controller wants to take or give a byte.
;; In: AH = 80h to take one, or C0h to give one
;; Out: DX = <DISKETTE_STATUS_PORT>
;;      carry = set when it didn't in time
;; Keeps: BX, SI, DI
.proc WaitDisketteByte
    mov dx,DISKETTE_STATUS_PORT
    mov cx,BYTE_REFRESHES
    Wait:
    in al,dx
    and al,$C0
    cmp al,ah
    je Done
    push ax
    call WaitRefresh
    pop ax
    loop Wait
    stc
    Done:
    ret
.endproc

;; Reads the controller's result bytes to <DisketteResults>.
;; Out: carry = set when it gave none
;; Keeps: BX, SI
.proc ReadResults
    mov di,DisketteResults
    mov ah,$C0
    call WaitDisketteByte
    jnc Next
    ret
    Next:
    inc dx
    in al,dx
    mov [di],al
    inc di
    cmp di,DisketteResults + 7
    je Done
    dec dx

    ; Another byte comes in a few microseconds, or the controller isn't busy any more.
    mov cx,3
    Wait:
    call WaitRefresh
    in al,dx
    and al,$D0
    cmp al,$D0
    je Next
    test al,$10
    jz Done
    loop Wait
    Done:
    clc
    ret
.endproc

;; Waits for the controller's interrupt, up to 2 seconds.
;; Out: carry = set when none came
;; Keeps: BX, SI, DI
.proc WaitDiskette
    push bx
    sti
    mov ax,$9001
    int $15
    jc Done
    mov bx,2
    sub cx,cx
    Wait:
    test byte [SeekState],$80
    jnz Came
    call WaitRefresh
    loop Wait
    dec bx
    jnz Wait
    stc
    Done:
    pop bx
    ret
    Came:
    and byte [SeekState],$7F
    clc
    pop bx
    ret
.endproc

;; Resets the controller, and sets its times.
;; Out: AH = the error, or 0
;;      carry = set on an error
.proc ResetDiskettes
    cli
    and byte [SeekState],$70
    mov al,[MotorState]
    mov ah,al
    shl al,4
    shr ah,4
    and ah,$03
    or al,ah
    or al,$08
    mov dx,DISKETTE_OUTPUT
    out dx,al
    call WaitRefresh
    mov al,[MotorState]
    mov ah,al
    shl al,4
    shr ah,4
    and ah,$03
    or al,ah
    or al,$0C
    out dx,al
    sti
    call WaitDiskette
    jc Failed

    ; It has an interrupt for each of four drives.
    mov bx,4
    Next:
    mov al,COMMAND_SENSE
    call SendDiskette
    jc Failed
    call ReadResults
    jc Failed
    dec bx
    jnz Next
    call Specify
    jc Failed
    mov ah,0
    ret
    Failed:
    mov ah,ERROR_CONTROLLER
    stc
    ret
.endproc

;; Gives the controller the table's times.
;; Out: carry = set when it didn't take them
.proc Specify
    mov al,COMMAND_SPECIFY
    call SendDiskette
    jc Done
    push es
    call DiskettePointer
    es
    mov al,[bx]
    push bx
    call SendDiskette
    pop bx
    es
    mov al,[bx+1]
    pop es
    jc Done
    call SendDiskette
    Done:
    ret
.endproc

;; Gets the diskettes' table, to which vector 1Eh points.
;; Out: ES:BX = the table
.proc DiskettePointer
    push ds
    sub bx,bx
    mov ds,bx
    les bx,[$1E * 4]
    pop ds
    ret
.endproc

;; Moves the heads, when they aren't there.
;; In: CH = the cylinder, as the drive counts them
;;     DL = the drive
;; Out: AH = the error, or 0
;;      carry = set on an error
;; Keeps: BX
.proc Seek
    push bx
    mov bl,dl
    mov bh,ch
    mov cl,dl
    mov ah,1
    shl ah,cl
    test [SeekState],ah
    jnz Calibrated

    ; A controller stops after 77 steps, which aren't always enough.
    or [SeekState],ah
    call Recalibrate
    jnc AtZero
    call Recalibrate
    jc Failed
    AtZero:
    push bx
    sub bh,bh
    mov byte [bx+Cylinders],0
    pop bx

    Calibrated:
    mov al,bh
    push bx
    sub bh,bh
    cmp al,[bx+Cylinders]
    mov [bx+Cylinders],al
    pop bx
    je There
    mov al,COMMAND_SEEK
    call SendDiskette
    mov al,bl
    call SendDiskette
    mov al,bh
    call SendDiskette
    jc Failed
    call EndSeek
    jc Failed
    There:
    mov ah,0
    pop bx
    ret

    Failed:
    mov ah,1
    mov cl,bl
    shl ah,cl
    not ah
    and [SeekState],ah
    mov ah,ERROR_SEEK
    stc
    pop bx
    ret
.endproc

;; Moves the heads to cylinder 0.
;; In: BL = the drive
;; Out: carry = set on an error
;; Keeps: BX
.proc Recalibrate
    mov al,COMMAND_RECALIBRATE
    call SendDiskette
    mov al,bl
    call SendDiskette
    jnc EndSeek
    ret
.endproc

;; Waits until the heads are there.
;; Out: carry = set on an error
;; Keeps: BX
.proc EndSeek
    call WaitDiskette
    jc Done
    mov al,COMMAND_SENSE
    call SendDiskette
    jc Done
    call ReadResults
    jc Done

    ; Bit 5 says that a seek ended, and bits 6 and 7 that it failed.
    mov al,[DisketteResults]
    and al,$E0
    cmp al,$20
    je Done
    stc
    Done:
    ret
.endproc
