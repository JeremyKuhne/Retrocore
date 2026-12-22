;; DUP.SYS: THE MENU
;;
;; DUP.SYS is DOS's menu and its options' code. DOS loads it at DUP_BEGIN when it is asked for, and its resident part
;; (Resident.asm) stays in memory after it. An option is a prompt's address, then the code that runs once the prompt is
;; shown, which goes back to <MENU> unless it runs a program or loads DUP.SYS again.

;; The first byte of DUP.SYS in memory; the name isn't used.
DUP_BEGIN:
    .byte "E:", EOL

;; The menu.
MENU_TEXT:
    .byte CLEAR_SCREEN
    .byte "DISK OPERATING SYSTEM II VERSION 2.0S", EOL
    .byte "COPYRIGHT 1980 ATARI", EOL, EOL
    .byte "A. DISK DIRECTORY I. FORMAT DISK", EOL
    .byte "B. RUN CARTRIDGE  J. DUPLICATE DISK", EOL
    .byte "C. COPY FILE      K. BINARY SAVE", EOL
    .byte "D. DELETE FILE(S) L. BINARY LOAD", EOL
    .byte "E. RENAME FILE    M. RUN AT ADDRESS", EOL
    .byte "F. LOCK FILE      N. CREATE MEM.SAV", EOL
    .byte "G. UNLOCK FILE    O. DUPLICATE FILE", EOL
    .byte "H. WRITE DOS FILES", EOL
    .byte CURSOR_DOWN, CURSOR_DOWN, CURSOR_DOWN, CURSOR_DOWN, CURSOR_DOWN

;; The options, A to O, each the address of a prompt's address with the option's code after it.
OPTION_TABLE:
    .word DIRECTORY_OPTION, CARTRIDGE_OPTION, COPY_OPTION, DELETE_OPTION, RENAME_OPTION
    .word LOCK_OPTION, UNLOCK_OPTION, WRITE_DOS_OPTION, FORMAT_OPTION, DUPLICATE_DISK_OPTION
    .word SAVE_OPTION, LOAD_OPTION, RUN_OPTION, MEMSAV_OPTION, DUPLICATE_FILE_OPTION

;; Starts DUP.SYS: sets the screen editor up, and goes on to the menu.
DUP_START:
    ldx #$FF
    cld                             ; what a program left may be decimal
    stx BRKKEY                      ; no BREAK pending
    inx
    stx LOAD_FLAGS
    lda #2
    sta LMARGN
    lda #SCREEN_COLUMNS-1
    sta RMARGN
    lda POKMSK
    ora #IRQ_BREAK
    sta POKMSK
    sta IRQEN
    jsr OPEN_EDITOR
    lda #OPTION_COUNT
    sta OPTION_LIMIT
    lda #<OPTION_TABLE
    sta DSKFMS
    lda #>OPTION_TABLE
    sta DSKFMS+1

;; Clears the screen and shows the menu.
DRAW_MENU:
    lda #<MENU_TEXT
    sta ICBAL
    lda #>MENU_TEXT
    sta ICBAH
    lda #<(OPTION_TABLE-MENU_TEXT)
    sta ICBLL
    lda #>(OPTION_TABLE-MENU_TEXT)
    sta ICBLH
    jsr PUT_TEXT

;; Asks for an option and goes to its code. Most options, and BREAK and errors in them, come back here, with whatever
;; they left on the stack.
MENU:
    ldx #$FF
    txs
    inx
    stx COPY_FLAGS
    lda #<SELECT_ITEM_TEXT
    ldx #>SELECT_ITEM_TEXT
    jsr PRINT_TEXT
    lda #SHFLOK_CAPS                ; upper case
    sta SHFLOK
    jsr READ_ANSWER
    cmp #EOL
    beq DRAW_MENU
    sec
    sbc #'A'
    bmi MENU_NO_SUCH_ITEM
    cmp OPTION_LIMIT
    bpl MENU_NO_SUCH_ITEM
    asl a
    tay
    lda (DSKFMS),y                  ; (DSKFMS) is <OPTION_TABLE>
    iny
    sta DSKUTL
    lda (DSKFMS),y
    sta DSKUTL+1

    ; Show the option's prompt, whose address is before its code.
    ldy #1
    lda (DSKUTL),y
    tax
    dey
    lda (DSKUTL),y
    jsr PRINT_MESSAGE
    jsr MAKE_ROOM

    ; The code comes after that address.
    lda DSKUTL
    clc
    adc #2
    sta DSKUTL
    lda DSKUTL+1
    adc #0
    sta DSKUTL+1
    jmp (DSKUTL)
MENU_NO_SUCH_ITEM:
    lda #<NO_SUCH_ITEM_TEXT
    ldx #>NO_SUCH_ITEM_TEXT
    jsr PRINT_MESSAGE
    jmp MENU

;; The message for a letter that isn't an option's.
NO_SUCH_ITEM_TEXT:
    .byte "NO SUCH ITEM", EOL

;; What the menu asks.
SELECT_ITEM_TEXT:
    .byte "SELECT ITEM OR "
    .hiascii "RETURN"
    .byte " FOR MENU", EOL
