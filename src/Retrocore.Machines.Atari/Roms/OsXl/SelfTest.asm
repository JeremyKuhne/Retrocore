;; THE SELF-TEST ($D000-$D7FF, WHERE IT RUNS AT $5000)
;;
;; The XL's built-in test, in the ROM that PORTB bit 7 puts at $5000 in place of RAM. A menu offers the memory test, the
;; audio-visual test, the keyboard test or all of them over and over; SELECT moves the choice and START runs it, and
;; after some 18 minutes (21 at 50 frames a second), SELECT or not, the menu runs them all. A power-up that finds bad
;; ROM or RAM comes straight to the memory test. HELP goes back to the menu, and RESET leaves by a cold start.
;;
;; The screen is at $3000, narrow: 32 bytes to a line of small text, 16 to one of large text or dots, and 8 to a bar.
;; The menu's display list loops to itself. Every other screen's ends by jumping to the line of
;; help at <SELF_TEST_HELP_LIST>, whose last instruction jumps into zero page, where <SELF_TEST_LIST_JUMP> leads back to
;; the screen's own list.

; The self-test's variables, in the zero page that BASIC and programs use.

SELF_TEST_IDLE = $80                ;; the menu's frames without a choice (2 bytes)
SELF_TEST_ALL = $82                 ;; $FF while every test runs in turn, with keys that press themselves
SELF_TEST_LIST_JUMP = $83           ;; ANTIC's jump to the start of the screen's display list (3 bytes)
SELF_TEST_CHOICE = $86              ;; the menu's choice, a bit for each line, in both nibbles so that ROL moves it
SELF_TEST_LINES = $87               ;; the menu's lines still to colour, lowest bit first, then a 1 for the end
SELF_TEST_SELECT_HELD = $88         ;; nonzero while SELECT stays held
SELF_TEST_KEYS_SHOWN = $8A          ;; nonzero when the interrupt shows the console keys, in the keyboard test
SELF_TEST_NIBBLE = $8D              ;; which half of its byte a block's mark is: $C0, or $0C; $FF for a bank's
SELF_TEST_MARK = $8E                ;; the block's or bank's mark's offset in <SELF_TEST_RAM_BAR>
SELF_TEST_BLOCK = $8F               ;; the first page of the 1K block under test; revision 3, the blocks left
SELF_TEST_POINTER = $90             ;; the page under test (2 bytes)
SELF_TEST_PAGES = $92               ;; the pages of the block left to test
SELF_TEST_PATTERN = $93             ;; the byte the test expects next
SELF_TEST_KEY = $94                 ;; the next of <SELF_TEST_AUTOMATIC_KEYS>
SELF_TEST_KEY_POINTER = $95         ;; where the search for a key's name on the screen starts (2 bytes)
SELF_TEST_VOICE = $97               ;; the voice playing, times 2
SELF_TEST_NOTE = $98                ;; the note playing, 0 to 5
SELF_TEST_CLEF_PLACE = $99          ;; the offset in <SELF_TEST_CLEF_POSITIONS> of the clef's next piece
SELF_TEST_CLEF_SHAPE = $9A          ;; the offset in <SELF_TEST_SHAPES> of the clef's next piece
SELF_TEST_DOTS = $9B                ;; where a shape's next row goes (2 bytes)
SELF_TEST_REPEATS = $9D             ;; how many times to draw a shape's row
SELF_TEST_FILL_POINTER = $9E        ;; the next byte to fill (2 bytes); also a text's characters left
SELF_TEST_FILL_END = $A0            ;; the byte to stop filling at (2 bytes)
SELF_TEST_FLASH = $A2               ;; counts for the flash of the menu's choice, which bit 5 turns on
SELF_TEST_ROWS = $A3                ;; a shape's rows left
SELF_TEST_STEP = $A6                ;; the shape the audio-visual test draws, in `SELF_TEST_STEP_NOTES`; revision 3
SELF_TEST_BANK = $A9                ;; the bank under test, in `SELF_TEST_BANK_BITS`; revision 3
SELF_TEST_LIGHTS = $A4              ;; the lights' bits in PORTB, swapped for each block
SELF_TEST_LIGHTS_NEW = $A5          ;; the bits `SELF_TEST_SET_LIGHTS` stores

; The menu's lines, the low nibble of SELF_TEST_CHOICE.

SELF_TEST_CHOICE_MEMORY = %0001     ;; the memory test
SELF_TEST_CHOICE_AUDIO = %0010      ;; the audio-visual test
SELF_TEST_CHOICE_KEYBOARD = %0100   ;; the keyboard test
SELF_TEST_CHOICE_ALL = %1000        ;; all of them; the menu's code tests only the others
SELF_TEST_IDLE_LIMIT = $FA          ;; the high byte of SELF_TEST_IDLE at which the menu runs all the tests

; The screen.

SELF_TEST_SCREEN = $3000            ;; the screen of every test, its first line of text
SELF_TEST_DIGIT = $300B             ;; the voice's number, after "VOICE #"
.if VERSION = VERSION_800XE
SELF_TEST_START_NAME = $3025        ;; S, which the interrupt shows for START
SELF_TEST_SELECT_NAME = $3028       ;; S, for SELECT
SELF_TEST_OPTION_NAME = $302B       ;; O, for OPTION
.else
SELF_TEST_START_NAME = $301C        ;; S, which the interrupt shows for START
SELF_TEST_SELECT_NAME = $301E       ;; S, for SELECT
SELF_TEST_OPTION_NAME = $3020       ;; O, for OPTION
.endif
SELF_TEST_KEY_SEARCH = $3021        ;; where the search for a pressed key's name starts
SELF_TEST_TAB_NAME = $3052          ;; TAB's two arrows
SELF_TEST_RETURN_NAME = $306D       ;; RETURN's two letters
SELF_TEST_ROM_1_BAR = $3020         ;; the first half of the ROM's bar (4 bytes)
SELF_TEST_ROM_2_BAR = $3024         ;; the second half's (4 bytes)
SELF_TEST_RAM_BAR = $3038           ;; the RAM's marks, half a byte for each 1K
SELF_TEST_STAFF = $3150             ;; the first of the staff's five lines
SELF_TEST_STAFF_GAP = $60           ;; from a line of the staff to the next: 6 rows of 16 bytes
SELF_TEST_ROW_SIZE = $10            ;; the bytes in a row of the narrow screen
SELF_TEST_DMA = $21                 ;; SDMCTL: the display list and the narrow screen

; The marks, in the bars' colours 1, 2 or 3: a ROM's byte is four dots with no gap, and a block's half a byte is a dot
; and a dark one.

SELF_TEST_TESTING = $55             ;; a ROM's bar under test, colour 1
SELF_TEST_BAD = $AA                 ;; a bad ROM's, colour 2
SELF_TEST_GOOD = $FF                ;; a good ROM's, colour 3
SELF_TEST_BLOCK_TESTING = $44       ;; a block of RAM under test
SELF_TEST_BLOCK_BAD = $88           ;; a bad block
SELF_TEST_BLOCK_GOOD = $CC          ;; a good block

; Colours, keys and waits.

SELF_TEST_LINE_COLOUR = $7A          ;; the colour of the menu's lines
SELF_TEST_CHOICE_COLOUR = $2C        ;; the choice's, which flashes between it and SELF_TEST_LINE_COLOUR
SELF_TEST_HELP_COLOUR = $0C          ;; the brightness of the line of help
SELF_TEST_LIGHTS_OFF = PORTB_LED_1 | PORTB_LED_2 ;; both of the 1200XL's lights off, which other machines lack
SELF_TEST_SECOND = $3C              ;; <SELF_TEST_WAIT>'s count for about a second
SELF_TEST_LONG = $96                ;; <SELF_TEST_WAIT>'s count for about 2.4 seconds
KEY_CODE_SPACE = $21                ;; the space bar's key code
KEY_CODE_TAB = $2C                  ;; TAB's key code
KEY_CODE_BACK_SPACE = $34           ;; BACK S's key code
KEY_CODE_RETURN = $0C               ;; RETURN's key code
SKSTAT_KEY_DOWN = %00000100         ;; SKSTAT's bit that is 0 while a key is held

