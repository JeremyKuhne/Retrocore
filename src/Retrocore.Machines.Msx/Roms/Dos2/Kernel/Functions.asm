; retrocore: style=strict

;; The kernel's entry for programs, which goes to the function whose number is in C, and the functions for the console.
;;
;; <CallFunction> is where every call of MSX-DOS arrives after the jump at $0005 has put the kernel into the pages 0 and
;; 2. The functions get the registers as the program set them, and may change all of them. The error code that they give
;; in A is also kept, for <GetLastError>.

;; Does a function of MSX-DOS.
;; In: C = the function's number, a DOS_ name of `Functions.asm`, and the function's own registers
;; Out: A = the error code, and the function's own registers
.proc CallFunction
    EI
    CALL HookFunction
    CALL DispatchFunction
    LD [LastError],A
    RET
.endproc

;; Goes to a function.
;; In: C = its number
.proc DispatchFunction
    PUSH HL
    PUSH BC
    EX AF,AF'
    LD A,[PrintTicks]                   ; characters wait for the screen
    DEC A
    CALL Z,FlushScreen                  ; and their time has come
    LD A,C
    CP FUNCTION_COUNT
    JR C,HaveNumber
    LD C,9                              ; this one isn't in the kernel
    HaveNumber:
    EX AF,AF'
    LD B,0
    LD HL,FunctionTable
    ADD HL,BC
    ADD HL,BC
    LD C,[HL]                           ; the return goes to it
    INC HL
    LD H,[HL]
    LD L,C
    LD IY,RingEnd
    POP BC
    EX [SP],HL
    RET
.endproc

;; Stands for the numbers without a function.
;; Out: A = <DOSERR_IBDOS>, HL = 0
.proc UnknownFunction
    LD A,DOSERR_IBDOS
    LD HL,0
    RET
.endproc

;; The number of functions, with the unused ones.
FUNCTION_COUNT = (FunctionTableEnd - FunctionTable) / 2

;; The routine of each function. Those that this table lacks are either unused or done before a call gets here:
;; <DOS_STROUT>, <DOS_DEFAB> and <DOS_DEFER> are, since they need the program's memory or the kernel's page 3.
FunctionTable:
    .word TerminateZero, ReadShownCharacter, WriteCharacter, ReadAuxiliary, WriteAuxiliary
    .word WritePrinter, DirectConsole, ReadDirect, ReadWithoutEcho, UnknownFunction
    .word ReadLine, GetConsoleStatus, GetCpmVersion, ResetDisks, SelectDrive
    .word OpenBlock, CloseBlock, SearchFirstBlock, SearchNextBlock, DeleteBlock
    .word ReadNextRecord, WriteNextRecord, MakeBlock, RenameBlock, GetDriveBits
    .word GetCurrentDrive, SetTransferAddress, CountFreeClusters, UnknownFunction, UnknownFunction
    .word UnknownFunction, UnknownFunction, UnknownFunction, ReadRandomRecord, WriteRandomRecord
    .word GetBlockSize, SetRandomRecord, UnknownFunction, WriteBlocks, ReadBlocks
    .word WriteRandomRecordCleared, UnknownFunction, GetDate, SetDate, GetTime
    .word SetTime, SetVerify, ReadDiskSectors, WriteDiskSectors, FillParameters
    .word UnknownFunction, UnknownFunction, UnknownFunction, UnknownFunction, UnknownFunction
    .word UnknownFunction, UnknownFunction, UnknownFunction, UnknownFunction, UnknownFunction
    .word UnknownFunction, UnknownFunction, UnknownFunction, UnknownFunction, FindFirst
    .word FindNext, FindNew, OpenPath, CreateFile, CloseHandle
    .word EnsureHandle, DuplicateHandle, ReadHandle, WriteHandle, SeekHandle
    .word ControlHandle, TestHandle, DeleteFile, RenameFile, MoveFile
    .word ControlAttributes, ControlTime, DeleteHandle, RenameHandle, MoveHandle
    .word ControlHandleAttributes, ControlHandleTime, GetTransferAddress, GetVerify, GetDirectory
    .word ChangeDirectory, ParseWholePath, ParseFileName, CheckCharacter, GetWholePath
    .word WriteChangedBuffers, ForkProcess, JoinProcess, Terminate, UnknownFunction
    .word UnknownFunction, GetLastError, GiveErrorText, Format, RamDisk
    .word SetBufferCount, AssignDrive, GetItem, SetItem, FindItemName
    .word SetDiskCheck, GetVersion, Redirect

