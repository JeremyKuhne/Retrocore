; retrocore: style=strict
;; The diskettes' services: INT 13h for drives 0 and 1, and INT 40h.

; The bits of MediaState. Bits 6 and 7 are the data rate, as the rate's port has it.

;; 360 KB in the 1.2 MB drive: two steps for each track.
DOUBLE_STEP = $20
;; What the diskette is, is known.
MEDIA_KNOWN = $10
;; 1.2 MB, in the 1.2 MB drive, not yet known: 500,000 bits a second.
TRY_HIGH = $02
;; 360 KB, in the 1.2 MB drive, not yet known: 300,000 bits a second.
TRY_LOW_IN_HIGH = $61
;; 360 KB, in its own drive, not yet known: 250,000 bits a second.
TRY_LOW = $80
;; 1.44 MB, in its own drive, not yet known: 500,000 bits a second. The low bits say that it is none of those above.
TRY_HIGH_35 = $07
;; 720 KB, in either 3.5-inch drive, not yet known: 250,000 bits a second.
TRY_LOW_35 = $87
;; What a state of a 5.25-inch diskette that isn't known adds to become one that is.
MAKE_KNOWN = MEDIA_KNOWN + 3
;; The low bits of a state that is none of a 5.25-inch diskette.
MEDIA_OTHER = $07

; The offsets in the diskettes' table.

;; The ticks until the motors stop.
TABLE_MOTOR_TICKS = 2
;; The sectors' size.
TABLE_SECTOR_SIZE = 3
;; The last sector of a track.
TABLE_LAST_SECTOR = 4
;; The gap, and the data length after it.
TABLE_GAP = 5
;; The gap for a format, and the byte that fills its sectors after it.
TABLE_FORMAT_GAP = 7

;; What the BIOS knows of a drive's type.
.struct DriveEntry
    ;; The states to try, as <MediaState> has them, which end with a 0.
    TRIES .word
    ;; The table of the largest diskette that it takes.
    TABLE .word
    LAST .word ;; That diskette's last sector, and its last track in the high byte.
    STATE .byte ;; The state that such a diskette has.
    KIND .byte ;; What AH 15h returns: 1, or <HAS_CHANGE_LINE>.
.endstruct

;; A diskette that a drive can format.
.struct DisketteFormat
    DRIVE .byte ;; The drive's type.
    STATE .byte ;; The state that it has.
    LAST .word ;; Its last sector, and its last track in the high byte.
    TABLE .word ;; Its table.
.endstruct

;; The <DriveEntry::KIND> of a drive whose line says that its diskette was changed.
HAS_CHANGE_LINE = 2

; The drives' types in the battery's memory.

;; 360 KB.
DRIVE_LOW = 1
;; 1.2 MB.
DRIVE_HIGH = 2
;; 720 KB.
DRIVE_LOW_35 = 3
;; 1.44 MB.
DRIVE_HIGH_35 = 4

;; AH 18h's error for a diskette that the drive can't have.
ERROR_NO_FORMAT = $0C

; The DMA controller's modes for channel 2.

;; From the diskette to memory.
DMA_READ = $46
;; From memory to the diskette.
DMA_WRITE = $4A
;; Nowhere, for a verify.
DMA_VERIFY = $42