; ANTIC's instructions that only the self-test's lists use.

DL_JUMP = $01                       ;; jump: the next two bytes are where the list goes on
DL_BLANK_3 = $20                    ;; three blank scan lines
DL_BLANK_5 = $40                    ;; five blank scan lines
DL_TEXT_20 = $06                    ;; ANTIC mode 6, 20 characters, or 16 on a narrow screen
DL_TEXT_20_TALL = $07               ;; ANTIC mode 7, mode 6 twice as tall
DL_BLOCKS = $08                     ;; ANTIC mode 8, 40 blocks of four colours, or 32
DL_DOTS = $0B                       ;; ANTIC mode 11, 160 dots of two colours, or 128
DL_LINE = $0E                       ;; ANTIC mode 14, 160 dots of four colours, or 128

    .org $D000
    .logicalorg $5000

.if VERSION != VERSION_800XE
;; The self-test's start, SLFTSV's target: shows the menu.
;; See: <SLFTSV>, `SELF_TEST`
SELF_TEST_START:
    jmp SELF_TEST_BEGIN
.endif

;; The memory test's start, where a power-up that finds bad ROM or RAM comes.
;; See: <COLD_START>
SELF_TEST_MEMORY_ENTRY:
    jsr SELF_TEST_SET_UP
    jmp SELF_TEST_MEMORY

; The menu: waits for START, with the interrupt moving the choice.
SELF_TEST_BEGIN:
.if VERSION = VERSION_800XE
SELF_TEST_START = SELF_TEST_BEGIN   ;; the self-test's start, SLFTSV's target
.endif
    jsr SELF_TEST_SET_UP
SELF_TEST_MENU:
    lda #$00
    sta SELF_TEST_IDLE
    sta SELF_TEST_IDLE+1
    sta SELF_TEST_ALL
    sta AUDCTL
    lda #SIO_SKCTL_KEYBOARD
    sta SKCTL
    jsr SELF_TEST_SILENCE
    lda #NMI_VBLANK
    sta NMIEN
    ldx #0
    jsr SELF_TEST_SET_COLOURS
    ldx #<SELF_TEST_MENU_LIST
    ldy #>SELF_TEST_MENU_LIST
    jsr SELF_TEST_SHOW_LIST         ; A <> 0 here, but the menu's own interrupt ignores it
    lda #<SELF_TEST_MENU_DLI
    sta VDSLST
    lda #>SELF_TEST_MENU_DLI
    sta VDSLST+1
    ldx #SELF_TEST_RULE_RANGE - SELF_TEST_RANGES
    lda #$AA                        ; the line above and below the choices, in colour 2
    jsr SELF_TEST_FILL
    ldx #0
SELF_TEST_MENU_SETTLE:
    stx WSYNC
    inx
    bne SELF_TEST_MENU_SETTLE
SELF_TEST_MENU_TOP:
    lda VCOUNT                      ; start the interrupts above the first of them
    cmp #$18
    bcs SELF_TEST_MENU_TOP
    lda #$10                        ; no line is the choice until the next frame
    sta SELF_TEST_LINES
    lda #NMI_DLI | NMI_VBLANK
    sta NMIEN
SELF_TEST_MENU_WAIT:
    lda CONSOL
    and #CONSOL_START
    bne SELF_TEST_MENU_WAIT
    lda #KEY_NONE
    sta CH
    lda SELF_TEST_CHOICE
    and #$0F
    cmp #SELF_TEST_CHOICE_MEMORY
    beq SELF_TEST_RUN_MEMORY
    cmp #SELF_TEST_CHOICE_AUDIO
    beq SELF_TEST_RUN_AUDIO
    cmp #SELF_TEST_CHOICE_KEYBOARD
    beq SELF_TEST_RUN_KEYBOARD
SELF_TEST_RUN_ALL:
    lda #SELF_TEST_CHOICE_ALL | SELF_TEST_CHOICE_ALL << 4
    sta SELF_TEST_CHOICE
    lda #$FF
    sta SELF_TEST_ALL
SELF_TEST_RUN_MEMORY:
    jmp SELF_TEST_MEMORY
SELF_TEST_RUN_AUDIO:
    jmp SELF_TEST_AUDIO
SELF_TEST_RUN_KEYBOARD:
    jmp SELF_TEST_KEYBOARD

;; Sets up what every screen shares: the menu's first choice, the narrow screen, the interrupts, and the jump that ends
;; each display list.
;; Uses: A
;; Keeps: X, Y
SELF_TEST_SET_UP:
    lda #SELF_TEST_CHOICE_MEMORY | SELF_TEST_CHOICE_MEMORY << 4
    sta SELF_TEST_CHOICE
    lda #SELF_TEST_DMA
    sta SDMCTL
    lda #NMI_DLI | NMI_VBLANK
    sta NMIEN
    lda #DL_JVB
    sta SELF_TEST_LIST_JUMP
    lda #KEY_NONE
    sta CH
    rts

;; Clears the screen and shows a display list, with the tests' interrupt.
;; In: X, Y = the display list, low byte and high byte; A = nonzero to show the console keys
;; Uses: A, X, Y
;; See: <SELF_TEST_DLI>
SELF_TEST_SHOW_LIST:
    sta SELF_TEST_KEYS_SHOWN
    tya
    pha
    txa
    pha
    lda #$00
    sta SDMCTL
    sta HELPFG
    lda #<SELF_TEST_DLI
    sta VDSLST
    lda #>SELF_TEST_DLI
    sta VDSLST+1
    ldx #SELF_TEST_SCREEN_RANGE - SELF_TEST_RANGES
    txa
    jsr SELF_TEST_FILL
    pla
    tax
    pla
    tay
    stx SDLSTL
    stx SELF_TEST_LIST_JUMP+1
    sty SDLSTH
    sty SELF_TEST_LIST_JUMP+2
    lda #SELF_TEST_DMA
    sta SDMCTL
    rts

;; The menu's display list interrupt, before each of its four lines: colours the line, flashing the choice.
;;
;; When all four are done, at the next frame's first line, it reads SELECT, which moves the choice down a line, and
;; counts the frame towards running all the tests; then it goes on to colour the line.
SELF_TEST_MENU_DLI:
    pha
    txa
    pha
SELF_TEST_MENU_LINE:
    ldx #SELF_TEST_LINE_COLOUR
    lda SELF_TEST_LINES
    cmp #$01
    beq SELF_TEST_MENU_FRAME        ; only the end's 1 is left
    and #$01
    beq SELF_TEST_MENU_COLOUR
    inc SELF_TEST_FLASH
    lda SELF_TEST_FLASH
    and #$20
    beq SELF_TEST_MENU_COLOUR
    ldx #SELF_TEST_CHOICE_COLOUR
SELF_TEST_MENU_COLOUR:
    stx WSYNC
    stx COLPF0
    clc
    ror SELF_TEST_LINES
    lda #$00
    sta ATRACT
    pla
    tax
    pla
    rti
