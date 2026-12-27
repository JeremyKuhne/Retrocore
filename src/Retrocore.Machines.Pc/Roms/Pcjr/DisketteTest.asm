; retrocore: style=strict

;; The tests of the diskette drives: 1, 2 and 3 in the menu.

;; What <MeasureSpeed> multiplies a part of a tick by.
SpeedFactor:
    .word 42

;; A tick of the BIOS, in units of a tenth of a millisecond.
TickLength:
    .word $0226

;; Half of a tick.
HalfTickLength:
    .word $0113

;; What the product with <SpeedFactor> is divided by. A count of the timer is 0.42 microseconds, so this gives tenths of
;; a millisecond.
SpeedDivisor:
    .word $2710

;; The turns of the diskette that <MeasureSpeed> measures, about.
TwoTurns:
    .word 2

;; The letters of the errors, by the bit of <DisketteTestStatus> from bit 7 down, and then those for $60, $03 and $09.
DisketteErrorLetters:
    .byte "DBBBBBCBBCB"

;; A diskette drive in the menu, for <ShowText>.
DrivePicture:
    .byte 40
    .byte 10, 11, 3, 218, 196, 196, 196, 191, 11, 251, 179, "   ", 179, 11
    .byte 251, 179, " O ", 179, 11, 251, 179, ' ', 179, ' ', 179, 11, 251, 192
    .byte 196, 196, 196, 217, 11, 251, 12
    .byte 255
    .byte 0, 252

;; What follows it when there is no drive.
NoDriveText:
    .byte 3
    .byte 7, '1'
    .byte 123, 162, 253, 31, 128, 252

;; What follows it when there is one drive.
OneDriveText:
    .byte 3
    .byte 135, '1'
    .byte 123, 162, 253, 31, 128, 252

;; What follows it when there are two.
TwoDrivesText:
    .byte 7
    .byte 135, '1', 7, ',', 135, '2'
    .byte 122, 162, 162, 162, 253, 31, 127, 252

;; What follows it when there are three.
ThreeDrivesText:
    .byte 11
    .byte 135, '1', 7, ',', 135, '2', 7, ',', 135, '3'
    .byte 121, 162, 162, 162, 162, 162, 253, 31, 126, 252

;; A drive with a diskette before it.
OpenDrivePicture:
    .byte 37
    .byte 218, 196, 191, 179, ' ', 218, 196, 7, 196, 191, ' ', 179, 179, ' '
    .byte 179, 205, 216, 205, 216, 205, 179, ' ', 179, 179, ' ', 192, 196, 217
    .byte ' ', 179, 179, ' ', 179, 192, 196, 217
    .byte 1, 21, 1, 98, 1, 11, 1, 5, 1, 1, 1, 1, 1, 98, 1, 11
    .byte 1, 2, 1, 1, 1, 2, 1, 1, 1, 98, 1, 11, 1, 7, 1, 1
    .byte 1, 98, 1, 21, 1, 98, 1, 21, 1, 252

;; The drive's light, which blinks while the test runs.
DriveLight:
    .byte 2
    .byte 7
    .byte 255

;; A diskette.
DiskettePicture:
    .byte 23
    .byte 218, 196, 191, 179, ' ', 179, ' ', 179, 179, ' ', 179, 179, " O ", 179
    .byte 179, ' ', 179, 192, 196, 217
    .byte 1, 5, 1, 114, 1, 2, 1, 2, 1, 114, 1, 5, 1, 114, 1, 2
    .byte 1, 2, 1, 114, 1, 5, 1, 114, 1, 5, 1, 252

;; A diskette with a crack across its corner, as the test destroys what is on it.
BrokenPicture1:
    .byte 53
    .byte 218, 196, 196, 196, 196, 196, 191, 11, 249, 198, 187, ' ', 179, "  "
    .byte 179, 11, 249, 179, 186, "    ", 179, 11, 249, 179, 200, 187, "O  ", 179
    .byte 11, 249, 179, ' ', 200, 187, "  ", 179, 11, 249, 192, 196, 196, 189
    .byte 196, 196, 217
    .byte 255

