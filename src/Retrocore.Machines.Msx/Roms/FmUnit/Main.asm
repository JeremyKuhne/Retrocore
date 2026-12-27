; retrocore: style=strict

;; The program of `CALL MUSIC`: its start and end, the solo and the poly screens, and their keys.

;; Shows lines of the settings again and applies others.
;; In: HL = the numbers of the lines to show and then of those to apply, each list with $FF at its end
.proc ShowAndApply
    LD A,[HL]
    INC HL
    CP $FF
    JR Z,Apply
    PUSH HL
    CALL ShowRow
    POP HL
    JR ShowAndApply
    Apply:
    LD A,[HL]
    INC HL
    CP $FF
    RET Z
    PUSH HL
    CALL ApplyRow
    POP HL
    JR Apply
    RET
.endproc

;; Runs the routine of a line.
;; In: A = its number
.proc ApplyRow
    LD HL,[RowPointer]
    PUSH HL
    CALL FindRow
    CALL ApplySetting
    POP HL
    LD [RowPointer],HL
    RET
.endproc

;; Draws a line of the settings again, if it is on the screen.
;; In: A = its number
.proc ShowRow
    LD B,A
    CALL FindRowOnScreen
    RET C

    ; Move the pointer's place and <ChosenRow> to the line meanwhile. The line is drawn where they are.
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD C,A
    LD A,[PointerY]
    PUSH AF
    ADD A,C
    LD [PointerY],A
    LD A,[ChosenRow]
    PUSH AF
    ADD A,B
    LD [ChosenRow],A
    LD HL,[RowPointer]
    PUSH HL
    CALL FindRow
    LD A,[PointerY]
    LD B,A
    LD C,$18
    CALL FindPoint
    PUSH DE
    LD A,$15                            ; black on light blue
    CALL ClearRowBuffer
    PUSH IY
    LD IY,[RowPointer]
    LD E,[IY+Row::TEXT]
    LD D,[IY+Row::TEXT+1]
    POP IY
    CALL DrawRow
    LD B,0                              ; shows the value without a change
    CALL ChangeValue
    LD B,27
    LD DE,[PatternBuffer]
    POP HL
    CALL WriteCells
    POP HL
    LD [RowPointer],HL
    POP AF
    LD [ChosenRow],A
    POP AF
    LD [PointerY],A
    RET
.endproc

;; Changes the value of the line with the pointer, and applies it.
;; In: B = how much to add, negative to go down
.proc ChangeChosenValue
    PUSH BC
    LD A,[PointerY]
    LD B,A
    LD C,$18
    CALL FindPoint
    EX DE,HL
    LD B,27
    LD DE,[PatternBuffer]
    PUSH HL
    CALL ReadCells
    POP HL
    POP BC
    PUSH DE
    PUSH HL
    CALL ChangeValue
    POP HL
    POP DE
    LD B,27
    CALL WriteCells
    JP ApplySetting
.endproc

;; Runs the program for one that uses the driver in operating mode 1.0, and returns to it. It can't use disks.
;;
;; It uses the driver's storage where it is, but clears it, and the event buffer as its memory (<FindRecordMemory>).
;; Errors: carry = set if there isn't enough memory
.proc StartIn10
    DI
    CALL FindRecordMemoryEntry
    RET C
    LD [StackLimit],SP
    LD C,ENTRY_RETURNS
    JR StartIn20::Start
.endproc

;; Runs the program for `CALL MUSIC`, with all of the memory from $8000 on. It doesn't come back to BASIC.
.proc StartFromBasic
    DI
    LD SP,[HighMemory]
    LD DE,BASIC_STORAGE
    CALL Initialize20Entry
    LD HL,BASIC_VOICES
    LD [BASIC_STORAGE+Midb::USER_VOICES],HL
    LD HL,BASIC_VOICES
    LD DE,BASIC_VOICES+1
    LD BC,USER_VOICES_SIZE-1
    LD [HL],0
    LDIR
    LD HL,BASIC_EVENTS
    LD [BASIC_STORAGE+Midb::EVENT_BUFFER],HL
    LD BC,BASIC_STACK_ROOM
    ADD HL,BC
    EX DE,HL
    LD HL,[HighMemory]
    OR A
    SBC HL,DE
    LD [BASIC_STORAGE+Midb::EVENT_SIZE],HL
    CALL FindRecordMemoryEntry
    LD [StackLimit],SP
    LD C,ENTRY_DISK
    JR StartIn20::Start
.endproc

