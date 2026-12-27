; retrocore: style=strict

;; The machine pack: starting the computer and programs, and the hardware that no other pack has. It has the start-up
;; message too.

.scope Machine continued

;; Starts the computer afresh, from <Kernel::Reset>: sets up the 8255 and the 6845, and then BASIC, or the program in
;; ROM 0.
.proc Restart
    DI

    ; The 8255's port A is an output, B an input, and C an output, and so is the printer port.
    LD BC,Port::PPI_CONTROL|Ppi::PORT_A_OUT
    OUT [C],C
    LD BC,Port::PPI_A|0
    OUT [C],C
    LD BC,Port::PPI_C|0
    OUT [C],C
    LD BC,Port::PRINTER|$7F
    OUT [C],C

    ; A link on the board says how many frames a second there are.
    LD B,>Port::PPI_B
    IN A,[C]
    AND Ppi::LINK_50_HZ
    LD HL,Crtc50Hz+CRTC_REGISTERS       ; past the end
    JR NZ,SetCrtc
    LD HL,Crtc60Hz+CRTC_REGISTERS
    SetCrtc:
    LD BC,Port::CRTC_SELECT|CRTC_REGISTERS-1 ; register 15 first
    NextRegister:
    OUT [C],C
    DEC HL
    LD A,[HL]
    INC B                               ; the port for the register's value
    OUT [C],A
    DEC B
    DEC C
    JP P,NextRegister
    JR StartBasic
.endproc

;; The 6845's registers 0 to 15 for the firmware's screen, 40 characters by 25, at 50 frames a second.
Crtc50Hz:
    .byte 63, 40, 46, $8E, 38, 0, 25, 30
    .byte 0, 7, 0, 0, $30, 0, $C0, 0

;; The same at 60 frames a second.
Crtc60Hz:
    .byte 63, 40, 46, $8E, 31, 6, 25, 27
    .byte 0, 7, 0, 0, $30, 0, $C0, 0

;; Starts the program in ROM 0, which is BASIC unless another ROM has that number, after the start-up message.
.proc StartBasic
    LD DE,ShowStartMessage
    LD HL,0                             ; no entry: ROM 0
    JR StartProgram::Start
.endproc

;; Loads a program and starts it. If it can't be loaded, says so and starts the program from before, or the ROM 0
;; if that program was in the RAM with both ROMs off.
;; In: HL = the routine that loads it, which returns with carry = set if it is loaded and HL = its entry
;; Also: MC_BOOT_PROGRAM (SOFT968)
.proc BootProgram
    LD SP,STACK_TOP
    PUSH HL
    CALL Sound::Initialize
    DI
    LD BC,Port::PERIPHERAL_RESET|$FF
    OUT [C],C
    CALL Kernel::ChokeOff
    POP HL
    PUSH DE
    PUSH BC
    PUSH HL
    CALL Keyboard::Reset
    CALL Text::Reset
    CALL Screen::Reset
    CALL Kernel::EnableUpperRom
    POP HL
.if MODEL = 464
    CALL JumpHl
.else
    CALL Kernel::JumpHl                 ; the loader
.endif
    POP BC                              ; the program from before
    POP DE
    JR C,StartProgram
    EX DE,HL                            ; HL = its entry
    LD C,B                              ; C = its ROM
    LD DE,ShowLoadFailed
    JR StartProgram::Start
.endproc

;; Starts a program, with the firmware set up afresh.
;; In: HL = the program's entry; C = its ROM's number
;; Also: MC_START_PROGRAM (SOFT968)
.proc StartProgram
    LD DE,ShowNothing

    ; Everything outside is set to its start.
    Start:
    DI
    IM 1
    EXX
    LD BC,Port::ROM_SELECT|0
    OUT [C],C
    LD BC,Port::PERIPHERAL_RESET|$FF
    OUT [C],C
.if MODEL = 6128
    LD BC,Port::GATE_ARRAY|GateArray::BANKS
    OUT [C],C
    LD BC,Port::DISK_MOTOR              ; the disk drives' motors
    XOR A
    OUT [C],A