;; The diskettes' services: INT 13h, or INT 40h when there is a fixed disk.
;; In: AH = the service
;;     DL = the drive
;; Out: AH = the error, or 0
;;      carry = set on an error
.proc DisketteService
    EnterService
    or byte [bp+Caller::FLAGS + 1],$02
    sti
    mov bl,ah
    mov al,1
    out DISK_SHORTCUT,al
    cmp bl,$18
    ja Invalid
    or bl,bl
    jz Call
    cmp bl,1
    je Call
    test dl,$80
    jnz Invalid
    cmp bl,8
    je Call
    cmp dl,1
    ja Invalid

    ; The motors run until a call ends.
    Call:
    sub bh,bh
    shl bx,1
    cs
    mov bx,[bx + Services - ROM_BASE]
    mov byte [MotorTicks],$FF
    call bx
    jmps Return
    Invalid:
    mov ah,ERROR_INVALID
    Return:
    mov [DisketteStatus],ah
    mov [bp+Caller::AH_BYTE],ah

    ; The motors stop after the table's time.
    LeaveWithMotor:
    mov al,0
    out DISK_SHORTCUT,al
    push bx
    call DiskettePointer
    es
    mov al,[bx+TABLE_MOTOR_TICKS]
    mov [MotorTicks],al
    pop bx
    and byte [bp+Caller::FLAGS],~CARRY_FLAG & $FF
    cmp byte [DisketteStatus],0
    je Done
    or byte [bp+Caller::FLAGS],CARRY_FLAG
    Done:
    LeaveService

    ;; The routines. Each returns the error in AH.
    Services:
    .word ResetDiskettes - ROM_BASE, LastStatus - ROM_BASE, TransferDiskette - ROM_BASE
    .word TransferDiskette - ROM_BASE, TransferDiskette - ROM_BASE, FormatDiskette - ROM_BASE
    .word NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE, DriveParameters - ROM_BASE
    .word NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE
    .word NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE
    .word NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE
    .word NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE, NoDisketteService - ROM_BASE
    .word DriveKind - ROM_BASE, ChangeLine - ROM_BASE, SetFormat - ROM_BASE, SetFormatMedia - ROM_BASE
.endproc

;; A service that diskettes don't have.
;; Out: AH = <ERROR_INVALID>
.proc NoDisketteService
    mov ah,ERROR_INVALID
    ret
.endproc

;; Returns the last call's error.
;; Out: AH = the error
.proc LastStatus
    mov ah,[DisketteStatus]
    ret
.endproc

;; Gets a drive's type from the battery's memory.
;; In: DL = the drive
;; Out: AL = the type, or 0 for none
;; Keeps: BX, CX, DX
.proc DriveType
    pushf
    cli
    ReadCmos CMOS_DISKETTES
    popf
    or dl,dl
    jnz Second
    shr al,4
    Second:
    and al,$0F
    ret
.endproc

;; Finds what the BIOS knows of a drive's type.
;; In: DL = the drive
;; Out: AL = the type, or 0 for none
;;      SI = its <DriveEntry> in the ROM. One of no type that it knows has the 360 KB drive's.
;; Keeps: BX, CX, DX
.proc FindDrive
    call DriveType
    push ax
    mov si,Drives - ROM_BASE
    sub ah,ah
    dec al
    cmp al,DRIVE_HIGH_35
    jae Done
    shl ax,3
    add si,ax
    Done:
    pop ax
    ret

    ;; The drives, by type.
    Drives:
    .word LowTries - ROM_BASE, LowTable - ROM_BASE, $2709
    .byte TRY_LOW + MAKE_KNOWN, 1
    .word HighTries - ROM_BASE, HighTable - ROM_BASE, $4F0F
    .byte TRY_HIGH + MAKE_KNOWN, HAS_CHANGE_LINE
    .word Low35Tries - ROM_BASE, Low35Table - ROM_BASE, $4F09
    .byte TRY_LOW_35 | MEDIA_KNOWN, HAS_CHANGE_LINE
    .word High35Tries - ROM_BASE, High35Table - ROM_BASE, $4F12
    .byte TRY_HIGH_35 | MEDIA_KNOWN, HAS_CHANGE_LINE

    ;; The states to try for a 1.2 MB drive.
    HighTries:
    .byte TRY_HIGH, TRY_LOW_IN_HIGH, 0
    ;; The same for a 360 KB drive.
    LowTries:
    .byte TRY_LOW, 0
    ;; The same for a 1.44 MB drive. It goes on with the next list, to its 0.
    High35Tries:
    .byte TRY_HIGH_35
    ;; The same for a 720 KB drive.
    Low35Tries:
    .byte TRY_LOW_35, 0
.endproc

