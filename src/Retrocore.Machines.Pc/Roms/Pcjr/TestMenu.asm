; retrocore: style=strict

;; The tests in the ROM: the menu that starts them, and the test of the memory that runs meanwhile. The startup begins
;; them after Ctrl, Alt and Ins and for the factory, and a program can by interrupt $80.

;; Where interrupts $80 to $8F go. The startup puts its own <FindPlace>, <ShowText> and <TestJoysticks> in for $81, $82
;; and $89.
TestVectorTable:
    .word TestMenu-ROM_BASE, IgnoreTestInterrupt-ROM_BASE, IgnoreTestInterrupt-ROM_BASE, MoveMenuCursor-ROM_BASE
    .word TestSerialFormat-ROM_BASE, IgnoreTestInterrupt-ROM_BASE, IgnoreTestInterrupt-ROM_BASE, TestDiskettes-ROM_BASE
    .word TestDisplayModes-ROM_BASE, IgnoreTestInterrupt-ROM_BASE, TestSound-ROM_BASE, TestByAdventure-ROM_BASE
    .word TestInternalModem-ROM_BASE, TestPrinter-ROM_BASE, TestSerialPrinter-ROM_BASE, TestSerialWithPlug-ROM_BASE

;; What the interrupts do that have no test here.
.proc IgnoreTestInterrupt
    iret
.endproc

;; Interrupt $80: shows the pictures of the tests, with the letters and digits that start them. The space bar and other
;; keys go from one to the next, and Enter runs a test. An asterisk goes on to the page before, and the omega at the end
;; to the first again. The memory's test runs while the menu waits.
.proc TestMenu
    call SetBiosData
    sub ah, ah
    mov al, [DisplayMode]
    int $10
    mov word [RestartFlag], 0           ; as after switching the machine on
    mov ax, TEST_DATA
    mov ss, ax
    mov ax, $0100
    mov sp, ax
    cli
    mov ax, [AllMemory]
    push ds
    call SetTestData
    mov [TestedMemory], ax
    sub ax, ax
    mov [CellSegment], ax
    mov [CellOffset], ax
    mov es, ax

    ; Each tick runs <TestMemoryCells>.
    mov di, TickVector
    es
    mov ax, [di]
    mov [SavedTickVector], ax
    mov ax, TestMemoryCells-ROM_BASE
    es
    mov [di], ax
    inc di
    inc di
    es
    mov ax, [di]
    mov [SavedTickVector+2], ax
    mov ax, cs
    es
    mov [di], ax
    sti
    pop ds
    call ShowTests
    mov ax, $0507
    int $10
    mov dx, $0900                       ; to the menu's first letter
    mov ah, 2
    mov bh, 7
    int $10
    int $83
    Wait:
    push bx
    push cx
    mov bl, 3
    NextWait:
    sub cx, cx
    WaitLoop:
    loop WaitLoop
    dec bl
    jne NextWait
    mov bx, [KeyBufferTail]
    mov [KeyBufferHead], bx             ; no keys typed ahead
    pop cx
    pop bx
    NextKey:
    push ax
    mov ah, 0
    int $16
    cmp ah, 28
    pop ax
    mov ah, al
    jne MoveOn
    jmps RunTest
    nop
    MoveOn:
    int $83
    jmps NextKey
.endproc

;; Interrupt $83: moves the menu's cursor to the next letter or digit. Blanks and commas are none.
;; Out: AL = the letter
.proc MoveMenuCursor
    sti
    push ds
    call SetTestData
    mov ah, 1
    mov ch, $20                         ; no cursor meanwhile
    int $10
    mov ah, 3
    int $10
    Next:
    inc dx
    cmp dl, 39
    jne Look
    mov dx, $1500                       ; on from row 9 to row 21
    Look:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    cmp al, ' '
    je Next
    cmp al, ','
    je Next
    cmp al, '*'
    je PageBefore
    cmp al, $EA
    je FirstPage
    mov [MenuPage], bh
    mov [MenuPlace], dx
    push ax
    mov ah, 1
    mov cx, 7
    int $10
    pop ax
    pop ds
    iret
    PageBefore:
    dec bh                              ; after an asterisk
    TurnPage:
    mov ah, 5
    mov al, bh
    int $10
    mov dx, $0900
    jmps Look
    FirstPage:
    mov bh, 7                           ; after the omega
    jmps TurnPage
