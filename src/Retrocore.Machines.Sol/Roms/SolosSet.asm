; retrocore: style=strict
;; SOLOS's SET and CUSTOM commands, for Solos.asm.

.scope Commands continued ; SET and CUST

;; SET name value: changes one of the <Settings>. Its routine gets the value in HL, and its low byte in A.
;; Also: SET (SOLSM78)
.proc Set
    call NextWord
    jz ShowError
    push d
    call RequiredNumber
    xthl                            ; the setting's name in HL, and the value on the stack for JumpThrough

    lxi d,Settings
    call Find
    jmp RunFound
.endproc

;; SET TAPE: sets the tape's speed, 0 for 1200 baud and anything else for 300.
;; In: A = the value
;; Also: TASPD (SOLSM78)
.proc SetTapeSpeed
    ora a
    jz Store
    mvi a,SLOW_TAPE

    ;; Stores the speed.
    ;; Also: SETSP (SOLSM78)
    Store:
    sta TapeSpeed
    ret
.endproc

.endscope

.scope Display continued ; the escape sequence that sets the speed

;; Sets <DisplaySpeed>: escape sequence 8.
;; In: B = the speed
;; Also: STSPD (SOLSM78)
.proc SetSpeed
    mov a,b
    ; Falls into Commands::SetDisplaySpeed.
.endproc

.endscope

.scope Commands continued ; the rest of SET, and CUST

;; SET S=: sets the display's speed.
;; In: A = the speed, from 0, the fastest, to 255
;; Also: DISPD (SOLSM78)
.proc SetDisplaySpeed
    sta DisplaySpeed
    ret
.endproc

;; SET I=: sets the pseudo port to read.
;; In: A = the pseudo port
;; Also: SETIN (SOLSM78)
.proc SetInput
    sta InputPort
    ret
.endproc

;; SET O=: sets the pseudo port to print on.
;; In: A = the pseudo port
;; Also: SETOT (SOLSM78)
.proc SetOutput
    sta OutputPort
    ret
.endproc

;; SET CIN: sets the user's input routine.
;; In: HL = its address
;; Also: SETCI (SOLSM78)
.proc SetUserInput
    shld UserInputDriver
    ret
.endproc

;; SET COUT: sets the user's output routine.
;; In: HL = its address
;; Also: SETCO (SOLSM78)
.proc SetUserOutput
    shld UserOutputDriver
    ret
.endproc

;; SET `TYPE`: sets the type of the next file to save.
;; In: A = the type
;; Also: SETTY (SOLSM78)
.proc SetFileType
    sta FileType
    ret
.endproc

;; SET XEQ: sets the start address of the next file to save.
;; In: HL = the address
;; Also: SETXQ (SOLSM78)
.proc SetFileStart
    shld FileStart
    ret
.endproc

;; SET N=: sets how many nulls follow each new line.
;; In: A = the count
;; Also: SETNU (SOLSM78)
.proc SetNulls
    sta NullCount
    ret
.endproc

;; SET CRC: sets whether tape data with a wrong checksum is accepted.
;; In: A = $FF to accept it, or anything else to reject it
;; Also: SETCR (SOLSM78)
.proc SetChecksums
    sta IgnoreChecksums
    ret
.endproc

;; CUST name (addr): adds a command to <CustomCommands>, or removes it when it is there already. Without an address the
;; command does nothing but return to SOLOS's commands.
;;
;; Removing one ends the table at its entry, so those after it go too, until another command takes that entry.
;; A name of one letter that is there isn't found (<Find>), and the new entry is written over the old one, a byte in.
;; Nothing stops a seventh command, which would overwrite the variables after the table.
;; Also: CUSET (SOLSM78)
.proc Custom
    call ReadFileName
    lxi h,NextCommand
    call OptionalNumber
    push h

    lxi h,FileHeader
    call FindCustom
    jz Store
    dcx d                           ; to the entry's first letter
    mvi m,0                         ; which becomes the 0 that ends the table

    ;; Stores the entry.
    ;; Also: CUSE2 (SOLSM78)
    Store:
    mov a,m
    stax d
    inx d
    inx h
    mov a,m
    stax d
    inx d
    pop h
    xchg
    mov m,e
    inx h
    mov m,d
    ret
.endproc

.endscope