.endif

    ; The firmware's variables are cleared.
    LD HL,FIRMWARE_VARIABLES
    LD DE,FIRMWARE_VARIABLES+1
    LD BC,FIRMWARE_VARIABLES_SIZE-1
.if MODEL != 6128
    LD [HL],0
.else
    LD [HL],A
.endif
    LDIR
    LD BC,Port::GATE_ARRAY|GateArray::MODE_AND_ROMS|GateArray::UPPER_ROM_OFF|1
    OUT [C],C
    EXX
    XOR A
    EX AF,AF'                           ; carry of AF' = clear: this isn't an interrupt
    LD SP,STACK_TOP
    PUSH HL
    PUSH BC
    PUSH DE

    ; Each pack is set up.
    CALL Kernel::InitializeHighKernel
    CALL RestoreJumps
    CALL Keyboard::Initialize
    CALL Sound::Initialize
    CALL Screen::Initialize
    CALL Text::Initialize
    CALL Graphics::Initialize
    CALL Cassette::Initialize
    CALL ResetPrinter
    EI
    POP HL
.if MODEL = 464
    CALL JumpHl
.else
    CALL Kernel::JumpHl                 ; prints a message, or nothing
.endif
    POP BC
    POP HL
    JP Kernel::StartForeground
.endproc

;; Prints the start-up message, with the maker's name that the links on the board choose.
;; Keeps: C, DE, IX, IY
.proc ShowStartMessage
.if MODEL != 464
    LD HL,$0202                         ; column 2, row 2
    CALL Text::SetCursor
.endif
    CALL GetMakerName
    CALL PrintText
    LD HL,StartText
.if MODEL != 6128
    CALL PrintText
    LD HL,CopyrightText
.endif
    JR PrintText
.endproc

.if MODEL = 464

;; The start-up message, after the maker's name.
StartText:
    .byte " 64K Microcomputer  (v1)", Ascii::CR, Ascii::LF, Ascii::CR, Ascii::LF, 0
    .byte "Copyright" ; not printed

.elseif MODEL = 664

;; The start-up message, after the maker's name.
StartText:
    .byte " 64K Microcomputer  (v2)", Ascii::CR, Ascii::LF, Ascii::CR, Ascii::LF, 0
    .byte "Copyright" ; not printed

.else

;; The start-up message, after the maker's name. <Text::CONTROL_LOCATE> has the column and the row after it.
StartText:
    .byte " 128K Microcomputer  (v3)", Text::CONTROL_LOCATE, 2, 4
    .byte "Copyright", Text::CONTROL_LOCATE, 2, 4, CHARACTER_COPYRIGHT, "1985 Amstrad Consumer Electronics plc"
    .byte Text::CONTROL_LOCATE, 12, 5, "and Locomotive Software Ltd.", Text::CONTROL_LOCATE, 1, 7, 0

.endif

.if MODEL != 6128

;; The rest of the start-up message.
CopyrightText:
    .byte " ", CHARACTER_COPYRIGHT, "1984 Amstrad Consumer Electronics plc", Ascii::CR, Ascii::LF
    .byte "           and Locomotive Software Ltd.", Ascii::CR, Ascii::LF, Ascii::CR, Ascii::LF, 0

.endif

;; Prints that the program couldn't be loaded.
;; Keeps: BC, DE, IX, IY
.proc ShowLoadFailed
    LD HL,LoadFailedText
    ; Falls into PrintText.
.endproc

;; Prints a text.
;; In: HL = the text, which ends with a 0
;; Out: HL = the byte after the 0; A = 0
;; Keeps: BC, DE, IX, IY
.proc PrintText
    LD A,[HL]
    INC HL
    OR A
    RET Z
    CALL Text::Output
    JR PrintText
.endproc

;; What <ShowLoadFailed> prints.
LoadFailedText:
    .byte "*** PROGRAM LOAD FAILED ***", Ascii::CR, Ascii::LF, 0

;; Gets the name that the computer is sold under, by the three links on the board.
;; Out: HL = the name
;; Keeps: C, DE, IX, IY
.proc GetMakerName
    LD B,>Port::PPI_B
    IN A,[C]
    CPL
    AND Ppi::LINKS_MAKER
    RRCA
    LD HL,MakerNames
    ; a link that isn't there reads as 1, so that none is 0; the first name is never chosen
    INC A
    LD B,A
    Skip:
    LD A,[HL]
    INC HL
    OR A
    JR NZ,Skip
    DJNZ Skip
    ; Falls into ShowNothing.