SELF_TEST_MENU_FRAME:
    lda SELF_TEST_SELECT_HELD
    bne SELF_TEST_MENU_RELEASE
    lda CONSOL
    and #CONSOL_SELECT
    bne SELF_TEST_MENU_NEXT
    lda SELF_TEST_CHOICE            ; the next line, wrapping round through the other nibble
    rol A
    rol SELF_TEST_CHOICE
    lda #$20
    sta SELF_TEST_FLASH
    lda #$FF
    sta SELF_TEST_SELECT_HELD
    bne SELF_TEST_MENU_NEXT         ; always
SELF_TEST_MENU_RELEASE:
    lda CONSOL
    and #CONSOL_SELECT
    beq SELF_TEST_MENU_NEXT
    lda #$00
    sta SELF_TEST_SELECT_HELD
SELF_TEST_MENU_NEXT:
    lda SELF_TEST_CHOICE
    and #$0F
    ora #$10
    sta SELF_TEST_LINES
    inc SELF_TEST_IDLE
    bne SELF_TEST_MENU_IDLE
    inc SELF_TEST_IDLE+1
SELF_TEST_MENU_IDLE:
    lda SELF_TEST_IDLE+1
    cmp #SELF_TEST_IDLE_LIMIT
.if VERSION = VERSION_800XE
    bne SELF_TEST_MENU_LINE
.else
    bne SELF_TEST_MENU_GO_ON
.endif
    cli
    jmp SELF_TEST_RUN_ALL           ; leaves the interrupt's bytes on the stack
.if VERSION != VERSION_800XE
SELF_TEST_MENU_GO_ON:
    jmp SELF_TEST_MENU_LINE
.endif

    SCREEN_CODES

;; The menu's display list. A line in colour 2 comes above and below the choices, whose four interrupts colour them.
;; See: <SELF_TEST_MENU_DLI>
SELF_TEST_MENU_LIST:
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8, DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_TEXT_20_TALL
    .word SELF_TEST_MENU_TITLE
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_LINE
    .word SELF_TEST_SCREEN
    .byte DL_BLANK_8, DL_DLI | DL_BLANK_8
    .byte DL_DLI | DL_LMS | DL_TEXT_20
    .word SELF_TEST_MENU_CHOICES
    .byte DL_BLANK_8, DL_DLI | DL_TEXT_20, DL_BLANK_8, DL_DLI | DL_TEXT_20, DL_BLANK_8, DL_TEXT_20
    .byte DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_LINE
    .word SELF_TEST_SCREEN
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_TEXT
    .word SELF_TEST_MENU_HELP
    .byte DL_JVB
    .word SELF_TEST_MENU_LIST

;; The menu's title.
SELF_TEST_MENU_TITLE:
    .byte "    SELF TEST   "

;; The menu's choices, in the order of SELF_TEST_CHOICE's bits.
SELF_TEST_MENU_CHOICES:
    .byte "  MEMORY        "
    .byte "  AUDIO-VISUAL  "
    .byte "  KEYBOARD      "
    .byte "  ALL TESTS     "

;; The menu's line of help.
SELF_TEST_MENU_HELP:
    .byte "    [select],[start]OR[reset]   "

;; The memory test's display list: the title, "ROM" and its bars, "RAM" and four rows of its blocks, the last always
;; empty but in revision 3, which has the extra memory's there.
SELF_TEST_MEMORY_LIST:
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_TEXT_20
    .word SELF_TEST_SCREEN
    .byte DL_BLANK_8, DL_BLANK_8, DL_TEXT_20, DL_BLANK_8, DL_BLOCKS
    .byte DL_BLANK_8, DL_BLANK_8, DL_TEXT_20, DL_BLANK_8, DL_BLOCKS
    .byte DL_BLANK_8, DL_BLOCKS, DL_BLANK_8, DL_BLOCKS, DL_BLANK_8, DL_BLOCKS
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8
    .byte DL_JUMP
    .word SELF_TEST_HELP_LIST

;; The end of every test's display list: the tests' interrupt, the line of help, and the jump through zero page to the
;; list's start.
;; See: <SELF_TEST_DLI>
SELF_TEST_HELP_LIST:
    .byte DL_DLI | DL_BLANK_3, DL_BLANK_5
    .byte DL_LMS | DL_TEXT
    .word SELF_TEST_HELP
    .byte DL_JUMP
    .word SELF_TEST_LIST_JUMP

;; The tests' line of help.
SELF_TEST_HELP:
    .byte $00, $00, $00, $00, $00
    .byte "[reset]OR[help]TO EXIT     "

;; The keyboard test's display list: the title, then the console keys and, except in revision 3, the function keys, and
;; five rows of keys.
SELF_TEST_KEYBOARD_LIST:
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_TEXT_20
    .word SELF_TEST_SCREEN
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8, DL_BLANK_8, DL_TEXT
    .byte DL_BLANK_8, DL_BLANK_8, DL_TEXT, DL_BLANK_8, DL_TEXT, DL_BLANK_8, DL_TEXT, DL_BLANK_8, DL_TEXT
    .byte DL_BLANK_8, DL_TEXT, DL_BLANK_8, DL_BLANK_8
    .byte DL_JUMP
    .word SELF_TEST_HELP_LIST

;; The audio-visual test's display list: the title, 43 rows of dots for the staff, and the voice's number.
SELF_TEST_AUDIO_LIST:
    .byte DL_BLANK_8, DL_BLANK_8, DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_TEXT_20
    .word SELF_TEST_AUDIO_TITLE
    .byte DL_BLANK_8, DL_TEXT_20, DL_BLANK_8, DL_BLANK_8
    .byte DL_LMS | DL_DOTS
    .word SELF_TEST_SCREEN + $100
    .res 42, DL_DOTS
    .byte DL_BLANK_8
    .byte DL_LMS | DL_TEXT_20
    .word SELF_TEST_SCREEN
    .byte DL_BLANK_8
    .byte DL_JUMP
    .word SELF_TEST_HELP_LIST

;; The audio-visual test's title.
SELF_TEST_AUDIO_TITLE:
    .byte "  AUDIO-VISUAL  "
    .byte "      TEST      "

    ASCII_CODES

;; The memory test: checks the ROM's two halves against their checksums and tests the RAM 1K at a time, showing each
;; good or bad in its colour, for ever, or on to the audio-visual test when all the tests run.
;;
;; Each page of a block is filled with each of 256 patterns of rising bytes and read back; revision 3's test is in
;; SelfTestBanks.asm. The blocks that hold zero page and the stack, the screen and the self-test's own ROM only wait and
;; pass. A block once bad isn't tested again.
SELF_TEST_MEMORY:
    ldx #<SELF_TEST_MEMORY_LIST
    ldy #>SELF_TEST_MEMORY_LIST
    lda #$00
    jsr SELF_TEST_SHOW_LIST
    ldx #1
    jsr SELF_TEST_SET_COLOURS
    ldx #0
    jsr SELF_TEST_DRAW_TEXT
    ldx #1
    jsr SELF_TEST_DRAW_TEXT
SELF_TEST_MEMORY_PASS:
    lda SELF_TEST_ROM_1_BAR
    cmp #SELF_TEST_BAD
    beq SELF_TEST_MEMORY_ROM_2      ; bad already
    lda #SELF_TEST_TESTING
    jsr SELF_TEST_FILL_ROM_1
    jsr SELF_TEST_WAIT_SECOND
    jsr CHECKSUM_ROM_1
    bcs SELF_TEST_MEMORY_ROM_1_BAD
    lda #SELF_TEST_GOOD
    jmp SELF_TEST_MEMORY_ROM_1_SHOW
SELF_TEST_MEMORY_ROM_1_BAD:
    lda #SELF_TEST_BAD
SELF_TEST_MEMORY_ROM_1_SHOW:
    jsr SELF_TEST_FILL_ROM_1