;; The same, with the corner broken off.
BrokenPicture2:
    .byte 63
    .byte 218, 196, 196, 196, 196, 196, 191, 11, 247, 218, 191, 192, 191, ' '
    .byte 179, "  ", 179, 11, 247, 179, 179, ' ', 179, "    ", 179, 11, 247, 179
    .byte 192, 191, 192, 191, "O  ", 179, 11, 247, 179, ' ', 192, 191, 192, 191
    .byte "  ", 179, 11, 247, 192, 196, 196, 217, ' ', 192, 196, 196, 217
    .byte 255

;; Three arrows up.
ArrowPicture:
    .byte 4
    .byte 24, 24, 24
    .byte 1, 120, 253, 38, 1, 120, 253, 38, 1, 252

;; One arrow up.
ArrowText:
    .byte 2
    .byte 24
    .byte 255

;; Clears <DiskettePicture>.
ClearDiskette:
    .byte 53
    .byte "       ", 11, 249, "       ", 11, 249, "       ", 11, 249, "       ", 11, 249, "       ", 11
    .byte 249, "       "
    .byte 255

;; Clears what is left of it.
ClearRest:
    .byte 19
    .byte "  ", 11, 254, "  ", 11, 254, "  ", 11, 254, "  ", 11, 254, "  "
    .byte 255

;; Clears the question mark of <AskForLetters>.
ClearQuestion:
    .byte 2
    .byte ' '
    .byte 255

;; What <AskForLetters> asks.
LettersQuestion:
    .byte 10
    .byte "---- ?", 11, 250, 12
    .byte 255
    .byte 0, 253, 39, 252

;; What the answer must be: a diskette that <TestDiskettes> writes on loses what it has.
WantedLetters:
    .byte "MPNP", $0D

;; Interrupt $87: tests the diskette drives with a diskette that it formats.
;; In: AH = 0 or 1 to show the picture, '1' to '3' for a drive, with instructions, or $FF for all of the drives
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
.proc TestDiskettes
    call SetDisketteData
    push ds
    pop es
    mov [TestRequest], ah
    mov byte [DriveExists], 0
    int $11                             ; what the machine has
    and ax, 1
    cmp ax, 1
    jne HaveDrives
    mov byte [DriveExists], 1
    int $11
    mov cl, 6
    shr ax, cl
    and ax, 3
    inc ax
    mov [TestDrives], al
    HaveDrives:
    call ChooseDrive
    cmp byte [TestRequest], 0
    je ShowPicture
    cmp byte [TestRequest], 1
    je ShowPicture
    cmp byte [TestRequest], $FF
    je Test
    cmp byte [TestRequest], '1'
    je Test
    cmp byte [TestRequest], '2'
    je Test
    cmp byte [TestRequest], '3'
    je Test
    iret
    ShowPicture:
    mov al, 5
    int $81
    mov bp, DrivePicture-ROM_BASE
    int $82
    cmp byte [DriveExists], 1
    je WithDrives
    mov bp, NoDriveText-ROM_BASE
    int $82
    jmps NoError
    WithDrives:
    mov ah, [TestDrives]
    cmp ah, 1
    je One
    cmp ah, 2
    je Two
    mov bp, ThreeDrivesText-ROM_BASE
    jmps ShowNumber
    One:
    mov bp, OneDriveText-ROM_BASE
    jmps ShowNumber
    Two:
    mov bp, TwoDrivesText-ROM_BASE
    ShowNumber:
    int $82
    NoError:
    mov byte [DisketteTestFailed], 0
    jmp Finish
    Test:
    cmp byte [DriveExists], 0
    jne Instruct

    ; There is no drive.
    mov byte [DisketteTestLetter], 'A'
    mov byte [DisketteTestCode], $97
    mov byte [DisketteTestFailed], 1
    jmp Finish
    Instruct:
    cmp byte [TestRequest], $FF
    je NextDrive
    call ShowInstructions
    call StopAsked
    jb ToReturn
    jmps NextDrive
    ToReturn:
    jmp Return
    NextDrive:
    call ResetDisketteTest
    mov byte [TestTrack], 39            ; the last track
    call ReadTestSector
    call ResetDisketteTest
    call ResetDrives
    jb ToFinish
    call FormatDiskette
    call StopAsked
    jb ToReturn
    cmp byte [DisketteTestFailed], 1
    je ToFinish
    mov byte [TestPass], 1

    ; Track 0 and track 39 of a side, the one after the other: read, write and verify.
    mov byte [TestHead], 0
    mov byte [TestTrack], 0
    NextTrack:
    call StopAsked
    jb ToReturn
    call ReadTestSector
    jb ToFinish
    call StopAsked
    jb ToReturn
    call WriteTestSector
    jb ToFinish
    call StopAsked
    jb ToReturn
    call VerifyTestSector
    jb ToFinish
    call StopAsked
    jb ToReturn
    cmp byte [TestPass], 2
    je AtRandom
    inc byte [TestPass]
    mov byte [TestTrack], 39
    jmps NextTrack
    ToFinish:
    jmps Finish

    ; Then seven tracks and sectors at random, and all of it again on the second side.
    AtRandom:
    call TestAtRandom
    jb ToFinish
    cmp byte [SecondSide], 0
    jne Speed
    inc byte [SecondSide]
    mov byte [TestPass], 1
    mov byte [TestHead], 1
    mov byte [TestTrack], 0
    mov byte [TestSector], 1
    jmps NextTrack
    Speed:
    call MeasureSpeed
    jb ToFinish
    call StopAsked
    jae DriveDone
    jmp ToReturn
    DriveDone:
    mov byte [DisketteTestFailed], 0
    cmp byte [TestRequest], $FF
    jne ToFinish
    mov ch, [TestDrives]
    inc byte [TestDrive]
    mov cl, [TestDrive]
    sub ch, cl
    je ToFinish
    jmp NextDrive

    ; BL is the diskette's status or the test's own code, and BH the side and the operation.
    Finish:
    xor dx, dx
    sub bx, bx
    cmp byte [DisketteTestFailed], 0
    je Return
    mov dh, [DisketteTestLetter]
    mov bl, [DisketteTestCode]
    mov bh, [TestHead]
    mov cl, 4
    shl bh, cl
    or bh, [TestOperation]
    Return:
    stc
    retf 2
