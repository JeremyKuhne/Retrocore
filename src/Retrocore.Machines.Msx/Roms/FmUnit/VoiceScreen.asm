; retrocore: style=strict

;; The screen that shows the 48 voices of a library, in three columns of 16, to choose the two of the last screen.

;; Shows the voice screen, for F3.
.proc ShowVoiceScreen
    LD SP,[StackLimit]
    CALL ShowVoiceNames
    CALL ClearComputerKeysEntry
    WaitKey:
    CALL BlinkPointer
    CALL ShowKeys
    CALL ShowBeat
    CALL ShowChoices
    CALL ReadComputerKeyEntry
    LD HL,RecordKey
    CP KEY_DELETE
    JR Z,RunKey
    CP 33
    JR NC,WaitKey
    ADD A,A
    LD HL,VoiceKeys
    LD E,A
    RST FetchField
    EX DE,HL
    RunKey:
    PUSH IX                             ; the routines have the pointer's place in <TextBuffer>
    PUSH IY
    LD IY,[TextBuffer]
    CALL JumpToRoutine
    POP IY
    POP IX
    JR WaitKey
.endproc

;; The routine of a key that does nothing.
.proc IgnoreVoiceKey
    RET
.endproc

;; The routines of the keys 0 to 32 on the voice screen.
VoiceKeys:
    .word IgnoreVoiceKey, ShowSoloScreen, ShowPolyScreen, IgnoreVoiceKey
    .word ShowFileScreen, SwitchRhythm, StopRecorder, AskToPrint
    .word IgnoreVoiceKey, ShowVersion, IgnoreVoiceKey, IgnoreVoiceKey
    .word IgnoreVoiceKey, ChooseVoice, PointRightVoices, PointLeftVoices
    .word IgnoreVoiceKey, IgnoreVoiceKey, PlayKey, IgnoreVoiceKey
    .word IgnoreVoiceKey, SwitchKeyMarks, IgnoreVoiceKey, IgnoreVoiceKey
    .word SwitchVoice, IgnoreVoiceKey, IgnoreVoiceKey, Exit
    .word PointRightVoices, PointLeftVoices, PointUpVoices, PointDownVoices
    .word ChooseVoice

;; Changes which of the two voices the pointer chooses, for SELECT. SELECT pressed twice quickly changes the
;; library.
.proc SwitchVoice
    CALL WaitComputerKeyEntry
    CALL ReadComputerKeyEntry
    PUSH AF
    CALL ClearComputerKeysEntry
    POP AF
    CP KEY_SELECT
    JP Z,SwitchLibrary

    ; The pointer is white for the first voice and light yellow for the second.
    LD A,[VoicePlace]
    XOR 1
    LD [VoicePlace],A
    LD C,$4F
    RRC A
    JR NC,GotColor
    LD C,$4B
    GotColor:
    LD [IY+3],C
    LD B,[IY+2]                         ; not a pattern, but <ShowSprite> sets both again
    LD A,SPRITE_VOICE_POINTER
    CALL SetSpriteLook
    LD A,SPRITE_VOICE_POINTER
    JP ShowSprite
    SwitchLibrary:
    LD A,[Options]
    XOR OPTION_USER_VOICES
    LD [Options],A
    LD DE,SystemVoiceLabel
    BIT OPTION_USER_VOICES_BIT,A
    JR Z,GotLabel
    LD DE,UserVoiceLabel
    GotLabel:
    CALL RunDrawing
    JP ShowVoiceNames
.endproc

;; Moves the pointer down.
.proc PointDownVoices
    CALL SplitPointedVoice
    LD A,B
    CP 15
    RET Z
    LD A,[PointedVoice]
    INC A
    JR PointVoice
.endproc

;; Moves it up.
.proc PointUpVoices
    CALL SplitPointedVoice
    LD A,B
    AND A
    RET Z
    LD A,[PointedVoice]
    DEC A
    JR PointVoice
.endproc

;; Moves it to the column at the right.
.proc PointRightVoices
    CALL SplitPointedVoice
    LD A,C
    CP 2
    RET Z
    LD A,[PointedVoice]
    ADD A,16
    JR PointVoice
.endproc

;; Moves it to the column at the left.
.proc PointLeftVoices
    CALL SplitPointedVoice
    LD A,C
    AND A
    RET Z
    LD A,[PointedVoice]
    SUB 16
.endproc

;; Moves the pointer to a voice.
;; In: A = the voice; IY = <TextBuffer>'s address
.proc PointVoice
    LD [PointedVoice],A
    CALL FindPointedPlace
    LD [IY+1],C
    LD [IY],B
    LD A,SPRITE_VOICE_POINTER
    CALL MoveSprite
    LD A,SPRITE_VOICE_POINTER
    JP ShowSprite
