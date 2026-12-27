; retrocore: style=strict

;; KANJI INPUT WITH AN MSX-JE ($67F0-$6BCE)
;;
;; An MSX-JE is an input method, that makes text with kanji of the keys typed, in a ROM of its own. Programs find it
;; through the extended BIOS, and give it memory of theirs to work in. The driver uses one for all of BASIC's input:
;; CTRL+SPACE or GRAPH+SELECT turns it on, and what it has made arrives as if it was typed. While it is on, its text is
;; in the line of the function keys, or in one more line below it, if the screen is interlaced and has room. If there is
;; no MSX-JE, the driver's own converter, in Kanji/Conversion.asm, does the same for single kanji.
;;
;; The memory for it is taken from the top of what BASIC has. It starts with the fields <CONVERTER_CALL> and
;; <CONVERTER_STATE>, then come those of <JE_RESULT> and on, the texts of the function keys while the MSX-JE is on, keys
;; that wait, the stack for calls, and from <JE_WORK> on the MSX-JE's own memory.

;; Looks for an MSX-JE through the extended BIOS, and takes memory for it from the top of BASIC's. The FS-A1WX starts it
;; here as well; the FS-A1ST does that when it is turned on.
;; Out:   carry = set if there is none, or no room on the stack to look for one
.proc FindJe
    LD A,[ExtendedBiosFlag]
    RRCA
    CCF
    RET C
    LD HL,-JE_TABLE_SIZE & $FFFF

    ; 64 bytes on the stack are for the table that the extended BIOS fills in. They must be in page 3.
    ADD HL,SP
    LD A,H
    CP $C0
    RET C
    LD SP,HL
    PUSH HL

    ; The slot of page 3, where the table is.
    IN A,[SlotSelect]
    AND $C0
    RLCA
    RLCA
    LD HL,ExpandedSlots
    LD C,A
    LD B,0
    ADD HL,BC
    LD A,[HL]
    AND $80
    JR Z,HaveSlot
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    AND $C0
    RRCA
    RRCA
    RRCA
    SCF
    RRA
    HaveSlot:
    OR C

    ; Function 0 of the device: each MSX-JE adds an entry of 4 bytes to the table, with what it can do, its slot
    ; and its address, and leaves HL after it.
    LD B,A
    LD DE,JE_DEVICE * $100
    POP HL
    PUSH HL
    CALL ExtendedBios
    POP DE

    ; The size of the table, and the number of entries in it.
    OR A
    SBC HL,DE
    JR Z,None
    SRA L
    SRA L
    LD B,L

    ; The first is taken that has bits 0 to 2 of what it can do 0.
    NextEntry:
    LD A,[DE]
    INC DE
    AND 7
    JR Z,Found
    INC DE
    INC DE
    INC DE
    DJNZ NextEntry
    None:
    SCF
    JR HaveResult
    Found:
    EX DE,HL
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    OR A
    HaveResult:
    PUSH AF
    LD HL,JE_TABLE_SIZE + 2             ; the table, and what was just pushed
    ADD HL,SP
    POP AF
    LD SP,HL
    RET C
    PUSH AF
    PUSH DE
    PUSH AF
    POP IY
    PUSH DE
    POP IX

    ; Its function 1, Inquiry, tells in BC how much memory it needs to be able to learn. The least it works with, in
    ; DE, isn't looked at.
    LD A,1
    CALL Bios::CallSlot
    PUSH BC

    ; That and <JE_WORK> bytes go from the top of BASIC's memory. With a disk, the disk ROM's record of the top has
    ; to follow.
    LD HL,JE_WORK
    ADD HL,BC
    EX DE,HL
    LD HL,[HighMemory]
    AND A
    SBC HL,DE
    LD [HighMemory],HL
    LD A,[HookDiskSectors]
    CP $C9
    JR Z,NoDisk
    LD [DiskMemoryTop],HL

    ; The stack is at the top of the memory, so it starts again below what was taken, with the return address alone.
    NoDisk:
    POP BC
    POP DE
    POP AF
    POP IX
    LD SP,HL
    PUSH IX
    PUSH BC
    PUSH AF
    PUSH DE
    CALL GetDriverWork
    LD [IX + DRIVER_CONVERTER],L
    LD [IX + DRIVER_CONVERTER + 1],H
    PUSH HL
    POP IY
    LD [IY + CONVERTER_CALL],$21        ; the code of `LD HL,nn`
    LD [IY + CONVERTER_CALL + 3],$F7    ; the code of `RST $30`
    LD [IY + CONVERTER_CALL + 7],$C9    ; the code of `RET`

    ; Keys that are waiting come back as the driver types them, and the work starts empty.
    CALL TakeKeysBack
    XOR A
    LD [IY + CONVERTER_STATE],A
    LD [IY + JE_RESULT],A
    LD [IY + JE_RESULT + 1],A
    LD DE,JE_WORK
    ADD HL,DE
    LD [IY + CONVERTER_CALL + 1],L
    LD [IY + CONVERTER_CALL + 2],H
    POP DE
    POP AF
    LD [IY + CONVERTER_CALL + 4],A
    LD [IY + CONVERTER_CALL + 5],E
    LD [IY + CONVERTER_CALL + 6],D

    .if MODEL = MODEL_FSA1WX
    ; Function 2, Invoke, starts it, with the size of its memory in DE. It may put texts of its own in the function
    ; keys, so the user's are saved before it, and put back after it.
    CALL SaveFunctionKeys
    POP DE
    LD A,2
    CALL CallJe
    .else
    ; The MSX-JE is only started when it is turned on.
    POP DE
    LD [IY + JE_SIZE],E
    LD [IY + JE_SIZE + 1],D
    RET
    .endif