.endproc

;; Clears the page, and shows the drive.
.proc ClearForInstructions
    mov ax, $0600
    mov bh, 7
    mov cx, 0
    mov dx, $2479
    int $10
    call ShowOpenDrive
    ret
.endproc

;; Has the cursor show.
;; Keeps: BX, DX, SI, DI, BP, DS, ES
.proc ShowTestCursor
    mov ah, 1
    mov cx, $0607
    int $10
    ret
.endproc

;; Has the cursor not show.
;; Keeps: BX, DX, SI, DI, BP, DS, ES
.proc HideTestCursor
    mov ah, 1
    mov cx, $2000
    int $10
    ret
.endproc

;; Shows the drive with a diskette before it.
.proc ShowOpenDrive
    mov bp, OpenDrivePicture-ROM_BASE
    mov dx, $0808
    int $82
    ret
.endproc

;; Has the four letters of <WantedLetters> and Enter typed, so that a diskette isn't lost by mistake. It asks until they
;; are right, or until Fn and Break.
.proc AskForLetters
    mov bp, LettersQuestion-ROM_BASE
    mov dx, $2304
    int $82
    xor di, di
    NextLetter:
    call StopAsked
    jb Return
    mov bx, WantedLetters-ROM_BASE
    xor ax, ax
    int $16
    cmp di, 4
    je Compare
    and al, $DF                         ; as a capital
    Compare:
    cs
    mov ah, [bx+di]
    cmp ah, al
    je Right
    jmps AskForLetters
    Right:
    cmp di, 4
    je Return
    mov ah, 14
    xor bh, bh
    mov cx, 1
    int $10
    inc di
    jmps NextLetter
    Return:
    ret
.endproc