;; Runs the program for one that uses the driver in operating mode 2.0, as <StartIn10> does. It can use disks.
;; Errors: carry = set if there isn't enough memory
.proc StartIn20
    DI
    CALL FindRecordMemoryEntry
    RET C
    LD [StackLimit],SP
    LD C,ENTRY_RETURNS|ENTRY_DISK
    ;; In: C = the <ENTRY_RETURNS> bits
    Start:
    LD A,[HookDiskSectors]
    CP $C9                              ; RET: there is no disk interface
    JR NZ,GotEntry
    RES ENTRY_DISK_BIT,C
    GotEntry:
    LD A,C
    LD [EntryType],A
    LD DE,[MidbPointer]
    CALL Initialize20Entry
    LD IY,[MidbPointer]
    CALL LayOutMonitorEntry
    CALL SetUpVideo
    LD D,0                              ; transparent, so that the gray border shows
    CALL SetUpScreen
    CALL SetDefaultsEntry
    LD A,[Modes]
    BIT MODE_POLY_BIT,A                 ; set by <SetDefaults>, so always
    CALL NZ,StopMotor
    CALL ClearTracks
    CALL DrawMonitor
    JP ShowPolyScreen::Start
.endproc

;; Ends the program if it returns to its caller: the driver's storage is cleared and its clocks
;; stop.
.proc Exit
    LD A,[EntryType]
    RRCA
    RET NC
    LD A,$80                            ; the video chip's screen off, without interrupts
    LD B,1
    CALL SetVideoRegister
    LD DE,[MidbPointer]
    CALL Initialize20Entry
    LD DE,[EventBuffer]
    LD BC,[EventBufferSize]
    LD A,SetupCall::DEFINE_EVENT_BUFFER
    RST CallSetup
    LD A,SetupCall::CLEAR_EVENT_BUFFER
    RST CallSetup
    LD C,$B0
    LD DE,$7B<<8|0                      ; all notes off
    CALL SendMessage
    LD SP,[StackLimit]
    JP StopEntry
.endproc

;; Draws the screen's fixed parts, puts the sprites but the cursor's in their places and hides them, and reads the
;; beat's bytes into the pointer's variables.
.proc DrawMonitor
    LD DE,MonitorLayout
    CALL RunDrawing
    CALL ShowScreen
    XOR A
    LD B,SPRITES-1
    NextSprite:
    CALL PlaceSprite
    CALL HideSprite
    INC A
    DJNZ NextSprite
    LD A,SPRITE_BEAT                    ; the pointer is read when a screen starts
    LD DE,PointerY
    JP ReadSprite
.endproc

;; Shows a list of the settings from its first line on, and applies all of them.
;; In: HL = the list, of <Row> structures; A = the number of its last line
.proc ShowSettings
    PUSH HL
    PUSH AF
    PUSH HL
    LD [LastRow],A
    LD [RowTable],HL
    LD DE,PanelLayout
    CALL RunDrawingStep
    LD A,$FF
    LD [LastShown],A
    LD [FirstShown],A
    CALL FillRows
    XOR A
    LD [FirstShown],A
    LD [ChosenRow],A
    CALL PlaceSprite
    LD DE,PointerY
    CALL ReadSprite
    POP HL
    POP BC
    LD [RowPointer],HL
    INC B
    NextRow:
    PUSH BC
    CALL ApplySetting
    POP BC
    LD HL,[RowPointer]
    LD DE,.sizeof(Row)
    ADD HL,DE
    LD [RowPointer],HL
    DJNZ NextRow
    POP HL
    LD [RowPointer],HL
    ;; Does nothing: for settings, values, drawings and events without a routine.
    DoNothing:
    RET
.endproc

;; Sets <Modes>, and lights the boxes of the function keys for its bits.
;; In: A = the new modes
.proc SetModes
    LD [Modes],A
    LD B,8
    LD C,A
    LD HL,ModeBoxes
    NextBox:
    RLC C
    PUSH BC
    PUSH AF
    CALL C,LightBox
    POP AF
    CALL NC,LightBox::Dim
    POP BC
    DJNZ NextBox
    RET
.endproc

;; Gives the next box of <ModeBoxes> the color of one that is on.
;; In: HL = the address of its entry
;; Out: HL = the address of the next
.proc LightBox
    LD A,$0B                            ; light yellow
    JR SetColor
    ;; Gives it the color of one that is off.
    Dim:
    LD A,3                              ; light green
    SetColor:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL

    ; Skip the operation and its color.
    INC HL
    INC HL
    CALL ReadPoints
    OR A
    CALL ColorBox
    POP HL
    RET
.endproc

;; The boxes for the bits of <Modes>, bit 7's first.
ModeBoxes:
    .word NoBox, StopBox, RecordBox, PlayBox
    .word FileBox, VoiceBox, PolyBox, SoloBox