SELF_TEST_MEMORY_ROM_2:
    lda SELF_TEST_ROM_2_BAR
    cmp #SELF_TEST_BAD
    beq SELF_TEST_MEMORY_RAM
    lda #SELF_TEST_TESTING
    jsr SELF_TEST_FILL_ROM_2
    jsr SELF_TEST_WAIT_SECOND
    jsr CHECKSUM_ROM_2
    bcs SELF_TEST_MEMORY_ROM_2_BAD
    lda #SELF_TEST_GOOD
    jmp SELF_TEST_MEMORY_ROM_2_SHOW
SELF_TEST_MEMORY_ROM_2_BAD:
    lda #SELF_TEST_BAD
SELF_TEST_MEMORY_ROM_2_SHOW:
    jsr SELF_TEST_FILL_ROM_2
.if VERSION = VERSION_800XE
.include "SelfTestBanks.asm"
.else
SELF_TEST_MEMORY_RAM:
    lda #$C0                        ; the left half of the first byte
    sta SELF_TEST_NIBBLE
    lda #PORTB_LED_1
    sta SELF_TEST_LIGHTS
    lda #$00
    sta SELF_TEST_MARK
    sta SELF_TEST_POINTER
    sta SELF_TEST_POINTER+1
    sta SELF_TEST_BLOCK
SELF_TEST_MEMORY_BLOCK:
    ldx SELF_TEST_MARK
    lda SELF_TEST_RAM_BAR,x
    and SELF_TEST_NIBBLE
    cmp #SELF_TEST_BLOCK_BAD & $F0
    beq SELF_TEST_MEMORY_NEXT
    cmp #SELF_TEST_BLOCK_BAD & $0F
    beq SELF_TEST_MEMORY_NEXT
    lda #SELF_TEST_BLOCK_TESTING
    jsr SELF_TEST_SET_MARK
    lda SELF_TEST_LIGHTS
    jsr SELF_TEST_SET_LIGHTS
    lda SELF_TEST_LIGHTS
    eor #SELF_TEST_LIGHTS_OFF
    sta SELF_TEST_LIGHTS
    ldx #SELF_TEST_SKIPPED_COUNT+1  ; reads two bytes past the table, <SELF_TEST_KEYBOARD>'s LDX #0
SELF_TEST_MEMORY_SKIPPED:
    lda SELF_TEST_SKIPPED_BLOCKS,x
    cmp SELF_TEST_POINTER+1
    beq SELF_TEST_MEMORY_SKIP
    dex
    bpl SELF_TEST_MEMORY_SKIPPED
    lda #4
    sta SELF_TEST_PAGES
SELF_TEST_MEMORY_PAGE:
    ldx #$00
SELF_TEST_MEMORY_PATTERN:
    ldy #0
SELF_TEST_MEMORY_WRITE:
    txa
    sta (SELF_TEST_POINTER),y
    inx
    iny
    bne SELF_TEST_MEMORY_WRITE
    stx SELF_TEST_PATTERN
    ldy #0
SELF_TEST_MEMORY_READ:
    lda (SELF_TEST_POINTER),y
    cmp SELF_TEST_PATTERN
    bne SELF_TEST_MEMORY_BAD
    inc SELF_TEST_PATTERN
    iny
    bne SELF_TEST_MEMORY_READ
    inx
    bne SELF_TEST_MEMORY_PATTERN
    inc SELF_TEST_POINTER+1
    dec SELF_TEST_PAGES
    bne SELF_TEST_MEMORY_PAGE
    beq SELF_TEST_MEMORY_GOOD       ; always
SELF_TEST_MEMORY_BAD:
    jsr SELF_TEST_WAIT_SECOND
    lda #SELF_TEST_BLOCK_BAD
    jsr SELF_TEST_SET_MARK
    jmp SELF_TEST_MEMORY_NEXT
SELF_TEST_MEMORY_SKIP:
    jsr SELF_TEST_WAIT_LONG
SELF_TEST_MEMORY_GOOD:
    lda #SELF_TEST_BLOCK_GOOD
    jsr SELF_TEST_SET_MARK
SELF_TEST_MEMORY_NEXT:
    lda SELF_TEST_NIBBLE
    bmi SELF_TEST_MEMORY_RIGHT
    lda #$C0
    sta SELF_TEST_NIBBLE
    inc SELF_TEST_MARK
SELF_TEST_MEMORY_ADVANCE:
    clc
    lda SELF_TEST_BLOCK
    adc #4
    sta SELF_TEST_POINTER+1
    sta SELF_TEST_BLOCK
    cmp RAMSIZ
    bne SELF_TEST_MEMORY_BLOCK
    lda SELF_TEST_ALL
    bne SELF_TEST_MEMORY_DONE
    jmp SELF_TEST_MEMORY_PASS
SELF_TEST_MEMORY_DONE:
    lda #SELF_TEST_LIGHTS_OFF
    jsr SELF_TEST_SET_LIGHTS
    jsr SELF_TEST_WAIT_LONG
    jmp SELF_TEST_AUDIO
SELF_TEST_MEMORY_RIGHT:
    lda #$0C
    sta SELF_TEST_NIBBLE
    bne SELF_TEST_MEMORY_ADVANCE    ; always
.endif

;; Fills the bar of the ROM's first half with a mark.
;; In: A = the mark
;; Uses: A, X, Y
SELF_TEST_FILL_ROM_1:
    ldx #SELF_TEST_ROM_1_RANGE - SELF_TEST_RANGES
    jsr SELF_TEST_FILL
    and #$FC                        ; a gap after it
    sta SELF_TEST_ROM_1_BAR+3
    rts

;; Fills the bar of the ROM's second half with a mark.
;; In: A = the mark
;; Uses: A, X, Y
SELF_TEST_FILL_ROM_2:
    ldx #SELF_TEST_ROM_2_RANGE - SELF_TEST_RANGES
    jsr SELF_TEST_FILL
    and #$FC
    sta SELF_TEST_ROM_2_BAR+3
    rts

.if VERSION = VERSION_800XE
;; Sets the mark of the block under test.
;; In: A = the mark, in both halves
;; Uses: A, X
SELF_TEST_SET_MARK:
    pha
    ldx SELF_TEST_MARK
    lda SELF_TEST_NIBBLE
    eor #$FF
    and SELF_TEST_RAM_BAR,x
    sta SELF_TEST_RAM_BAR,x
    pla
    and SELF_TEST_NIBBLE
    ora SELF_TEST_RAM_BAR,x
    sta SELF_TEST_RAM_BAR,x
    rts
.else
;; Sets the 1200XL's two lights, each on when its bit is 0.
;; In: A = PORTB_LED_1 and PORTB_LED_2, for each light that is off
;; Uses: A
SELF_TEST_SET_LIGHTS:
    sta SELF_TEST_LIGHTS_NEW
    lda PORTB
    and #~SELF_TEST_LIGHTS_OFF & $FF
    ora SELF_TEST_LIGHTS_NEW
    sta PORTB
    rts
.endif

;; Waits about a second.
;; Uses: X, Y
SELF_TEST_WAIT_SECOND:
    ldx #SELF_TEST_SECOND
    bne SELF_TEST_WAIT              ; always

;; Waits about 2.4 seconds.
;; Uses: X, Y
SELF_TEST_WAIT_LONG:
    ldx #SELF_TEST_LONG

;; Waits 255 scan lines, X times.
;; In: X = the count
;; Uses: X, Y
SELF_TEST_WAIT:
    ldy #$FF
SELF_TEST_WAIT_LINE:
    sty WSYNC
    dey
    bne SELF_TEST_WAIT_LINE
    dex
    bne SELF_TEST_WAIT
    rts