FunctionTableEnd:

;; Empties the ring of lines typed before.
.proc StartConsole
    LD HL,LineRing
    LD [RingPlace],HL
    LD [RingEnd],HL
    LD DE,ConsoleLine
    EX DE,HL
    OR A
    SBC HL,DE
    EX DE,HL
    Clear:
    LD [HL],13
    INC HL
    DEC DE
    LD A,D
    OR E
    JR NZ,Clear
    LD [HasLines],A
.endproc

;; Forgets a character that waits, and the printer's echo.
;; Out: A = 0
.proc ResetConsole
    XOR A
    LD [KeyAhead],A
    LD [PrinterEcho],A
    RET
.endproc

;; Reads a character from standard input and shows it. Function <DOS_CONIN>.
;; Out: A = 0, L = the character, H = 0
.proc ReadShownCharacter
    CALL ReadWithoutEcho
    PUSH HL
    LD A,L
    CALL IsPrinted                      ; keys such as escape aren't shown
    CALL NC,ShowTab
    POP HL
    XOR A
    RET
.endproc

;; Writes a character to standard output. Function <DOS_CONOUT>.
;; In: E = the character
;; Out: A = 0, HL = 0
.proc WriteCharacter
    LD A,E
    CALL ShowAndCheck
    XOR A
    LD H,A
    LD L,A
    RET
.endproc

;; Reads a character from standard input. Function <DOS_INNOE>.
;; Out: A = 0, L = the character, H = 0
.proc ReadWithoutEcho
    BIT 0,[IY+Redirection-KernelState]
    LD C,$FF                            ; with checks, as text
    JR NZ,ReadStandardInput
    CALL WaitForKey
    LD L,A
    XOR A
    LD H,A
    RET
.endproc

;; Tells whether a key waits. Function <DOS_CONST>.
;; Out: A = 0, L = $FF if one waits, else 0, H = 0
.proc GetConsoleStatus
    CALL CheckKey
    LD L,A
    XOR A
    LD H,A
    RET
.endproc

;; Writes a character without looking at the keyboard, or reads one if there is one. Function <DOS_DIRIO>.
;; In: E = the character, or $FF to read
;; Out: A = 0, L = the character read, or 0, H = 0
.proc DirectConsole
    LD A,E
    INC A
    JR Z,Read
    BIT 1,[IY+Redirection-KernelState]
    LD A,E
    LD C,0                              ; as binary
    JR NZ,WriteStandardOutput
    CALL BiosCharacterOut
    XOR A
    LD H,A
    LD L,A
    RET
    Read:
    BIT 0,[IY+Redirection-KernelState]
    LD C,0
    JR NZ,ReadStandardInput
    LD HL,KeyAhead
    CP [HL]
    JR NZ,ReadDirect::FromKeyboard
    CALL BiosKeyWaiting
    JR NZ,ReadDirect::FromKeyboard
    LD L,A
    LD H,A
    RET
.endproc

;; Reads a character without looking for control keys. Function <DOS_DIRIN>.
;; Out: A = 0, L = the character, H = 0
.proc ReadDirect
    BIT 0,[IY+Redirection-KernelState]
    LD C,0                              ; as binary
    JR NZ,ReadStandardInput
    FromKeyboard:
    LD A,[KeyAhead]
    OR A
    CALL Z,BiosCharacterIn
    LD L,A
    XOR A
    LD H,A
    LD [KeyAhead],A
    RET
.endproc

;; Reads a character from handle 0, and ends the program when that fails.
;; In: C = the way to read, bit 5 set for text
;; Out: A = 0, L = the character, H = 0
.proc ReadStandardInput
    LD B,0
    PUSH BC
    CALL ReadHandleByte
    POP DE
    OR A
    JR NZ,InputFailed
    OR E
    JR Z,Done
    LD A,B
    SUB 3                               ; Ctrl+C in a file read as text ends the program too
    JR Z,InputFailed
    Done:
    LD L,B
    XOR A
    LD H,A
    RET