;; Reads, writes or verifies sectors: AH 2, 3 and 4.
.proc TransferDiskette
    call CheckChange
    jc Failed
    call FindMedia
    jc Failed
    call SeekTrack
    jc Failed

    ; Set the DMA controller, and say which command.
    mov bl,[bp+Caller::AH_BYTE]
    sub bl,2
    sub bh,bh
    shl bx,1
    cs
    mov bx,[bx + Commands - ROM_BASE]
    mov ah,[bp+Caller::AL_BYTE]
    sub al,al
    shl ax,1
    call SetDma
    jc Failed
    mov al,bh
    call SendCommand
    mov al,[bp+Caller::CH_BYTE]
    call SendDiskette
    mov al,[bp+Caller::DH_BYTE]
    call SendDiskette
    mov al,[bp+Caller::CL_BYTE]
    call SendDiskette
    call MediaTable
    mov si,TABLE_SECTOR_SIZE
    Next:
    es
    mov al,[bx+si]
    call SendDiskette
    inc si
    cmp si,TABLE_GAP + 2
    jb Next
    call EndCommand
    jc Partly
    ret

    ; AL is how many sectors there were before the error.
    Partly:
    cmp ah,ERROR_TIMEOUT
    je Failed
    push ax
    call MediaTable
    mov al,[DisketteResults + 4]
    sub al,[bp+Caller::DH_BYTE]
    es
    mul byte [bx+TABLE_LAST_SECTOR]
    add al,[DisketteResults + 5]
    sub al,[bp+Caller::CL_BYTE]
    mov [bp+Caller::AL_BYTE],al
    pop ax
    ret
    Failed:
    mov byte [bp+Caller::AL_BYTE],0
    ret

    ;; The DMA controller's mode and the diskette controller's command for a read, a write and a verify.
    Commands:
    .byte DMA_READ, $E6, DMA_WRITE, $C5, DMA_VERIFY, $E6
.endproc

;; Gets the diskettes' table for the caller's diskette. Vector 1Eh's table is the BIOS's own until a system sets
;; another, and has the 15 sectors of a 1.2 MB track. For a 1.44 MB diskette it's then <High35Table>, with its 18.
;; Out: ES:BX = the table
;; Keeps: CX, DX, SI, DI
.proc MediaTable
    call DiskettePointer
    mov ax,es
    cmp ax,ROM_SEGMENT
    jne Done
    cmp bx,DisketteTable - ROM_BASE
    jne Done
    mov bl,[bp+Caller::DL_BYTE]
    sub bh,bh
    cmp byte [bx+MediaState],TRY_HIGH_35 | MEDIA_KNOWN
    mov bx,DisketteTable - ROM_BASE
    jne Done
    mov bx,High35Table - ROM_BASE
    Done:
    ret
.endproc

;; Sends a command and its second byte, the head and the drive.
;; In: AL = the command
.proc SendCommand
    call SendDiskette
    mov al,[bp+Caller::DH_BYTE]
    shl al,2
    and al,$04
    or al,[bp+Caller::DL_BYTE]
    jmp SendDiskette
.endproc

;; Waits for the end of a command that moves data.
;; Out: AH = the error, or 0
;;      carry = set on an error
.proc EndCommand
    call WaitDiskette
    jc Late
    call ReadResults
    jc Bad
    mov al,[DisketteResults]
    and al,$C0
    mov ah,0
    jz Done
    mov ah,ERROR_CONTROLLER
    cmp al,$40
    jne Failed

    ; Bits of the second status byte, the most important first.
    mov al,[DisketteResults + 1]
    mov si,ResultErrors - ROM_BASE
    Next:
    cs
    mov ah,[si+1]
    cs
    test [si],al
    jnz Failed
    inc si
    inc si
    cmp si,ResultErrorsEnd - ROM_BASE
    jb Next
    Bad:
    mov ah,ERROR_CONTROLLER
    Failed:
    stc
    Done:
    ret

    ; With nothing turning, the command never ends, and only a reset stops it.
    Late:
    call ResetDiskettes
    mov ah,ERROR_TIMEOUT
    stc
    ret

    ;; The bits and their errors.
    ResultErrors:
    .byte $80, ERROR_NO_SECTOR, $20, ERROR_DATA, $10, ERROR_OVERRUN
    .byte $04, ERROR_NO_SECTOR, $02, ERROR_PROTECTED, $01, ERROR_NO_MARK
    ;; The end of the list.
    ResultErrorsEnd:
.endproc

