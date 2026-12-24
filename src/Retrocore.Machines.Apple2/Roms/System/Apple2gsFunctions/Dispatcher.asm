; retrocore: style=strict
;; The dispatcher of the firmware's functions, $9F88-$A05C: it finds the function that <Apple2gsMonitor:CallFirmware>
;; is given the number of, and runs it.

; The first number with an entry for the 80-column firmware.

;; The first function that has two routines, one for each of the dispatcher's text tables.
FIRST_TEXT_PAIR = FIRMWARE_HOME

;; The bits of <EightyColumns::Mode> that must be clear for the 80-column firmware's routines: Pascal's, its hidden
;; cursor and inverse text, Pascal 1.0's, and bit 6. All are set while the firmware is off.
MODE_NOT_BASIC = MODE_PASCAL | $40 | MODE_CURSOR_OFF | MODE_INVERSE | MODE_PASCAL10

;; Runs the firmware function whose number is in Y, with the ROM at $C100-$CFFF switched in for it.
;;
;; <Apple2gsMonitor:CallFirmware> calls it far, in native mode at the fast speed, with the speed it puts back and A on
;; the stack. The function is reached by an rts, and its own rts goes to <ReturnFromFunction>. It gets the A and X the
;; caller had, and X in Y too: the function's number is lost.
;;
;; Numbers below $80 are the text screen's. Of them, <FIRST_TEXT_PAIR> and up run the 80-column firmware's routine while
;; none of <MODE_NOT_BASIC> is set, with its cursor brought up to date first; else they run the 40-column one.
;; In: Y = the function's number, the stack = the caller's A, the speed and the far return address
.proc DispatchFunction
.if ROM_VERSION = 0
    .assert * = $9F62, "DispatchFunction must stay at $9F62, where the Monitor calls it."
.elseif ROM_VERSION = 1
    .assert * = $9F88, "DispatchFunction must stay at $9F88, where the Monitor calls it."
.endif
    lda InternalCxRomState
    pha
    sta InternalCxRomOn
    pea ReturnFromFunction - 1
    tya
    bmi Commands
    php
    cmp #FIRST_TEXT_PAIR
    bcs EitherWidth
    asl a
    plp
    bra FromTextTable

    ;; One of the pairs: which table, by the 80-column firmware's mode.
    EitherWidth:
    plp
    lda EightyColumns::Mode
    and #MODE_NOT_BASIC
    php
    tya
    asl a
    plp
    bne FromTextTable
    clc
    adc #<(TextFunctions80 - TextFunctions - FIRST_TEXT_PAIR * 2)
    pha
    jsr SyncCursor
    jsr LineBase
    pla

    ;; Pushes the entry at offset A from <TextFunctions>.
    FromTextTable:
    txy
    tax
    lda l:FIRMWARE_BANK + TextFunctions + 1,x
    pha
    lda l:FIRMWARE_BANK + TextFunctions,x

    ;; Pushes the address's low byte, takes the caller's A from the stack, and goes to the function.
    Run:
    pha
    tyx
    lda STACKED_A,s
    rts

    ;; Functions $80 and up: the number's bit 7 is lost as it is doubled.
    Commands:
    php
    asl a
    plp
    txy
    tax
    lda l:FIRMWARE_BANK + CommandFunctions + 1,x
    pha
    lda l:FIRMWARE_BANK + CommandFunctions,x
    bra Run
.endproc

;; Where <DispatchFunction> finds the A that <Apple2gsMonitor:CallFirmware> pushed: under the function's address, the
;; return to <ReturnFromFunction>, the ROM's state, the far return address and the speed.
STACKED_A = 10