.endproc

;; Returns, in place of a message.
;; Keeps: A, BC, DE, HL, IX, IY
.proc ShowNothing
    RET
.endproc

.if MODEL = 464

;; The names for <GetMakerName>. The first one is never used.
MakerNames:
    .byte "Arnold", 0
    .byte Ascii::LF, " Amstrad", 0
    .byte Ascii::LF, " Orion", 0
    .byte Ascii::LF, " Schneider", 0
    .byte Ascii::LF, " Awa", 0
    .byte Ascii::LF, " Solavox", 0
    .byte Ascii::LF, " Saisho", 0
    .byte Ascii::LF, " Triumph", 0
    .byte Ascii::LF, " Isp", 0

.else

;; The names for <GetMakerName>. The first one is never used.
MakerNames:
    .byte "Arnold", 0
    .byte "Amstrad", 0
    .byte "Orion", 0
    .byte "Schneider", 0
    .byte "Awa", 0
    .byte "Solavox", 0
    .byte "Saisho", 0
    .byte "Triumph", 0
    .byte "Isp", 0

.endif

.if MODEL = 464

;; Jumps to the address in HL.
;; In: HL = the address
.proc JumpHl
    JP [HL]
.endproc

.endif

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Tells the gate array the screen's mode. It changes nothing else.
;; In: A = the mode, 0 to 2; nothing happens for a higher number
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SET_MODE (SOFT968)
.proc SetMode
    CP 3
    RET NC
    DI
    EXX
    RES 1,C
    RES 0,C
    OR C
    LD C,A
    OUT [C],C
    EI
    EXX
    RET
.endproc

.if MODEL = 464

;; Tells the gate array the border's color and one color for all the inks.
;; In: DE = two bytes: the border's color and the inks', by the gate array's numbers
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_CLEAR_INKS (SOFT968)
.proc ClearInks
    PUSH BC
    PUSH DE
    LD BC,Port::GATE_ARRAY|GateArray::BORDER
    CALL SetInk
    LD C,0                              ; the ink 0
    NextInk:
    CALL SetInk
    DEC DE
    JR NZ,NextInk
    POP DE
    POP BC
    RET
.endproc

.else

;; Tells the gate array the border's color and one color for all the inks.
;; In: DE = two bytes: the border's color and the inks', by the gate array's numbers
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_CLEAR_INKS (SOFT968)
.proc ClearInks
    PUSH HL
    LD HL,0                             ; the same byte for each ink
    JR SetInks::Set
.endproc

.endif

;; Tells the gate array the border's color and those of the 16 inks.
;; In: DE = 17 bytes: the border's color and the inks', by the gate array's numbers
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SET_INKS (SOFT968)
.proc SetInks
.if MODEL = 464
    PUSH BC
    PUSH DE
    LD BC,Port::GATE_ARRAY|GateArray::BORDER
    CALL SetInk
.else
    PUSH HL
    LD HL,1
    Set:
    PUSH DE
    PUSH BC
    EX DE,HL
    LD BC,Port::GATE_ARRAY|GateArray::BORDER
    CALL SetInk
    INC HL
.endif
    LD C,0                              ; the ink 0
    NextInk:
    CALL SetInk
.if MODEL = 464
    JR NZ,NextInk
    POP DE
    POP BC
.else
    ADD HL,DE
    INC C
    LD A,C
    CP INKS
    JR NZ,NextInk
    POP BC
    POP DE
    POP HL
.endif
    RET
.endproc

.if MODEL = 464

;; Tells the gate array the color of one ink, or the border's.
;; In: C = the ink, or <GateArray::BORDER>; DE = the color's address; B = the gate array's port
;; Out: DE = the next color's address; A, C = the next ink; zero = set after the last ink
;; Keeps: B, HL, IX, IY
.proc SetInk
    OUT [C],C
    LD A,[DE]
    INC DE
    AND COLOR_MASK
    OR GateArray::COLOR
    OUT [C],A
    INC C
    LD A,C
    CP INKS
    RET
