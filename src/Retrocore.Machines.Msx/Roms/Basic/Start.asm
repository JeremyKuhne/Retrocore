; retrocore: style=strict

;; BASIC's start: the work area, the title, the cartridges, and MAXFILES.

;; Starts BASIC, from the BIOS's start: sets the work area up, shows the title, starts the cartridges and goes to the
;; prompt.
.proc InitializeBasic
    LD SP,$F376                         ; below the work area
    LD BC,HOOK_BYTES-1
    LD DE,HookInterrupt+1               ; each hook is a RET until something changes it
    LD HL,HookInterrupt
    LD [HL],$C9                         ; RET
    LDIR
    LD HL,ReadPrimary
    LD [HighMemory],HL
    CALL FindRam                        ; the lowest address with RAM
    LD [RamStart],HL
    LD BC,WORK_AREA_DEFAULTS
    LD DE,ReadPrimary
    LD HL,WorkAreaDefaults
    LDIR
    CALL Bios::InitializeFunctionKeys
    XOR A
    LD [LineBufferEnd],A
    LD [LoadFlags],A
    LD A,','
    LD [LineBufferComma],A
    LD A,':'
    LD [CrunchBufferColon],A
    LD HL,[Bios::FontTable]
    LD [FontAddress],HL

    ; For now, 200 bytes of strings below the end of memory, with the stack under ParameterChain.
    LD HL,ParameterChain
    LD [ParameterPrevious],HL
    LD [StackTop],HL
    LD BC,200
    ADD HL,BC
    LD [MemoryTop],HL
    LD A,1                              ; the variables' start at 256, so that there is room for it
    LD [VariablesStart+1],A
    CALL MakeFileBlocks
    CALL ResetStack

    ; A zero before the program, and no lines.
    LD HL,[RamStart]
    XOR A
    LD [HL],A
    INC HL
    LD [ProgramStart],HL
    CALL EraseProgram
    CALL Bios::InitializeIo
    .if MODEL < MODEL_NMS8250
    CALL Bios::StartScreen1
    CALL Bios::ClearSprites
    LD HL,10 << 8 | 11
    LD [CursorRow],HL
    LD HL,SystemMessage
    CALL PrintText
    LD HL,10 << 8 | 12
    LD [CursorRow],HL
    LD HL,VersionMessage
    CALL PrintText
    LD HL,2 << 8 | 14
    LD [CursorRow],HL
    LD HL,CopyrightMessage
    CALL PrintText

    ; Leave it on the screen for a while.
    LD B,6
    Wait:
    DEC HL
    LD A,L
    OR H
    JR NZ,Wait
    DJNZ Wait
    CALL StartCartridges
    .else
    JR StartWithExtensions
.endproc

;; The SET statement.
;;
;; In: HL = the text after SET, A = its character
;; Errors: Syntax error, Illegal function call
.proc CallSetStatement
    CALL HookSetStatement
    LD IX,Extension::SetStatement
    JP Bios::CallExtension
.endproc

;; Sets the screen up as the clock's memory has it, for <Bios::StartExtensions>.
.proc StartScreen
    LD IX,Extension::StartScreen
    JP Bios::CallExtension
.endproc

;; Sends PUT SPRITE to the extension ROM on the screens from 4 up.
;;
;; In: HL, B = as <PutSpriteStatement> has them
.proc CheckSpriteScreen
    LD A,[ScreenMode]
    CP 4
    JP C,PutSpriteStatement::HaveScreen
    LD IX,Extension::PutSpriteStatement
    JP Bios::CallExtension
.endproc

;; The COPY statement: copies pixels, or for a hook, files.
;;
;; In: HL = the text after COPY, A = its character
;; Errors: Syntax error, Illegal function call
.proc CallCopyStatement
    LD IX,Extension::CopyStatement
    CALL Bios::CallExtension
    RET NC
    CALL HookCopyStatement
    JP IllegalFunctionCall
.endproc

;; Unused.
UnusedStart:
    .byte 0, 0, 0

;; Starts the extension ROM and the cartridges, and BASIC without a program.
.proc StartWithExtensions
    CALL Bios::StartExtensions
    .endif

    ; The cartridges may have taken memory: start again with no program.
    LD HL,[RamStart]
    XOR A
    LD [HL],A
    INC HL
    LD [ProgramStart],HL
    CALL EraseProgram
    CALL ShowTitle
    JP ReadyForCommand
.endproc