.endproc

;; Runs a test, or all of them. It calls each of the 64 interrupts from $85 on with the letter, until one knows it.
;; In: AH = the test's letter or digit, or $FF for all
;; Out: AL = the letter
.proc RunTest
    call SetTestData
    mov byte [TestingCells], 0          ; the memory's test waits
    push ax
    mov ah, 1
    mov ch, $20
    int $10
    call SetBiosData
    and byte [BreakPressed], $7F
    call ClearFirstPage
    mov ax, $0500
    int $10
    pop ax
    mov cx, 64
    mov di, $0214                       ; interrupt $85

    ; The factory's port shows how many are left.
    NextVector:
    push cx
    push di
    push es
    push ax
    push ds
    mov al, cl
    out FactoryPort, al
    clc
    pushf
    es
    callf [di]
    pop ds
    pop ax
    pop es
    pop di
    pop cx
    jb CheckAll
    add di, 4
    loop NextVector

    ; None is left. This goes where the 8088 starts.
    mov ax, $FFFF
    mov es, ax
    mov di, 1
    es
    jmpf [di]

    ; A test ends with the carry flag, and with DX as its error's two characters, or DH = 0. With all of them, no error,
    ; and the A for what the machine doesn't have, go on.
    CheckAll:
    cmp ah, $FF
    jne ShowResult
    or dh, dh
    jne CheckError
    GoOn:
    dec cx
    add di, 4
    jmps NextVector
    CheckError:
    cmp dh, 'A'
    je GoOn
    call SetTestData
    mov [FailedVector], cl
    jmpf [FailureExit]

    ; The result goes below the test's letter: an asterisk when all is well. Else it is the error's two characters, or
    ; for the service the code in BX.
    ShowResult:
    push bx
    push dx
    call ShowTests
    call SetTestData
    mov al, [MenuPage]
    mov bh, al
    mov ah, 5
    int $10
    mov ah, 2
    mov dx, [MenuPlace]
    inc dh
    int $10
    mov dx, GamePort
    in al, dx
    pop dx
    pop bx
    or dh, dh
    jne HaveError
    mov al, '*'
    jmps WriteSecond
    HaveError:
    and al, $F0
    cmp al, $40                         ; the service's plug has $40 in the joysticks' port
    je WriteCode
    mov al, dh
    call WriteInMenu
    mov al, dl
    WriteSecond:
    call WriteInMenu
    jmps Finish
    WriteCode:
    mov al, bh
    call WriteHex
    mov al, bl
    call WriteHex
    Finish:
    mov bh, [MenuPage]
    mov dx, [MenuPlace]
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    call SetBiosData
    jmp TestMenu::Wait
.endproc

;; Points DS at the tests' variables.
;; Out: DS = <TEST_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES, SS, SP, flags
.proc SetTestData
    push ax
    mov ax, TEST_DATA
    mov ds, ax
    pop ax
    ret
.endproc

