; retrocore: style=strict
;; 8K BASIC's restarts, and what it does when it starts, for Basic8K.asm.

;; BASIC's start, and the routines that its restarts call.
.scope Restarts

;; Starts at address 0 with the first address to try for the end of memory.
;; Also: BASIC (IMSB8K)
.proc Start
    lxi h,Memory + LEAST_MEMORY
    mvi a,USART_MODE_LOW
    jmp SetUp
.endproc

;; The first byte to the 8251: the mode for 8 data bits, no parity, 1.5 stop bits and 16 clocks a bit, or, if the
;; 8251 had its mode already, a command.
USART_MODE_LOW = $AE

.org 8 * SKIP_SPACES

;; Finds the next character that isn't a space.
;; In: HL = where to look
;; Out: A = the character, HL = its address, zero = clear
;; Keeps: B, C, D, E
;; Also: RST1 (IMSB8K)
.proc SkipSpaces
    mov a,m
    cpi ' '
    rnz
    inx h
    jmp SkipSpaces
.endproc

.org 8 * MATCH

;; Compares the text at HL with a word, passing over spaces before each letter. Three letters are enough: once they are
;; the same, a text that goes on in another way matches too.
;; In: HL = the text, DE = the word, with a 0 after it
;; Out: zero = set if the text starts with the word, with HL = what follows and A = its character
;; Keeps: B, C
;; Also: RST2 (IMSB8K)
.proc Match
    push b
    mvi b,0

    ;; Goes on with the next character, after B of them.
    ;; Also: COMP1 (IMSB8K)
    NextCharacter:
    rst SKIP_SPACES
    ldax d
    jmp MatchCharacter
.endproc

.org 8 * STORE

;; Stores <Accumulator>.
;; In: HL = where it goes
;; Out: HL = the address after it, B = 0
;; Keeps: C
;; Also: RST3 (IMSB8K)
.proc Store
    lxi d,Accumulator
    mvi b,NUMBER_SIZE
    jmp CopyToHL
.endproc

.org 8 * ADD_NEXT

;; Adds the byte after the restart, from -128 to 127, to HL, and returns after it.
;; Keeps: B, C, D, E
;; Also: RST4 (IMSB8K)
.proc Add
    xthl
    mov a,m
    inx h
    xthl
    push d
    jmp AddByte
.endproc

.org 8 * LOAD

;; Loads <Accumulator>.
;; In: HL = the number's address
;; Out: HL = the address after it, B = 0
;; Keeps: C
;; Also: RST5 (IMSB8K)
.proc Load
    lxi d,Accumulator
    mvi b,NUMBER_SIZE
    jmp CopyFromHL
.endproc

.org 8 * SHOW_ERROR

;; Shows the error whose text is after the restart, and the line it is in. If the byte after the text is <FATAL>, that
;; ends the program, and otherwise this returns there with the registers as they were.
;; Also: RST6 (IMSB8K)
.proc ShowError
    xthl
    push psw
    push d
    push b
    jmp ShowErrorText
.endproc

; Three bytes are left for a debugger's restart 7.
.org 8 * 7 + 3

;; Adds a byte to HL, for <Add>, and takes DE back from the stack.
;; In: A = the byte
;; Also: RST4A (IMSB8K)
.proc AddByte
    mov e,a
    ora a
    mvi d,0
    jp Positive
    mvi d,$FF

    ;; Adds DE.
    ;; Also: RST4B (IMSB8K)
    Positive:
    dad d
    pop d
    ret
.endproc

    .byte "COPYRIGHT (C) 1977 "
    .byte "IMSAI MFG CORP "
    .byte "SAN LEANDRO CA 94577 USA"

.endscope

;; Sets the terminal up, finds how much memory there is, and says which version this is.
;;
;; The 8251 gets two bytes and then its mode and its command, so that it takes the mode whatever it was waiting for.
;; In: A = <Restarts::USART_MODE_LOW>, HL = the first address to try
;; Also: INIT1 (IMSB8K)
.proc SetUp
    out TERMINAL_STATUS
    mvi a,USART_RESET
    out TERMINAL_STATUS
    mvi a,USART_MODE
    out TERMINAL_STATUS
    mvi a,USART_COMMAND
    out TERMINAL_STATUS
    lxi b,MEMORY_STEP

    ;; Tries a byte of the next kilobyte, up to 64 KB: memory is what gives a changed byte back.
    ;; Also: INIT2 (IMSB8K)
    NextKilobyte:
    mov a,m
    cma
    mov m,a
    cmp m
    jnz EndOfMemory
    cma
    mov m,a
    dad b
    jnc NextKilobyte

    ;; Puts the stack at the end of memory, and the variables below it.
    ;; Also: INIT3 (IMSB8K)
    EndOfMemory:
    sphl
    lxi b,-STACK_SIZE & $FFFF
    dad b
    shld Variables
.if LARGE
    mvi a,PROTECT_FIRST

    ;; Write protects the next of the first 9 kilobytes, for memory boards that have this, as IMSAI's RAM 4A does. Then
    ;; it leaves a word on the stack that isn't a <GOSUB_MARK>, clears <Memory>, and shows the version.
    ;; Also: PROTC (IMSB8K)
    ProtectNext:
    out PROTECT_PORT
    adi PROTECT_NEXT
    cpi PROTECT_FIRST + (9 * PROTECT_NEXT)
    jnz ProtectNext
.endif
    xra a
    push psw
    lxi h,0
    dad sp
    shld StackStart
    call Commands::ClearMemory
    lxi d,FirstRandomNumbers
    mvi b,RANDOM_SIZE
    call CopyToHL
    mvi m,2
    lxi h,VersionText
.endproc

;; The command that makes an 8251 wait for a mode.
USART_RESET = $40

;; The 8251's mode: 16 clocks a bit, 7 data bits, even parity and 1.5 stop bits.
USART_MODE = $BA

;; The 8251's command: it sends and receives, with its DTR and RTS on, and no errors.
USART_COMMAND = $37

;; The port that protects memory: the kilobyte is in the bits from 2 up, and what to do in the lowest two.
PROTECT_PORT = $FE

;; What write protects the first kilobyte.
PROTECT_FIRST = 2

;; Added for the next kilobyte.
PROTECT_NEXT = 4