;; Shows BASIC's title, with the function keys, from the MSX2 on if the clock's memory says so, and, but for the NMS
;; 8250, the free memory.
;;
;; In: VariablesStart, StackTop = the free memory's ends
.proc ShowTitle
    .if MODEL < MODEL_NMS8250
    LD A,$FF
    LD [FunctionKeysShown],A
    CALL Bios::StartScreen0
    LD HL,BasicMessage
    CALL PrintText
    LD HL,VersionMessage
    CALL PrintText
    .else
    JR Show
    .byte 0, 0, 0, 0                    ; unused, as is what is left of a call
    .word StartScreen
    Show:
    CALL ShowTitleLines
    LD HL,SlotWork                      ; keep only bit 5 of the first byte, the extension ROM's
    LD A,[HL]
    AND $20
    LD [HL],A
    .byte 0, 0                          ; two NOPs
    .endif
    LD HL,CopyrightMessage
    CALL PrintText
    .if MODEL != MODEL_NMS8250
    LD HL,[VariablesStart]
    EX DE,HL
    LD HL,[StackTop]
    LD A,L                              ; HL = the memory between, less 14 bytes
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    LD BC,-14 & $FFFF
    ADD HL,BC
    CALL PrintInteger
    LD HL,FreeMessage
    JP PrintText
    .else
    RET
    .res 25, $00
    .endif
.endproc

;; Finds the lowest address of the RAM that is in one piece down from $EFFF, a page of 256 bytes at a time.
;;
;; Out: HL = the address, $8000 or above
;; Remarks: it turns each byte over twice, which leaves it as it was
.proc FindRam
    LD HL,$EF00
    NextByte:
    LD A,[HL]
    CPL
    LD [HL],A
    CP [HL]
    CPL
    LD [HL],A
    JR NZ,Found
    INC L
    JR NZ,NextByte
    LD A,H
    DEC A
    RET P                               ; not below $8000
    LD H,A
    JR NextByte
    Found:
    LD L,0
    INC H
    RET
.endproc

;; Looks for cartridges in all slots, starts them, and runs a cartridge's BASIC program if there is one.
;;
;; A cartridge has a header at $4000 or $8000: "AB", and the addresses of its start, its STATEMENT and DEVICE routines
;; and its BASIC program, or 0. <SlotAttributes> gets the three last.
.proc StartCartridges
    DI
    LD C,0
    LD DE,ExpandedSlots
    LD HL,SlotAttributes
    NextPrimary:
    LD A,[DE]                           ; bit 7: an expanded slot
    OR C
    LD C,A
    PUSH DE

    ; Page 0 has no cartridges: go past it.
    NextSecondary:
    INC HL
    PUSH HL
    LD HL,$4000
    NextPage:
    CALL ReadSlotWord
    PUSH HL
    LD HL,'A' | 'B' << 8
    RST $20                             ; CompareHlDe
    POP HL
    LD B,0
    JR NZ,StoreAttributes
    CALL ReadSlotWord

    ; Start it, with its slot in IY and the address in IX.
    PUSH HL
    PUSH BC
    PUSH DE
    POP IX
    LD A,C
    PUSH AF
    POP IY
    .if MODEL < MODEL_NMS8250
    CALL NZ,Bios::CallSlot              ; if it has a start
    .else
    CALL NZ,CallAfterFrame              ; if it has a start
    .endif
    POP BC
    POP HL
    CALL ReadSlotWord
    ADD A,$FF                           ; carry = set if it isn't 0
    RR B
    CALL ReadSlotWord
    ADD A,$FF
    RR B
    CALL ReadSlotWord
    ADD A,$FF
    RR B
    LD DE,-8 & $FFFF                    ; back to just past its first two bytes
    ADD HL,DE
    StoreAttributes:
    EX [SP],HL
    LD [HL],B
    INC HL
    EX [SP],HL
    LD DE,$3FFE                         ; the next page, less the two bytes read
    ADD HL,DE
    LD A,H
    CP $C0
    JR C,NextPage

    ; Page 3 has none either.
    POP HL
    INC HL
    LD A,C
    AND A
    LD DE,12                            ; the three slots inside that are not there
    JP P,NotExpanded
    ADD A,4
    LD C,A
    CP $90
    JR C,NextSecondary
    AND $03
    LD C,A
    .byte $3E                           ; LD A,n: skips the next byte
    NotExpanded:
    ADD HL,DE
    POP DE
    INC DE
    INC C
    LD A,C
    CP 4
    JR C,NextPrimary
    LD HL,SlotAttributes
    LD B,64
    CheckPage:
    LD A,[HL]
    ADD A,A
    JR C,RunCartridgeProgram
    INC HL
    DJNZ CheckPage
    RET
.endproc

;; Runs the BASIC program in a cartridge, at $8000.
;;
;; In: B = 64 less the page's place in <SlotAttributes>
.proc RunCartridgeProgram
    CALL GetPageSlot
    CALL Bios::SelectSlot

    ; The variables can't be below $C000 when the cartridge's slot is there.
    LD HL,[VariablesStart]
    LD DE,$C000
    RST $20                             ; CompareHlDe
    JR NC,HaveVariables
    EX DE,HL
    LD [VariablesStart],HL
    HaveVariables:
    LD HL,[$8008]                       ; the address of the program
    INC HL
    LD [ProgramStart],HL
    LD A,H
    LD [ProgramInRom],A
    CALL ResetProgramState
    JP NextStatement