;; Sets channel 2 of the DMA controller for the caller's ES:BX.
;; In: AX = the bytes
;;     BL = the mode
;; Out: AH = <ERROR_BOUNDARY> with carry set, when the bytes would cross a 64K boundary
;; Keeps: BX
.proc SetDma
    mov cx,ax
    dec cx
    mov ax,[bp+Caller::ES_WORD]
    mov dx,ax
    shl ax,4
    shr dx,12
    add ax,[bp+Caller::BL_BYTE]
    adc dl,0
    mov si,ax

    ; A verify moves nothing, so it has no boundary.
    add ax,cx
    jnc Fits
    cmp bl,DMA_VERIFY
    je Fits
    mov ah,ERROR_BOUNDARY
    stc
    ret
    Fits:
    cli
    mov al,$06
    out $0A,al
    out $0C,al
    mov al,bl
    out $0B,al
    mov ax,si
    out $04,al
    mov al,ah
    out $04,al
    mov al,dl
    out $81,al
    mov al,cl
    out $05,al
    mov al,ch
    out $05,al
    mov al,$02
    out $0A,al
    sti
    clc
    ret
.endproc

;; Selects the caller's drive and runs its motor.
;; Keeps: BX
.proc SelectDrive
    cli
    mov cl,[bp+Caller::DL_BYTE]
    mov al,$01
    shl al,cl
    mov ah,cl
    shl ah,4
    or al,ah
    mov ah,[MotorState]
    and ah,$0F
    or al,ah
    mov [MotorState],al
    shl al,4
    or al,cl
    or al,$0C
    mov dx,DISKETTE_OUTPUT
    out dx,al
    sti
    ret
.endproc

;; Selects the caller's drive, and looks at the line that says that its diskette was changed.
;; Out: AH = <ERROR_CHANGED> with carry set after a change, or <ERROR_TIMEOUT> without a diskette
.proc CheckChange
    call SelectDrive
    mov dx,DISKETTE_RATE
    in al,dx
    shl al,1
    jnc Done
    mov dl,[bp+Caller::DL_BYTE]
    call FindDrive
    cs
    cmp byte [si+DriveEntry::KIND],HAS_CHANGE_LINE
    clc
    jne Done

    ; Nothing is known of this one. Only a step of the heads, with a diskette there, clears the line.
    mov bl,dl
    sub bh,bh
    mov byte [bx+MediaState],0
    mov ch,1
    call Seek
    mov dl,[bp+Caller::DL_BYTE]
    mov ch,0
    call Seek
    mov dx,DISKETTE_RATE
    in al,dx
    mov ah,ERROR_CHANGED
    shl al,1
    jnc Changed
    mov ah,ERROR_TIMEOUT
    Changed:
    stc
    Done:
    ret
.endproc

;; Sets the data rate of the caller's drive's <MediaState>.
;; Keeps: BX
.proc SetRate
    push bx
    mov bl,[bp+Caller::DL_BYTE]
    sub bh,bh
    mov al,[bx+MediaState]
    and al,$C0
    mov [LastRate],al
    rol al,2
    mov dx,DISKETTE_RATE
    out dx,al
    pop bx
    ret
.endproc

;; Finds what the diskette is, when it isn't known: a sector's address can be read only at the right rate.
;; Out: AH = the error, or 0
;;      carry = set on an error
.proc FindMedia
    mov bl,[bp+Caller::DL_BYTE]
    sub bh,bh
    test byte [bx+MediaState],MEDIA_KNOWN
    jnz Known
    mov dl,bl
    call FindDrive
    cs
    mov si,[si+DriveEntry::TRIES]
    Next:
    cs
    lodsb
    mov bl,[bp+Caller::DL_BYTE]
    sub bh,bh
    mov [bx+MediaState],al
    push si
    call SetRate
    call SeekTrack
    jc Failed
    mov al,COMMAND_READ_ID
    call SendCommand
    call EndCommand
    Failed:
    pop si
    mov bl,[bp+Caller::DL_BYTE]
    mov bh,0
    jnc Found
    cs
    cmp byte [si],0
    jne Next

    ; No rate does. The error is the last one's.
    mov byte [bx+MediaState],0
    stc
    ret
    Found:
    mov al,[bx+MediaState]
    test al,MEDIA_OTHER - 3
    jnz Other
    add al,MAKE_KNOWN
    Other:
    or al,MEDIA_KNOWN
    mov [bx+MediaState],al
    Known:
    call SetRate
    mov ah,0
    clc
    ret