;; Shows how the diskette goes into the drive, and waits until <WantedLetters> have been typed.
.proc ShowInstructions
    call ClearForInstructions
    call HideTestCursor
    mov bp, DiskettePicture-ROM_BASE
    mov dx, $0E15
    int $82
    mov cx, 3

    ; An arrow goes up to the drive three times.
    NextRound:
    push cx
    mov bh, 13
    mov cx, 4
    NextArrow:
    push cx
    mov bp, ArrowText-ROM_BASE
    mov dh, bh
    mov dl, 24
    int $82
    mov cx, 8
    call Delay
    call ShowOpenDrive
    dec bh
    pop cx
    loop NextArrow
    pop cx
    loop NextRound
    mov bp, ArrowPicture-ROM_BASE
    mov dx, $0D18
    int $82
    mov bh, 14
    mov cx, 5

    ; The diskette goes up into it, and back.
    NextUp:
    push cx
    mov bp, DiskettePicture-ROM_BASE
    mov dh, bh
    mov dl, 21
    int $82
    mov cx, 8
    call Delay
    mov bp, ClearDiskette-ROM_BASE
    mov dh, bh
    mov dl, 21
    int $82
    dec bh
    pop cx
    loop NextUp
    call ShowOpenDrive
    mov cx, 8
    call Delay
    mov bh, 10
    mov cx, 4
    NextDown:
    push cx
    call ShowOpenDrive
    mov bp, DiskettePicture-ROM_BASE
    mov dh, bh
    mov dl, 21
    int $82
    mov cx, 8
    call Delay
    mov bp, ClearDiskette-ROM_BASE
    mov dh, bh
    mov dl, 21
    int $82
    inc bh
    pop cx
    loop NextDown
    call ShowOpenDrive
    mov bp, BrokenPicture1-ROM_BASE
    mov dx, $0E15
    int $82
    mov cx, 8
    call Delay
    mov bp, BrokenPicture2-ROM_BASE
    mov dx, $0E15
    int $82
    call ShowTestCursor
    call AskForLetters
    call StopAsked
    jb Return
    call HideTestCursor
    mov bp, ClearQuestion-ROM_BASE
    mov dx, $0309
    int $82
    mov bp, ClearDiskette-ROM_BASE
    mov dx, $0E15
    int $82
    mov bp, ClearRest-ROM_BASE
    mov dx, $0F13
    int $82
    mov bp, DriveLight-ROM_BASE
    mov dx, $891A
    mov bl, $87
    int $82
    Return:
    ret
.endproc

;; Sets the variables of the tests as they are at the start of a drive.
.proc ResetDisketteTest
    mov di, TestWriteBuffer
    mov cx, 256
    mov ax, $6DB0
    NextWord:
    mov [di], ax
    inc di
    inc di
    loop NextWord
    mov byte [SecondSide], 0
    mov byte [TestTrack], 0
    mov byte [TestHead], 0
    mov byte [TestSector], 1
    mov byte [TestSectors], 1
    mov byte [TestOperation], 0
    mov word [RandomRounds], 0
    mov word [RandomSeed], 0
    mov byte [DisketteTestFailed], 0
    mov byte [DisketteTestLetter], 0
    mov byte [DisketteTestCode], 0
    mov byte [DisketteTestStatus], 0
    ret
.endproc

;; Sets the drive that the test's digit names, or the first for all.
.proc ChooseDrive
    cmp byte [DriveExists], 0
    je Return
    mov ah, [TestRequest]
    cmp ah, $FF
    je First
    or ah, ah
    je Return
    cmp ah, 1
    je Return
    cmp ah, '1'
    je First
    cmp ah, '2'
    je Second
    mov byte [TestDrive], 2
    jmps Return
    nop
    First:
    mov byte [TestDrive], 0
    jmps Return
    nop
    Second:
    mov byte [TestDrive], 1
    Return:
    ret
.endproc

;; Does <TestOperation> on a drive.
;; In: BX = the buffer
;; Out: carry = set after an error, with its letter and its code
.proc CallDiskette
    mov ah, [TestOperation]
    mov dl, [TestDrive]
    mov dh, [TestHead]
    mov ch, [TestTrack]
    mov cl, [TestSector]
    mov al, [TestSectors]
    int $13
    or ah, ah
    je Return
    mov [DisketteTestStatus], ah
    call SaveDisketteError
    Return:
    ret
.endproc

;; Fills in <FormatTable> for a track.
;; Keeps: AH, BX, DX, SI, BP, DS, ES
.proc MakeFormatTable
    mov byte [FormatSector], 1
    mov cx, 8
    mov di, FormatTable
    NextSector:
    mov al, [TestTrack]
    stosb
    mov al, [TestHead]
    stosb
    mov al, [FormatSector]
    stosb
    inc byte [FormatSector]
    mov al, 2                           ; 512 bytes
    stosb
    loop NextSector
    ret