.endproc

;; Reads a word in a slot.
;;
;; In: HL = the address, C = the slot
;; Out: DE = the word, zero = set if it is 0, HL = the address after it
;; Keeps: BC
;; Entry: NextByte = reads a byte into D, with zero for D and E
.proc ReadSlotWord
    CALL NextByte
    LD E,D
    NextByte:
    LD A,C
    PUSH BC
    PUSH DE
    CALL Bios::ReadSlot
    POP DE
    POP BC
    LD D,A
    OR E
    INC HL
    RET
.endproc

;; Gives the slot and the address of a page in <SlotAttributes>.
;;
;; In: B = 64 less its place there
;; Out: A = the slot, as <Bios::CallSlot> takes it, C = the same without bit 7, H = the high byte of the page's address,
;;   L = as it was
;; Entry: FromPlace = with its place in A
;; Keeps: DE
.proc GetPageSlot
    LD A,64
    SUB B
    FromPlace:
    LD B,A

    ; The two lowest bits are the page.
    LD H,0
    RRA
    RR H
    RRA
    RR H

    ; The next two are the slot inside, and the two highest the primary slot.
    RRA
    RRA
    AND $03
    LD C,A
    LD A,B
    LD B,0
    PUSH HL
    LD HL,ExpandedSlots
    ADD HL,BC
    AND $0C
    OR C
    LD C,A
    LD A,[HL]
    POP HL
    OR C
    RET
.endproc

;; The MAXFILES statement: sets how many files can be open, 0 to 15. It clears the variables.
;;
;; In: HL = the text after MAX
;; Errors: Syntax error, Illegal function call, Out of memory
.proc MaxStatement
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_FILES
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    CALL EvaluateByte
    JP NZ,SyntaxError
    CP 16
    JP NC,IllegalFunctionCall
    LD [Scratch],HL
    PUSH AF
    CALL CloseAllFiles
    POP AF
    CALL MakeFileBlocks
    CALL ClearVariables::KeepPointer
    JP NextStatement
.endproc

;; Makes room for the files' blocks below the top of BASIC's memory, and moves the strings and the stack below them.
;;
;; In: A = the last file's number
;; Out: LastFile = the number, FileTable = the table, File0Buffer = file 0's buffer, MemoryTop = the end of the strings,
;;   StackTop = the top of the stack
;; Errors: Out of memory
.proc MakeFileBlocks
    PUSH AF
    LD HL,[HighMemory]
    LD DE,-FILE_SPACE & $FFFF
    NextFile:
    ADD HL,DE
    DEC A
    JP P,NextFile
    EX DE,HL                            ; DE = the start of the table
    LD HL,[StackTop]
    LD B,H
    LD C,L
    LD HL,[MemoryTop]
    LD A,L                              ; the size of the string space
    SUB C
    LD L,A
    LD A,H
    SBC A,B
    LD H,A
    POP AF
    PUSH HL
    PUSH AF
    LD BC,140                           ; 140 bytes for the stack, and more
    ADD HL,BC
    LD B,H
    LD C,L
    LD HL,[VariablesStart]
    ADD HL,BC
    RST $20                             ; CompareHlDe
    JP NC,OutOfMemoryError
    POP AF
    LD [LastFile],A
    LD L,E
    LD H,D
    LD [FileTable],HL
    DEC HL
    DEC HL
    LD [MemoryTop],HL
    POP BC
    LD A,L
    SUB C
    LD L,A
    LD A,H
    SBC A,B
    LD H,A
    LD [StackTop],HL
    DEC HL
    DEC HL
    POP BC                              ; the return address
    LD SP,HL
    PUSH BC

    ; Fill the table in, and close all the files. The blocks follow it.
    LD A,[LastFile]
    LD L,A
    INC L
    LD H,0
    ADD HL,HL
    ADD HL,DE
    EX DE,HL
    PUSH DE
    LD BC,FILE_SPACE-2
    NextBlock:
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    LD [HL],0
    ADD HL,BC
    EX DE,HL
    DEC A
    JP P,NextBlock
    POP HL
    LD BC,FILE_BUFFER
    ADD HL,BC
    LD [File0Buffer],HL
    RET
.endproc

;; The first line of the title at the start.
SystemMessage:
    .byte "MSX  system", 0