;; Shows the solo screen, for F1.
.proc ShowSoloScreen
    LD A,[Screen]
    AND A
    RET Z
    LD SP,[StackLimit]
    CALL PauseMonitor
    CALL ClearRows
    XOR A
    LD [Screen],A
    LD A,MODE_SOLO|MODE_STOPPED
    CALL SetModes
    CALL SetUpAccompanimentEntry
    LD HL,SoloRows
    LD A,(PolyRows-SoloRows)/.sizeof(Row)-1
    JR ShowPolyScreen::Show
.endproc

;; Shows the poly screen, for F2.
.proc ShowPolyScreen
    LD A,[Screen]
    CP 1
    RET Z
    LD SP,[StackLimit]
    CALL PauseMonitor
    CALL ClearRows
    Start:
    LD A,1
    LD [Screen],A
    LD A,MODE_POLY|MODE_STOPPED
    CALL SetModes
    CALL SetUpDriverEntry
    LD HL,PolyRows
    LD A,26                             ; the last of <PolyRows>
    ;; In: HL, A = as <ShowSettings> takes them
    Show:
    CALL ShowSettings
    XOR A
    LD [PointerSprite],A
    CALL ResumeMonitor
    WaitKey:
    CALL BlinkPointer
    CALL ShowKeys
    CALL ShowBeat
    CALL ShowChanges
    CALL ReadComputerKeyEntry
    LD HL,RecordKey
    CP KEY_DELETE
    JR Z,RunKey
    CP 32
    JR NC,WaitKey
    ADD A,A
    LD HL,SettingsKeys
    LD E,A
    RST FetchField
    EX DE,HL
    RunKey:
    CALL JumpToRoutine
    JR WaitKey
.endproc

;; The routine of a key that does nothing.
.proc IgnoreKey
    RET
.endproc

;; The routines of the keys 0 to 31, whose codes are in <ComputerKeys>, on the screens of the settings.
SettingsKeys:
    .word IgnoreKey, ShowSoloScreen, ShowPolyScreen, ShowVoiceScreen
    .word ShowFileScreen, SwitchRhythm, StopRecorder, AskToPrint
    .word IgnoreKey, ShowVersion, IgnoreKey, IgnoreKey
    .word IgnoreKey, IgnoreKey, LowerFast::RaiseFast, LowerFast
    .word IgnoreKey, IgnoreKey, PlayKey, IgnoreKey
    .word IgnoreKey, SwitchKeyMarks, IgnoreKey, IgnoreKey
    .word ChooseSplit, IgnoreKey, IgnoreKey, Exit
    .word LowerFast::Raise, LowerFast::Lower, PointUp, PointDown

;; Lowers the value by 10, for the left arrow with SHIFT.
.proc LowerFast
    LD B,<-10
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    Lower:
    LD B,<-1
    .byte $21
    RaiseFast:
    LD B,10
    .byte $21
    Raise:
    LD B,1
    CALL SlowClock
    CALL ChangeChosenValue
    RestoreClock:
    POP HL
    LD [HL],$80
    RET
.endproc

;; Makes clock A's interrupts half as frequent while the screen changes. It leaves an address on the stack, where the
;; caller puts $80 to end that.
.proc SlowClock
    LD A,Midb::CLOCK_A+1
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],0
    EX [SP],HL
    JP [HL]
.endproc

;; Moves the pointer up, for the up arrow.
.proc PointUp
    CALL SlowClock
    CALL MovePointerUp
    JR LowerFast::RestoreClock
.endproc

;; Moves it down, for the down arrow.
.proc PointDown
    CALL SlowClock
    CALL MovePointerDown
    JR LowerFast::RestoreClock
.endproc

;; Prints the screen, for HOME: shows the printer at F4, and the next one with each other HOME. HOME pressed
;; twice quickly prints, and STOP ends it.
.proc AskToPrint
    CALL WaitComputerKeyEntry
    CALL ReadComputerKeyEntry
    PUSH AF
    CALL ClearKeyRing
    CALL ShowKeys
    CALL ShowPrinter
    POP AF
    CP KEY_HOME
    JR Z,Print
    CALL WaitKeyUpEntry
    NextKey:
    CALL ReadComputerKeyEntry
    CP KEY_STOP
    JR Z,ShowFileLabel
    CP KEY_HOME
    JR NZ,NextKey
    CALL WaitComputerKeyEntry
    CALL ReadComputerKeyEntry
    CP KEY_HOME
    JR Z,Print
    CALL ShowPrinter::ShowNext
    CALL WaitKeyUpEntry
    JR NextKey
    ;; Shows F4 as it was.
    ShowFileLabel:
    LD DE,FileLabel
    CALL RunDrawing
    LD A,[Modes]
    JP SetModes
