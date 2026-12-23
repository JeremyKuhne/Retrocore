; retrocore: style=strict
;; The Self-Contained System's line editor, for Scs1.asm.

;; The editor of the current file. A file is its lines in the order of their numbers, and an <END_OF_FILE>. A line is a
;; byte with the line's length, that byte included, its number in four digits, its text and a Return.
.scope Editor

;; Puts the line typed in the file, in place of one with the same number.
;;
;; The byte before the file's first line becomes a Return when a line goes in there.
;; Also: LINE (SCS76)
.proc PutLine
    lda CurrentFile
    ora a
    jz Commands::Failed

    ; Its first four characters must be digits.
    mvi c,NUMBER_LENGTH
    lxi h,InputLine - 1

    ;; Checks the next digit.
    ;; Also: LICK (SCS76)
    NextDigit:
    inx h
    mov a,m
    cpi '0'
    jc Commands::Failed
    cpi '9' + 1
    jnc Commands::Failed
    dcr c
    jnz NextDigit

    shld SoughtText
    lxi d,HighestLine + NUMBER_LENGTH - 1
    call CompareNumbers
    jnc Insert

    ; A new highest number goes at the end.
    inx h
    call LoadNumber
    lxi h,HighestLine + NUMBER_LENGTH - 1
    call StoreNumber
    lxi d,InputLength
    lhld FileEnd
    mvi c,END_OF_FILE
    call CopyUp

    ;; Ends the file.
    ;; Also: SEOF (SCS76)
    EndFile:
    mvi m,END_OF_FILE
    shld FileEnd
    jmp Monitor

    ;; Makes room for the line among the others.
    ;; Also: INSR (SCS76)
    Insert:
    call Find::FromStart
    mvi c,REPLACES
    jz Mark
    dcr c

    ;; Marks the Return before the place, where moving the file stops.
    ;; Also: EQUL (SCS76)
    Mark:
    mov b,m
    dcx h
    mvi m,MOVE_LIMIT
    shld InsertAddress
    lda InputLength
    dcr c
    jz MakeRoom
    sub b
    jz Store
    jc CloseUp

    ;; Moves the rest of the file up.
    ;; In: A = how far
    ;; Also: LESS (SCS76)
    MakeRoom:
    lhld FileEnd
    mov d,h
    mov e,l
    call AddToAddress
    shld FileEnd
    mvi c,MOVE_LIMIT
    call CopyDown
    jmp Store

    ;; Moves the rest of the file down over the end of a longer line.
    ;; In: A = the new line's length less the old one's, HL = the address of <MOVE_LIMIT>, C = <END_OF_FILE>
    ;; Also: MORE (SCS76)
    CloseUp:
    cma
    inr a
    mov d,h
    mov e,l
    call AddToAddress
    xchg
    call CopyUp
    mvi m,END_OF_FILE
    shld FileEnd

    ;; Copies the line in, and the Return back before it.
    ;; Also: ZERO (SCS76)
    Store:
    lhld InsertAddress
    mvi m,RETURN
    inx h
    lxi d,InputLength
    mvi c,END_OF_FILE
    call CopyUp
    jmp Monitor

    ;; What C is for a line that replaces one, and one more than for a new line.
    REPLACES = 2
.endproc

;; Looks in the file for the line with a number, or the next one after it. It goes back to <Monitor> if there is
;; neither, or no file.
.proc Find
    ;; Looks for the first parameter's number.
    ;; Out: HL = the line's address, zero = set if its number is the one
    ;; Also: FIND (SCS76)
    First:
    lxi h,FirstText + NUMBER_LENGTH - 1
    shld SoughtText

    ;; Looks for the number whose last digit is at <SoughtText>.
    ;; Out: HL = the line's address, zero = set if its number is the one
    ;; Also: FIN1 (SCS76)
    FromStart:
    lhld FileStart
    mov a,h
    ora l
    jz Monitor

    ;; Looks from a line on.
    ;; In: HL = the line's address
    ;; Out: HL = the line's address, zero = set if its number is the one
    ;; Also: FI1 (SCS76)
    From:
    call CheckFileEnd::Here
    xchg
    lhld SoughtText
    xchg
    mvi a,NUMBER_LENGTH
    call AddToAddress
    call CompareNumbers
    rc
    rz

    ;; Looks from the line after.
    ;; In: HL = the line's address
    ;; Out: HL = the address of the line found, zero = set if its number is the one
    ;; Also: FI2 (SCS76)
    After:
    mov a,m
    call AddToAddress
    jmp From
