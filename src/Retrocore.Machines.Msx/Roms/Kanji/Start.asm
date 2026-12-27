; retrocore: style=strict

;; THE ROM'S HEADER, THE HOOKS AND THE EXTENDED BIOS ($4000-$41AA)
;;
;; The driver's screen, keyboard and printer are off until the first `CALL KANJI`. After that, a program can set a kanji
;; mode as well, through the extended BIOS. The driver then puts calls to itself in the hooks of the BIOS that the
;; console, the editor, the printer, `WIDTH` and `SCREEN` go through, and `CALL ANK` takes them out again.

;; The header that the BIOS finds a ROM by, with a routine for `CALL` statements only.
CartridgeHeader:
    .byte "AB"
    .word 0                             ; INIT: nothing to do at the start
    .word StatementHandler              ; STATEMENT
    .word 0, 0                          ; DEVICE, TEXT
    .res 6, $00
    .res 16, $00

;; A mark that says there is a converter of single kanji in the ROM, with its version.
ConverterMark:
    .byte "TANKAN  02IED   "

;; Makes hooks call this ROM: `RST $30`, the slot, the address and `RET`, five bytes each.
;; In:    HL = a table of the hooks, each followed by its routine's address, that ends with a 0 word
;; Out:   HL = the address after the table
.proc InstallHooks
    PUSH HL
    CALL GetThisSlot
    LD C,A
    POP HL
    NextHook:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    RET Z
    LD A,$F7                            ; the code of `RST $30`
    LD [DE],A
    INC DE
    LD A,C
    LD [DE],A
    INC DE
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    LD A,$C9
    LD [DE],A
    JR NextHook
.endproc

;; Fills hooks with `RET`, so that the BIOS does its own work again. What was in a hook before <InstallHooks> is lost.
;; In:    HL = a table as for <InstallHooks>
;; Out:   HL = the address after the table
.proc RemoveHooks
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    RET Z
    LD A,$C9                            ; the code of `RET`
    LD [DE],A
    INC DE
    LD [DE],A
    INC DE
    LD [DE],A
    INC DE
    LD [DE],A
    INC DE
    LD [DE],A

    ; The routine's address isn't needed.
    INC HL
    INC HL
    JR RemoveHooks
.endproc

;; The hooks of the BIOS and BASIC that the driver takes over, and its routine for each.
HookTable:
    .word HookTextScreen, TextScreenHandler
    .word HookCharacterOut, CharacterOutHandler
    .word HookShowCursor, ShowCursorHandler
    .word HookHideCursor, HideCursorHandler
    .word HookHideFunctionKeys, HideKeysHandler
    .word HookShowFunctionKeys, ShowKeysHandler
    .word HookProgramLine, ProgramLineHandler
    .word HookInputLine, InputLineHandler
    .word HookPrinterOut, PrinterHandler
    .word HookCharacterIn, CharacterInHandler
    .word HookWidthStatement, WidthHandler
    .word HookScreenStatement, ScreenHandler
    .word 0

;; Finds the eight bytes of <SlotWork> that belong to the slot this ROM is in, which the driver keeps its state in
;; (<DRIVER_MODE> and what follows it).
;; Out:   IX = the first of them
;; Keeps: AF, BC, DE, HL
.proc GetDriverWork
    PUSH HL
    PUSH BC
    PUSH AF

    ; The primary slot in page 1.
    IN A,[SlotSelect]
    RRCA
    RRCA
    AND 3
    LD C,A
    LD B,0
    LD HL,ExpandedSlots
    ADD HL,BC

    ; If the slot is expanded, the secondary one in bits 2 and 3.
    BIT 7,[HL]
    LD A,0
    JR Z,HaveSlot
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    AND $0C

    ; 32 bytes for each primary slot, and 8 for each secondary one.
    HaveSlot:
    RLC C
    RLC C
    RLC C
    RLC C
    OR C
    RLCA
    LD C,A
    LD IX,SlotWork
    ADD IX,BC
    POP AF
    POP BC
    POP HL
    RET
.endproc

;; Makes <ExtendedBios> call this ROM, and saves what was there in <SavedExtendedBios>. If there was no extended BIOS
;; yet, <ExtendedBiosFlag> is set, and <ExtendedBios> and the 14 bytes after it are filled with `RET` first.
.proc HookExtendedBios
    LD A,[ExtendedBiosFlag]
    BIT 0,A
    JR NZ,SaveOther
    OR 1
    LD [ExtendedBiosFlag],A
    LD HL,ExtendedBios
    LD DE,ExtendedBios + 1
    LD BC,14
    LD [HL],$C9
    LDIR

    ; The second byte is the slot, if the hook is a call with `RST $30`.
    SaveOther:
    LD A,[ExtendedBios + 1]
    LD [SavedExtendedBios],A
    LD HL,[ExtendedBios + 2]
    LD [SavedExtendedBios + 1],HL
    CALL GetThisSlot
    LD H,A
    LD L,$F7                            ; the code of `RST $30`
    LD [ExtendedBios],HL
    LD HL,ExtendedBiosHandler
    LD [ExtendedBios + 2],HL
    RET