.endproc

;; Puts the function keys' texts back as <SaveFunctionKeys> saved them.
;; In:    IY = the converter's work
.proc RestoreFunctionKeys
    CALL GetFunctionKeyPlaces
    DI
    LDIR
    EI
    RET
.endproc

;; Saves the function keys' texts, while the MSX-JE has its own there.
;; In:    IY = the converter's work
.proc SaveFunctionKeys
    CALL GetFunctionKeyPlaces
    EX DE,HL
    LDIR
    RET
.endproc

;; Gets what copies the function keys' texts back.
;; In:    IY = the converter's work
;; Out:   HL = the place they are saved in, DE = <FunctionKeys>, BC = the size of all 5 that the first line shows
;; Keeps: A
.proc GetFunctionKeyPlaces
    PUSH IY
    POP HL
    LD DE,JE_FUNCTION_KEYS
    ADD HL,DE
    LD DE,FunctionKeys
    LD BC,5 * 16
    RET
.endproc

;; Waits for a character with the cursor shown, and puts what is typed through the converter if that is on.
;; In:    IX = the driver's work
;; Out:   A = the character, or a byte of one
.proc ConvertKeys
    CALL ShowForInput
    CALL ConvertNext
    PUSH AF
    CALL HideAfterInput
    POP AF
    RET
.endproc