.endproc

;; Writes a character to handle 1, and ends the program when that fails.
;; In: A = the character, C = the way to write, bit 5 set for text
;; Out: A = 0, HL = 0
.proc WriteStandardOutput
    LD B,1
    JR WritePrinter::ToHandle
.endproc

;; Reads a character from handle 3. Function <DOS_AUXIN>.
;; Out: A = 0, L = the character, H = 0
.proc ReadAuxiliary
    LD B,3
    LD C,$FF
    CALL ReadHandleByte
    OR A
    LD L,B
    LD H,A
    RET Z
.endproc

;; Ends the program for an error of standard input or the auxiliary device.
;; In: A = the error's code
.proc InputFailed
    LD C,DOSERR_INERR
    JR WritePrinter::Abort
.endproc

;; Writes a character to handle 3. Function <DOS_AUXOUT>.
;; In: E = the character
;; Out: A = 0, HL = 0
.proc WriteAuxiliary
    LD B,3
    JR WritePrinter::AsText
.endproc

;; Writes a character to handle 4. Function <DOS_LSTOUT>.
;; In: E = the character
;; Out: A = 0, HL = 0
.proc WritePrinter
    LD B,4
    AsText:
    LD C,$FF
    LD A,E
    ToHandle:
    CALL WriteHandleByte
    OR A
    LD L,A
    LD H,A
    RET Z
    LD C,DOSERR_OUTERR
    Abort:
    LD B,A                              ; the error is the second code
    LD A,C
    CALL AbortProgram
    Forever:
    JR Forever
.endproc

;; Reads a line. Function <DOS_BUFIN>.
;;
;; From the keyboard it can be edited, and lines typed before come back.
;; In: DE = the address of the line: a byte with the most characters, one for their number, and their places
;; Out: A = 0, HL = 0
.proc ReadLine
    PUSH DE
    BIT 0,[IY+Redirection-KernelState]
    JR NZ,FromFile
    XOR A
    CALL EditLine
    JR Finish
    FromFile:
    EX DE,HL
    LD B,[HL]
    LD C,0
    INC HL
    PUSH HL
    NextCharacter:
    PUSH HL
    PUSH BC
    LD C,$FF
    CALL ReadStandardInput
    LD A,L
    POP BC
    POP HL
    OR A
    JR Z,NextCharacter
    CP 10                               ; a line feed is left out
    JR Z,NextCharacter
    CP 13                               ; the end
    JR Z,End
    LD E,A
    LD A,B
    CP C
    JR Z,Full
    INC C                               ; it fits
    INC HL
    LD [HL],E
    LD A,E
    PUSH HL
    PUSH BC
    CALL ShowAndCheck
    JR Next
    Full:
    PUSH HL
    PUSH BC
    LD A,7                              ; a bell for each character that doesn't fit
    CALL BiosCharacterOut
    Next:
    POP BC
    POP HL
    JR NextCharacter
    End:
    POP HL
    LD [HL],C
    CALL ShowAndCheck

    ; Put a return after the text if there is room.
    Finish:
    POP HL
    PUSH HL
    LD A,[HL]
    INC HL
    CP [HL]
    JR Z,Skip
    LD E,[HL]
    LD D,0
    ADD HL,DE
    INC HL
    LD [HL],13
    Skip:
    POP DE
    XOR A
    LD L,A
    LD H,A
    RET
.endproc