.if VERSION != VERSION_800XE
;; Sets the mark of the block under test.
;; In: A = the mark, in both halves
;; Uses: A, X
SELF_TEST_SET_MARK:
    pha
    ldx SELF_TEST_MARK
    lda SELF_TEST_NIBBLE
    eor #$FF
    and SELF_TEST_RAM_BAR,x
    sta SELF_TEST_RAM_BAR,x
    pla
    and SELF_TEST_NIBBLE
    ora SELF_TEST_RAM_BAR,x
    sta SELF_TEST_RAM_BAR,x
    rts
.endif

;; The tests' display list interrupt, above the line of help: colours it, goes back to the menu when HELP was pressed,
;; and in the keyboard test shows START, SELECT and OPTION in inverse video while they are up, with a tone while one is
;; held.
SELF_TEST_DLI:
    pha
    lda #SELF_TEST_HELP_COLOUR
    sta COLPF1
    lda COLOR4
    sta COLPF2
    lda #$00
    sta ATRACT
    lda HELPFG
    beq SELF_TEST_DLI_CONSOLE
    lda #$00
    sta HELPFG
.if VERSION != VERSION_800XE
    lda #SELF_TEST_LIGHTS_OFF
    jsr SELF_TEST_SET_LIGHTS
.endif
    cli
    jmp SELF_TEST_MENU
SELF_TEST_DLI_CONSOLE:
    lda SELF_TEST_KEYS_SHOWN
    beq SELF_TEST_DLI_DONE
    lda CONSOL
    and #CONSOL_START
    beq SELF_TEST_DLI_START
    lda #$B3                        ; S in inverse video
    bne SELF_TEST_DLI_SHOW_START    ; always
SELF_TEST_DLI_START:
    lda #$33                        ; S
SELF_TEST_DLI_SHOW_START:
    sta SELF_TEST_START_NAME
    lda CONSOL
    and #CONSOL_SELECT
    beq SELF_TEST_DLI_SELECT
    lda #$F3                        ; a small S in inverse video
    bne SELF_TEST_DLI_SHOW_SELECT   ; always
SELF_TEST_DLI_SELECT:
    lda #$73                        ; a small S
SELF_TEST_DLI_SHOW_SELECT:
    sta SELF_TEST_SELECT_NAME
    lda CONSOL
    and #CONSOL_OPTION
    beq SELF_TEST_DLI_OPTION
    lda #$AF                        ; O in inverse video
    bne SELF_TEST_DLI_SHOW_OPTION   ; always
SELF_TEST_DLI_OPTION:
    lda #$2F                        ; O
SELF_TEST_DLI_SHOW_OPTION:
    sta SELF_TEST_OPTION_NAME
    lda CONSOL
    and #CONSOL_START | CONSOL_SELECT | CONSOL_OPTION
    cmp #CONSOL_START | CONSOL_SELECT | CONSOL_OPTION
    beq SELF_TEST_DLI_QUIET
    lda #$64
    sta AUDF2
    lda #SIO_AUDC_NOISY
    bne SELF_TEST_DLI_VOLUME        ; always
SELF_TEST_DLI_QUIET:
    lda #$00
SELF_TEST_DLI_VOLUME:
    sta AUDC2
SELF_TEST_DLI_DONE:
    pla
    rti

.if VERSION != VERSION_800XE
;; The first pages of the blocks the memory test leaves alone: zero page and the stack's, the self-test's ROM's two, and
;; the screen's.
SELF_TEST_SKIPPED_BLOCKS:
    .byte $00
    .byte $50, $54
    .byte >SELF_TEST_SCREEN, >SELF_TEST_SCREEN, >SELF_TEST_SCREEN
SELF_TEST_SKIPPED_COUNT = * - SELF_TEST_SKIPPED_BLOCKS ;; the entries in <SELF_TEST_SKIPPED_BLOCKS>
.endif

;; The keyboard test: turns each key's name over, between normal and inverse video, while it is held, with a
;; tone, for ever.
;;
;; When all the tests run it presses the keys of <SELF_TEST_AUTOMATIC_KEYS> itself, then goes on to the memory test.
SELF_TEST_KEYBOARD:
    ldx #0
    stx SELF_TEST_KEY
    ldx #3
    jsr SELF_TEST_SET_COLOURS
    ldx #<SELF_TEST_KEYBOARD_LIST
    ldy #>SELF_TEST_KEYBOARD_LIST
    lda #$FF
    jsr SELF_TEST_SHOW_LIST
SELF_TEST_KEYBOARD_REDRAW:
    ldx #2
    jsr SELF_TEST_DRAW_TEXT
    ldx #7
    jsr SELF_TEST_DRAW_TEXT
    lda SELF_TEST_ALL
    beq SELF_TEST_KEYBOARD_WAIT
    ldx SELF_TEST_KEY
    lda SELF_TEST_AUTOMATIC_KEYS,x
    inc SELF_TEST_KEY
    ldx SELF_TEST_KEY
    cpx #SELF_TEST_AUTOMATIC_KEY_COUNT+1
    bne SELF_TEST_KEYBOARD_SHOW
    jsr SELF_TEST_WAIT_LONG
    jmp SELF_TEST_MEMORY
SELF_TEST_KEYBOARD_WAIT:
    lda CH
    cmp #KEY_NONE
    beq SELF_TEST_KEYBOARD_WAIT
    cmp #KEY_CONTROL_SHIFT
    bcs SELF_TEST_KEYBOARD_WAIT     ; CTRL and SHIFT together
.if VERSION != VERSION_800XE
    lda CH
.endif
SELF_TEST_KEYBOARD_SHOW:
    ldx #KEY_NONE
    stx CH
    pha
    and #KEY_CONTROL
    beq SELF_TEST_KEYBOARD_SHIFT
    ldx #8
    jsr SELF_TEST_DRAW_TEXT
SELF_TEST_KEYBOARD_SHIFT:
    pla
    pha
    and #KEY_SHIFT
    beq SELF_TEST_KEYBOARD_KEY
    ldx #5
    jsr SELF_TEST_DRAW_TEXT
    ldx #4
    jsr SELF_TEST_DRAW_TEXT
SELF_TEST_KEYBOARD_KEY:
    pla
    and #KEY_CODE_MASK
    cmp #KEY_CODE_SPACE
    beq SELF_TEST_KEYBOARD_SPACE
    cmp #KEY_CODE_TAB
    beq SELF_TEST_KEYBOARD_TAB
.if VERSION != VERSION_800XE
    cmp #KEY_CODE_BACK_SPACE
    beq SELF_TEST_KEYBOARD_BACK_SPACE
.endif
    cmp #KEY_CODE_RETURN
    beq SELF_TEST_KEYBOARD_RETURN
    tax                             ; any other key: find its name on the screen and turn its video over
    lda SELF_TEST_KEY_NAMES,x
    pha
    lda #<SELF_TEST_KEY_SEARCH
    sta SELF_TEST_KEY_POINTER
    lda #>SELF_TEST_KEY_SEARCH
    sta SELF_TEST_KEY_POINTER+1
    pla
    ldy #$FF
SELF_TEST_KEYBOARD_FIND:
    iny
    cmp (SELF_TEST_KEY_POINTER),y
    bne SELF_TEST_KEYBOARD_FIND
.if VERSION != VERSION_800XE
    lda (SELF_TEST_KEY_POINTER),y
.endif
    eor #DISPLAY_INVERSE
    sta (SELF_TEST_KEY_POINTER),y