;; Gets the next character for <ConvertKeys>.
;; In:    IX = the driver's work
;; Out:   A = the character, or a byte of one
.proc ConvertNext
    CALL GetConverterWork
    JP Z,ConvertKanji

    ; The rest of a result comes first.
    LD L,[IY + JE_RESULT]
    LD H,[IY + JE_RESULT + 1]
    LD A,L
    OR H
    JP NZ,NextByte
    NextKey:
    BIT 1,[IY + CONVERTER_STATE]
    JR NZ,Dispatch
    CALL WaitForKey
    JR C,GotKey

    ; The converter was turned on or off.
    BIT 0,[IY + CONVERTER_STATE]
    JR NZ,TurnedOn

    .if MODEL = MODEL_FSA1ST
    ; Function 3, Release, ends it.
    LD A,3
    CALL CallJe
    .endif
    CALL RestoreFunctionKeys
    CALL HideConverterLine
    CALL NC,HomeAndClearJeLine
    Redraw:
    CALL RedrawFunctionKeys
    JR NextKey
    TurnedOn:
    CALL SaveFunctionKeys

    .if MODEL = MODEL_FSA1ST
    ; Function 2, Invoke, starts it, with the size of its memory in DE. It may put texts of its own in the function
    ; keys, so the user's were saved before it.
    LD E,[IY + JE_SIZE]
    LD D,[IY + JE_SIZE + 1]
    LD A,2
    CALL CallJe
    .endif
    LD A,4                              ; its function Clear
    CALL CallJe
    CALL ShowConverterLine
    CALL ClearJeLine
    JR Redraw

    ; Only characters that can be seen, and CTRL+A for the graphic ones, start the MSX-JE. While it has none of
    ; them, the others are read as always.
    GotKey:
    BIT 0,[IY + CONVERTER_STATE]
    JR Z,ReadPlain
    CP CHAR_GRAPHIC_HEADER
    JR Z,GiveKeys
    CP $20
    JR C,ReadPlain
    CP CHAR_RUBOUT
    JR Z,ReadPlain
    GiveKeys:
    CALL GiveRawKeys
    SET 1,[IY + CONVERTER_STATE]

    ; Function 6, Dispatch, lets it take the keys from the buffer. It returns a bit for each thing to do: bit 0 to
    ; show its text, bit 1 to fetch a result, and bit 2 when it has ended, so that keys are the driver's again.
    Dispatch:
    LD A,6
    CALL CallJe
    BIT 2,A
    JR Z,NotEnded
    CALL TakeKeysBack
    RES 1,[IY + CONVERTER_STATE]
    NotEnded:
    RRCA
    PUSH AF
    .if MODEL = MODEL_FSA1WX
    CALL C,ShowJeText
    .else
    CALL C,ShowJeTextAlone
    .endif
    POP AF
    RRCA
    JP NC,NextKey
    LD A,7                              ; its function Get Result
    CALL CallJe
    LD A,[HL]
    AND A
    JP Z,NextKey

    ; While there is a result to read, the buffer looks as if there was a key in it.
    LD A,[KeyBufferOut]
    LD [IY + JE_SAVED_KEY_OUT],A
    LD A,$80
    LD [KeyBufferOut],A

    ; The next byte of the result, and whether it is the last.
    NextByte:
    LD B,[HL]
    INC HL
    LD A,[HL]
    AND A
    JR NZ,HaveNext
    LD A,[IY + JE_SAVED_KEY_OUT]
    LD [KeyBufferOut],A
    LD HL,0
    HaveNext:
    LD [IY + JE_RESULT],L
    LD [IY + JE_RESULT + 1],H
    LD A,B
    RET
    ReadPlain:
    JP Bios::CharacterIn
.endproc

;; Waits for a key, and turns the converter on or off if it is CTRL+SPACE or GRAPH+SELECT.
;; In:    IY = the converter's work
;; Out:   carry = set for another key, with the key in A, which stays in the buffer, carry = clear if bit 0 of
;;   <CONVERTER_STATE> was changed
.proc WaitForKey
    PUSH IY
    PUSH IX
    CALL Bios::KeyWaiting
    POP IX
    POP IY
    JR Z,WaitForKey
    LD HL,[KeyBufferOut]
    LD A,[HL]
    CP $20
    JR NZ,NotSpace
    LD A,6                              ; the row of SHIFT, CTRL and GRAPH
    CALL Bios::ReadKeyRow
    AND 2                               ; CTRL
    JR Z,Toggle
    LD A,$20
    NotSpace:
    CP CHAR_SELECT                      ; SELECT
    SCF
    RET NZ
    LD A,6
    CALL Bios::ReadKeyRow
    AND 4                               ; GRAPH
    LD A,CHAR_SELECT
    SCF
    RET NZ
    Toggle:
    CALL Bios::ClearKeyBuffer
    LD A,[IY + CONVERTER_STATE]
    XOR 1                               ; on or off
    AND $FD                             ; and nothing was given to it yet
    LD [IY + CONVERTER_STATE],A
.endproc