;; The version.
VersionMessage:
    .if MODEL < MODEL_NMS8250
    .byte "version 1.0", CHAR_RETURN, CHAR_LINE_FEED, 0
    .elseif MODEL = MODEL_NMS8250
    .byte "version 2.1", CHAR_RETURN, CHAR_LINE_FEED, 0
    .elseif MODEL = MODEL_FSA1WX
    .byte "version 3.0", CHAR_RETURN, CHAR_LINE_FEED, 0
    .else
    .byte "version 4.0", CHAR_RETURN, CHAR_LINE_FEED, 0
    .endif

;; BASIC's name.
BasicMessage:
    .byte "MSX BASIC ", 0

;; The copyright.
CopyrightMessage:
    .if MODEL < MODEL_NMS8250
    .byte "Copyright 1983 by Microsoft", CHAR_RETURN, CHAR_LINE_FEED, 0
    .elseif MODEL = MODEL_NMS8250
    .byte "Copyright 1986 by Microsoft", CHAR_RETURN, CHAR_LINE_FEED, 0
    .elseif MODEL = MODEL_FSA1WX
    .byte "Copyright 1988 by Microsoft", CHAR_RETURN, CHAR_LINE_FEED, 0
    .else
    .byte "Copyright 1990 by Microsoft", CHAR_RETURN, CHAR_LINE_FEED, 0
    .endif

;; What follows the number of free bytes.
FreeMessage:
    .byte " Bytes free", 0

;; What the work area starts with, from <ReadPrimary> to <DirectEnd>.
WorkAreaDefaults:
    ; ReadPrimary: reads a byte from another primary slot.
    OUT [$A8],A
    LD E,[HL]
    JR *+5

    ; WritePrimary: writes a byte to another primary slot. ReadPrimary ends here too.
    OUT [$A8],A
    LD [HL],E
    LD A,D
    OUT [$A8],A
    RET

    ; CallPrimary: calls a routine in another primary slot.
    OUT [$A8],A
    EX AF,AF'
    CALL CallPrimary+12
    EX AF,AF'
    POP AF
    OUT [$A8],A
    EX AF,AF'
    RET
    JP [IX]

    .repeat 10
    .word IllegalFunctionCall ; UserFunctions: USR0 to USR9
    .endrepeat
    .if MODEL = MODEL_CX5M || MODEL = MODEL_NMS8250
    .byte 37, 29, 29, 24, 14 ; LineLength40, LineLength32, LineLength, ScreenLines, LastCommaColumn
    .else
    .byte 39, 29, 29, 24, 14 ; LineLength40, LineLength32, LineLength, ScreenLines, LastCommaColumn
    .endif

    ; The video chip's tables: names, colors, patterns, sprites and sprites' patterns.
    .word $0000, $0000, $0800, $0000, $0000 ; screen 0
    .word $1800, $2000, $0000, $1B00, $3800 ; screen 1
    .word $1800, $2000, $0000, $1B00, $3800 ; screen 2
    .word $0800, $0000, $0000, $1B00, $3800 ; screen 3

    .byte 1, 1, 1, 0 ; KeyClickEnabled, CursorRow, CursorColumn, FunctionKeysShown
    .byte $00, $E0, 0, 0, 0, 0, 0, 0 ; VdpRegister0 to VdpRegister7
    .byte 0, $FF ; VdpStatus, TriggerState
    .if MODEL < MODEL_FSA1WX
    .byte 15, 4, 4 ; ForegroundColor, BackgroundColor, BorderColor
    .else
    .byte 15, 4, 7 ; ForegroundColor, BackgroundColor, BorderColor
    .endif
    .byte $C3, 0, 0, $C3, 0, 0 ; LineMajorStep, LineMinorStep: JP 0
    .byte 15 ; DrawColor
    .word Queues ; QueueTables
    .byte $FF ; TapeVerify
    .byte 1, 50 ; KeyScanCount, KeyRepeatCount
    .word KeyBuffer, KeyBuffer ; KeyBufferIn, KeyBufferOut
    .byte 83, 92, 38, 45, 15 ; Baud1200
    .byte 37, 45, 14, 22, 31 ; Baud2400
    .byte 83, 92, 38, 45, 15 ; CassetteZero, CassetteOne, CassetteHeader: 1200 baud
    .word 256, 256 ; AspectWide, AspectTall
    .byte ':' ; DirectEnd

;; Gives the place for a device's name, and has a name of no characters count as one, for <FindExpansionDevice>.
;;
;; In: A, B = the characters in the name
;; Out: DE = <StatementName>, B = the characters to copy
.proc GetDeviceNameStart
    LD DE,StatementName
    AND A
    RET NZ
    INC B
    RET
.endproc

.if MODEL < MODEL_NMS8250
;; The rest of the ROM, which isn't used.
UnusedBytes:
    .res 66, $00
.else
.include "Msx2End.asm"
.endif
