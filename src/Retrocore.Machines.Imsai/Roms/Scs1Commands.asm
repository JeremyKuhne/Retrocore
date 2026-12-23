; retrocore: style=strict
;; How the Self-Contained System reads a command and finds its routine, for Scs1.asm.

;; The commands: their parameters, their table and most of their routines.
.scope Commands

;; Runs the program at the first parameter. A return from it comes back to <Monitor>, by <Run>'s caller.
;; Also: EXEC (SCS76)
.proc Execute
    call NeedFirst
    call Console::NewLine
    lhld FirstValue
    pchl
.endproc

;; Runs the command at <SoughtText>, the start of the line.
;; Also: COMM (SCS76)
.proc Run
    lxi d,Table
    mvi b,COMMAND_COUNT
    mvi a,NUMBER_LENGTH
    sta TextLength
    call FindInTable
    jnz Failed
    pchl
.endproc

;; Looks for the text at <SoughtText> in a table whose entries are a text of <TextLength> characters and two bytes.
;; In: DE = the table, B = its entries, 0 for 256
;; Out: zero = set when found, with L = the first of the entry's two bytes, H = the second, and DE = the second's
;;   address; otherwise DE = the address after the table
;; Also: COMS (SCS76)
.proc FindInTable
    lhld SoughtText
    lda TextLength
    mov c,a
    call Compare

    ; The loads and INX leave the flags.
    ldax d
    mov l,a
    inx d
    ldax d
    mov h,a
    rz
    inx d
    dcr b
    jnz FindInTable
    inr b
    ret
.endproc

;; Compares two texts.
;; In: DE = one, HL = the other, C = their length
;; Out: zero = set if they are the same, DE = the address after the first
;; Keeps: B
;; Also: SEAR (SCS76)
.proc Compare
    ldax d
    cmp m
    jnz Different
    inx h
    inx d
    dcr c
    jnz Compare
    ret

    ;; Skips the rest of the first.
    ;; Also: INCA (SCS76)
    Different:
    inx d
    dcr c
    jnz Different
    inr c
    ret
.endproc

;; Clears <Word>.
;; Out: A = 0, B = 0, DE = <Word>, zero = set
;; Keeps: C, H, L
;; Also: ZBUF (SCS76)
.proc ClearWord
    xra a
    lxi d,Word + WORD_LENGTH
    mvi b,WORD_LENGTH

    ;; Clears a byte.
    ;; Also: ZBU1 (SCS76)
    NextByte:
    dcx d
    stax d
    dcr b
    jnz NextByte
    ret
.endproc

;; Reads the command's parameters, and says WHAT if one is wrong.
;; Also: VALC (SCS76)
.proc ReadParameters
    call Parse
    jc Failed
    ret
.endproc

;; Reads the command's parameters: a file's name between slashes into <FileName>, then up to two hexadecimal numbers
;; into <FirstText>, <FirstValue>, <SecondText> and <SecondValue>. A command that is longer than its four letters, as
;; FILES, is read up to the space after it.
;;
;; A number that is not there leaves its text and its value 0, but the first value as it was. A name that is too long
;; goes to <Failed>.
;; Out: carry = set if a number is wrong
;; Also: ETRA (SCS76)
.proc Parse
    lxi h,0
    shld SecondValue
    shld FileName
    call ClearWord

    ; Finds the space after the command.
    lxi h,InputLine - 1

    ;; Looks at the next character.
    ;; Also: VAL1 (SCS76)
    NextCharacter:
    inx h
    mov a,m
    cpi ' '
    cmc
    rnc
    jnz NextCharacter
    shld LinePointer
    call Assembler::SkipSpaces
    cmc
    rnc

    ; A file's name.
    cpi '/'
    jnz NoName
    lxi d,FileName
    mvi c,FILE_NAME_LENGTH

    ;; Copies the name.
    ;; Also: VAL2 (SCS76)
    NextOfName:
    inx h
    mov a,m
    cpi '/'
    jz NameEnds
    dcr c
    jm Failed
    stax d
    inx d
    jmp NextOfName

    ;; Fills the rest with spaces.
    ;; Also: VAL3 (SCS76)
    NameEnds:
    mvi a,' '

    ;; Writes the next space.
    ;; Also: VAL4 (SCS76)
    NextSpace:
    dcr c
    jm AfterName
    stax d
    inx d
    jmp NextSpace

    ;; Goes on after the slash.
    ;; Also: DONE (SCS76)
    AfterName:
    call Assembler::SkipSpaces::Next
    cmc
    rnc

    ;; Reads the first number.
    ;; Also: VAL5 (SCS76)
    NoName:
    lxi d,FirstText
    call Operands::ReadWord
    mov a,b
    cpi NUMBER_LENGTH + 1
    cmc
    rc
    lxi b,FirstText
    call Numbers::ReadHex
    rc
    shld FirstValue
    lxi h,FirstText
    call Editor::PadNumber

    ; The second.
    call Assembler::SkipSpaces
    cmc
    rnc
    lxi d,SecondText
    call Operands::ReadWord
    mov a,b
    cpi NUMBER_LENGTH + 1
    cmc
    rc
    lxi b,SecondText
    call Numbers::ReadHex
    rc
    shld SecondValue
    lxi h,SecondText
    call Editor::PadNumber
    ora a
    ret
.endproc

.endscope