.endproc

;; Moves the heads to the caller's track.
;; Out: AH = the error, or 0
;;      carry = set on an error
.proc SeekTrack
    mov bl,[bp+Caller::DL_BYTE]
    sub bh,bh
    mov ch,[bp+Caller::CH_BYTE]
    test byte [bx+MediaState],DOUBLE_STEP
    jz Single
    shl ch,1
    Single:
    mov dl,bl
    jmp Seek
.endproc

;; Formats a track: AH 5. AH 17h or 18h has said what the diskette is to be.
.proc FormatDiskette
    call CheckChange
    jc Done
    mov bl,[bp+Caller::DL_BYTE]
    sub bh,bh
    test byte [bx+MediaState],MEDIA_KNOWN
    jnz Known

    ; Nothing has: take the drive's most.
    mov dl,bl
    call FindDrive
    cs
    mov al,[si+DriveEntry::STATE]
    mov [bx+MediaState],al
    Known:
    call SetRate
    call SeekTrack
    jc Done
    call MediaTable
    es
    mov al,[bx+TABLE_LAST_SECTOR]
    sub ah,ah
    shl ax,2
    mov bl,DMA_WRITE
    call SetDma
    jc Done
    mov al,$4D
    call SendCommand
    call MediaTable
    mov si,TABLE_SECTOR_SIZE
    Next:
    es
    mov al,[bx+si]
    call SendDiskette
    inc si
    cmp si,TABLE_GAP
    jb Next
    es
    mov al,[bx+TABLE_FORMAT_GAP]
    call SendDiskette
    es
    mov al,[bx+TABLE_FORMAT_GAP + 1]
    call SendDiskette
    call EndCommand
    Done:
    ret
.endproc

;; Returns what a drive can have: AH 8.
.proc DriveParameters
    sub ax,ax
    mov [bp+Caller::AL_BYTE],ax
    mov [bp+Caller::BL_BYTE],ax
    mov [bp+Caller::CL_BYTE],ax
    mov [bp+Caller::DL_BYTE],ax
    mov [bp+Caller::DI_WORD],ax
    mov [bp+Caller::ES_WORD],ax
    cmp dl,1
    ja None
    call FindDrive
    or al,al
    jz None
    mov [bp+Caller::BL_BYTE],al
    cs
    mov ax,[si+DriveEntry::LAST]
    mov [bp+Caller::CL_BYTE],ax
    cs
    mov ax,[si+DriveEntry::TABLE]
    mov [bp+Caller::DI_WORD],ax
    mov [bp+Caller::ES_WORD],cs
    mov byte [bp+Caller::DH_BYTE],1

    ; The number of drives.
    None:
    mov al,[Equipment]
    test al,$01
    jz Done
    rol al,2
    and al,$03
    inc al
    mov [bp+Caller::DL_BYTE],al
    Done:
    mov ah,0
    ret
.endproc

;; The table of <DisketteTable>'s kind for a 1.2 MB diskette.
HighTable:
    .byte $DF, $02, 37, 2, 15, $1B, $FF, $54, $F6, 15, 8

;; The same for a 360 KB diskette in its own drive.
LowTable:
    .byte $DF, $02, 37, 2, 9, $2A, $FF, $50, $F6, 15, 8

;; The same for a 360 KB diskette in the 1.2 MB drive.
LowInHighTable:
    .byte $DF, $02, 37, 2, 9, $23, $FF, $50, $F6, 15, 8

;; The same for a 720 KB diskette. Its tracks are as long as those of 360 KB, and have the same gaps.
Low35Table:
    .byte $DF, $02, 37, 2, 9, $2A, $FF, $50, $F6, 15, 8

;; The same for a 1.44 MB diskette. A track's 12,500 bytes take its 18 sectors with gaps of up to 112.
High35Table:
    .byte $DF, $02, 37, 2, 18, $1B, $FF, 108, $F6, 15, 8