;; Reads a line from the keyboard, and keeps it in the ring of lines.
;; In: A = <LineForDevice>, DE = the address of the line, as for <ReadLine>
.proc EditLine
    LD [LineForDevice],A
    INC DE
    XOR A
    LD [DE],A
    DEC DE
    LD [RecalledLength],A
    Again:
    PUSH DE
    CALL TypeLine
    POP DE
    DEC A                               ; the key for the line before
    JR Z,Before
    DEC A                               ; the key for the line after
    JR Z,After
    INC DE
    LD A,[DE]
    OR A
    RET Z
    LD B,A
    LD [HasLines],A

    ; An old line that comes back as it was isn't kept again.
    LD A,[RecalledLength]
    OR A
    JR Z,Keep
    PUSH DE
    PUSH BC
    LD HL,[RingPlace]
    Compare:
    INC DE
    LD A,[DE]
    CP [HL]
    JR NZ,Differs
    CALL NextRingByte
    DJNZ Compare
    LD A,[HL]
    CP 13
    Differs:
    POP BC
    POP DE
    JR Z,SetPlace
    Keep:
    LD HL,[RingEnd]
    CopyIt:
    INC DE
    LD A,[DE]
    LD [HL],A
    CALL NextRingByte
    DJNZ CopyIt
    LD A,[HL]
    LD [HL],13
    CALL NextRingByte
    LD [RingEnd],HL
    SetPlace:
    LD [RingPlace],HL

    ; The bytes up to the next line's end belong to a line that is now partly gone.
    ClearRest:
    CP 13
    RET Z
    LD A,[HL]
    LD [HL],13
    CALL NextRingByte
    JR ClearRest
    Before:
    LD A,[HasLines]
    OR A
    JR Z,Again                          ; no line was typed yet
    LD HL,[RingPlace]
    SkipReturns:
    CALL LastRingByte
    LD A,[HL]
    CP 13
    JR Z,SkipReturns
    SkipLine:
    CALL LastRingByte
    LD A,[HL]
    CP 13
    JR NZ,SkipLine
    CALL NextRingByte
    JR Recall
    After:
    LD A,[HasLines]
    OR A
    JR Z,Again
    LD HL,[RingPlace]
    SkipOver:
    LD A,[HL]
    CP 13
    CALL NextRingByte
    JR NZ,SkipOver
    SCF
    SkipEmpty:
    CALL NC,NextRingByte
    LD A,[HL]
    CP 13
    JR Z,SkipEmpty
    Recall:
    LD [RingPlace],HL
    PUSH DE
    LD A,[DE]
    LD B,A
    INC DE
    INC DE
    LD C,$FF
    CopyBack:
    LD A,[HL]
    LD [DE],A
    INC C
    CALL NextRingByte
    CP 13
    INC DE
    JR Z,SetLength
    DJNZ CopyBack
    INC C                               ; it fills the line, or was too long
    SetLength:
    POP DE
    INC DE
    LD A,C
    LD [DE],A
    DEC DE
    LD [RecalledLength],A
    JP Again
.endproc

;; Goes on in the ring.
;; In: HL = a place in <LineRing>
;; Out: HL = the next place
;; Keeps: AF, BC, DE
.proc NextRingByte
    PUSH AF
    PUSH DE
    LD DE,ConsoleLine - 1
    OR A
    SBC HL,DE
    ADD HL,DE
    INC HL
    JR NZ,Done
    LD HL,LineRing
    Done:
    POP DE
    POP AF
    RET
.endproc

;; Goes back in the ring.
;; In: HL = a place in <LineRing>
;; Out: HL = the place before
;; Keeps: AF, BC, DE
.proc LastRingByte
    PUSH AF
    PUSH DE
    LD DE,LineRing
    OR A
    SBC HL,DE
    ADD HL,DE
    DEC HL
    JR NZ,Done
    LD HL,ConsoleLine - 1
    Done:
    POP DE
    POP AF
    RET
.endproc

