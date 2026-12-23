; retrocore: style=strict
;; The Self-Contained System's files, its messages and its command that writes memory, for Scs1.asm.

;; The directory of files, which are kept in memory.
.scope Files

;; Makes a file, makes one the current file, forgets one, or shows them.
;;
;; With a name and an address, it makes the file there, empty. With a name alone, it makes that file current. With a
;; name and the address 0, it forgets the file, whose bytes stay in memory. FILE alone shows the current file, and FILES
;; all of them.
;; Also: FILE (SCS76)
.proc Choose
    call Console::NewLine
    lda FileName
    ora a
    jz ShowFiles
    call Find
    xchg
    jnz Exists

    ; A new file needs an address and a place.
    lda FirstText
    ora a
    jz Commands::Failed::SameLine
    lda HasFreePlace
    ora a
    jnz Add
    lxi h,NoRoom
    jmp Commands::Failed::Show

    ;; Refuses an address for a file that exists, unless it is 0, which forgets the file.
    ;; Also: TEST (SCS76)
    Exists:
    lda FirstText
    ora a
    jz MakeCurrent
    lhld FirstValue
    mov a,h
    ora l
    jz MakeCurrent
    lxi h,NameTaken
    jmp Commands::Failed::Show

    ;; Puts the name in the free place.
    ;; Also: ROOM (SCS76)
    Add:
    lhld FreePlace
    xchg
    lxi h,FileName
    push d
    mvi c,FILE_NAME_LENGTH

    ;; Copies a character of the name.
    ;; Also: MOV23 (SCS76)
    NextOfName:
    mov a,m
    stax d
    inx d
    dcr c
    inx h
    jnz NextOfName
    pop d

    ;; Exchanges the file with the current one.
    ;; In: DE = its place in the directory
    ;; Also: SWAPS (SCS76)
    MakeCurrent:
    lxi h,CurrentFile
    mvi c,FILE_SIZE

    ;; Exchanges a byte.
    ;; Also: SWAP (SCS76)
    NextByte:
    ldax d
    mov b,m
    mov m,a
    mov a,b
    stax d
    inx d
    inx h
    dcr c
    jnz NextByte

    ; An address starts the file afresh there.
    lda FirstText
    ora a
    jz ShowFiles::ShowCurrent
    lhld FirstValue
    shld FileStart
    shld FileEnd
    mov a,l
    ora h
    jz ClearHighest

    ;; Ends the empty file.
    ;; Also: FIL30 (SCS76)
    MarkEnd:
    mvi m,END_OF_FILE

    ;; Makes the highest line number one that any number is above.
    ;; Also: FIL35 (SCS76)
    ClearHighest:
    xra a
    sta HighestLine
    jmp ShowFiles::ShowCurrent
.endproc

;; Shows the current file, or all of them for FILES.
;; Also: FOUT (SCS76)
.proc ShowFiles
    lda InputLine + NUMBER_LENGTH
    cpi 'S'
    mvi c,FILE_COUNT
    jz Show

    ;; Shows the current one.
    ;; Also: FOOT (SCS76)
    ShowCurrent:
    mvi c,1

    ;; Shows the first files.
    ;; In: C = how many
    ;; Also: FOUL (SCS76)
    Show:
    lxi h,CurrentFile
    mov a,c

    ;; Shows the next file, unless its start is 0.
    ;; Also: FINE (SCS76)
    NextFile:
    sta FilesLeft
    push h
    lxi d,File::START
    dad d
    mov a,m
    ora a
    jnz ShowName
    inx h
    add m
    inx h
    jnz ShowName

    ; Drops the address, and goes on past the end's.
    inx sp
    inx sp
    inx h
    inx h
    jmp Shown

    ;; Shows the file's name, its start and its end.
    ;; Also: FOOD (SCS76)
    ShowName:
    pop h
    mvi c,FILE_NAME_LENGTH

    ;; Shows a character of the name.
    ;; Also: FAST (SCS76)
    NextCharacter:
    mov b,m
    call Console::Write
    dcr c
    inx h
    jnz NextCharacter
    call ShowAddress
    call ShowAddress
    call Console::NewLine

    ;; Goes on to the next file, past the highest line number.
    ;; Also: FEET (SCS76)
    Shown:
    lxi d,FILE_SIZE - File::HIGHEST_LINE
    dad d
    lda FilesLeft
    dcr a
    jnz NextFile
    ret