SELF_TEST_KEYBOARD_SOUND:
    lda SELF_TEST_ALL
    beq SELF_TEST_KEYBOARD_HELD
    jsr SELF_TEST_KEY_TONE
    ldx #20
    jsr SELF_TEST_WAIT
    jsr SELF_TEST_SILENCE
    ldx #10
    jsr SELF_TEST_WAIT
    jmp SELF_TEST_KEYBOARD_REDRAW
SELF_TEST_KEYBOARD_HELD:
    jsr SELF_TEST_KEY_TONE
SELF_TEST_KEYBOARD_RELEASE:
    lda SKSTAT
    and #SKSTAT_KEY_DOWN
    beq SELF_TEST_KEYBOARD_RELEASE
    jsr SELF_TEST_SILENCE
    jmp SELF_TEST_KEYBOARD_REDRAW

.if VERSION != VERSION_800XE
;; Starts a pressed key's tone, on channel 1.
;; Uses: A
SELF_TEST_KEY_TONE:
    lda #$64
    sta AUDF1
    lda #SIO_AUDC_NOISY
    sta AUDC1
    rts

;; Turns all four channels off.
;; Uses: A
SELF_TEST_SILENCE:
    lda #$00
    sta AUDC1
    sta AUDC2
    sta AUDC3
    sta AUDC4
    rts
.endif
SELF_TEST_KEYBOARD_SPACE:
    ldx #3
    jsr SELF_TEST_DRAW_TEXT
.if VERSION = VERSION_800XE
    beq SELF_TEST_KEYBOARD_SOUND    ; always
.else
    jmp SELF_TEST_KEYBOARD_SOUND
SELF_TEST_KEYBOARD_BACK_SPACE:
    ldx #6
    jsr SELF_TEST_DRAW_TEXT
    jmp SELF_TEST_KEYBOARD_SOUND
.endif
SELF_TEST_KEYBOARD_TAB:
    lda #$7F                        ; TAB's arrow
    sta SELF_TEST_TAB_NAME
    sta SELF_TEST_TAB_NAME+1
    bne SELF_TEST_KEYBOARD_SOUND    ; always
SELF_TEST_KEYBOARD_RETURN:
    lda #$32                        ; RT
    sta SELF_TEST_RETURN_NAME
    lda #$34
    sta SELF_TEST_RETURN_NAME+1
    bne SELF_TEST_KEYBOARD_SOUND    ; always

;; The key codes the keyboard test presses by itself: "Copyright 1983 Atari" (1985 in revision 3), without the spaces,
;; or on the 1200XL and 600XL "Michael Colburn".
SELF_TEST_AUTOMATIC_KEYS:
.if (VERSION = VERSION_600XL) | OS_1200XL
    .byte KEY_SHIFT | $25, $0D, $12, $39, $3F, $2A, $00 ; Michael
    .byte $21                       ; the space bar
    .byte KEY_SHIFT | $12, $08, $00, $15, $0B, $28, $23 ; Colburn
.else
    .byte KEY_SHIFT | $12, $08, $0A, $2B, $28, $0D, $3D, $39, $2D ; Copyright
.if VERSION = VERSION_800XE
    .byte $1F, $30, $35, $1D        ; 1985
.else
    .byte $1F, $30, $35, $1A        ; 1983
.endif
    .byte KEY_SHIFT | $3F, $2D, $3F, $28, $0D ; Atari
.endif
SELF_TEST_AUTOMATIC_KEY_COUNT = * - SELF_TEST_AUTOMATIC_KEYS ;; the keys in <SELF_TEST_AUTOMATIC_KEYS>

.if VERSION = VERSION_800XE
;; Starts a pressed key's tone, on channel 1.
;; Uses: A
SELF_TEST_KEY_TONE:
    lda #$64
    sta AUDF1
    lda #SIO_AUDC_NOISY
    sta AUDC1
    rts

;; Turns all four channels off.
;; Uses: A
SELF_TEST_SILENCE:
    lda #$00
    sta AUDC1
    sta AUDC2
    sta AUDC3
    sta AUDC4
    rts
.endif

;; The audio-visual test: draws a staff with a clef, then plays six notes, drawing each as it sounds, on each of the
;; four voices in turn, for ever, or once when all the tests run.
;;
;; The notes are G, F, B flat, C, F and D; the fourth and fifth are half as long as the others.
SELF_TEST_AUDIO:
    ldx #2
    jsr SELF_TEST_SET_COLOURS
SELF_TEST_AUDIO_AGAIN:
    lda #0
    sta SELF_TEST_VOICE
SELF_TEST_AUDIO_VOICE:
    lda #0
    sta SELF_TEST_NOTE
    ldx #<SELF_TEST_AUDIO_LIST
    ldy #>SELF_TEST_AUDIO_LIST
    lda #$00
    jsr SELF_TEST_SHOW_LIST
    ldx #9
    jsr SELF_TEST_DRAW_TEXT
    lda SELF_TEST_VOICE
    lsr A
    clc
    adc #$11                        ; 1
    sta SELF_TEST_DIGIT
    ldx #SELF_TEST_ROW_SIZE-1
SELF_TEST_AUDIO_STAFF:
    lda #$FF
    sta SELF_TEST_STAFF,x
    sta SELF_TEST_STAFF + SELF_TEST_STAFF_GAP,x
    sta SELF_TEST_STAFF + SELF_TEST_STAFF_GAP * 2,x
    sta SELF_TEST_STAFF + SELF_TEST_STAFF_GAP * 3,x
    sta SELF_TEST_STAFF + SELF_TEST_STAFF_GAP * 4,x
    dex
    bpl SELF_TEST_AUDIO_STAFF
    lda #0
    sta SELF_TEST_CLEF_PLACE
    lda #SELF_TEST_CLEF_SHAPES - SELF_TEST_SHAPES
    sta SELF_TEST_CLEF_SHAPE
SELF_TEST_AUDIO_CLEF:
    ldx SELF_TEST_CLEF_PLACE
    lda SELF_TEST_CLEF_POSITIONS+1,x
    tay
    lda SELF_TEST_CLEF_POSITIONS,x
    tax
    lda SELF_TEST_CLEF_SHAPE
    jsr SELF_TEST_DRAW_SHAPE
    clc
    lda SELF_TEST_CLEF_SHAPE
    adc #SELF_TEST_SHAPE_SIZE
    sta SELF_TEST_CLEF_SHAPE
    inc SELF_TEST_CLEF_PLACE
    inc SELF_TEST_CLEF_PLACE
    lda SELF_TEST_CLEF_PLACE
    cmp #SELF_TEST_CLEF_PIECES * 2
    bne SELF_TEST_AUDIO_CLEF
    jsr SELF_TEST_WAIT_SECOND
.if VERSION = VERSION_800XE
    ldx #0
    stx SELF_TEST_STEP
SELF_TEST_AUDIO_STEP:
    lda SELF_TEST_STEP_NOTES,x
    pha
    lda SELF_TEST_STEP_SHAPES,x
    pha
    lda SELF_TEST_STEP_HIGH,x
    tay
    lda SELF_TEST_STEP_LOW,x
    tax
    pla
    jsr SELF_TEST_DRAW_SHAPE
    pla
    beq SELF_TEST_AUDIO_NEXT_STEP
    ldy SELF_TEST_VOICE
    sta AUDF1,y
    lda #SIO_AUDC_NOISY
    sta AUDC1,y
    ldx SELF_TEST_NOTE
    lda SELF_TEST_NOTE_LENGTHS,x
    tax
    jsr SELF_TEST_WAIT
    inc SELF_TEST_NOTE
    jsr SELF_TEST_SILENCE
SELF_TEST_AUDIO_NEXT_STEP:
    inc SELF_TEST_STEP
    ldx SELF_TEST_STEP
    cpx #SELF_TEST_STEP_COUNT
    bne SELF_TEST_AUDIO_STEP