.endproc

;; Formats both sides of a diskette with 40 tracks.
;; Out: carry = set after an error, or after Fn and Break
.proc FormatDiskette
    mov byte [TestPass], 0
    mov byte [TestHead], 0
    NextSide:
    mov byte [TestTrack], 0
    NextTrack:
    call StopAsked
    jb Stopped
    call MakeFormatTable
    mov byte [TestOperation], 5         ; format
    mov bx, FormatTable
    call CallDiskette
    jb Return
    inc byte [TestTrack]
    cmp byte [TestTrack], 40
    jne NextTrack
    inc byte [TestHead]
    cmp byte [TestHead], 2
    jne NextSide
    Return:
    ret
    Stopped:
    inc byte [TestPass]
    ret
.endproc

;; Reads a sector.
;; Out: carry = set after an error
.proc ReadTestSector
    mov byte [TestOperation], 2
    mov bx, TestReadBuffer
    call CallDiskette
    ret
.endproc

;; Writes a sector, with each word 1 more than the last time.
;; Out: carry = set after an error
.proc WriteTestSector
    mov di, TestWriteBuffer
    mov cx, 256
    NextWord:
    mov ax, [di]
    inc ax
    mov [di], ax
    inc di
    inc di
    loop NextWord
    mov byte [TestOperation], 3
    mov bx, TestWriteBuffer
    call CallDiskette
    ret
.endproc

;; Verifies a sector.
;; Out: carry = set after an error
.proc VerifyTestSector
    mov byte [TestOperation], 4
    mov bx, TestReadBuffer
    call CallDiskette
    ret
.endproc

;; Resets the diskette controller.
;; Out: carry = set after an error
.proc ResetDrives
    mov byte [TestOperation], 0
    call CallDiskette
    ret
.endproc

;; Writes seven sectors at random, reads them and compares.
;; Out: carry = set after an error
.proc TestAtRandom
    mov word [RandomRounds], 7
    NextRound:
    call ChooseSector
    call WriteTestSector
    jb Error
    call ReadTestSector
    jb Error
    mov di, TestReadBuffer
    mov si, TestWriteBuffer
    mov cx, 512
    Compare:
    cmpsb
    loope Compare
    jne Different
    dec word [RandomRounds]
    jne NextRound
    clc
    ret
    Error:
    stc
    ret
    Different:
    mov byte [DisketteTestFailed], 1    ; an error that <DisketteServices> didn't find
    mov byte [DisketteTestLetter], 'B'
    mov byte [DisketteTestCode], $99
    stc
    ret
.endproc

;; Takes a track and a sector at random.
.proc ChooseSector
    xor bx, bx
    mov bl, $27
    call NextRandom
    mov [TestTrack], dl
    xor bx, bx
    mov bl, 8
    call NextRandom
    inc dl
    mov [TestSector], dl
    ret
.endproc

;; Makes the next number at random.
;; In: BX = the limit
;; Out: DX = a number from 0 to less than the limit
.proc NextRandom
    mov ax, [RandomSeed]
    mov cx, $0805                       ; 2053 times the last, and 13849
    mul cx
    add ax, $3619
    mov [RandomSeed], ax
    xor dx, dx
    div bx
    ret
.endproc