.endproc

;; Finds the pointer's place on the screen.
;; Out: B, C = its Y and X
.proc FindPointedPlace
    CALL SplitPointedVoice
    GotCell:
    LD H,C
    LD A,72
    CALL MultiplyByte
    LD A,[SpritePlaces+2*SPRITE_VOICE_POINTER]
    ADD A,L
    LD C,A
    LD H,B
    LD A,8
    CALL MultiplyByte
    LD A,[SpritePlaces+2*SPRITE_VOICE_POINTER+1]
    ADD A,L
    LD B,A
    RET
.endproc

;; Finds the line and the column of the voice at the pointer.
;; Out: B = the line, 0 to 15; C = the column, 0 to 2
;; Keeps: DE, HL
.proc SplitPointedVoice
    LD A,[PointedVoice]
    ;; Finds those of a voice.
    ;; In: A = the voice
    Split:
    LD C,$FF
    NextColumn:
    INC C
    LD B,A
    SUB 16
    JR NC,NextColumn
    RET
.endproc

;; Finds a voice's place on the screen.
;; In: A = the voice
;; Out: B, C = its Y and X
.proc FindVoicePlace
    CALL SplitPointedVoice::Split
    JR FindPointedPlace::GotCell
.endproc

;; Chooses the voice at the pointer, for RETURN and the space bar.
.proc ChooseVoice
    DI
    LD A,[Modes]
    RRCA
    JR NC,Poly
    LD A,[VoicePlace]
    RRCA
    JR NC,SoloFirst
    JR SoloSecond
    Poly:
    LD A,[VoicePlace]
    RRCA
    JR NC,PolyFirst
    JR PolySecond
    ;; In: HL = the voice's setting; B = its instrument
    Load:
    LD A,[PointedVoice]
    LD C,A
    LD [HL],C
    CALL LoadMonitorVoiceEntry
    JP ShowChoices
    SoloFirst:
    LD HL,SoloChanges
    SET 0,[HL]
    LD B,0
    LD HL,Settings+Setting::VOICES
    JR Load
    SoloSecond:
    LD HL,SoloChanges
    SET 0,[HL]
    LD B,1
    LD HL,Settings+Setting::VOICES+1
    JR Load
    PolyFirst:
    LD HL,PolyChanges
    SET 0,[HL]
    LD B,0
    LD HL,Settings+Setting::POLY_VOICES
    JR Load
    PolySecond:
    LD HL,PolyChanges
    SET 1,[HL]
    LD B,1
    LD HL,Settings+Setting::POLY_VOICES+1
    JR Load
.endproc

;; Shows the voices that are chosen, if they changed.
.proc ShowChoices
    CALL CheckRequests
    LD A,[Modes]
    RRCA
    JR NC,Poly
    LD HL,SoloChanges
    CALL TakeChanges
    AND 3
    CALL NZ,ShowSoloChoices
    RET
    Poly:
    LD HL,PolyChanges
    CALL TakeChanges
    AND 3
    CALL NZ,ShowPolyChoices
    RET
.endproc

;; Takes a byte that an interrupt sets, as <TakeByte> does.
;; In: HL = its address
;; Out: A = the byte; interrupts are on
;; Keeps: BC, DE, HL
.proc TakeChanges
    DI
    LD A,[HL]
    LD [HL],0
    EI
    RET
.endproc

;; Shows the solo mode's voices.
.proc ShowSoloChoices
    CALL ClearChoices
    LD A,[Settings+Setting::VOICES]
    LD D,A
    LD A,[Settings+Setting::VOICES+1]
    LD E,A
    JP ShowTwoChoices
.endproc

;; Shows the poly mode's first two.
.proc ShowPolyChoices
    CALL ClearChoices
    LD A,[Settings+Setting::POLY_VOICES]
    LD D,A
    LD A,[Settings+Setting::POLY_VOICES+1]
    LD E,A
    JP ShowTwoChoices
.endproc

;; Gives the two voices that were chosen the color of the others.
.proc ClearChoices
    LD B,$F4                            ; white on dark blue
    LD A,[LitVoices]
    CALL ColorVoice
    LD B,$F4
    LD A,[LitVoices+1]
    JP ColorVoice
.endproc