;; Clears the pages, and has each test show its picture. With the factory's plug in the joysticks' port it runs them all
;; instead.
;; The tests get 0 in AH, or 1 when the service's plug is there.
;; Out: DS = <BIOS_DATA>
.proc ShowTests
    xor ax, ax
    mov es, ax
    int $10
    mov ax, $0507
    int $10
    mov ah, 2
    mov dx, $0102
    mov bh, 7
    int $10
    call SetBiosData
    mov dx, GamePort
    in al, dx
    and al, $F0
    mov ah, 0
    cmp al, $10
    jne CheckService
    dec ah                              ; all the tests
    add sp, 2                           ; this doesn't return
    jmp RunTest
    CheckService:
    cmp al, $40
    jne HaveMode
    inc ah

    ; Each of the 64 interrupts from $85 on may show one.
    HaveMode:
    mov cx, 64
    mov di, $0214
    NextVector:
    push cx
    push di
    push es
    push ax
    push ds
    pushf
    es
    callf [di]
    pop ds
    pop ax
    pop es
    pop di
    pop cx
    add di, 4
    loop NextVector
    mov ah, 15
    int $10

    ; The omega is where the last page ends.
    mov dx, $1525
    mov ah, 2
    int $10
    mov ax, $0AEA
    mov cx, 1
    int $10
    push ds
    call SetTestData
    mov byte [TestingCells], $FF
    pop ds
    push ax
    push cx
    mov ah, 1
    mov cx, 7
    int $10
    pop cx
    pop ax
    ret
.endproc

;; Writes a byte as two digits.
;; In: AL = the byte, BL = the color, in the graphics modes
;; Keeps: BX, DX
.proc WriteHex
    push ax
    mov cl, 4
    shr al, cl
    call WriteDigit
    pop ax
    and al, $0F
    ; Falls into <WriteDigit>.
.endproc

;; Writes a digit.
;; In: AL = the digit, 0 to 15
;; Keeps: BX, CX, DX
.proc WriteDigit
    add al, $90
    daa
    adc al, $40
    daa
    ; Falls into <WriteInMenu>.
.endproc

;; Writes a character on the page that shows, as a terminal does.
;; In: AL = the character
;; Keeps: BX, CX, DX
.proc WriteInMenu
    push bx
    mov ah, 14
    mov bh, 0
    int $10
    pop bx
    ret
.endproc

;; Clears the first page.
;; Keeps: AX, BX, CX, DX, SI, BP, DS, ES
.proc ClearFirstPage
    push es
    push ax
    push di
    push cx
    cld
    sub di, di
    mov ax, $0F20
    mov cx, COLOR_MEMORY
    mov es, cx
    mov cx, $0400
    rep
    stosw
    pop cx
    pop di
    pop ax
    pop es
    ret
.endproc

;; Points DS at the diskette tests' variables.
;; Out: DS = <DISKETTE_TEST_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES, SS, SP, flags
.proc SetDisketteData
    push ax
    mov ax, DISKETTE_TEST_DATA
    mov ds, ax
    pop ax
    ret
.endproc

;; What <ShowKilobytes> shows after the number.
KilobytesDone:
    .byte " KB *"

;; Interrupt $1C while the menu waits: tests 128 bytes of the memory and leaves in them what was there. The number of
;; kilobytes that are done is on the menu's first page.
.proc TestMemoryCells
    push ds
    call SetTestData
    cmp byte [TestingCells], $FF
    je Test
    CallOld:
    pushf
    callf [SavedTickVector]
    pop ds
    iret
    Test:
    cli
    push ax
    push bx
    push cx
    push dx
    push es
    mov ax, [CellSegment]
    mov bx, [CellOffset]
    push ds
    mov ds, ax
    mov cx, 128

    ; Four patterns, $AA, $55, $FF and 0, without the keyboard's interrupt.
    NextByte:
    mov ah, [bx]
    mov dx, $55AA
    mov al, 0
    out NmiMask, al
    mov [bx], dl
    xor dl, [bx]
    jne Failed
    mov [bx], ah
    mov al, $80
    out NmiMask, al
    xchg dl, dh
    mov al, 0
    out NmiMask, al
    mov [bx], dl
    xor dl, [bx]
    jne Failed
    mov [bx], ah
    mov al, $80
    out NmiMask, al
    mov dx, $00FF
    nop
    mov al, 0
    out NmiMask, al
    mov [bx], dl
    xor dl, [bx]
    jne Failed
    mov [bx], ah
    mov al, $80
    out NmiMask, al
    xchg dl, dh
    mov al, 0
    out NmiMask, al
    mov [bx], dl
    xor dl, [bx]
    jne Failed
    mov [bx], ah
    mov al, $80
    out NmiMask, al
    inc bx
    loop NextByte
    jmps Good
    Failed:
    pop ds
    jmp ShowCellError
    Good:
    mov ax, ds
    pop ds
    or bx, bx
    jne HaveSegment
    add ah, 16                          ; the next 64K
    HaveSegment:
    mov [CellSegment], ax
    mov [CellOffset], bx
    inc byte [CellBlocks]
    cmp byte [CellBlocks], 8            ; eight blocks are a kilobyte
    jne Return
    mov byte [CellBlocks], 0
    inc word [CellKilobytes]
    call ShowKilobytes
    mov ax, [TestedMemory]
    cmp ax, [CellKilobytes]
    jne Return
    sub ax, ax
    mov [CellKilobytes], ax
    mov [CellSegment], ax
    mov [CellOffset], ax
    Return:
    pop es
    pop dx
    pop cx
    pop bx
    pop ax
    jmp CallOld
