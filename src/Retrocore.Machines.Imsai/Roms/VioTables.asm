; retrocore: style=strict
;; The VIOROM's tables of control codes and escape sequences, for Viorom.asm.

; The tables themselves.
.scope Tables continued

;; An entry of a table.
;; Parameters:
;;   code = the code
;;   routine = the routine
.macro Entry code, routine
    .byte code
    .word routine
.endmacro

;; The control codes, and <RUBOUT>.
;; Also: CTRTBL (VIOFM77)
ControlCodes:
    Entry RETURN, Controls::Return
    Entry LINE_FEED, Controls::LineFeed
    Entry ('K' - '@'), Controls::Up
    Entry ('L' - '@'), Controls::Forward
    Entry ('H' - '@'), Controls::Back
    Entry ('^' - '@'), Controls::Home
    Entry ('Z' - '@'), Controls::EraseScreen
    Entry ('U' - '@'), Controls::EraseField
    Entry ('V' - '@'), Controls::ToggleReversing
    Entry ('I' - '@'), Controls::Tab
    Entry RUBOUT, Controls::DeleteCharacter
    Entry ('T' - '@'), Controls::ToggleInserting
    Entry ('D' - '@'), Controls::DeleteLine
    Entry ('E' - '@'), Controls::InsertLine
    Entry ('P' - '@'), Controls::ToggleProtection
    .byte 0

;; The characters after ESC, ANDed with <CAPITAL_MASK>, which makes = a control code.
;; Also: ESCTBL (VIOFM77)
EscapeSequences:
    Entry '=' & CAPITAL_MASK, Controls::Place
    Entry 'I', Controls::ToggleTab
    Entry ('I' - '@'), Controls::ClearTabs
    Entry 'T', Controls::AsciiText
    Entry 'E', Controls::ExtendedText
    Entry 'G', Controls::Graphics
    Entry 'S', Controls::ToggleScroll
    Entry 'U', Controls::ToggleLowercase
    Entry 'V', Controls::ToggleScreen
    Entry 'L', Controls::ToggleLines
    Entry 'C', Controls::ToggleColumns
    .byte 0

.endscope