;; Measures how fast the diskette turns. Reading sector 9, which no track of this diskette has, takes until the index
;; hole has come by twice. The time between the ends of two such reads is two turns, and a bit.
;; Out: carry = set for a drive that is too fast or too slow three times, or when a read ends in another way
.proc MeasureSpeed
    mov byte [TestPass], 1
    NextRound:
    mov ax, $0201
    mov dl, [TestDrive]
    mov dh, 0
    mov cx, 9
    mov bx, TestReadBuffer
    int $13
    cmp ah, 4                           ; no such sector
    jne Error
    call ReadTimer
    mov [SpeedTimer1], ax
    mov [SpeedTicks1], cx

    ; The timer goes through its count twice in a tick. If the tick doesn't come when the count is 0, the first half of
    ; it was meant.
    call WaitForZero
    call ReadTimer
    cmp [SpeedTicks1], cx
    je FirstHalf
    jmps SecondRead
    nop
    FirstHalf:
    add word [SpeedHalves], 1
    SecondRead:
    add word [SpeedTicks1], 1
    mov ax, $0201
    mov dl, [TestDrive]
    mov dh, 0
    mov cx, 9
    mov bx, TestReadBuffer
    int $13
    cmp ah, 4
    jne Error
    call ReadTimer
    mov [SpeedTimer2], ax
    not word [SpeedTimer2]
    mov [SpeedTicks2], cx
    call WaitForZero
    call ReadTimer
    cmp [SpeedTicks2], cx
    je Compute
    add word [SpeedHalves], 1

    ; A turn takes 223.1 to 232.3 milliseconds by this measure. At 300 turns a minute it is 200.
    Compute:
    call ComputeSpeed
    cmp ax, $08B7
    jl TooFar
    cmp ax, $0913
    jg TooFar
    clc
    ret
    TooFar:
    inc byte [TestPass]
    cmp byte [TestPass], 4
    je Error
    mov word [SpeedHalves], 0
    jmp NextRound
    Error:
    mov byte [DisketteTestFailed], 1
    mov byte [DisketteTestLetter], 'B'
    mov byte [DisketteTestCode], $98
    stc
    ret
.endproc

;; Reads the timer, and the ticks.
;; Out: AX = the timer's count, CX = the low word of <Ticks>
;; Keeps: BX, DX, SI, DI, BP, DS, ES
.proc ReadTimer
    mov al, 0
    cli
    out TimerControl, al
    nop
    nop
    in al, Timer0
    mov ah, al
    in al, Timer0
    xchg ah, al
    push ds
    push si
    sub si, si
    mov ds, si
    mov si, $046C
    mov cx, [si]
    pop si
    pop ds
    sti
    ret
.endproc

;; Waits until the timer has counted as far as it still had to go.
;; In: AX = the count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc WaitForZero
    push bx
    push cx
    push dx
    mov dx, ax
    call ReadTimer
    mov bx, ax
    Next:
    call ReadTimer
    mov cx, bx
    sub cx, ax
    cmp cx, dx
    jb Next
    pop dx
    pop cx
    pop bx
    ret
.endproc

;; Computes how long a turn has taken.
;; Out: AX = the time in tenths of a millisecond
.proc ComputeSpeed
    push cx
    mov dx, 0
    mov ax, [SpeedTicks2]
    sub ax, [SpeedTicks1]
    cs
    mov cx, [TickLength-ROM_BASE]
    mul cx
    mov [SpeedWhole], ax
    mov ax, [SpeedTimer1]
    add ax, [SpeedTimer2]
    jae HaveFraction
    add word [SpeedHalves], 1
    HaveFraction:
    cs
    mov cx, [SpeedFactor-ROM_BASE]
    mul cx
    mov [SpeedFraction], ax
    mov [SpeedFractionHigh], dx
    cs
    mov cx, [SpeedDivisor-ROM_BASE]
    div cx
    mov [SpeedPart], ax
    mov ax, [SpeedHalves]
    cs
    mov cx, [HalfTickLength-ROM_BASE]
    mul cx
    add ax, [SpeedWhole]
    add ax, [SpeedPart]
    cs
    mov cx, [TwoTurns-ROM_BASE]
    div cx
    pop cx
    ret
.endproc

;; Finds the letter for <DisketteTestStatus>, and keeps the error.
;; Out: carry = set
.proc SaveDisketteError
    mov ah, [DisketteTestStatus]
    mov cx, 8
    cmp ah, 9
    je Boundary                         ; across 64K
    cmp ah, 96
    je Two                              ; two errors in one: the seek and the controller
    cmp ah, 3
    je Protected                        ; protected against writing
    NextBit:
    test ah, 1
    jne HaveLetter
    shr ah, 1
    loop NextBit
    mov cx, 8
    jmps HaveLetter
    Boundary:
    mov cx, 11
    jmps HaveLetter
    Two:
    mov cx, 9
    jmps HaveLetter
    Protected:
    mov cx, 10
    HaveLetter:
    dec cx
    mov di, cx
    cs
    mov ah, [di+DisketteErrorLetters-ROM_BASE]
    mov [DisketteTestLetter], ah
    mov ah, [DisketteTestStatus]
    mov [DisketteTestCode], ah
    mov byte [DisketteTestFailed], 1
    stc
    ret
.endproc