.endproc

;; What <ExtendedBios> calls. It does the driver's functions, and goes on to the extended BIOS that was there before.
;; In:    D = the device, <KANJI_DEVICE> for the driver, E = the function, A = its parameter
;; Out:   A = as <RunDriverFunction> leaves it, or what the extended BIOS that was there before gives
.proc ExtendedBiosHandler
    CALL RunDriverFunction

    ; A `RET` where the slot was says that there was no other.
    PUSH AF
    LD A,[SavedExtendedBios]
    CP $C9
    JR Z,NoOther
    PUSH AF
    POP IY
    LD IX,[SavedExtendedBios + 1]
    POP AF
    JP Bios::CallSlot
    NoOther:
    POP AF
    RET
.endproc

;; Does a function of the kanji driver, if the call is for it. Function 0 gives the mode of the screen: 0 for ANK, and 1
;; to 4 for `KANJI0` to `KANJI3`. Function 1 sets it, once a `CALL KANJI` has been done.
;; In:    D = the device, <KANJI_DEVICE> for the driver, E = the function, A = the mode to set, for function 1
;; Out:   A = the mode, after function 0; otherwise A is unchanged
.proc RunDriverFunction
    PUSH AF
    LD A,D
    CP KANJI_DEVICE
    JR NZ,Ignore
    CALL GetDriverWork
    LD A,E
    OR A
    JR NZ,NotGetMode
    POP AF
    XOR A
    BIT 5,[IX + DRIVER_SCREEN]
    RET Z
    LD A,[IX + DRIVER_MODE]
    RLCA
    RLCA
    AND 3
    INC A
    RET
    NotGetMode:
    DEC A
    JR NZ,Ignore

    ; The first `CALL KANJI` moves BASIC's memory, so a program can't be the one that does it.
    LD A,[IX + DRIVER_MODE]
    OR A
    JR Z,Ignore
    POP AF
    CP 5
    RET NC
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    CALL SetModeByNumber
    POP HL
    POP DE
    POP BC
    POP AF
    RET
    Ignore:
    POP AF
    RET
.endproc

;; Sets the mode of the screen, as `CALL ANK` and `CALL KANJI0` to `CALL KANJI3` do.
;; In:    A = 0 for ANK, or 1 to 4 for `KANJI0` to `KANJI3`
.proc SetModeByNumber
    DEC A
    JP M,AnkStatement

    ; The number of the kanji mode goes in bits 6 and 7.
    RRCA
    RRCA
    JP SetKanjiMode
.endproc

;; Makes <HookTimer> call <TimerHandler>, and saves what was there in <SavedTimerHook>, unless that is done already.
.proc HookTimerInterrupt
    LD A,[SavedTimerHook]
    AND A
    RET NZ
    LD A,[HookTimer + 1]
    LD [SavedTimerHook],A
    LD HL,[HookTimer + 2]
    LD [SavedTimerHook + 1],HL
    CALL GetThisSlot
    LD H,A
    LD L,$F7                            ; the code of `RST $30`
    DI
    LD [HookTimer],HL
    LD HL,TimerHandler
    EI
    LD [HookTimer + 2],HL
    RET
.endproc

;; Puts back what <HookTimer> had before <HookTimerInterrupt>, if the hook still calls <TimerHandler>.
.proc UnhookTimerInterrupt
    CALL GetThisSlot
    LD HL,HookTimer + 1
    CP [HL]
    RET NZ
    LD HL,[HookTimer + 2]
    LD DE,TimerHandler
    SBC HL,DE
    RET NZ

    ; If there was no other handler, the hook gets five `RET`s, of which this writes four.
    LD A,[SavedTimerHook]
    CP $C9
    JR Z,NoOther
    LD HL,[SavedTimerHook + 1]
    DI
    LD [HookTimer + 1],A
    JR PutAddress
    NoOther:
    LD L,A
    LD H,A
    LD [HookTimer],HL
    PutAddress:
    EI
    LD [HookTimer + 2],HL
    XOR A
    LD [SavedTimerHook],A
    RET
.endproc
