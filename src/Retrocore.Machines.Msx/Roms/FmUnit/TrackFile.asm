; retrocore: style=strict

;; The recorder's tracks as they are in files.
;;
;; In a file, the second track comes first and nothing is between them. Each note has its own end there, so <PackTrack>
;; writes ends for the keys that a stop of all notes ends, and leaves out <TrackEvent::FILLER>.

;; Stops the recorder and takes its tracks away.
.proc ClearTracks
    CALL StopRecorder
    LD HL,0
    LD [FirstTrack],HL
    LD [SecondTrack],HL
.endproc

;; Puts an empty <TrackFile> before the tracks.
.proc PutHeader
    LD HL,EmptyTrackFile
    LD DE,[RecordMemory]
    LD BC,.sizeof(TrackFile)
    LDIR
    RET
.endproc

;; A <TrackFile> without tracks.
EmptyTrackFile:
    .byte "COM-ESEQ", "        "
    .byte $80, 0, $61, 0
    .word 0, 0
    .word 0, 0
    .byte 0, 0, 0, 0

;; Finds the size of the tracks with what is before them, for a file.
;; Out: HL = the size; carry = set if there is something else in the memory
;; Keeps: IX
.proc CheckTrackFile
    PUSH IX
    LD IX,[RecordMemory]
    CALL FindTracksSize
    LD A,[IX+TrackFile::MARK_2]
    AND %11110000
    JR NZ,Bad
    LD A,[IX+TrackFile::KIND]
    CP $61
    JR Z,Return
    Bad:
    SCF
    Return:
    POP IX
    RET
.endproc

;; Stops the recorder and packs its tracks for a file, for the start of the file screen.
;;
;; It packs them to an address 256 bytes lower, where <LayOutMonitor> leaves room, and moves them back.
;; Out: HL = their size with what is before them
;; Keeps: IX
.proc PackTracks
    CALL StopRecorder
    PUSH IX
    LD IX,[RecordMemory]
    LD A,[IX+TrackFile::KIND]
    CP $61
    JR NZ,GotSize
    Pack:
    LD HL,EmptyTrackFile
    LD DE,[RecordMemory]
    DEC D
    PUSH DE
    POP IX
    LD BC,.sizeof(TrackFile)
    LDIR

    ; Copy the second track.
    LD HL,[SecondTrack]
    LD A,L
    OR H
    JR Z,PackFirst
    LD BC,0
    NextByte:
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    INC BC
    CP TrackEvent::END
    JR NZ,NextByte
    LD [IX+TrackFile::SECOND_SIZE],C
    LD [IX+TrackFile::SECOND_SIZE+1],B
    PackFirst:
    LD HL,[FirstTrack]
    LD A,L
    OR H
    CALL NZ,PackTrack
    LD HL,0
    LD [FirstTrack],HL
    LD [SecondTrack],HL
    JR C,Pack                           ; if there was no room, pack again without tracks

    ; Set the tracks' addresses as they will be.
    LD HL,[RecordMemory]
    LD DE,.sizeof(TrackFile)
    ADD HL,DE
    LD A,[IX+TrackFile::SECOND_SIZE]
    LD E,A
    LD D,[IX+TrackFile::SECOND_SIZE+1]
    OR D
    JR Z,FirstAddress
    LD [SecondTrack],HL
    ADD HL,DE
    FirstAddress:
    LD A,[IX+TrackFile::FIRST_SIZE]
    LD E,A
    LD D,[IX+TrackFile::FIRST_SIZE+1]
    OR D
    JR Z,MoveBack
    LD [FirstTrack],HL
    ADD HL,DE
    MoveBack:
    CALL FindTracksSize
    LD C,L
    LD B,H
    LD HL,[RecordMemory]
    ADD HL,BC
    DEC HL
    LD E,L
    LD D,H
    DEC H
    LDDR
    LD IX,[RecordMemory]
    GotSize:
    CALL FindTracksSize
    POP IX
    RET
.endproc

;; Finds the size of the tracks with what is before them.
;; In: IX = the <TrackFile>
;; Out: HL = the size; DE = lost
;; Keeps: A, BC
.proc FindTracksSize
    LD HL,.sizeof(TrackFile)
    LD E,[IX+TrackFile::SECOND_SIZE]
    LD D,[IX+TrackFile::SECOND_SIZE+1]
    ADD HL,DE
    LD E,[IX+TrackFile::FIRST_SIZE]
    LD D,[IX+TrackFile::FIRST_SIZE+1]
    ADD HL,DE
    RET
.endproc

;; Copies the first track as it is in a file.
;; In: HL = its address; DE = where it goes; IX = the new <TrackFile>
;; Out: carry = set if there is no room
;; Keeps: IY
.proc PackTrack
    PUSH IY
    PUSH HL
    POP IY
    XOR A
    LD [IX+TrackFile::FIRST_SIZE],A
    LD [IX+TrackFile::FIRST_SIZE+1],A
    LD [IX+TrackFile::HAS_FIRST],1

    ; Clear the counts of the keys that are down.
    LD HL,[RecordedKeys]
    LD B,128
    NextKey:
    LD [HL],A
    INC HL
    DJNZ NextKey
    CALL PackEvents
    POP IY
    RET
.endproc

;; Goes on after <TrackEvent::FILLER>, in <PackEvents>.
.proc SkipFiller
    INC IY
.endproc