.else
    ldx #$54                        ; G
    ldy #$31
    lda #SELF_TEST_NOTE_UP - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    lda #$51
    jsr SELF_TEST_PLAY_NOTE
    ldx #$86                        ; F
    ldy #$31
    lda #SELF_TEST_NOTE_UP - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    lda #$5B
    jsr SELF_TEST_PLAY_NOTE
    ldx #$F8                        ; B flat
    ldy #$30
    lda #SELF_TEST_HEAD - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    ldx #$C7
    ldy #$30
    lda #SELF_TEST_FLAT - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    ldx #$48
    ldy #$32
    lda #SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    lda #$44
    jsr SELF_TEST_PLAY_NOTE
    ldx #$CA                        ; C, half as long
    ldy #$30
    lda #SELF_TEST_HEAD - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    ldx #$1A
    ldy #$32
    lda #SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    ldx #$CA
    ldy #$31
    lda #SELF_TEST_TAIL - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    lda #$3C
    jsr SELF_TEST_PLAY_NOTE
    ldx #$3C                        ; F, half as long
    ldy #$30
    lda #SELF_TEST_HEAD - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    ldx #$8C
    ldy #$31
    lda #SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    ldx #$3C
    ldy #$31
    lda #SELF_TEST_TAIL - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    lda #$2D
    jsr SELF_TEST_PLAY_NOTE
    ldx #$9E                        ; D
    ldy #$30
    lda #SELF_TEST_HEAD - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    ldx #$EE
    ldy #$31
    lda #SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES
    jsr SELF_TEST_DRAW_SHAPE
    lda #$35
    jsr SELF_TEST_PLAY_NOTE
.endif
    jsr SELF_TEST_WAIT_LONG
    inc SELF_TEST_VOICE
    inc SELF_TEST_VOICE
    lda SELF_TEST_VOICE
    cmp #4 * 2
    bne SELF_TEST_AUDIO_NEXT
    lda SELF_TEST_ALL
    bne SELF_TEST_AUDIO_DONE
    jmp SELF_TEST_AUDIO_AGAIN
SELF_TEST_AUDIO_NEXT:
    jmp SELF_TEST_AUDIO_VOICE
SELF_TEST_AUDIO_DONE:
    jsr SELF_TEST_WAIT_LONG
    jmp SELF_TEST_KEYBOARD

.if VERSION = VERSION_800XE
;; The notes the audio-visual test plays, a step for each shape it draws: the note's divider, to play when the shape is
;; drawn, or 0 to go on to the next shape.
;; See: <SELF_TEST_STEP_SHAPES>, <SELF_TEST_STEP_LOW>, <SELF_TEST_STEP_HIGH>
SELF_TEST_STEP_NOTES:
    .byte $51                       ; G
    .byte $5B                       ; F
    .byte 0, 0, $44                 ; B flat
    .byte 0, 0, $3C                 ; C, half as long
    .byte 0, 0, $2D                 ; F, half as long
    .byte 0, $35                    ; D
SELF_TEST_STEP_COUNT = * - SELF_TEST_STEP_NOTES ;; the steps in <SELF_TEST_STEP_NOTES>

;; The shape each of <SELF_TEST_STEP_NOTES>'s steps draws.
SELF_TEST_STEP_SHAPES:
    .byte SELF_TEST_NOTE_UP - SELF_TEST_SHAPES
    .byte SELF_TEST_NOTE_UP - SELF_TEST_SHAPES
    .byte SELF_TEST_HEAD - SELF_TEST_SHAPES
    .byte SELF_TEST_FLAT - SELF_TEST_SHAPES
    .byte SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES
    .byte SELF_TEST_HEAD - SELF_TEST_SHAPES
    .byte SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES
    .byte SELF_TEST_TAIL - SELF_TEST_SHAPES
    .byte SELF_TEST_HEAD - SELF_TEST_SHAPES
    .byte SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES
    .byte SELF_TEST_TAIL - SELF_TEST_SHAPES
    .byte SELF_TEST_HEAD - SELF_TEST_SHAPES
    .byte SELF_TEST_STEM_DOWN - SELF_TEST_SHAPES

;; Where each step's shape goes, the address's low byte.
SELF_TEST_STEP_LOW:
    .byte $54, $86, $F8, $C7, $48, $CA, $1A, $CA, $3C, $8C, $3C, $9E, $EE

;; Where each step's shape goes, the address's high byte.
SELF_TEST_STEP_HIGH:
    .byte $31, $31, $30, $30, $32, $30, $32, $31, $30, $31, $31, $30, $31
.else
;; Plays a note on the voice under test, for as long as <SELF_TEST_NOTE_LENGTHS> says.
;; In: A = the note's divider
;; Uses: A, X, Y
SELF_TEST_PLAY_NOTE:
    ldy SELF_TEST_VOICE
    sta AUDF1,y
    lda #SIO_AUDC_NOISY
    sta AUDC1,y
    ldx SELF_TEST_NOTE
    lda SELF_TEST_NOTE_LENGTHS,x
    tax
    jsr SELF_TEST_WAIT
    inc SELF_TEST_NOTE
    jsr SELF_TEST_SILENCE
    rts
.endif

;; Draws a shape over what is on the screen: its first byte sixteen times, down the screen, then its other five below.
;;
;; The first byte is a note's stem or the clef's upright, or a blank to leave the rows as they are.
;; In: A = the shape's offset in <SELF_TEST_SHAPES>, X, Y = where it goes, low byte and high byte
;; Uses: A, X, Y
SELF_TEST_DRAW_SHAPE:
    stx SELF_TEST_DOTS
    sty SELF_TEST_DOTS+1
    tax
    ldy #0
    lda #16
    sta SELF_TEST_REPEATS
    lda #SELF_TEST_SHAPE_SIZE
    sta SELF_TEST_ROWS
SELF_TEST_DRAW_SHAPE_ROW:
    lda SELF_TEST_SHAPES,x
    ora (SELF_TEST_DOTS),y
    sta (SELF_TEST_DOTS),y
.if VERSION = VERSION_800XE
    clc
    lda SELF_TEST_DOTS
    adc #SELF_TEST_ROW_SIZE
    sta SELF_TEST_DOTS
    bcc SELF_TEST_DRAW_SHAPE_REPEAT
    inc SELF_TEST_DOTS+1
SELF_TEST_DRAW_SHAPE_REPEAT:
.else
    jsr SELF_TEST_NEXT_ROW
.endif
    dec SELF_TEST_REPEATS
    bne SELF_TEST_DRAW_SHAPE_ROW
    inc SELF_TEST_REPEATS
    inx
    dec SELF_TEST_ROWS
    bne SELF_TEST_DRAW_SHAPE_ROW
    rts

.if VERSION != VERSION_800XE
;; Moves SELF_TEST_DOTS down a row.
;; Uses: A
SELF_TEST_NEXT_ROW:
    clc
    lda SELF_TEST_DOTS
    adc #SELF_TEST_ROW_SIZE
    sta SELF_TEST_DOTS
    bcc SELF_TEST_NEXT_ROW_DONE
    inc SELF_TEST_DOTS+1
SELF_TEST_NEXT_ROW_DONE:
    rts
.endif

;; The six notes' lengths, for <SELF_TEST_WAIT>.
SELF_TEST_NOTE_LENGTHS:
    .byte 32, 32, 32, 16, 16, 32

SELF_TEST_SHAPE_SIZE = 6            ;; the bytes in a shape

