; retrocore: style=strict

;; How the formatting program reads what the user types. A mistake doesn't end a routine: it goes into a list, with its
;; place in the line, and <ShowProblems> shows all of them at the end. Only a character that can't be there ends it at
;; once, by <ProblemStack>.

;; Reads a drive's parameters, from <NewCylinders> on: the cylinders and the heads, and then what can be left out.
;; Out: carry = set after a mistake
.proc ReadDriveLine
    ss
    mov [ProblemStack], sp
    call StartLine
    call ReadCylinder

    ; More than 1024 cylinders: those that are read from now on count half, and heads twice.
    cmp bx, MOST_CYLINDERS
    jle HaveCylinders
    ss
    or byte [Answers], HALF_CYLINDERS
    HaveCylinders:
    mov [bp+NewAllCylinders], bx
    call SkipSeparator
    call ReadHeads
    mov [bp+NewHeads], bl
    call SkipSeparator
    mov bx, [bp+NewAllCylinders]
    inc bx
    mov [bp+NewPrecompensation], bx
    call ReadCylinderOr
    mov [bp+NewLowCurrent], bx
    call SkipSeparator
    mov bx, [bp+NewPrecompensation]
    call ReadCylinderOr
    mov [bp+NewPrecompensation], bx
    call SkipSeparator
    mov bx, 11
    call ReadErrorLength
    mov [bp+NewErrorLength], bl
    call SkipSeparator
    mov bx, 5
    call ReadStepRate
    mov [bp+NewStepRate], bl
    jmp ShowProblems
.endproc

;; Reads the cylinders of the parts, up to two.
;; Out: carry = set after a mistake
.proc ReadSplit
    ss
    mov [ProblemStack], sp
    call StartLine
    ss
    mov byte [PartCount], 0
    ss
    mov word [SplitCylinders], 0
    ss
    mov byte [PartsLeft], 2
    xor di, di
    NextPart:
    call ReadCylinder
    ss
    add [SplitCylinders], bx
    es
    mov [di+PartCylinders], bx
    ss
    inc byte [PartCount]
    mov bx, [bp+NewAllCylinders]
    ss
    cmp bx, [SplitCylinders]
    jge HavePart
    mov al, PROBLEM_SPLIT
    call AddProblemOf
    HavePart:
    call SkipSeparator
    cmp dh, IS_END
    je Done
    ss
    dec byte [PartsLeft]
    je TooMany

    ; BP is 0, so this adds a word of the stack's segment, at 26, that nothing here sets.
    add di, [bp+26]
    jmps NextPart
    Done:
    jmp ShowProblems
    TooMany:
    mov al, PROBLEM_PARTS
    call AddProblem
    jmp ShowProblems
.endproc

;; Reads the letter of a drive.
;; In: AL = the character, C for the first drive
;; Out: BL = the drive, from 0
.proc ReadDrive
    ss
    mov [ProblemStack], sp
    ss
    mov [NumberPlace], si
    sub al, 'C'
    jb Bad
    mov bl, al
    inc bl
    push ds
    xor ax, ax
    mov ds, ax
    cmp bl, [FirstController+DriveCount]
    pop ds
    jbe Return
    Bad:
    mov al, PROBLEM_DRIVE
    call AddProblemOf
    Return:
    dec bl
    ret
.endproc

;; Reads the interleave.
;; Out: BL = the interleave, from 1 to 16, or for tracks of 27 sectors to 26
.proc ReadInterleave
    ss
    mov [ProblemStack], sp
    call ReadNumber
    cmp bx, 0
    je Bad
    mov al, [bp+SwitchesNow]
    not al
    and al, $30
    je Whole
    cmp bx, 26
    jmps Check
    Whole:
    cmp bx, 16
    Check:
    jbe Return
    Bad:
    mov al, [bp+SwitchesNow]
    not al
    and al, $30
    mov al, PROBLEM_INTERLEAVE_16
    je AddIt
    mov al, PROBLEM_INTERLEAVE_25
    AddIt:
    call AddProblemOf
    Return:
    ret
.endproc

;; Reads a cylinder that may be left out.
;; In: BX = the cylinder when there is none in the line, DH = the character's kind
;; Out: BX = the cylinder
.proc ReadCylinderOr
    test dh, IS_DIGIT
    je ReadCylinder::Return
    ; Falls into <ReadCylinder>.
.endproc