.endproc

;; Shows the printer that is chosen.
.proc ShowPrinter
    LD A,[Options]
    LD C,A
    AND <~OPTION_PRINTER
    LD B,A
    LD A,C
    JR Show
    ;; Chooses the next printer and shows it.
    ShowNext:
    LD A,[Options]
    LD C,A
    AND <~OPTION_PRINTER
    LD B,A
    LD A,C
    AND OPTION_PRINTER
    ADD A,OPTION_NEXT_PRINTER
    ;; In: A = <Options> with the printer; B = <Options> without it
    Show:
    AND OPTION_PRINTER
    JR Z,MsxDouble
    CP OPTION_NEXT_PRINTER
    JR Z,MsxSingle
    CP 2*OPTION_NEXT_PRINTER
    JR Z,EpsonDouble
    LD DE,EpsonSingleLabel
    JR GotLabel
    EpsonDouble:
    LD DE,EpsonDoubleLabel
    JR GotLabel
    MsxSingle:
    LD DE,MsxSingleLabel
    JR GotLabel
    MsxDouble:
    LD DE,MsxDoubleLabel
    GotLabel:
    OR B
    LD [Options],A
    ;; Shows a label at F4.
    ;; In: DE = its drawing program
    ShowLabel:
    PUSH DE
    LD DE,PrinterBox
    CALL RunDrawingStep
    POP DE
    JP RunDrawingStep
.endproc

;; Prints the screen, with F4 lit.
.proc Print
    LD A,$0B
    LD BC,[FileBox+2]
    LD DE,[FileBox+4]
    OR A
    CALL ColorBox
    LD DE,VIDEO_NAMES
    LD A,[Options]
    RRCA                                ; bits 2 and 3 are the printer
    RRCA
    AND OPTION_PRINTER>>2
    CALL PrintScreenEntry
    JR AskToPrint::ShowFileLabel
.endproc

;; Shows the keys that are down on the picture of the keyboard, or no longer, for GRAPH.
.proc SwitchKeyMarks
    LD A,[Options]
    XOR OPTION_SHOW_KEYS
    LD [Options],A
    CALL ClearKeyRing
    CALL ShowKeys
    JP WaitKeyUpEntry
.endproc

;; Shows the ROM's version at F4 while TAB is down.
.proc ShowVersion
    LD DE,[VersionPointer]
    CALL ShowPrinter::ShowLabel
    CALL WaitKeyUpEntry
    JP AskToPrint::ShowFileLabel
.endproc

;; Chooses the split of the keyboard on the poly screen, for SELECT: the next key on the music keyboard is the first
;; voice's lowest. STOP ends it, and SELECT pressed twice quickly changes the voices with
;; <ChangeLibrary>. A note from MIDI for the first voice chooses the split too.
.proc ChooseSplit
    CALL WaitComputerKeyEntry
    CALL ReadComputerKeyEntry
    PUSH AF
    CALL ClearKeyRing
    CALL ShowKeys
    POP AF
    CP KEY_SELECT
    JP Z,ChangeLibrary
    LD A,[Modes]
    RRCA
    JR C,Return
    LD A,[Settings+Setting::PLAY_MODE]
    CP 1
    JR NZ,Return
    LD A,[SplitState]
    LD B,7                              ; cyan
    CALL ColorLowKeys
    XOR A
    LD [SplitKey],A
    NextKey:
    CALL ReadComputerKeyEntry
    CP KEY_STOP
    JR Z,Done
    LD A,[SplitKey]
    LD D,A
    AND A
    JR Z,NextKey
    LD C,$90
    LD E,0
    CALL MidiToEventEntry
    RES 7,D
    LD A,D
    LD [SplitState],A
    Done:
    CALL ApplySplit
    Return:
    JP WaitKeyUpEntry
.endproc

