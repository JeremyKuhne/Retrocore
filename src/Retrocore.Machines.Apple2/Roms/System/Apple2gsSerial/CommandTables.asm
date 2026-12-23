; retrocore: style=strict
;; The commands' tables ($4E63-$4EA0), and the ports' channels of the serial chip.

;; Gives the low byte of a command's routine, less 1 for the rts that goes to it.
.macro Command routine
    .assert >(routine - 1) = >(SetNumberedMode - 1), "The commands' routines must be in one page."
    .byte <(routine - 1)
.endmacro

;; Gives a letter of a command, without bit 7.
.macro Letter character
    .byte character & ASCII_BITS
.endmacro

;; The routines of <OneLetterCommands>.
CommandRoutines:
    Command SetNumberedMode::SetMode
    Command SetNumberedMode::SetMode
    Command SetNumberedMode::SetMode
    Command SetNumberedMode
    Command SetNumberedMode
    Command SetBaud
    Command SetDataFormat
    Command SetParity
    Command ChangeTerminalMode
    Command ResetCommand
    Command SendBreak
    Command ChangeTerminalMode::Start
    Command IgnoreCommands

;; What stays of <LineModes>: for I, K, L, N and the return, then for X, F, M and E, each with E and with D.
ModeMasks:
    .byte <~LINE_ECHO, <~LINE_FEED, <~LINE_FEED, <~LINE_ECHO, %11111111
    .byte <~LINE_XON, <~LINE_XON
    .byte <~LINE_NO_KEYBOARD, <~LINE_NO_KEYBOARD
    .byte <~LINE_KEEP_LINE_FEEDS, <~LINE_KEEP_LINE_FEEDS
    .byte <~LINE_ECHO, <~LINE_ECHO

;; What is set in <LineModes>, in the order of <ModeMasks>.
ModeBits:
    .byte LINE_ECHO, 0, LINE_FEED, 0, 0
    .byte LINE_XON, 0
    .byte 0, LINE_NO_KEYBOARD
    .byte 0, LINE_KEEP_LINE_FEEDS
    .byte LINE_ECHO, 0

;; The commands of one letter: I echoes, K sends no line feeds, L sends them, N and the return take the line's length,
;; B the baud rate, D the data's format, P the parity, Q ends terminal mode, R resets, S sends a break, T starts
;; terminal mode, and Z ends commands.
OneLetterCommands:
    Letter 'I'
    Letter 'K'
    Letter 'L'
    Letter 'N'
    .byte Ascii::CR
    Letter 'B'
    Letter 'D'
    Letter 'P'
    Letter 'Q'
    Letter 'R'
    Letter 'S'
    Letter 'T'
    Letter 'Z'

;; The letters that E or D follows: L line feeds, X XON and XOFF, F the keyboard, M leaving line feeds out, E echo, B
;; buffers, C ending lines, and A tabs.
TwoLetterCommands:
    Letter 'L'
    Letter 'X'
    Letter 'F'
    Letter 'M'
    Letter 'E'
    Letter 'B'
    Letter 'C'
    Letter 'A'

;; Y for each port: its channel of the serial chip.
PortChips:
    .byte CHIP_A, CHIP_B