;; Reads a cylinder.
;; Out: BX = the cylinder
.proc ReadCylinder
    call ReadNumber
    cmp bx, [bp+CylinderLimit]
    jle Good
    mov al, PROBLEM_CYLINDER
    call AddProblemOf
    ret
    Good:
    ss
    test byte [Answers], HALF_CYLINDERS
    je Return
    shr bx, 1
    Return:
    ret
.endproc

;; Reads the number of heads, or a head.
;; Out: BL = the number
.proc ReadHeads
    call ReadNumber
    cmp bl, [bp+HeadLimit]
    jle Good
    mov al, PROBLEM_HEADS
    call AddProblemOf
    ret
    Good:
    ss
    test byte [Answers], HALF_CYLINDERS
    je Return
    shl bl, 1
    and bl, $1F
    Return:
    ret
.endproc

;; Nothing calls this: reads a sector, 1 to 17.
.proc ReadSector
    call ReadNumber
    cmp bx, 1
    jl Bad
    cmp bx, 17
    jle Return
    Bad:
    mov al, PROBLEM_SECTOR
    call AddProblemOf
    Return:
    ret
.endproc

;; Reads the length of the longest error, which may be left out.
;; In: BX = the length when there is none in the line, DH = the character's kind
;; Out: BL = the longest error that is corrected, 5 or 11 bits
.proc ReadErrorLength
    test dh, IS_DIGIT
    je Return
    call ReadNumber
    cmp bx, 5
    je Return
    cmp bx, 11
    je Return
    mov al, PROBLEM_ERROR_LENGTH
    call AddProblemOf
    Return:
    ret
.endproc

;; Reads the step rate, which may be left out.
;; In: BX = the rate when there is none in the line, DH = the character's kind
;; Out: BL = the step rate, 0 to 7
.proc ReadStepRate
    test dh, IS_HEXADECIMAL
    je Return
    call ReadHexadecimal
    test bl, $F8
    je Return
    mov al, PROBLEM_STEP_RATE
    call AddProblemOf
    Return:
    ret
.endproc

;; Forgets the last line's mistakes, and gets the first character.
;; In: SI = the line, CX = its length
;; Out: AL, DL, DH = as <NextCharacter> has them
.proc StartLine
    push cx
    xor al, al
    mov cx, 26
    mov di, ProblemCount
    rep
    stosb
    pop cx
    dec si
    jmp NextNotBlank
.endproc

;; Shows the mistakes of the line.
;; Out: carry = set when there are some
.proc ShowProblems
    clc
    ss
    mov cx, [ProblemCount]
    jcxz Return
    call MarkProblems
    call ListProblems
    stc
    Return:
    ret
.endproc

;; Shows a ^ below each mistake of the line.
.proc MarkProblems
    mov cx, 78
    mov ax, $2020
    mov di, LineText
    rep
    stosb
    ss
    mov cx, [ProblemCount]
    xor di, di
    NextProblem:
    ss
    mov si, [di+ProblemPlaces]
    es
    mov byte [si], '^'
    add di, 3
    loop NextProblem
    es
    mov byte [si+1], '$'
    push cs
    pop ds
    mov dx, NewLineText-ROM_BASE
    mov ah, 9
    int $21
    push es
    pop ds
    mov dx, LineText
    mov ah, 9
    int $21
    push cs
    pop ds
    mov dx, NewLineText-ROM_BASE
    mov ah, 9
    int $21
    ret
.endproc

;; Shows the text of each mistake, with a number.
.proc ListProblems
    ss
    mov cx, [ProblemCount]
    xor si, si
    mov dl, '0'
    NextProblem:
    inc dl
    mov ah, 2
    int $21
    push dx
    ss
    mov al, [si+ProblemCodes]
    xor ah, ah
    mov di, ax
    cs
    mov dx, [di+ProblemTexts-ROM_BASE]
    mov ax, cs
    mov ds, ax
    mov ah, 9
    int $21
    pop dx
    add si, 3
    loop NextProblem
    ret
.endproc

;; Reads a decimal number.
;; Out: BX = the number, or $7FFF for one that is too large
.proc ReadNumber
    ss
    mov [NumberPlace], si
    test dh, IS_DIGIT
    je Bad
    mov bl, dl
    xor bh, bh
    NextDigit:
    call NextCharacter
    test dh, IS_DIGIT
    je Return
    xor dh, dh
    mov ax, bx
    mov bx, dx
    cs
    mul word [Ten-ROM_BASE]
    jo TooLarge
    js TooLarge
    add bx, ax
    jno NextDigit
    TooLarge:
    call SkipNumber
    mov bx, $7FFF
    Return:
    ret
    Bad:
    jmp BadCharacter