;; The text screen's functions, $00 and up, less one for the rts that goes to them; with 40 columns' routine for the
;; ones that have two.
TextFunctions:
    .word TextOutput - 1, EscapeKey - 1, ScreenLineAddress - 1, WaitForKeyOnScreen - 1
    .word SetTextLine - 1, HomeWindow - 1, ScrollWindow - 1, ClearLineRest - 1
    .word ClearLineFromColumn - 1, ResetTextState - 1, ClearWindowRest - 1, FlashCursor - 1
    .word SetWindow40 - 1, ReadUnderCursor - 1, FinishHook - 1

;; Where every function returns: keeps its A for <Apple2gsMonitor:CallFirmware> to pull, puts back whether slots or the
;; built-in ROM show at $C100-$CFFF, and returns far.
;; In: A = what the function returns
.proc ReturnFromFunction
    sta 6,s
    pla
    bmi Done
    sta InternalCxRomOff

    ;; Returns to <Apple2gsMonitor:CallFirmware>.
    Done:
    rtl

    ; Unused.
    .byte $00
.endproc

;; The routines of functions <FIRST_TEXT_PAIR> to $0E while the 80-column firmware is on for BASIC.
TextFunctions80:
    .word HomeWindow80 - 1, ScrollUp80 - 1, ClearLineRest80 - 1, ClearLineFromColumn80 - 1
    .word ResetTextState - 1, ClearWindowRest80 - 1, ShowCursor40 - 1, SetWindow80 - 1
    .word ReadUnderCursor - 1, FinishHook80 - 1

;; The Monitor's commands and the rest, functions $80 and up.
CommandFunctions:
.if ROM_VERSION = 3
    .word StartExamine - 1, StartFind - 1, MoveMemory - 1, StartVerify - 1
.else
    .word ExamineMemory - 1, FindPattern - 1, MoveMemory - 1, VerifyMemory - 1
.endif
    .word AssembleLine - 1, StoreNumber - 1, Trace - 1, Step - 1
    .word Resume - 1, SetValue - 1, ListInstructions - 1, StartPattern - 1
    .word FillMemory - 1, StoreText - 1, Go - 1, Execute - 1
.if ROM_VERSION = 0
    .word CallTool - 1, ResetDevices - 1, ShowRegisters - 1, ShowBreak - 1
.else
    .word CallTool - 1, SetNativeMode - 1, InstallAccessories - 1, ShowBreak - 1
.endif
    .word ReadCommandNumber - 1, ReadPaddle - 1, ResetRegisters - 1, PrintPcAndDecode - 1
    .word NoStartupDevice - 1, PrintInstruction - 1, GetLength - 1, CursorLeft - 1
    .word CursorToLineEnd - 1, PowerUp - 1, RingBell - 1, GetLength6502 - 1
.if ROM_VERSION = 0
    .word BellTone - 1, Calculate - 1, TurnOn80 - 1
.else
    .word BellTone - 1, Calculate - 1, TurnOn80 - 1, ResetDevices - 1
    .word ShowCopyright - 1, ShowRegisters - 1
.endif
.if ROM_VERSION = 3
    .word ToggleAlternateMode - 1, ShadowTextPage2 - 1, ShowName - 1, ShowTextScreen - 1
    .word ToggleScreen - 1
.endif

; The tables end at the Monitor's last function numbers. The 10 bytes of ReturnFromFunction are between the first two.
.if ROM_VERSION = 0
.assert (* - CommandFunctions) / 2 = FIRMWARE_TURN_ON_80 + 1 - FIRMWARE_EXAMINE, "Each command has an entry."
.elseif ROM_VERSION = 3
.assert (* - CommandFunctions) / 2 = FIRMWARE_TOGGLE_TEXT + 1 - FIRMWARE_EXAMINE, "Each command has an entry."
.else
.assert (* - CommandFunctions) / 2 = FIRMWARE_SHOW_REGISTERS + 1 - FIRMWARE_EXAMINE, "Each command has an entry."
.endif
.assert (TextFunctions80 - TextFunctions - 10) / 2 = FIRMWARE_SET_HOOK + 1, "Each text function has an entry."
