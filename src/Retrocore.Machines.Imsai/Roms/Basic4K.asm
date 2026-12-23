; retrocore: style=strict
;; IMSAI's 4K BASIC for the IMSAI 8080, in the 4 KB at $0000. It assembles byte-identically to z80pack's basic4k.hex
;; (ImsaiProgramSourceTests), which Udo Munk changed for a terminal on the SIO 2's port 2, as 8K BASIC has it. The
;; program is not dated.
;;
;; <Commands::ReadCommand> takes each line typed: a line with a number goes into the program, and anything else runs at
;; once. The program is kept as it is typed, and <Commands::RunStatement> looks up each statement's first word when it
;; comes to it. A statement ends its line, and a word is known by its first letters: LIS lists.
;;
;; Numbers are decimal, with six digits. An expression is put into prefix order above the program, and worked out
;; there from the right.
;;
;; The names of IMSAI's source are kept as historical names.

.cpu I8080

.include "Basic4KEquates.asm"

.org $0000

;; What the 8080's restarts do, which are calls of one byte.
.scope Restarts

;; Starts BASIC. It needs NEW before anything else.
;; Also: BASIC (IMSB4K)
.proc Start
    lxi h,Memory + LEAST_MEMORY
    mvi a,USART_MODE
    jmp SetUp
.endproc

;; The 8251's mode: 16 clocks a bit, 7 data bits, even parity and 1.5 stop bits.
USART_MODE = $BA

.org 8 * SKIP_SPACES

;; Finds the next character that isn't a space.
;; In: HL = where to look
;; Out: A = the character, HL = its address, zero = clear
;; Keeps: B, C, D, E
;; Also: RST1 (IMSB4K)
.proc SkipSpaces
    mov a,m
    cpi ' '
    rnz
    inx h
    jmp SkipSpaces
.endproc

.org 8 * MATCH

;; Compares the text at HL with a word, passing over spaces.
;; In: HL = the text, DE = the word, with a 0 after it
;; Out: zero = set if the text starts with the word, with HL = what follows and A = its character
;; Keeps: B, C
;; Also: RST2 (IMSB4K)
.proc Match
    rst SKIP_SPACES
    ldax d
    ora a
    jnz MatchCharacter
    mov a,m
    ret
.endproc

.org 8 * FAIL

;; Shows an error and the line it is in, and goes back for a command.
;; In: B, C = the error's two letters
;; Also: RST3 (IMSB4K)
.proc Fail
    lxi h,LineBuffer
    mov m,b
    inx h
    jmp ShowError
.endproc

.org 8 * SHIFT_LEFT

;; Moves the right one of two digits to the left.
;; In: A = the digits
;; Out: A = the right one in bits 4 to 7, and 0
;; Keeps: B, C, D, E, H, L
;; Also: RST4 (IMSB4K)
.proc ShiftLeft
    ani DIGIT_MASK
    ral
    ral
    ral
    ral
    ret
.endproc

.org 8 * LOAD

;; Loads <Accumulator>.
;; In: HL = the number's address
;; Out: HL = the address after it, B = 0
;; Keeps: C
;; Also: RST5 (IMSB4K)
.proc Load
    lxi d,Accumulator
    mvi b,NUMBER_SIZE
    jmp CopyFromHL
.endproc

.org 8 * STORE

;; Stores <Accumulator>.
;; In: HL = where it goes
;; Out: HL = the address after it, B = 0
;; Keeps: C
;; Also: RST6 (IMSB4K)
.proc Store
    lxi d,Accumulator
    mvi b,NUMBER_SIZE
    jmp CopyToHL
.endproc

.org 8 * ADD_NEXT

;; Adds the byte after the restart, from -128 to 127, to HL, and returns after it.
;; Keeps: B, C, D, E
;; Also: RST7 (IMSB4K)
.proc Add
    xthl
    mov a,m
    inx h
    xthl
    push d
    mov e,a
    ora a
    mvi d,0
    jp Positive
    mvi d,$FF

    ;; Adds DE.
    ;; Also: RST7A (IMSB4K)
    Positive:
    dad d
    pop d
    ret
.endproc

.endscope

;; Sets the terminal up, finds how much memory there is, and waits for a key while it steps the random numbers.
;; In: A = <Restarts::USART_MODE>, HL = the first address to try
;; Also: CONTI (IMSB4K)
.proc SetUp
    out TERMINAL_STATUS
    mvi a,USART_COMMAND
    out TERMINAL_STATUS
    lxi b,MEMORY_STEP

    ;; Tries a byte of the next kilobyte, up to 64 KB.
    ;; Also: FINDL (IMSB4K)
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
    ;; Also: MEMEN (IMSB4K)
    EndOfMemory:
    sphl
    rst ADD_NEXT
    .byte <-STACK_SIZE
    shld Variables
    xra a
    mov m,a
    sta OutputIsOff
    push psw
    lxi h,0
    dad sp
    shld StackStart

    ; The 0 before the program. The program itself waits for NEW, which has to be typed first.
    lxi h,Program - 1
    mov m,a
    lxi h,RandomFactor
    rst LOAD
    lxi h,LastRandom
    rst STORE
    lxi h,NoLineNumber
    mvi m,$FF

    ;; Steps the random numbers until a key waits, so that they start anywhere.
    ;; Also: GENRN (IMSB4K)
    NextRandom:
    call Functions::Random
    in TERMINAL_STATUS
    ani CHARACTER_WAITS
    jz NextRandom
    ; Falls into Commands::ReadCommand.
.endproc

;; The 8251's command: receive, send, tell the terminal to, and forget errors.
USART_COMMAND = $37

.include "Basic4KCommands.asm"
.include "Basic4KStatements.asm"
.include "Basic4KConversion.asm"
.include "Basic4KArithmetic.asm"
.include "Basic4KFunctions.asm"
.include "Basic4KExpressions.asm"
.include "Basic4KTerminal.asm"
.include "Basic4KSupport.asm"
.include "Basic4KTables.asm"