;; Ends <GiveRawKeys>: the driver types full-width characters again, also for the keys that still wait.
;; In:    IY = the converter's work
;; Keeps: AF, HL
.proc TakeKeysBack
    PUSH HL
    PUSH AF
    PUSH IY
    POP HL
    LD BC,JE_WAITING_KEYS
    ADD HL,BC
    EX DE,HL
    PUSH DE
    LD HL,KanjiFlags
    DI
    RES 5,[HL]
    LD HL,[KeyBufferOut]
    LD B,0
    NextKey:
    LD A,[KeyBufferIn]
    CP L
    JR Z,PutBack
    LD A,[HL]
    LD [DE],A
    CALL NextKeyPlace
    INC DE
    INC B
    JR NextKey
    PutBack:
    POP DE
    LD A,B
    AND A
    JR Z,Done
    LD HL,[KeyBufferOut]
    LD [KeyBufferIn],HL
    TypeKey:
    LD A,[DE]
    PUSH BC
    CALL AddFullWidth
    POP BC
    INC DE
    DJNZ TypeKey
    Done:
    EI
    POP AF
    POP HL
    RET
.endproc

;; Puts the function keys back in the line of the converter, or hides the line, as it was before <ShowConverterLine>.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   carry = set if the function keys were shown again, or clear if the line is still to be cleared, which it also
;;   is when it is the converter's own
.proc HideConverterLine
    CALL HasRoomForLine
    RET NC
    BIT 2,[IY + CONVERTER_STATE]
    JR NZ,RedrawFunctionKeys
    XOR A
    LD [FunctionKeysShown],A
    RET
.endproc

;; Draws the line of the function keys again, if they are to be shown and the converter's line isn't in its place.
;; Out:   carry = set
;; Keeps: IX, IY
.proc RedrawFunctionKeys
    PUSH IY
    PUSH IX
    CALL ShowKeysAgain
    POP IX
    POP IY
    SCF
    RET
.endproc

;; Makes room for the converter's line in place of the function keys', unless it has a line of its own. Bit 2 of
;; <CONVERTER_STATE> remembers whether the keys were shown; it is always set for a line of its own.
;; In:    IX = the driver's work, IY = the converter's work
.proc ShowConverterLine
    SET 2,[IY + CONVERTER_STATE]
    LD A,[FunctionKeysShown]
    AND A
    RET NZ
    CALL HasRoomForLine
    RET NC
    RES 2,[IY + CONVERTER_STATE]

    ; If they weren't and the cursor is in the last line, the screen goes one line up.
    LD A,[CursorRow]
    LD B,A
    LD A,[ScreenLines]
    CP B
    JR NZ,TakeLine
    LD L,1
    PUSH IY
    CALL CloseLine
    POP IY
    LD A,[CursorRow]
    DEC A
    LD [CursorRow],A
    TakeLine:
    LD A,$FF
    LD [FunctionKeysShown],A
    RET
.endproc

;; Calls a function of the MSX-JE. It gives what the function does.
;; In:    A = the function; other registers as it needs them, IY = the converter's work
;; Keeps: IX, IY
.proc CallJe
    PUSH IY
    PUSH IX
    CALL CallOnSafeStack
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    POP IX
    POP IY
    RET
.endproc

;; Calls the MSX-JE through <CONVERTER_CALL>. If the stack is near the start of page 3, below $C100, it is in the
;; converter's work for the call. It gives what the function does.
;; In:    IY = the converter's work; the other registers for the function
.proc CallOnSafeStack
    EXX
    EX AF,AF'
    LD HL,0
    ADD HL,SP
    LD A,H
    CP $C1
    JR NC,CallNow
    EX DE,HL
    PUSH IY
    POP HL
    LD BC,JE_WORK
    ADD HL,BC
    LD SP,HL
    PUSH DE
    CALL CallNow
    EXX
    POP HL
    LD SP,HL
    EXX
    RET
.endproc

;; Calls the MSX-JE with the registers that <CallOnSafeStack> put aside.
;; In:    IY = the converter's work
.proc CallNow
    EX AF,AF'
    EXX
    JP [IY]
.endproc

.if MODEL = MODEL_FSA1ST
;; Shows the MSX-JE's text in the converter's line, as <ShowJeText> does. The first byte of a kanji that BASIC is
;; printing is kept from it.
;; In:    HL = the text, with control codes, up to a 0, IX = the driver's work, IY = the converter's work
.proc ShowJeTextAlone
    LD A,[IX + DRIVER_LEAD_BYTE]
    PUSH AF
    LD [IX + DRIVER_LEAD_BYTE],0
    CALL ShowJeText
    POP AF
    LD [IX + DRIVER_LEAD_BYTE],A
    RET