;; Copies events, for <PackTrack>.
;; In: IY = their address; DE = where they go; IX = the new <TrackFile>
;; Out: carry = set if there is no room
.proc PackEvents
    LD A,[IY]
    CP TrackEvent::FILLER
    JR Z,SkipFiller
    CP MIDI_NOTE_ON
    JR Z,Note
    CP MIDI_CONTROL
    JR Z,AllOff
    CP TrackEvent::END
    JR NZ,Copy
    CALL CopyTrackByte
    OR A
    RET
    ;; Bytes of a time are copied one by one.
    Copy:
    CALL CopyTrackByte
    JR PackEvents

    ; Count the key up or down. The end of a key that isn't down is left out.
    Note:
    LD C,[IY+1]
    LD B,0
    LD HL,[RecordedKeys]
    ADD HL,BC
    LD A,[IY+2]
    AND A
    JR NZ,KeyDown
    LD A,[HL]
    AND A
    JR Z,SkipThree
    DEC [HL]
    JR CopyThree
    KeyDown:
    INC [HL]
    CopyThree:
    CALL CopyTrackByte
    CALL CopyTrackByte
    CALL CopyTrackByte
    JR PackEvents
    SkipThree:
    INC IY
    INC IY
    JR SkipFiller
    AllOff:
    LD B,128
    LD C,0
    LD HL,[RecordedKeys]
    CheckKey:
    LD A,[HL]
    AND A
    JR Z,NextKey
    CALL PutKeyEnd
    JR NC,CheckKey
    RET
    NextKey:
    INC C
    INC HL
    DJNZ CheckKey
    LD BC,3
    ADD IY,BC
    JR PackEvents
.endproc

;; Puts the end of a key in the packed track.
;; In: C = the key; HL = the address of its count; DE = where the event goes; IY = the address of the next event to pack
;; Out: DE = the address after it, carry = clear; or carry = set if it would write over the events to pack
;; Keeps: BC, HL
.proc PutKeyEnd
    PUSH HL
    PUSH DE
    PUSH IY
    POP HL
    INC DE
    INC DE
    INC DE
    OR A
    SBC HL,DE
    POP DE
    POP HL
    RET C
    EX DE,HL
    LD [HL],MIDI_NOTE_ON
    INC HL
    LD [HL],C
    INC HL
    LD [HL],0
    INC HL
    EX DE,HL
    PUSH HL
    LD L,[IX+TrackFile::FIRST_SIZE]
    LD H,[IX+TrackFile::FIRST_SIZE+1]
    INC HL
    INC HL
    INC HL
    LD [IX+TrackFile::FIRST_SIZE],L
    LD [IX+TrackFile::FIRST_SIZE+1],H
    POP HL
    DEC [HL]
    OR A
    RET
.endproc

;; Copies a byte of the track and counts it in <TrackFile::FIRST_SIZE>.
;; In: IY = its address; DE = where it goes
;; Out: IY, DE = the next addresses
;; Keeps: BC, HL
.proc CopyTrackByte
    LD A,[IY]
    LD [DE],A
    INC IY
    INC DE
    PUSH HL
    LD L,[IX+TrackFile::FIRST_SIZE]
    LD H,[IX+TrackFile::FIRST_SIZE+1]
    INC HL
    LD [IX+TrackFile::FIRST_SIZE],L
    LD [IX+TrackFile::FIRST_SIZE+1],H
    POP HL
    RET
.endproc

;; Takes the tracks of a file that was read into the recorder's memory.
;; Out: carry = set if it has another type; there are no tracks then
;; Keeps: IX
.proc TakeTrackFile
    CALL StopRecorder
    PUSH IX
    LD IX,[RecordMemory]
    LD HL,0
    LD [FirstTrack],HL
    LD [SecondTrack],HL
    LD DE,[RecordMemory]
    LD HL,EmptyTrackFile
    LD B,.sizeof(TrackFile::TYPE)
    NextCharacter:
    LD A,[DE]
    CP [HL]
    JR NZ,Bad
    INC DE
    INC HL
    DJNZ NextCharacter
    LD A,[IX+TrackFile::MARK]
    CP $80
    JR NZ,Bad
    LD A,[IX+TrackFile::MARK_2]
    AND %11110000
    JR NZ,Bad
    LD A,[IX+TrackFile::SECOND_SIZE_HIGH]
    OR [IX+TrackFile::SECOND_SIZE_HIGH+1]
    OR [IX+TrackFile::FIRST_SIZE_HIGH]
    OR [IX+TrackFile::FIRST_SIZE_HIGH+1]
    JR NZ,Bad

    ; With the header, the sizes must be less than 64K.
    LD L,[IX+TrackFile::SECOND_SIZE]
    LD H,[IX+TrackFile::SECOND_SIZE+1]
    LD E,[IX+TrackFile::FIRST_SIZE]
    LD D,[IX+TrackFile::FIRST_SIZE+1]
    ADD HL,DE
    JR C,Bad
    LD DE,.sizeof(TrackFile)
    ADD HL,DE
    JR C,Bad
    LD HL,[RecordMemory]
    LD DE,.sizeof(TrackFile)
    ADD HL,DE
    EX DE,HL
    LD L,[IX+TrackFile::SECOND_SIZE]
    LD H,[IX+TrackFile::SECOND_SIZE+1]

    ; Set the addresses of the tracks that it has.
    LD A,[IX+TrackFile::KIND]
    CP $61
    JR NZ,TakeFirst
    LD A,L
    OR H
    JR Z,TakeFirst
    LD [SecondTrack],DE
    TakeFirst:
    ADD HL,DE
    EX DE,HL
    LD A,[IX+TrackFile::HAS_FIRST]
    AND A
    JR Z,Good
    LD L,[IX+TrackFile::FIRST_SIZE]
    LD H,[IX+TrackFile::FIRST_SIZE+1]
    LD A,L
    OR H
    JR Z,Good
    LD [FirstTrack],DE
    Good:
    OR A
    POP IX
    RET
    Bad:
    CALL ClearTracks
    SCF
    POP IX
    RET
.endproc