.endproc

;; Shows an address with a space on each side.
;; In: HL = the address of its low byte
;; Out: HL = the address after its high byte
;; Keeps: C, D, E
;; Also: FOOL (SCS76)
.proc ShowAddress
    call Numbers::ShowSpace
    inx h
    mov a,m
    dcx h
    push h
    call Numbers::ShowByte
    pop h
    mov a,m
    inx h
    inx h
    push h
    call Numbers::ShowByteAndSpace
    pop h
    ret
.endproc

;; Looks for the file in <FileName>, and for a place without a file up to it.
;; Out: zero = clear if it is there, with HL = its place in the directory; <HasFreePlace> and <FreePlace> are set
;; Also: FSEA (SCS76)
.proc Find
    xra a
    sta HasFreePlace
    mvi b,FILE_COUNT
    lxi d,CurrentFile

    ;; Compares a file's name.
    ;; Also: FSE10 (SCS76)
    NextFile:
    lxi h,FileName
    mvi c,FILE_NAME_LENGTH
    call Commands::Compare
    push psw
    push d

    ; A place whose file starts at 0 is free, whatever its name.
    ldax d
    ora a
    jnz InUse
    inx d
    ldax d
    ora a
    jnz InUse
    xchg
    lxi d,-(File::START + 1) & $FFFF
    dad d
    shld FreePlace

    ; D is $FF.
    mov a,d
    sta HasFreePlace
    pop h
    pop psw

    ;; Goes on to the next.
    ;; In: HL = the file's <File::START>
    ;; Also: FSE15 (SCS76)
    Skip:
    lxi d,FILE_SIZE - File::START
    dad d
    xchg
    dcr b
    rz
    jmp NextFile

    ;; Stops at the file when the names were the same.
    ;; Also: FSE20 (SCS76)
    InUse:
    pop h
    pop psw
    jnz Skip
    lxi d,-File::START & $FFFF
    dad d

    ; D is $FF, which clears the zero flag.
    mov a,d
    ora a
    ret
.endproc

.endscope

; The third part of the commands.
.scope Commands continued

;; Says WHAT on a new line, for a command that is not one or whose parameters are wrong, and goes back to <Monitor>.
;; Also: WHAT (SCS76)
.proc Failed
    call Console::NewLine

    ;; Says it on this line.
    ;; Also: WHA1 (SCS76)
    SameLine:
    lxi h,NotUnderstood

    ;; Shows a message and goes back to <Monitor>.
    ;; In: HL = the message, with a Return after it
    ;; Also: MESS (SCS76)
    Show:
    call Numbers::ShowText
    jmp Monitor
.endproc

.endscope

;; What the system says of a command that it doesn't understand.
;; Also: EMES (SCS76)
NotUnderstood:
    .byte "WHAT", RETURN

;; What it says when the directory is full.
;; Also: EMES1 (SCS76)
NoRoom:
    .byte "FULL", RETURN

;; What it says of an address for a file that exists.
;; Also: EMES2 (SCS76)
NameTaken:
    .byte "NO NO", RETURN

; The last part of the commands.
.scope Commands continued

;; Writes the bytes that the user types into memory, from the first parameter on.
;; Also: ENTR (SCS76)
.proc Enter
    call NeedFirst
    call EnterLines
    jc Failed
    call Console::NewLine
    ret
.endproc

;; Reads lines of hexadecimal numbers of one or two digits into memory from <FirstValue>, up to <END_OF_DATA>.
;; Out: carry = set at a wrong number, with the ones before it written
;; Also: ENTS (SCS76)
.proc EnterLines
    call Console::NewLine
    call Console::ReadLine
    lxi h,InputLine
    shld LinePointer

    ;; Reads the next number.
    ;; Also: ENT1 (SCS76)
    NextNumber:
    call ClearWord
    call Assembler::SkipSpaces
    jc EnterLines
    cpi END_OF_DATA
    rz
    call Operands::ReadWord
    mov a,b
    cpi 2 + 1
    cmc
    rc
    lxi b,Word
    call Numbers::ReadHex
    rc
    mov a,l
    lhld FirstValue
    mov m,a
    call Numbers::NextAddress::Step
    jmp NextNumber
.endproc

.endscope