.endproc

;; Goes back to <Monitor> at the end of the file.
;; Out: HL = the next address, A = <END_OF_FILE>
;; Keeps: B, C, D, E
;; Also: EOF (SCS76)
.proc CheckFileEnd
    inx h

    ;; Looks without going on first.
    ;; In: HL = the address
    ;; Also: EO1 (SCS76)
    Here:
    mvi a,END_OF_FILE
    cmp m
    rnz
    jmp Monitor
.endproc

;; Adds a byte to an address.
;; In: A = the byte, HL = the address
;; Out: HL = the sum, A = its low byte
;; Keeps: B, C, D, E
;; Also: ADR (SCS76)
.proc AddToAddress
    add l
    mov l,a
    rnc
    inr h
    ret
.endproc

;; Copies bytes, from the first on, up to one that ends them.
;; In: DE = the first, HL = where it goes, C = the byte that ends them, which isn't copied
;; Out: A = that byte, DE = the address after it, HL = the address after the last copy, zero = set
;; Keeps: B, C
;; Also: LMOV (SCS76)
.proc CopyUp
    ldax d
    inx d
    cmp c
    rz
    mov m,a
    inx h
    jmp CopyUp
.endproc

;; Copies bytes, from the last back, up to one that ends them.
;; In: DE = the last, HL = where it goes, C = the byte that ends them, which isn't copied
;; Out: A = that byte, DE = the address before it, HL = the address before the last copy, zero = set
;; Keeps: B, C
;; Also: RMOV (SCS76)
.proc CopyDown
    ldax d
    dcx d
    cmp c
    rz
    mov m,a
    dcx h
    jmp CopyDown
.endproc

;; Gets a line number's four digits.
;; In: HL = the first
;; Out: B, C, D, E = the digits, HL = the last one's address
;; Keeps: A
;; Also: LODM (SCS76)
.proc LoadNumber
    mov b,m
    inx h
    mov c,m
    inx h
    mov d,m
    inx h
    mov e,m
    ret
.endproc

;; Puts a line number's four digits in memory. It leaves the flags.
;; In: B, C, D, E = the digits, HL = where the last goes
;; Out: HL = the first one's address
;; Keeps: A, B, C, D, E
;; Also: STOM (SCS76)
.proc StoreNumber
    mov m,e
    dcx h
    mov m,d
    dcx h
    mov m,c
    dcx h
    mov m,b
    ret
.endproc

;; Compares two line numbers.
;; In: DE = the last digit of one, HL = the last digit of the other
;; Out: zero = set if they are the same, carry = set if DE's is below HL's, DE and HL = the addresses before the first
;;   digits
;; Also: COM0 (SCS76)
.proc CompareNumbers
    mvi b,1
    mvi c,NUMBER_LENGTH
    ora a

    ;; Subtracts the next digit, and counts it in B if it differs.
    ;; Also: CO1 (SCS76)
    NextDigit:
    ldax d

    ;; Subtracts, with the digit in A.
    Subtract:
    sbb m
    jz Same
    inr b

    ;; Goes on to the digit before.
    ;; Also: CO2 (SCS76)
    Same:
    dcx d
    dcx h
    dcr c
    jnz NextDigit
    dcr b
    ret
.endproc

;; Compares two line numbers so that the carry is set for equal ones too. Nothing here uses it.
;; In: DE = the last digit of one, HL = the last digit of the other, B = 1 for the zero flag to mean anything
;; Out: carry = set if DE's isn't above HL's
;; Also: COM1 (SCS76)
.proc CompareForAbove
    mvi c,NUMBER_LENGTH
    ldax d
    sui 1
    jmp CompareNumbers::Subtract
.endproc