;; Reads a line from the keyboard, which the keys change on the way.
;;
;; The line starts with <RecalledLength> characters of an old one, after which the cursor is.
;; In: DE = the address of the line, as for <ReadLine>
;; Out: A = 0 for the return key, 1 for the line before, 2 for the line after
.proc TypeLine
    LD HL,[Column]
    LD [LineColumn],HL
    LD [LineRight],HL
    EX DE,HL
    StartAgain:
    LD C,[HL]                           ; the most characters
    INC HL
    LD [LineText],HL
    LD A,[HL]
    OR A
    LD B,A
    JR Z,HaveOld
    INC HL
    CALL ShowCharacters
    DEC HL
    LD A,B
    HaveOld:
    LD [LineCount],A
    XOR A
    CALL SetInsert

    ; A key's routine returns to here, with the address before the cursor's character in HL and its place in B. C has
    ; the most characters.
    NextKey:
    LD DE,NextKey                       ; the routines for keys return to it
    PUSH DE
    PUSH HL
    LD HL,LineCount
    LD A,[HL]
    CP B
    JR NC,HaveCount
    LD [HL],B
    HaveCount:
    POP HL
    CALL WaitForKey
    OR A
    RET Z
    CP 10                               ; the line feed key does nothing
    RET Z
    CP 13
    JP Z,EndLine
    CP $1D                              ; the cursor left
    JP Z,CursorLeft
    CP $1C                              ; the cursor right
    JP Z,CursorRight
    CP $7F                              ; delete
    JP Z,DeleteHere
    CP 8                                ; back space
    JP Z,DeleteBefore
    CP $12                              ; insert
    JP Z,ToggleInsert
    CP $1B                              ; escape
    JR Z,Escape
    CP $18                              ; Ctrl+X
    JR Z,Escape
    CP $15                              ; Ctrl+U
    Escape:
    JP Z,StartOver
    CP $1E                              ; the cursor up
    JP Z,WantBefore
    CP $1F                              ; the cursor down
    JP Z,WantAfter
    CP $0B                              ; home
    JP Z,CursorHome

    ; Any other key is a character. A Kanji takes the place of two.
    LD E,A
    LD A,[LineInsertMode]
    OR A
    JP NZ,Insert
    LD A,[LineCount]
    CP B
    JR Z,AtEnd                          ; the cursor is at the end
    INC HL
    LD A,E
    CALL IsKanjiFirst
    JR NC,Over                          ; the new one is no Kanji
    LD A,[LineCount]
    DEC A
    CP B
    JR NZ,KanjiOver                     ; one character is left of the old line
    INC A                               ; which a Kanji makes one longer
    CP C
    DEC HL
    JP NC,NoRoomForKanji                ; it doesn't fit
    INC HL
    INC A
    LD [LineCount],A
    KanjiOver:
    LD A,[HL]
    CALL IsKanjiFirst
    INC HL
    CALL NC,BlankSecondHalf             ; a Kanji after a single character there loses its first half
    DEC HL
    JR StoreKanji
    Over:
    CALL BlankSecondHalf
    JR C,StoreOne
    LD A,[HL]
    CP $20
    JR C,StoreOne
    LD A,E
    CP $20
    JR C,StoreOne
    JR PutSimple
    AtEnd:
    CP C
    JR NC,NoRoom
    LD A,E
    CALL IsKanjiFirst
    JR C,InsertKanji
    INC HL

    ; A simple character for a simple character can go straight to the screen.
    PutSimple:
    LD [HL],E
    LD A,E
    INC B
    CALL ShowKey
    CALL SetRight
    RET
    Insert:
    LD A,E
    CALL IsKanjiFirst
    JR NC,InsertOne
    InsertKanji:
    LD A,[LineCount]
    INC A
    CP C
    JR NC,NoRoomForKanji
    INC A
    LD [LineCount],A
    DEC A
    DEC A
    SUB B
    JR Z,SetKanji
    PUSH DE
    PUSH BC
    LD C,A                              ; move the rest by two places
    LD B,0
    ADD HL,BC
    LD D,H
    LD E,L
    INC DE
    INC DE
    LDDR
    POP BC
    POP DE
    SetKanji:
    INC HL
    StoreKanji:
    LD [HL],E
    INC HL
    CALL WaitForKey                     ; the second half
    LD [HL],A
    DEC HL
    CALL ShowFromHere
    INC B
    INC B
    JP SetCursor
    InsertOne:
    LD A,[LineCount]
    CP C
    JR NC,NoRoom
    INC A
    LD [LineCount],A
    DEC A
    SUB B
    JR Z,SetOne
    PUSH DE
    PUSH BC
    LD C,A                              ; move the rest by one place
    LD B,0
    ADD HL,BC
    LD D,H
    LD E,L
    INC DE
    LDDR
    POP BC
    POP DE
    SetOne:
    INC HL
    StoreOne:
    LD [HL],E
    CALL ShowFromHere
    INC B
    JP SetCursor
    NoRoomForKanji:
    CALL WaitForKey                     ; drop the second half
    NoRoom:
    LD A,7                              ; a bell
    PUSH BC
    PUSH HL
    CALL BiosCharacterOut
    POP HL
    POP BC
    RET
.endproc