.endproc

.else

;; Tells the gate array the color of one ink, or the border's.
;; In: C = the ink, or <GateArray::BORDER>; HL = the color's address; B = the gate array's port
;; Out: A = what the gate array was told
;; Keeps: BC, DE, HL, IX, IY
.proc SetInk
    OUT [C],C
    LD A,[HL]
    AND COLOR_MASK
    OR GateArray::COLOR
    OUT [C],A
    RET
.endproc

.endif

;; Waits for the frame flyback, or returns at once in it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: MC_WAIT_FLYBACK (SOFT968)
.proc WaitFlyback
    PUSH AF
    PUSH BC
    LD B,>Port::PPI_B
    Wait:
    IN A,[C]
    RRA                                 ; bit 0 is the frame flyback
    JR NC,Wait
    POP BC
    POP AF
    RET
.endproc

;; Tells the 6845 where the screen is in the memory.
;; In: A = the high byte of its address, of which bits 6 and 7 count; HL = the offset, of which bits 1 to 10 count
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SCREEN_OFFSET (SOFT968)
.proc SetScreenOffset
    PUSH BC
    RRCA
    RRCA
    AND $30
    LD C,A
    LD A,H
    RRA
    AND 3
    OR C
    LD BC,Port::CRTC_SELECT|CRTC_START_HIGH
    OUT [C],C
    INC B
    OUT [C],A
    DEC B
    INC C
    OUT [C],C
    INC B
    LD A,H
    RRA
    LD A,L
    RRA
    OUT [C],A
    POP BC
    RET
.endproc

;; Puts <PrintWaiting> in its place, and from the 664 on, the standard printer translations.
;; Keeps: A, IX, IY
;; Also: MC_RESET_PRINTER (SOFT968)
.proc ResetPrinter
    LD HL,PrinterCodes
.if MODEL != 464
    LD DE,PrinterTranslationCount
    LD BC,SetPrintTranslation-PrinterCodes
    LDIR
    LD HL,PrinterJumps
.endif
    JP CopyJumps
.endproc

.if MODEL != 464

;; The indirection of this pack, for <CopyJumps>.
PrinterJumps:
    .byte 3
    .word PrintWaitingJump
    JP PrintWaiting

.endif

.if MODEL = 464

;; The indirection of this pack, for <CopyJumps>.
PrinterCodes:
    .byte 3
    .word PrintWaitingJump
    JP PrintWaiting

.else

;; The standard translations for <SetPrintTranslation>: how many there are, and then pairs of a character of the
;; computer and what goes to the printer for it, which are the national characters of ISO 646.
PrinterCodes:
    .byte 10
    .byte $A0, $5E
    .byte $A1, $5C
    .byte $A2, $7B
    .byte $A3, $23
    .byte $A6, $40
    .byte $AB, $7C
    .byte $AC, $7D
    .byte $AD, $7E
    .byte $AE, $5D
    .byte $AF, $5B

.endif

.if MODEL != 464

;; Sets which other codes go to the printer for some characters.
;; In: HL = the table in the RAM: how many pairs, up to 20, and then the pairs, a character and its code, or $FF for
;;   none
;; Out: carry = set if the table isn't too long
;; Keeps: IX, IY
;; Also: MC_PRINT_TRANSLATION (SOFT968)
.proc SetPrintTranslation
    RST $20
    ADD A,A
    INC A
    LD C,A
    LD B,0
    LD DE,PrinterTranslationCount
    CP 2*PRINTER_TRANSLATIONS+2
    CALL C,Kernel::CopyUp
    RET
.endproc

.endif

.if MODEL = 464

;; Prints a character.
;; In: A = the character
;; Out: carry = clear if the printer was busy for too long
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_PRINT_CHAR (SOFT968)
.proc PrintCharacter
    PUSH BC
    CALL PrintWaitingJump
    POP BC
    RET
.endproc

.else