;; Gives the two voices of the poly mode their keys, and shows the split.
;; Keeps: IX, IY
.proc ApplySplit
    PUSH IX
    PUSH IY
    LD A,$7F
    LD B,$0F                            ; white
    CALL ColorLowKeys
    LD A,[Modes]
    RRCA
    JR C,Return
    DI
    LD IX,[SoloInstruments]
    LD IY,[SoloInstruments+2]
    XOR A
    LD [IX+Idb::LOWEST_KEY],A
    LD [IY+Idb::LOWEST_KEY],A
    LD [IX+Idb::HIGHEST_KEY],$7F        ; no limit
    LD [IY+Idb::HIGHEST_KEY],$7F        ; no limit

    ; In split mode, the first voice has the keys from the split's on, and the second those below.
    LD A,[Settings+Setting::PLAY_MODE]
    CP 1
    JR NZ,Unlock
    LD A,[SplitState]
    LD [IX+Idb::LOWEST_KEY],A
    DEC A
    JR NC,GotHighest
    LD A,0
    GotHighest:
    LD [IY+Idb::HIGHEST_KEY],A
    EI
    LD A,[SplitState]
    LD B,$0B
    CALL ColorLowKeys
    Unlock:
    EI
    Return:
    POP IY
    POP IX
    RET
.endproc

;; Changes between the ROM's voices and the user's.
.proc ChangeLibrary
    LD A,[Options]
    XOR OPTION_USER_VOICES
    LD [Options],A
    LD DE,SystemVoiceLabel
    BIT OPTION_USER_VOICES_BIT,A
    JR Z,GotLabel
    LD DE,UserVoiceLabel
    GotLabel:
    CALL RunDrawing
    LD A,[Modes]
    LD HL,PolyVoiceRows
    RRCA
    JR NC,GotRows
    LD HL,SoloVoiceRows
    GotRows:
    CALL ShowAndApply
    JP WaitKeyUpEntry
.endproc

;; The voices' lines of the solo screen, for <ShowAndApply>.
SoloVoiceRows:
    .byte $01, $00, $FF
    .byte $01, $00, $FF

;; Those of the poly screen.
PolyVoiceRows:
    .byte $03, $02, $01, $00, $FF
    .byte $03, $02, $01, $00, $FF

;; Shows what the interrupts changed: stops the recorder after its end, and draws the settings that changed through
;; MIDI.
.proc ShowChanges
    CALL CheckRequests
    LD A,[Modes]
    RRCA
    JR NC,Poly
    LD DE,SoloRowsToShow
    LD HL,SoloChanges
    JR Show
    Poly:
    LD DE,PolyRowsToShow
    LD HL,PolyChanges
    CALL Show
    LD DE,MorePolyRows
    LD HL,MorePolyChanges
    ;; In: DE = eight lines; HL = the address of the bits of those that changed
    Show:
    CALL TakeByte
    LD B,8
    LD C,A
    EX DE,HL
    NextRow:
    RRC C
    JR NC,NotChanged
    PUSH HL
    PUSH BC
    LD A,[HL]
    PUSH AF
    AND $3F
    CALL ShowRow
    POP AF
    PUSH AF

    ; A voice may have changed the low frequency oscillator.
    RLCA
    CALL C,TakeSoloOscillator
    POP AF
    AND $40
    CALL NZ,TakePolyOscillator
    POP BC
    POP HL
    NotChanged:
    INC HL
    DJNZ NextRow
    RET
.endproc

;; Takes a byte that an interrupt sets, and clears it.
;; In: HL = its address
;; Out: A = the byte; interrupts are on
;; Keeps: BC, DE, HL
.proc TakeByte
    DI
    LD A,[HL]
    LD [HL],0
    EI
    RET
.endproc

;; Does what the interrupts asked for in <Requests>: stops the recorder, and shows an error of MIDI for a while.
.proc CheckRequests
    LD HL,Requests
    CALL TakeByte
    BIT STOP_REQUEST_BIT,A
    JR Z,CheckError
    PUSH AF
    CALL StopRecorder
    POP AF
    CheckError:
    BIT MIDI_ERROR_BIT,A
    RET Z
    LD A,[RecorderClock]
    RLCA                                ; bit 7 for MIDI's clock
    JR NC,ShowError
    CALL StopRecorder
    CALL DisableRhythm
    ShowError:
    CALL RestartMidi
    LD DE,MidiErrorLabel
    CALL RunDrawing
    LD HL,0
    LD [Ticks],HL
    Wait:
    LD HL,[Ticks]
    OR A
    LD DE,200                           ; almost two seconds
    SBC HL,DE
    JR C,Wait
    JP AskToPrint::ShowFileLabel
.endproc

;; The lines of the solo screen for the bits of <SoloChanges>, with bit 7 for a voice.
SoloRowsToShow:
    .byte $80, $81, $02, $08, $0C, $0A, $00, $00

;; The lines of the poly screen for the bits of <PolyChanges>, with bit 6 for a voice.
PolyRowsToShow:
    .byte $40, $41, $42, $43, $04, $05, $06, $07

;; Those for the bits of <MorePolyChanges>.
MorePolyRows:
    .byte $0A, $00, $00, $00, $00, $00, $00, $00