;; Colors the two voices that are chosen, or two halves of one.
;; In: D, E = the voices
.proc ShowTwoChoices
    LD A,D
    CP E
    JR Z,Same
    PUSH DE
    LD B,$4F                            ; dark blue on white
    LD A,D
    LD [LitVoices],A
    CALL ColorVoice
    POP DE
    LD B,$4B                            ; dark blue on light yellow
    LD A,E
    LD [LitVoices+1],A
    JP ColorVoice
    Same:
    PUSH DE
    LD B,$4F
    LD A,D
    LD [LitVoices],A
    CALL ColorUpperHalf
    POP DE
    LD B,$4B
    LD A,E
    LD [LitVoices+1],A
    JP ColorLowerHalf
.endproc

;; Colors a voice's box.
;; In: A = the voice; B = the color
.proc ColorVoice
    CALL FindVoiceBox
    JP ColorBox
.endproc

;; Finds a voice's box, as <ColorBox> takes it.
;; In: A = the voice; B = the color
;; Out: A = the color, carry = clear; B, C, D, E = the corners
.proc FindVoiceBox
    PUSH BC
    CALL FindVoicePlace
    LD A,C
    ADD A,8
    LD C,A
    ADD A,$3F
    LD E,A
    LD A,B
    ADD A,7
    LD D,A
    POP AF
    OR A
    RET
.endproc

;; Colors the upper half of a voice's box.
;; In: A = the voice; B = the color
.proc ColorUpperHalf
    CALL FindVoiceBox
    PUSH AF
    LD A,D
    SUB 4
    LD D,A
    POP AF
    JP ColorBox
.endproc

;; Colors the lower half.
;; In: A = the voice; B = the color
.proc ColorLowerHalf
    CALL FindVoiceBox
    PUSH AF
    LD A,B
    ADD A,4
    LD B,A
    POP AF
    JP ColorBox
.endproc

;; Draws the voice screen: the numbers and names of the library's voices, with those that are chosen.
;; Keeps: IX, IY
.proc ShowVoiceNames
    PUSH IX
    PUSH IY
    CALL PauseMonitor
    CALL ClearRows
    LD A,2
    LD [Screen],A
    LD A,[Modes]
    AND MODE_SOLO|MODE_POLY|MODE_CURSOR
    OR MODE_VOICE|MODE_STOPPED
    CALL SetModes
    LD DE,PanelLayout
    CALL RunDrawingStep
    LD A,1
    NextLine:
    PUSH AF
    LD A,$F5                            ; white on light blue
    CALL ClearRowBuffer
    LD DE,VoiceNameBoxes
    CALL DrawRow

    ; Copy <VoiceNameText> and fill it in for each of the line's three voices.
    LD DE,[TextBuffer]
    LD IY,[TextBuffer]
    LD HL,VoiceNameText
    LD BC,17
    LDIR
    POP AF
    PUSH AF
    LD B,3
    LD L,[IY+2]                         ; the X of the number
    LD H,[IY+8]                         ; and of the name
    NextVoice:
    PUSH AF
    PUSH BC
    PUSH HL
    CALL ToDecimal
    LD [IY+4],E
    LD [IY+5],D

    ; The voices have numbers from 1 on.
    LD DE,[TextBuffer]
    PUSH DE
    LD HL,10
    ADD HL,DE
    EX DE,HL
    DEC A
    CALL FindChosenVoiceEntry
    LD BC,.sizeof(Voice::NAME)
    LDIR
    POP DE
    CALL DrawRow
    POP HL
    POP BC
    POP AF
    LD DE,72<<8|72
    ADD HL,DE
    LD [IY+2],L
    LD [IY+8],H
    ADD A,16
    DJNZ NextVoice
    CALL ScrollUp
    POP AF
    INC A
    CP 17
    JR C,NextLine

    ; Mark the voices as changed; on the solo screen the first is enough for <ShowChoices> to show both.
    LD A,[Modes]
    RRCA
    JR NC,Poly
    LD A,[Settings+Setting::VOICES]
    LD [LitVoices],A
    LD A,[Settings+Setting::VOICES+1]
    LD [LitVoices+1],A
    LD A,1
    LD [SoloChanges],A
    JR ShowPointers
    Poly:
    LD A,[Settings+Setting::POLY_VOICES]
    LD [LitVoices],A
    LD A,[Settings+Setting::POLY_VOICES+1]
    LD [LitVoices+1],A
    LD A,3
    LD [PolyChanges],A

    ; Load both voices, the second first, which leaves the pointer at the first.
    ShowPointers:
    LD A,1
    LD [VoicePlace],A
    LD A,[LitVoices+1]
    CALL PointVoice
    CALL ChooseVoice
    LD A,0
    LD [VoicePlace],A
    LD A,[LitVoices]
    CALL PointVoice
    CALL ChooseVoice
    LD A,SPRITE_VOICE_POINTER
    LD [PointerSprite],A
    CALL ResumeMonitor
    POP IY
    POP IX
    RET
.endproc