;; Prints a character, or what <PrinterTranslations> has for it.
;; In: A = the character
;; Out: carry = set if it was sent; clear if the printer was busy for too long, or if the character isn't printed
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_PRINT_CHAR (SOFT968)
.proc PrintCharacter
    PUSH BC
    PUSH HL
    LD HL,PrinterTranslationCount
    LD B,[HL]
    INC B
    Next:
    DEC B
    JR Z,Print
    INC HL
    CP [HL]
    INC HL
    JR NZ,Next                          ; not this one, whose code is skipped
    LD A,[HL]
    CP NOT_PRINTED
    JR Z,Done
    Print:
    CALL PrintWaitingJump
    Done:
    POP HL
    POP BC
    RET
.endproc

.endif

;; Sends a character to the printer when it is ready, or gives up after about 0.4 seconds. The indirection
;; `MC WAIT PRINTER` comes here.
;; In: A = the character
;; Out: carry = set if it was sent
;; Keeps: DE, HL, IX, IY
.proc PrintWaiting
    LD BC,50                            ; 50 times 256
    Wait:
    CALL TestPrinterBusy
    JR NC,SendPrinter
    DJNZ Wait
    DEC C
    JR NZ,Wait
    OR A
    RET
.endproc

;; Sends a character to the printer, which has to be ready.
;; In: A = the character, of which the printer gets seven bits
;; Out: carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SEND_PRINTER (SOFT968)
.proc SendPrinter
    PUSH BC
    LD B,>Port::PRINTER
    AND $7F
    OUT [C],A
    OR Printer::STROBE                  ; the strobe goes on for a moment
    DI
    OUT [C],A
    AND $7F
    EI
    OUT [C],A
    POP BC
    SCF
    RET
.endproc

;; Tests whether the printer is busy.
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: MC_BUSY_PRINTER (SOFT968)
.proc TestPrinterBusy
    PUSH BC
    LD C,A
    LD B,>Port::PPI_B
    IN A,[C]
    RLA
    RLA                                 ; bit 6
    LD A,C
    POP BC
    RET
.endproc

;; Sets a register of the sound chip.
;; In: A = the register; C = the value
;; Keeps: DE, HL, IX, IY
;; Also: MC_SOUND_REGISTER (SOFT968)
.proc SetSoundRegister
    DI
    LD B,>Port::PPI_A
    OUT [C],A
    LD B,>Port::PPI_C
    IN A,[C]
    OR Ppi::PSG_SELECT
    OUT [C],A
    AND <(~Ppi::PSG_SELECT&$FF)
    OUT [C],A
    LD B,>Port::PPI_A
    OUT [C],C
    LD B,>Port::PPI_C
    LD C,A
    OR Ppi::PSG_WRITE
    OUT [C],A
    OUT [C],C
    EI
    RET
.endproc

;; Reads all ten rows of keys through the sound chip.
;; In: HL = ten bytes for the rows as they are read, with those of the time before; DE = ten bytes for the keys
;; Out: HL, DE = the bytes after; the ten bytes that DE pointed to have a 1 for each key that was down this time or the
;;   time before
;; Keeps: IX, IY
.proc ScanKeyboard
    LD BC,Port::PPI_A|PSG_PORT_A
    OUT [C],C
    LD B,>Port::PPI_C
    IN A,[C]
    AND Ppi::MOTOR_AND_WRITE            ; the recorder stays as it is
    LD C,A
    OR Ppi::PSG_SELECT
    OUT [C],A
    OUT [C],C
    INC B
    LD A,Ppi::PORT_A_IN
    OUT [C],A
    PUSH BC
    SET 6,C                             ; the sound chip is to be read
    NextRow:
    LD B,>Port::PPI_C
    OUT [C],C
    LD B,>Port::PPI_A
    IN A,[C]
    LD B,[HL]
    LD [HL],A
    AND B                               ; a key that is down is a 0
    CPL
    LD [DE],A
    INC HL
    INC DE
    INC C
    LD A,C
    AND $0F
    CP KEY_ROWS
    JR NZ,NextRow
    POP BC
    LD A,Ppi::PORT_A_OUT
    OUT [C],A
    DEC B
    OUT [C],C
    RET
.if MODEL = 464
    .res 8, $C7
.elseif MODEL = 664
    .byte $7D
    .res 13, $C7
.endif
.endproc

.endscope
