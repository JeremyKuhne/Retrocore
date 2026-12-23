; retrocore: style=strict
;; The Self-Contained System's terminal, for Scs1.asm.

;; The terminal: a line typed, and characters read and written.
.scope Console

;; Reads a line into <InputLine>: a Return ends it, <RUBOUT> takes back a character, and <CANCEL> all of them. An empty
;; line is asked for again.
;;
;; The characters from the space to Z go into the line, and any other key does nothing. A Return and <END_OF_FILE> go
;; after the line, and then spaces to the end of its room. A key when there is no more room is answered with
;; <BACK_ARROW>, though it takes nothing back.
;; Out: HL = <InputLength>, which has the line's length in the file
;; Also: READ (SCS76)
.proc ReadLine
    lxi h,InputLine
    shld SoughtText
    mvi e,EMPTY_LENGTH

    ;; Reads the next key.
    ;; Also: NEXT (SCS76)
    NextKey:
    call Read
    mov a,b
    cpi CANCEL
    jnz NotCancel
    call NewLine
    jmp ReadLine

    ;; Ends the line at a Return.
    ;; Also: CR (SCS76)
    NotCancel:
    cpi RETURN
    jnz NotReturn
    mov a,l
    cpi <InputLine
    jz ReadLine
    mvi m,RETURN
    inx h
    mvi m,END_OF_FILE
    inx h
    mvi a,<(InputLine + LINE_LENGTH)
    call FillWithSpaces
    lxi h,InputLength
    mov m,e
    ret

    ;; Takes back a character at a <RUBOUT>.
    ;; Also: DEL (SCS76)
    NotReturn:
    cpi RUBOUT
    jnz NotRubout
    mvi a,<InputLine
    cmp l
    jz NextKey
    dcx h
    dcr e

    ;; Answers with <BACK_ARROW>.
    ;; Also: BSPA (SCS76)
    TakenBack:
    mvi b,BACK_ARROW
    call Write
    jmp NextKey

    ;; Puts the character in the line. It is written at the end of the room too, but stays outside the line.
    ;; Also: CHAR (SCS76)
    NotRubout:
    cpi ' '
    jc NextKey
    cpi 'Z' + 1
    jnc NextKey
    mov b,a
    call Write
    mov m,b
    mvi a,<(InputLine + LINE_LENGTH - 2)
    cmp l
    jz TakenBack
    inx h
    inr e
    jmp NextKey

    ;; An empty line's length in the file: the length's own byte and the Return.
    EMPTY_LENGTH = 2
.endproc

;; Writes spaces from an address up to another less than 256 bytes on.
;; In: HL = the first address, A = the low byte of the address after the last
;; Out: HL = the address after the last, zero = set
;; Keeps: A, B, C, D, E
;; Also: CLER (SCS76)
.proc FillWithSpaces
    cmp l
    rz
    mvi m,' '
    inx h
    jmp FillWithSpaces
.endproc

;; Finds out if the user has pressed <CANCEL>, without waiting for a key.
;; Out: zero = set if so
;; Keeps: B, C, D, E, H, L
;; Also: INK (SCS76)
.proc IsCancelled
    in TERMINAL_STATUS
    cma
    ani CHARACTER_WAITS
    rnz
    in TERMINAL_DATA
    ani CHARACTER_MASK
    cpi CANCEL
    ret
.endproc

;; Waits for a key and reads it.
;; Out: A = the character, B = the same
;; Keeps: C, D, E, H, L
;; Also: IN8 (SCS76)
.proc Read
    in TERMINAL_STATUS
    ani CHARACTER_WAITS
    jz Read
    in TERMINAL_DATA
    ani CHARACTER_MASK
    mov b,a
    ret
.endproc

;; Writes a character.
;; In: B = the character
;; Out: A = the character
;; Keeps: B, C, D, E, H, L
;; Also: OUT8 (SCS76)
.proc Write
    in TERMINAL_STATUS
    ani READY_TO_SEND
    jz Write

    ;; Sends it.
    ;; Also: OK (SCS76)
    Send:
    mov a,b
    out TERMINAL_DATA
    ret
.endproc

;; Starts a new line, with two characters after it that give the print head the time to come back.
;; Out: A = <RUBOUT>, B = the same
;; Keeps: C, D, E, H, L
;; Also: CRLF (SCS76)
.proc NewLine
    mvi b,RETURN
    call Write

    ;; Moves the paper up.
    ;; Also: LF (SCS76)
    Feed:
    mvi b,LINE_FEED
    call Write
    mvi b,RUBOUT
    call Write
    call Write
    ret
.endproc

.endscope