.endproc

;; Reads a hexadecimal number.
;; Out: BX = the number, or $7FFF for one that is too large
.proc ReadHexadecimal
    ss
    mov [NumberPlace], si
    test dh, IS_HEXADECIMAL
    je BadCharacter
    xor bx, bx
    NextDigit:
    or bl, dl
    call NextCharacter
    test dh, IS_HEXADECIMAL
    je Return
    push cx
    mov cl, 4
    shl bx, cl
    pop cx
    test bh, $FF
    je NextDigit
    call SkipNumber
    mov bx, $7FFF
    Return:
    ret
.endproc

;; Goes on to the end of a number.
.proc SkipNumber
    call NextCharacter
    test dh, IS_SEPARATOR|IS_END
    jne SkipNumber
    ret
.endproc

;; Skips blanks, and a comma among them.
.proc SkipSeparator
    call SkipBlanks
    cmp dl, ','
    jne Return
    call NextNotBlank
    Return:
    ret
.endproc

;; Gets the next character that isn't a blank.
;; Out: AL, DL, DH = as <NextCharacter> has them
.proc NextNotBlank
    call NextCharacter
    ; Falls into <SkipBlanks>.
.endproc

;; Goes on to a character that isn't a blank.
;; In: AL, DL, DH = as <NextCharacter> has them
;; Out: AL, DL, DH = the same of the first character that isn't a blank
.proc SkipBlanks
    cmp dl, ' '
    je NextNotBlank
    ret
.endproc

;; Gets the next character of the line. One that can't be there ends the reading.
;; In: SI = the place of the last one, CX = how many are left
;; Out: AL = the character as a capital, SI = its place, DH = its kind, <IS_DIGIT> and so on, DL = the digit's value, or
;; a separator itself
.proc NextCharacter
    jcxz End
    inc si
    es
    mov al, [si]
    dec cx
    cmp al, 'a'
    jb Capital
    sub al, $20
    Capital:
    mov dh, IS_DIGIT|IS_HEXADECIMAL
    mov dl, al
    sub dl, '0'
    cmp al, '0'
    jl MaybeLetter
    cmp al, '9'
    jle Return
    MaybeLetter:
    mov dh, IS_HEXADECIMAL
    add dl, $F9
    cmp al, 'A'
    jl MaybeSeparator
    cmp al, 'F'
    jle Return
    jmps BadCharacter
    MaybeSeparator:
    mov dl, al
    mov dh, IS_SEPARATOR
    cmp al, ' '
    je Return
    cmp al, ','
    je Return
    jmps BadCharacter
    End:
    xor dl, dl
    mov dh, IS_END
    xor al, al
    Return:
    ret
.endproc

;; Ends the reading of the line, with this mistake.
.proc BadCharacter
    mov al, PROBLEM_CHARACTER
    call AddProblem
    ss
    mov sp, [ProblemStack]
    jmp ShowProblems
.endproc

;; Puts a mistake of a whole number into the list.
;; In: AL = its code, a place in <ProblemTexts>, NumberPlace = where the number begins
;; Keeps: SI
.proc AddProblemOf
    ss
    xchg si, [NumberPlace]
    call AddProblem
    ss
    xchg si, [NumberPlace]
    ret
.endproc

;; Puts a mistake into the list.
;; In: AL = its code, a place in <ProblemTexts>, SI = the place in the line
.proc AddProblem
    ss
    mov di, [ProblemCount]
    add di, di
    ss
    add di, [ProblemCount]
    ss
    mov [di+ProblemCodes], al
    ss
    mov [di+ProblemPlaces], si
    ss
    inc word [ProblemCount]
    ret
.endproc

;; Shows a byte in hexadecimal.
;; In: AL = the byte
.proc ShowByte
    push ax
    mov cl, 4
    shr al, cl
    call ShowDigit
    pop ax
    jmps ShowDigit
    nop
.endproc

;; Shows a hexadecimal digit.
;; In: AL = the digit, in bits 0 to 3
.proc ShowDigit
    ; This makes 0 to 9 and A to F of a number.
    and al, $0F
    add al, $90
    daa
    adc al, $40
    daa
    mov dl, al
    mov ah, 2
    int $21
    ret
.endproc

;; What <ReadNumber> multiplies by.
Ten:
    .word 10

    ; Nothing uses this.
    .byte $11