;; Returns whether a drive is there, and has a line for a changed diskette: AH 15h.
.proc DriveKind
    call FindDrive
    mov ah,0
    or al,al
    jz Return
    cs
    mov ah,[si+DriveEntry::KIND]
    Return:
    mov [bp+Caller::AH_BYTE],ah
    pop ax
    mov byte [DisketteStatus],0
    jmp DisketteService::LeaveWithMotor
.endproc

;; Returns whether the diskette was changed: AH 16h.
.proc ChangeLine
    call SelectDrive
    mov dx,DISKETTE_RATE
    in al,dx
    mov cl,al
    mov dl,[bp+Caller::DL_BYTE]
    call FindDrive
    cs
    cmp byte [si+DriveEntry::KIND],HAS_CHANGE_LINE
    mov al,cl
    mov ah,ERROR_CHANGED

    ; A drive without the line can't say, so it says yes. The next read or write clears the line.
    jne Done
    shl al,1
    jc Done
    mov ah,0
    Done:
    ret
.endproc

;; Says what a diskette is to be, before a format: AH 17h.
.proc SetFormat
    mov bl,[bp+Caller::AL_BYTE]
    dec bl
    cmp bl,3
    jbe Valid
    mov ah,ERROR_INVALID
    ret
    Valid:
    sub bh,bh
    cs
    mov al,[bx + FormatStates - ROM_BASE]
    ; Falls into StartFormat.
.endproc

;; Sets what a diskette is to be, when there is one.
;; In: AL = its <MediaState>
;; Out: AH = the error, or 0
.proc StartFormat
    push ax
    call CheckChange
    pop bx
    jnc Set
    cmp ah,ERROR_CHANGED
    jne Done
    Set:
    mov al,bl
    mov bl,[bp+Caller::DL_BYTE]
    sub bh,bh
    mov [bx+MediaState],al
    mov ah,0
    Done:
    ret
.endproc

;; The states of 320 or 360 KB in its own drive, of the same in the 1.2 MB drive, of 1.2 MB, and of 720 KB.
FormatStates:
    .byte TRY_LOW + MAKE_KNOWN, TRY_LOW_IN_HIGH + MAKE_KNOWN, TRY_HIGH + MAKE_KNOWN
    .byte TRY_LOW_35 | MEDIA_KNOWN

;; Says what a diskette is to be by its tracks and sectors, and returns its table: AH 18h.
.proc SetFormatMedia
    call DriveType
    mov cx,[bp+Caller::CL_BYTE]
    mov si,Formats - ROM_BASE
    Next:
    cs
    cmp [si+DisketteFormat::DRIVE],al
    jne Other
    cs
    cmp [si+DisketteFormat::LAST],cx
    je Found
    Other:
    add si,.sizeof(DisketteFormat)
    cmp si,FormatsEnd - ROM_BASE
    jb Next
    mov ah,ERROR_NO_FORMAT
    ret
    Found:
    push si
    cs
    mov al,[si+DisketteFormat::STATE]
    call StartFormat
    pop si
    or ah,ah
    jnz Done
    cs
    mov ax,[si+DisketteFormat::TABLE]
    mov [bp+Caller::DI_WORD],ax
    mov [bp+Caller::ES_WORD],cs
    mov ah,0
    Done:
    ret

    ;; What the drives can format.
    Formats:
    .byte DRIVE_LOW, TRY_LOW + MAKE_KNOWN
    .word $2709, LowTable - ROM_BASE
    .byte DRIVE_HIGH, TRY_HIGH + MAKE_KNOWN
    .word $4F0F, HighTable - ROM_BASE
    .byte DRIVE_HIGH, TRY_LOW_IN_HIGH + MAKE_KNOWN
    .word $2709, LowInHighTable - ROM_BASE
    .byte DRIVE_LOW_35, TRY_LOW_35 | MEDIA_KNOWN
    .word $4F09, Low35Table - ROM_BASE
    .byte DRIVE_HIGH_35, TRY_HIGH_35 | MEDIA_KNOWN
    .word $4F12, High35Table - ROM_BASE
    .byte DRIVE_HIGH_35, TRY_LOW_35 | MEDIA_KNOWN
    .word $4F09, Low35Table - ROM_BASE
    ;; The end of the list.
    FormatsEnd:
.endproc