.endproc

;; Shows how much memory <TestMemoryCells> has tested.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc ShowKilobytes
    push bx
    push cx
    push dx
    push ax
    push di
    push es
    mov ax, COLOR_MEMORY+$0380          ; the menu's first page
    mov es, ax
    mov di, $079C                       ; row 24, column 14
    mov ax, [CellKilobytes]
    mov bx, 10
    mov cx, 3
    NextDigit:
    xor dx, dx
    div bx
    or dl, $30
    push dx
    loop NextDigit
    mov cx, 3
    NextWrite:
    pop ax
    call PutCharacter
    loop NextWrite
    mov cx, 5
    push si
    mov si, KilobytesDone-ROM_BASE
    NextCharacter:
    cs
    mov al, [si]
    inc si
    call PutCharacter
    loop NextCharacter
    pop si
    pop di
    pop es
    pop ax
    pop dx
    pop cx
    pop bx
    ret
.endproc

;; Puts a character into display memory.
;; In: AL = the character, ES:DI = its place
;; Out: DI = the next place
;; Keeps: AX, BX, CX, DX, SI, BP, DS, ES
.proc PutCharacter
    es
    mov [di], al
    inc di
    inc di
    ret
.endproc

;; Shows that a byte of the memory has failed, and stops the machine: an X, or for the service half of ES, 0 or 1 for an
;; even or an odd address, and 01. That was to be the bits that differ, in DL, but DX has the joysticks' port by then.
;; ES isn't the byte's segment, which was in DS.
;; In: BX = the byte's offset
.proc ShowCellError
    push ax
    mov ax, $0507
    int $10
    pop ax
    mov cx, es
    mov dx, COLOR_MEMORY+$0380          ; the menu's first page
    mov es, dx
    mov di, $07AA
    mov dx, GamePort
    in al, dx
    and al, $F0
    cmp al, $40                         ; the service's plug
    je Service
    mov al, 'X'
    call PutCharacter
    jmps StopHere
    Service:
    mov al, ch
    call PutHex
    mov al, 0
    rcr bl, 1
    jae HaveSide
    inc al
    HaveSide:
    call PutHex
    inc di
    inc di
    mov al, dl
    call PutHex
    StopHere:
    cli
    sub al, al
    out NmiMask, al
    hlt
.endproc

;; Puts a byte into display memory as two digits.
;; In: AL = the byte, ES:DI = the place
;; Out: DI = the next place
.proc PutHex
    push ax
    mov cl, 4
    shr al, cl
    call PutDigit
    pop ax
    and al, $0F
    ; Falls into <PutDigit>.
.endproc

;; Puts a digit into display memory.
;; In: AL = the digit, 0 to 15, ES:DI = the place
;; Out: DI = the next place
.proc PutDigit
    add al, $90
    daa
    adc al, $40
    daa
    call PutCharacter
    ret
.endproc