.endproc
.endif

;; Shows the MSX-JE's text in the converter's line.
;; In:    HL = the text, with control codes, up to a 0, IX = the driver's work, IY = the converter's work
.proc ShowJeText
    CALL InvertJeCursor
    NextCharacter:
    LD A,[HL]
    INC HL
    AND A
    JR Z,InvertJeCursor
    CALL PutJeCharacter
    JR NextCharacter
.endproc

;; Shows the converter's line again after the line was cleared for something else. Its text is lost, so the line is
;; empty. If the converter is off this does nothing.
;; In:    IX = the driver's work
.proc RedrawConverterLine
    CALL GetConverterWork
    BIT 0,[IY + CONVERTER_STATE]
    RET Z
    CALL GetConverterWork
    JP Z,ClearLine                      ; its own converter's line is only cleared
.endproc

;; Clears the MSX-JE's line, and shows its cursor.
;; In:    IX = the driver's work, IY = the converter's work
.proc ClearJeLine
    CALL HomeAndClearJeLine
.endproc

;; Shows or hides the cursor in the MSX-JE's line.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: HL, IY
.proc InvertJeCursor
    PUSH HL
    CALL GetConverterPlace
    LD E,0
    PUSH IY
    CALL InvertCursor
    POP IY
    POP HL
    RET
.endproc

;; Shows a character in the MSX-JE's line, or does a control code.
;; In:    A = the character, HL = the text after it, IX = the driver's work, IY = the converter's work
;; Out:   HL = the text after the parameter of a control code, if it has one
.proc PutJeCharacter
    CP CHAR_CLEAR_SCREEN                ; clear the line
    JR Z,HomeAndClearJeLine
    CP CHAR_CTRL_E                      ; clear the rest of it
    JR Z,HomeAndClearJeLine::ClearRest
    CP CHAR_BACKSPACE                   ; back one character
    JR Z,BackOneColumn
    CP $12                              ; show the next n characters inverted, which is ignored
    JR Z,SkipParameter
    CP $18                              ; go to a column
    JR Z,SetJeColumn
    CP $1A                              ; set the colors
    JR Z,SetJeColors

    ; Other codes from $10 to $1F have a parameter, which is skipped. Below that they have none.
    CP $10
    RET C
    CP $20
    INC HL
    RET C
    DEC HL
    PUSH HL
    LD HL,[ForegroundColor]
    PUSH HL
    LD L,[IY + JE_COLORS]
    LD H,[IY + JE_COLORS + 1]
    LD [ForegroundColor],HL
    LD C,A
    CALL GetConverterPlace
    PUSH IY
    CALL DrawHalf
    POP IY
    INC [IY + JE_COLUMN]
    POP HL
    LD [ForegroundColor],HL
    POP HL
    RET
.endproc

;; Goes to the start of the MSX-JE's line, and clears it.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: HL, IY
.proc HomeAndClearJeLine
    LD [IY + JE_COLUMN],1
    ClearRest:
    PUSH HL
    CALL GetConverterPlace
    PUSH IY
    CALL EraseToEdge
    POP IY
    POP HL
    RET
.endproc

;; Goes back one column in the MSX-JE's line, and clears it. The driver mustn't take the space for the second byte of a
;; kanji that BASIC is printing.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: HL, IY
.proc BackOneColumn
    PUSH HL
    DEC [IY + JE_COLUMN]
    CALL GetConverterPlace
    .if MODEL = MODEL_FSA1WX
    LD A,[IX + DRIVER_LEAD_BYTE]
    PUSH AF
    LD [IX + DRIVER_LEAD_BYTE],0
    .endif
    LD C,$20
    PUSH IY
    CALL DrawHalf
    POP IY
    .if MODEL = MODEL_FSA1WX
    POP AF
    LD [IX + DRIVER_LEAD_BYTE],A
    .endif
    POP HL
    RET
.endproc

;; Skips the parameter of a control code.
;; In:    HL = the parameter
;; Out:   HL = the address after it
.proc SkipParameter
    LD A,[HL]
    INC HL
    RET
.endproc