;; Puts zeros before a number to make it four digits.
;; In: HL = the number, with zero bytes after it up to four, or only those
;; Also: NORM (SCS76)
.proc PadNumber
    call LoadNumber
    xra a
    cmp b
    rz

    ;; Stores the number once its last digit is there, or moves it on by one.
    ;; Also: NOR1 (SCS76)
    NextZero:
    cmp e
    cnz StoreNumber
    rnz
    mov e,d
    mov d,c
    mov c,b
    mvi b,'0'
    jmp NextZero
.endproc

;; Lists the file, from the line whose number is the first parameter. Without one it starts at the first line, as the
;; parameter's zeros are below any digit. <CANCEL> stops it after a line.
;; Also: LIST (SCS76)
.proc List
    call Console::NewLine
    call Find::First

    ;; Lists a line, without its length.
    ;; Also: LIST0 (SCS76)
    NextLineOfFile:
    inx h
    call Numbers::ShowText
    call Console::NewLine
    call CheckFileEnd
    call Console::IsCancelled
    jnz NextLineOfFile
    ret
.endproc

;; Deletes the lines from the first parameter's number to the second's, or the first's alone.
;;
;; A deletion that includes the highest line usually leaves the new highest number wrong when the last line left
;; has 7 characters after its number and isn't the file's only one: <HighestLine> then gets the number's last three
;; digits and the first of those characters. In a file of more than 8 KB, other lines
;; can do it too.
;; Also: DELL (SCS76)
.proc Delete
    call Commands::NeedFirst
    call Find::First
    shld DeleteAddress
    lxi h,SecondText + NUMBER_LENGTH - 1
    mov a,m
    ora a
    jnz ToSecond
    lxi h,FirstText + NUMBER_LENGTH - 1

    ;; Deletes up to a number.
    ;; In: HL = its last digit
    ;; Also: DEL1 (SCS76)
    ToSecond:
    shld SoughtText
    xchg
    lxi h,HighestLine + NUMBER_LENGTH - 1
    call CompareNumbers
    lhld DeleteAddress
    jc CloseUp

    ; The highest line goes, so the file ends here.
    shld FileEnd
    mvi m,END_OF_FILE
    xchg
    lhld FileStart
    xchg

    ; Finds the last line left, back past its Return: the Return before it, or its length if that is 13. B stays 13
    ; only if there is no line.
    mvi b,RETURN
    dcx h

    ;; Looks a byte further back.
    ;; Also: DEL2 (SCS76)
    NextByte:
    mov a,l
    sub e
    mov a,h
    sbb d
    mvi a,RETURN
    jc PastStart
    dcr b
    dcx h
    cmp m
    jnz NextByte

    ; Tells the two apart by the byte before, which is a Return if this is the length. But A is no longer 13: it is the
    ; high byte of how far this is into the file.
    dcx h
    mov a,l
    sub e
    mov a,h
    sbb d
    jc FirstLine
    cmp m
    inx h
    inx h
    jz SetHighest

    ;; Goes on past the length.
    PastLength:
    inx h

    ;; Makes the line's number the highest.
    ;; In: HL = its first digit
    ;; Also: DEL3 (SCS76)
    SetHighest:
    call LoadNumber
    lxi h,HighestLine + NUMBER_LENGTH - 1
    call StoreNumber
    ret

    ;; Finds out if a line is left when the search has come to the file's start.
    ;; In: A = <RETURN>, B = the same if none is left
    ;; Also: DEL4 (SCS76)
    PastStart:
    cmp b

    ;; Takes the first line's number, or makes the highest one below any other when no line is left.
    ;; In: DE = the file's start, zero = clear if a line is left
    ;; Also: DEL5 (SCS76)
    FirstLine:
    xchg
    jnz PastLength
    sta HighestLine
    ret

    ;; Finds the first line to keep, and moves the file down.
    ;; Also: NOVR (SCS76)
    CloseUp:
    call Find::From
    cz Find::After

    ;; Moves it.
    ;; In: HL = the first line to keep
    ;; Also: NOV1 (SCS76)
    MoveDown:
    xchg
    lhld DeleteAddress
    mvi c,END_OF_FILE
    call CopyUp
    shld FileEnd
    mvi m,END_OF_FILE
    ret
.endproc

.endscope
