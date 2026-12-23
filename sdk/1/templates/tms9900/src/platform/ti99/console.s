; retrocore: style=strict
;; The TI-99/4A's console: the video chip's 32 by 24 characters
;;
;; A bare program starts before the console's ROM has set up the screen, so this sets the video chip's registers, gives
;; it the colors, and copies the capitals, digits and symbols of the console's title screen from GROM into its RAM,
;; each under its ASCII code. The video chip's RAM is its own: a byte goes there through `VdpWriteData`, at an address
;; set through `VdpWriteAddress`.

.include <machine.inc>

;; The console the program writes to.
.scope Console

;; The program's workspace, its registers R0 to R15, in the scratchpad, which is the console's fastest RAM. Each of the
;; console's routines keeps R0 and R1 but where it says, and uses the rest.
Workspace = Scratchpad

;; The address in the video chip's RAM of the next character's name: a word after the workspace, so at an even address,
;; where the processor's words are.
Cursor = Workspace + 32

;; Where the video chip's RAM holds the names, a character code for each place on the screen, a row after another.
NAMES = $0000

;; Where it holds the sprites' attributes. The first is <NO_SPRITES>.
SPRITES = $0300

;; Where it holds the colors, a byte for each eight character codes: the characters' in the high half and the paper's
;; in the low.
COLORS = $0380

;; Where it holds the patterns, eight bytes for each character code.
PATTERNS = $0800

;; Added to an address in the video chip's RAM to write there, rather than read.
WRITE = $4000

;; Set for a value for one of the video chip's registers, whose number is the high byte's low bits.
REGISTER = $8000

;; A sprite's vertical position that ends the list of sprites.
NO_SPRITES = $D0

;; Black characters, 1, on cyan paper, 7, as TI BASIC's are.
BLACK_ON_CYAN = $17

;; Where the console's first GROM has the address, which differs in the 99/4QI's, of the title screen's characters: the
;; 64 from the space to `_`, eight bytes each.
TITLE_CHARACTERS = $004C

;; The characters at the address <TITLE_CHARACTERS> holds.
TITLE_COUNT = 64

.section CODE

;; Readies the console: a clear screen, with the cursor at its top.
;; Keeps: R0, R1
.proc Start
    mov  R11, R10
    li   R2, Registers
    NextRegister:
    mov  *R2+, R3
    bl   @SetVideoAddress
    ci   R2, RegistersEnd
    jne  NextRegister

    li   R3, NAMES + WRITE
    li   R4, ' ' * $100
    li   R5, SPRITES - NAMES
    bl   @Fill
    li   R3, SPRITES + WRITE
    li   R4, NO_SPRITES * $100
    li   R5, 1
    bl   @Fill
    li   R3, COLORS + WRITE
    li   R4, BLACK_ON_CYAN * $100
    li   R5, 32
    bl   @Fill

    li   R3, TITLE_CHARACTERS
    movb R3, @GromWriteAddress
    swpb R3
    movb R3, @GromWriteAddress
    movb @GromReadData, R3
    swpb R3
    movb @GromReadData, R3
    swpb R3
    movb R3, @GromWriteAddress
    swpb R3
    movb R3, @GromWriteAddress
    li   R3, PATTERNS + ' ' * 8 + WRITE
    bl   @SetVideoAddress
    li   R5, TITLE_COUNT * 8
    NextRow:
    movb @GromReadData, @VdpWriteData
    dec  R5
    jne  NextRow

    li   R3, NAMES + WRITE
    mov  R3, @Cursor
    b    *R10
.endproc

;; Writes a character at the cursor, which moves on, and from the end of the last line to the top.
;; In: R0 = the character, in ASCII, in its high byte: a capital, a digit or a symbol, from the space to `_`
;; Keeps: R0, R1
.proc Write
    mov  R11, R10
    mov  @Cursor, R3
    bl   @SetVideoAddress
    movb R0, @VdpWriteData
    inc  R3
    b    @MoveCursor
.endproc

;; Ends the line: the cursor goes to the start of the next, and from the last line to the top.
;; Keeps: R0, R1
.proc NewLine
    mov  R11, R10
    mov  @Cursor, R3
    ai   R3, SCREEN_COLUMNS
    andi R3, $FFFF - (SCREEN_COLUMNS - 1)
    b    @MoveCursor
.endproc

; Moves the cursor to the address in R3, or to the top from past the end, and returns through R10.
.proc MoveCursor
    ci   R3, NAMES + WRITE + SCREEN_COLUMNS * SCREEN_ROWS
    jlt  OnScreen
    li   R3, NAMES + WRITE
    OnScreen:
    mov  R3, @Cursor
    b    *R10
.endproc

; Writes the byte in R4's high half R5 times, from the address in R3, which is left as it was.
.proc Fill
    mov  R11, R9
    bl   @SetVideoAddress
    NextByte:
    movb R4, @VdpWriteData
    dec  R5
    jne  NextByte
    b    *R9
.endproc

; Gives the video chip the word in R3, its low byte first: an address, with <WRITE> to write there, or a register's
; number and its value, with <REGISTER>.
.proc SetVideoAddress
    swpb R3
    movb R3, @VdpWriteAddress
    swpb R3
    movb R3, @VdpWriteAddress
    b    *R11
.endproc

.section RODATA

; The video chip's registers, each its number and its value.
Registers:
    .dbyt REGISTER + $0000 ; Characters, not the bitmap.
    .dbyt REGISTER + $01C0 ; 16K of RAM, the screen on, no interrupt, 8 by 8 sprites.
    .dbyt REGISTER + $0200 + NAMES / $400
    .dbyt REGISTER + $0300 + COLORS / $40
    .dbyt REGISTER + $0400 + PATTERNS / $800
    .dbyt REGISTER + $0500 + SPRITES / $80
    .dbyt REGISTER + $0600 ; The sprites' patterns, which none use.
    .dbyt REGISTER + $0700 + BLACK_ON_CYAN ; The border, in the paper's color.
RegistersEnd:

.endscope