;; Goes to the column in the parameter.
;; In:    HL = the parameter, IY = the converter's work
;; Out:   HL = the address after it
.proc SetJeColumn
    LD A,[HL]
    INC HL
    LD [IY + JE_COLUMN],A
    RET
.endproc

;; Sets the colors: that of the characters in the high four bits of the parameter, and of what is behind them in the low
;; ones. SCREEN 8 takes the byte for what is behind, and the opposite color for the characters.
;; In:    HL = the parameter, IX = the driver's work, IY = the converter's work
;; Out:   HL = the address after it
.proc SetJeColors
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 7
    LD A,[HL]
    JR Z,Screen8
    AND $0F
    LD [IY + JE_COLORS + 1],A
    LD A,[HL]
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    .if MODEL = MODEL_FSA1WX
    LD [IY + JE_COLORS],A
    INC HL
    RET
    .else
    JR PutTextColor
    .endif
    Screen8:
    LD [IY + JE_COLORS + 1],A
    CPL
    .if MODEL = MODEL_FSA1ST
    PutTextColor:
    .endif
    LD [IY + JE_COLORS],A
    INC HL
    RET
.endproc

;; Gets the place in the converter's line that is next.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   H = <JE_COLUMN>, L = the line, which is 25 if it has one of its own
;; Keeps: BC, DE
.proc GetConverterPlace
    LD HL,[ScreenLines]                 ; H is overwritten
    LD H,[IY + JE_COLUMN]
    CALL HasRoomForLine
    RET C
    LD L,$19
    RET
.endproc

;; Asks whether the converter is on, and has a line of its own under those that BASIC knows.
;; In:    IX = the driver's work
;; Out:   carry = set if not
;; Keeps: BC, DE, HL
.proc HasOwnLine
    CALL GetConverterWork
    BIT 0,[IY + CONVERTER_STATE]
    SCF
    RET Z
.endproc

;; Asks whether the screen has room for a line of the converter's own: from SCREEN 5 on, if it is interlaced.
;; In:    IX = the driver's work
;; Out:   carry = set if not
;; Keeps: BC, DE, HL
.proc HasRoomForLine
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    RET C
    LD A,[IX + DRIVER_MODE]
    BIT 7,A
    RET NZ
    SCF
    RET
.endproc

;; Has the keys typed as the BIOS does it, as the MSX-JE wants them, and changes back those that wait: a hiragana of two
;; bytes becomes the half-wide katakana of one. Other characters of two bytes are lost.
;; In:    IY = the converter's work
.proc GiveRawKeys
    PUSH IY
    POP HL
    LD BC,JE_WAITING_KEYS
    ADD HL,BC
    EX DE,HL
    PUSH DE
    LD HL,KanjiFlags
    DI
    SET 5,[HL]                          ; <KanjiFlags>: keys are for a converter
    LD HL,[KeyBufferOut]
    LD B,0
    NextKey:
    LD A,[KeyBufferIn]
    CP L
    JR Z,PutBack
    LD A,[HL]
    LD [DE],A
    CALL NextKeyPlace
    INC DE
    INC B
    JR NextKey
    PutBack:
    POP DE
    LD A,B
    AND A
    JR Z,Done
    LD HL,[KeyBufferOut]
    NextCharacter:
    LD A,[DE]
    CALL IsSingleByte
    JR C,PutByte
    DEC B
    JR Z,SetEnd
    PUSH BC
    LD B,A
    INC DE
    LD A,[DE]
    LD C,A
    CALL GetRowAndPlace
    CP 4                                ; the row of hiragana
    LD A,C
    POP BC
    JR NZ,Next

    ; The place in the row, from 1, gives the katakana of one byte. A sound mark that would follow it is lost.
    PUSH HL
    PUSH BC
    LD C,A
    LD B,0
    LD HL,HalfKana - 2
    ADD HL,BC
    ADD HL,BC
    LD A,[HL]
    POP BC
    POP HL
    PutByte:
    LD [HL],A
    CALL NextKeyPlace
    Next:
    INC DE
    DJNZ NextCharacter
    SetEnd:
    LD [KeyBufferIn],HL
    Done:
    EI
    RET
.endproc