;; Changes between writing over the old characters and putting new ones in.
.proc ToggleInsert
    LD A,[LineInsertMode]
    CPL
.endproc

;; Sets <LineInsertMode> and the cursor's form with it.
;; In: A = 0 to write over, else to insert
;; Keeps: BC, DE, HL
.proc SetInsert
    LD [LineInsertMode],A
    OR A
    LD A,'y'                            ; a low cursor
    JR NZ,Skip
    DEC A                               ; or "x", a full one
    Skip:
    PUSH BC
    PUSH HL
    PUSH DE
    PUSH AF
    LD A,$1B
    CALL BiosCharacterOut
    POP AF
    CALL BiosCharacterOut
    LD A,'4'
    CALL BiosCharacterOut
    POP DE
    POP HL
    POP BC
    RET
.endproc

;; Moves the cursor over a character.
.proc CursorRight
    LD A,[LineCount]
    CP B
    RET Z
    INC HL
    INC B
    LD A,[HL]
    CALL IsKanjiFirst
    JP NC,ShowKey
    CALL ShowKey
    INC HL
    INC B
    LD A,[HL]
    JP ShowKey
.endproc

;; Moves the cursor to the start of the line.
.proc CursorHome
    LD A,B
    OR A
    RET Z
    LD B,0
    JR SetCursor
.endproc

;; Moves the cursor back by a character.
.proc CursorLeft
    LD A,B
    OR A
    RET Z
    DEC B
.endproc

;; Moves the cursor to a character, or for the second half of a Kanji to the first.
;;
;; It counts the columns up to there, and sends as many back spaces as there are from the cursor to it.
;; In: B = the number of the character
;; Out: B = the number of the character, HL = the address before it
.proc SetCursor
    LD HL,[LineText]
    LD DE,[LineColumn]
    PUSH BC
    INC B
    JR NextCharacter
    Character:
    INC HL
    LD A,[HL]
    CALL IsKanjiFirst
    JR NC,OneByte
    INC HL
    DJNZ TwoColumns
    DEC HL                              ; the second half of a Kanji: back to the first
    DEC HL
    POP BC
    DEC B
    PUSH BC
    JR GoBack
    OneByte:
    CP 9                                ; a tab
    JR NZ,NotTab
    LD A,E
    OR %00000111
    LD E,A
    JR OneColumn
    NotTab:
    CP ' '
    JR NC,OneColumn
    TwoColumns:
    INC DE
    OneColumn:
    INC DE
    NextCharacter:
    DJNZ Character
    GoBack:
    PUSH HL
    LD HL,[Column]
    OR A
    SBC HL,DE
    JR Z,Done
    BackSpace:
    LD A,8
    CALL ShowKey
    DEC HL
    LD A,H
    OR L
    JR NZ,BackSpace
    Done:
    POP HL
    POP BC
    RET
.endproc

;; Deletes the character before the cursor.
.proc DeleteBefore
    LD A,B
    OR A
    RET Z
    DEC B
    CALL SetCursor
.endproc

;; Deletes the character at the cursor.
.proc DeleteHere
    LD A,[LineCount]
    CP B
    RET Z
    DEC A
    LD [LineCount],A
    SUB B
    JR Z,ShowRest
    LD E,A
    INC HL
    LD A,[HL]
    DEC HL
    CALL IsKanjiFirst                   ; a Kanji takes two bytes away
    LD A,E
    JR NC,DeleteOne
    PUSH HL
    LD HL,LineCount
    DEC [HL]
    POP HL
    DEC A
    JR Z,ShowRest
    PUSH BC
    PUSH HL
    LD C,A
    LD B,0
    INC HL
    LD D,H
    LD E,L
    INC HL
    INC HL
    LDIR
    POP HL
    POP BC
    JR ShowRest
    DeleteOne:
    PUSH BC
    PUSH HL
    LD C,A
    LD B,0
    INC HL
    LD D,H
    LD E,L
    INC HL
    LDIR
    POP HL
    POP BC
    ShowRest:
    INC HL
    CALL ShowFromHere
    DEC HL
    JP SetCursor
.endproc