;; The shapes, six bytes each, for <SELF_TEST_DRAW_SHAPE>. This first one is a note with its stem up.
SELF_TEST_SHAPES:
SELF_TEST_NOTE_UP:
    .byte %00000001
    .byte %00011111
    .byte %00111111
    .byte %01111111
    .byte %00111110
    .byte %00011100

;; The tail of a note half as long, at the foot of its stem.
SELF_TEST_TAIL:
    .byte %00000000
    .byte %01000001
    .byte %01000010
    .byte %01001100
    .byte %01110000
    .byte %01000000

;; The clef, in ten pieces, which <SELF_TEST_CLEF_POSITIONS> places.
SELF_TEST_CLEF_SHAPES:
    .byte $00, $01, $02, $04, $08, $10
    .byte $00, $43, $44, $48, $48, $48
    .byte $00, $44, $22, $10, $08, $07
    .byte $00, $04, $08, $05, $02, $00
    .byte $00, $30, $48, $88, $84, $84
    .byte $00, $88, $88, $90, $A0, $C0
    .byte $00, $F0, $88, $84, $82, $82
    .byte $00, $82, $82, $84, $88, $F0
    .byte $00, $00, $00, $00, $00, $80
    .byte $80, $80, $80, $80, $80, $80

;; The head of a note with its stem down.
SELF_TEST_HEAD:
    .byte %00000000
    .byte %00011100
    .byte %00111110
    .byte %01111111
    .byte %01111110
    .byte %01111100

;; The stem of a note, down from its head.
SELF_TEST_STEM_DOWN:
    .byte %01000000
    .byte $00, $00, $00, $00, $00

;; The flat sign.
SELF_TEST_FLAT:
    .byte %00000000
    .byte %00000100
    .byte %00000100
    .byte %00000110
    .byte %00000101
    .byte %00000110

;; Where each of the clef's pieces goes on the screen.
SELF_TEST_CLEF_POSITIONS:
    .word $30C1, $3121, $3181, $31F1, $3002, $3062, $3122, $3182, $30C2, $31C2
SELF_TEST_CLEF_PIECES = (* - SELF_TEST_CLEF_POSITIONS) / 2 ;; the pieces in <SELF_TEST_CLEF_POSITIONS>

;; Fills a range of the screen with a byte.
;; In: A = the byte, X = the range's offset in <SELF_TEST_RANGES>
;; Out: Y = 0
;; Keeps: A, X
SELF_TEST_FILL:
    pha
    lda SELF_TEST_RANGES,x
    sta SELF_TEST_FILL_POINTER
    lda SELF_TEST_RANGES+1,x
    sta SELF_TEST_FILL_POINTER+1
    lda SELF_TEST_RANGES+2,x
    sta SELF_TEST_FILL_END
    lda SELF_TEST_RANGES+3,x
    sta SELF_TEST_FILL_END+1
    ldy #0
SELF_TEST_FILL_LOOP:
    pla
    sta (SELF_TEST_FILL_POINTER),y
    inc SELF_TEST_FILL_POINTER
    bne SELF_TEST_FILL_TEST
    inc SELF_TEST_FILL_POINTER+1
SELF_TEST_FILL_TEST:
    pha
    lda SELF_TEST_FILL_POINTER
    cmp SELF_TEST_FILL_END
    bne SELF_TEST_FILL_LOOP
    lda SELF_TEST_FILL_POINTER+1
    cmp SELF_TEST_FILL_END+1
    bne SELF_TEST_FILL_LOOP
    pla
    rts

;; Draws a text at its place on the screen.
;; In: X = the text's number
;; Uses: A, X, Y
;; See: <SELF_TEST_TEXT_OFFSETS>
SELF_TEST_DRAW_TEXT:
    lda SELF_TEST_TEXT_OFFSETS,x
    tay
    lda SELF_TEST_TEXT_LENGTHS,x
    sta SELF_TEST_FILL_POINTER
    lda SELF_TEST_TEXT_POSITIONS,x
    tax
SELF_TEST_DRAW_TEXT_LOOP:
    lda SELF_TEST_TEXT,y
    sta SELF_TEST_SCREEN,x
    iny
    inx
    dec SELF_TEST_FILL_POINTER
    bne SELF_TEST_DRAW_TEXT_LOOP
    rts

;; Sets a screen's colours.
;; In: X = the screen: 0 the menu, 1 the memory test, 2 the audio-visual test, 3 the keyboard test
;; Uses: A
;; Keeps: X, Y
SELF_TEST_SET_COLOURS:
    lda SELF_TEST_COLOUR_0,x
    sta COLOR0
    lda SELF_TEST_COLOUR_1,x
    sta COLOR1
    lda SELF_TEST_COLOUR_2,x
    sta COLOR2
    lda SELF_TEST_COLOUR_4,x
    sta COLOR4
    rts

;; COLOR0 for each of <SELF_TEST_SET_COLOURS>'s screens.
SELF_TEST_COLOUR_0:
    .byte $2C, $0C, $2A, $18

;; COLOR1 for each screen.
SELF_TEST_COLOUR_1:
    .byte $0F, $32, $0C, $0E

;; COLOR2 for each screen.
SELF_TEST_COLOUR_2:
    .byte $D2, $D6, $00, $B4

;; COLOR4, the background, for each screen.
SELF_TEST_COLOUR_4:
    .byte $D2, $A0, $30, $B4

    SCREEN_CODES

;; Each key's name on the screen, by its key code, 0 for a code no key gives. RETURN's, TAB's and HELP's are never
;; looked up, nor is BACK S's, but as DELETE in revision 3.
SELF_TEST_KEY_NAMES:
    .byte "LJ;", $91, $92, "K+*"    ; $00: F1 and F2
    .byte "O PUr", "I-="            ; $08: RETURN
    .byte "VhC", $93, $94, "BXZ"    ; $10: HELP, F3 and F4
    .byte "4 36", $5B, "521"        ; $18: ESC
.if VERSION = VERSION_800XE
    .byte ", .N M/", $48            ; $20: the space bar has none; the inverse video key
.else
    .byte ", .N M/a"                ; $20: the space bar has none; the Atari key
.endif
    .byte "R EY", $FF, "TWQ"        ; $28: TAB
.if VERSION = VERSION_800XE
    .byte "9 07d8<>"                ; $30: DELETE
.else
    .byte "9 07b8<>"                ; $30: BACK S
.endif
    .byte "FHD cGSA"                ; $38: CAPS

    ASCII_CODES

;; The ranges <SELF_TEST_FILL> fills, each a first byte and the byte after the last. This first is the screen.
SELF_TEST_RANGES:
SELF_TEST_SCREEN_RANGE:
.if VERSION = VERSION_800XE
    .word SELF_TEST_SCREEN, $3EEF
.else
    .word SELF_TEST_SCREEN, $3EFF
.endif

;; The bar of the ROM's first half.
SELF_TEST_ROM_1_RANGE:
    .word SELF_TEST_ROM_1_BAR, SELF_TEST_ROM_1_BAR + 4

;; The bar of the ROM's second half.
SELF_TEST_ROM_2_RANGE:
    .word SELF_TEST_ROM_2_BAR, SELF_TEST_ROM_2_BAR + 4

;; The line above and below the menu's choices.
SELF_TEST_RULE_RANGE:
    .word SELF_TEST_SCREEN, SELF_TEST_SCREEN + $20

.if VERSION != VERSION_800XE
.include "SelfTestTextPlaces.asm"
.endif
.if (VERSION = VERSION_600XL) | OS_1200XL
    .byte $00, $00, $00             ; unused
.elseif VERSION = VERSION_800XE
    .res 14, $00                    ; unused
.endif
    .assert * = $5800, "The self-test fills $5000-$57FF."
    .logicalorg