;; Empties the line, on the screen too.
;; Out: B = 0
;; Keeps: C
.proc ClearLine
    XOR A
    CP B
    LD B,A
    CALL NZ,SetCursor
    CALL ClearShown
    LD B,0
    CALL SetCursor
    LD HL,[LineText]
    LD [HL],0
    DEC HL
    RET
.endproc

;; Empties the line and starts again.
.proc StartOver
    CALL ClearLine
    POP DE
    JP TypeLine::StartAgain
.endproc

;; Ends the line: shows the rest of it, and sets its length.
;; Out: A = 0, to the caller of <TypeLine>
.proc EndLine
    INC HL
    CALL ShowFromHere
    LD HL,[LineText]
    LD A,[LineCount]
    LD [HL],A
    XOR A
    CALL SetInsert
    LD A,13
    CALL ShowKey
    POP HL
    XOR A
    RET
.endproc

;; Ends the line to have the one before.
;; Out: A = 1, to the caller of <TypeLine>
.proc WantBefore
    POP HL
    CALL ClearLine
    LD A,1
    RET
.endproc

;; Ends the line to have the one after.
;; Out: A = 2, to the caller of <TypeLine>
.proc WantAfter
    POP HL
    CALL ClearLine
    LD A,2
    RET
.endproc

;; Makes the second half of a Kanji a space, before the first is written over. HL stays the same.
;; In: HL = the address of the character
.proc BlankSecondHalf
    LD A,[HL]
    CALL IsKanjiFirst
    RET NC
    INC HL
    LD [HL],' '
    DEC HL
    RET
.endproc

;; Clears what the line has on the screen, from the cursor on.
;; Keeps: BC, DE, HL
.proc ClearShown
    PUSH BC
    PUSH DE
    PUSH HL
    JR ShowFromHere::ClearRest
.endproc

;; Shows the line from the cursor on, and clears what was longer before.
;; In: B = the number of the character, HL = its address
;; Keeps: BC, DE, HL
.proc ShowFromHere
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,[LineCount]
    SUB B
    LD B,A
    CALL ShowCharacters
    ClearRest:
    LD DE,[Column]
    LD HL,[LineRight]
    OR A
    SBC HL,DE
    JR Z,EraseLine
    JR C,EraseLine
    Space:
    LD A,' '
    CALL ShowKey
    DEC HL
    LD A,H
    OR L
    JR NZ,Space
    LD [LineRight],DE

    ; Escape K erases the line on the screen from the cursor on.
    EraseLine:
    LD A,$1B
    CALL BiosCharacterOut
    LD A,'K'
    CALL BiosCharacterOut
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Shows characters of the line.
;; In: B = their number, HL = the address of the first
;; Out: HL = the address after the last
;; Keeps: BC
.proc ShowCharacters
    PUSH BC
    INC B
    JR Count
    Next:
    LD A,[HL]
    CALL ShowKey
    CALL SetRight
    INC HL
    Count:
    DJNZ Next
    POP BC
    RET
.endproc

;; Keeps the column of the cursor in <LineRight> if it is further right. A stays the same.
;; Keeps: BC, DE, HL
.proc SetRight
    PUSH HL
    PUSH BC
    LD HL,[LineRight]
    LD BC,[Column]
    OR A
    SBC HL,BC
    JR NC,Done
    LD [LineRight],BC
    Done:
    POP BC
    POP HL
    RET
.endproc

;; Shows a character, and a control key as ^ with its letter.
;; In: A = the character
;; Keeps: BC, DE, HL
.proc ShowKey
    PUSH BC
    PUSH DE
    PUSH HL
    CALL IsPrinted
    JR NC,ShowIt
    PUSH AF
    LD A,'^'
    CALL ShowByte
    POP AF
    ADD A,$40
    ShowIt:
    CALL ShowByte
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Shows a character, for a function or for the device CON.
;; In: A = the character
.proc ShowByte
    LD B,A
    LD A,[LineForDevice]
    OR A
    LD A,B
    JP Z,ShowTab
    JP ShowForDevice
.endproc

;; Tells whether a character is shown as it is.
;; In: A = the character
;; Out: carry = set if it is shown as a control key
;; Keeps: A, BC, DE, HL
.proc IsPrinted
    CP 13
    RET Z
    CP 10
    RET Z
    CP 9                                ; a tab
    RET Z
    CP 8
    RET Z
    CP $7F
    RET Z
    CP ' '
    RET
.endproc

;; Looks for control keys and writes a character.
;; In: A = the character
.proc ShowAndCheck
    PUSH AF
    CALL CheckKey
    POP AF
.endproc

;; Writes a character to standard output, with spaces for a tab.
;; In: A = the character
.proc ShowTab
    CP 9                                ; a tab
    JR NZ,ShowOne
    Space:
    LD A,' '
    CALL ShowOne
    LD A,[Column]
    AND 7
    JR NZ,Space
    RET
.endproc

;; Writes a character to standard output, and counts its column.
;; In: A = the character
.proc ShowOne
    LD HL,[Column]
    CALL MoveColumn
    LD [Column],HL
    BIT 1,[IY+Redirection-KernelState]
    JP Z,ShowAndEcho
    LD C,$FF                            ; as text
    JP WriteStandardOutput
.endproc

;; Looks whether a key waits, and does what control keys ask for.
;;
;; The key is read, and kept in <KeyAhead>.
;; Out: A = $FF if a key waits, else 0
.proc CheckKey
    CALL BiosKeyWaiting
    LD B,A
    LD A,[KeyAhead]
    OR A
    JR NZ,Waits
    LD A,B
    OR A
    RET Z
    CALL BiosCharacterIn
    CALL HandleKey
    OR A
    RET Z
    LD [KeyAhead],A
    Waits:
    XOR A
    DEC A
    RET
.endproc

;; Waits for a key, and does what control keys ask for.
;; Out: A = the key
.proc WaitForKey
    LD A,[KeyAhead]
    LD [IY+KeyAhead-KernelState],0
    OR A
    RET NZ
    Next:
    CALL BiosCharacterIn
    CALL HandleKey
    OR A
    JR Z,Next
    RET
.endproc

;; Does what a control key asks for: Ctrl+P and Ctrl+N turn the printer's echo on and off, Ctrl+S waits for another key,
;; and Ctrl+C ends the program.
;; In: A = the key
;; Out: A = the key, or 0 if it is done
.proc HandleKey
    CP $10                              ; Ctrl+P
    JR Z,EchoOn
    CP $0E                              ; Ctrl+N
    JR Z,EchoOff
    CP 3                                ; Ctrl+C
    JR Z,Break
    CP $13                              ; Ctrl+S
    RET NZ
    CALL BiosCharacterIn
    CP 3
    LD A,0
    RET NZ
    Break:
    LD A,DOSERR_CTRLC
    LD B,0
    CALL AbortProgram
    Forever:
    JR Forever
    EchoOn:
    LD A,$FF
    .byte $FE                          ; `cp`, which skips the next instruction
    EchoOff:
    XOR A
    SetEcho:
    LD [PrinterEcho],A
    XOR A
    RET
.endproc

;; Shows a character for the device CON, with spaces for a tab, whatever standard output is.
;; In: A = the character
.proc ShowForDevice
    CP 9                                ; a tab
    JR NZ,ShowOneForDevice
    Space:
    LD A,' '
    CALL ShowOneForDevice
    LD A,[Column]
    AND 7
    JR NZ,Space
    RET
.endproc

;; Shows a character for the device CON, and counts its column.
;; In: A = the character
.proc ShowOneForDevice
    LD HL,[Column]
    CALL MoveColumn
    LD [Column],HL
.endproc

;; Shows a character on the screen, and on the printer if <PrinterEcho> is set.
;; In: A = the character
.proc ShowAndEcho
    CALL BiosCharacterOut
    LD HL,PrinterEcho
    BIT 0,[HL]
    RET Z
    LD E,A
    JP WritePrinter
.endproc

;; Works out the column after a character.
;; In: A = the character, HL = the column
;; Out: HL = the new column
;; Keeps: A
.proc MoveColumn
    INC HL
    CP $7F
    JR Z,Control
    CP ' '
    RET NC
    Control:
    DEC HL
    LD B,A
    LD A,H
    OR L
    LD A,B
    RET Z
    DEC HL
    CP 8                                ; a back space goes back
    RET Z
    CP $7F
    RET Z
    INC HL
    CP 13
    RET NZ
    LD HL,0
    RET
.endproc
