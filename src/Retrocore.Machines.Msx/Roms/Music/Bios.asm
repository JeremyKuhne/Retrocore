; retrocore: style=strict

;; THE FM BIOS ($4128-$4750)
;;
;; The routines that the MSX-Datapack describes for programs: they write to the FM chip, a YM2413, and play a song from
;; memory. The BASIC statements don't use them.
;;
;; A song starts with the offsets of its parts' data from its own start: 9 for nine voices, or 7, the first for the
;; rhythm. The first offset shows which, as it is also the length of this table. <PlaySongTick>, which the program has
;; to call from its timer hook, plays one tick of all parts.
;;
;; The program gives 160 bytes of work area at an even address. The slot's word in <SlotWork> keeps the address, and its
;; bit 0 says whether BASIC uses this ROM (<IsMusicOn>). The work area starts with a copy of the chip's registers, which
;; can't be read.

;; The frequency of each note from C, 9 bits, for the chip's registers $10 to $28.
SongNotes:
    .word 171, 181, 192, 204, 216, 229, 242, 257, 272, 288, 305, 323

;; Writes to a register of the FM chip, and waits as long as the chip needs: the FS-A1ST by its timer, as the R800 is
;; faster. The caller has to keep interrupts out.
;; In:    A = the register, E = the value
;; Keeps: AF, BC, DE, HL
;; Also: WRTOPL (MSXDP)
.proc WriteFm
    .if MODEL = MODEL_FSA1ST
    PUSH BC
    .endif
    OUT [FmRegister],A
    PUSH AF
    .if MODEL = MODEL_FSA1ST
    LD B,3                              ; 11.7 us
    CALL WaitForTimer
    .endif
    LD A,E
    OUT [FmData],A
    .if MODEL = MODEL_FSA1WX
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    POP AF
    .else
    LD B,13                             ; 50.8 us
    CALL WaitForTimer
    POP AF
    POP BC
    .endif
    RET
.endproc

.if MODEL = MODEL_FSA1ST
;; Waits a time that is the same for both CPUs.
;; In:    B = the time in ticks of 3.911 us; up to one less is waited
;; Keeps: B, DE, HL
.proc WaitForTimer
    IN A,[SystemTimer]
    LD C,A
    Wait:
    IN A,[SystemTimer]
    SUB C
    CP B
    JP C,Wait
    RET
.endproc
.endif

;; Writes to a register of the FM chip, and to its copy.
;; In:    A = the register, E = the value, IY = the work area
;; Keeps: A, BC, DE, HL, IY
.proc WriteSongFm
    .if MODEL = MODEL_FSA1ST
    PUSH BC
    .endif
    PUSH IY
    PUSH DE
    ADD A,0
    LD D,0
    LD E,A
    ADD IY,DE
    POP DE
    OUT [FmRegister],A
    PUSH AF
    .if MODEL = MODEL_FSA1ST
    LD B,3                              ; 11.7 us
    CALL WaitForTimer
    .endif
    LD A,E
    OUT [FmData],A
    LD [IY],A
    .if MODEL = MODEL_FSA1WX
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    .else
    LD B,13                             ; 50.8 us
    CALL WaitForTimer
    .endif
    POP AF
    POP IY
    .if MODEL = MODEL_FSA1ST
    POP BC
    .endif
    RET
.endproc

;; Reads the copy of a register of the FM chip.
;; In:    A = the register, IY = the work area
;; Out:   A = its value
;; Keeps: BC, DE, HL, IY
.proc ReadSongFm
    PUSH HL
    PUSH IY
    POP HL
    ADD A,0
    ADD A,L
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    POP HL
    RET
.endproc

;; Prepares the FM BIOS and the chip. This has to be called before the other entries. It lets interrupts come.
;; In:    HL = the work area, 160 bytes at an even address
;; Also: INIOPL (MSXDP)
.proc InitializeFmBios
    DI
    LD A,L
    AND $FE
    LD L,A
    PUSH HL
    LD BC,MusicHeader
    CALL FindSlotWork
    POP BC

    ; Bit 0 of the address says that BASIC uses this ROM, and stays.
    LD A,[HL]
    AND 1
    OR C
    LD [HL],A
    INC HL
    LD [HL],B
    PUSH BC
    POP IY

    ; Turn the chip of a cartridge on if there is no other.
    CALL EnableFmChip

    ; Clear the work area, and one byte more.
    PUSH IY
    POP HL
    LD DE,0
    ADD HL,DE
    LD E,L
    LD D,H
    INC DE
    LD BC,160
    LD [HL],0
    LDIR

    ; Voice 0 for the user's, no rhythm, and every channel at one frequency, with its key off, instrument 11 and
    ; volume 3.
    LD A,0
    CALL LoadRomVoice
    LD A,$0E                            ; the rhythm and the test register
    LD E,0
    CALL WriteSongFm
    INC A
    CALL WriteSongFm
    LD A,$10
    LD E,$20
    LD B,9
    NextFrequency:
    CALL WriteSongFm
    INC A
    DJNZ NextFrequency
    LD A,$20
    LD E,7
    LD B,9
    NextKey:
    CALL WriteSongFm
    INC A
    DJNZ NextKey
    LD A,$30
    LD E,$B3
    LD B,9
    NextInstrument:
    CALL WriteSongFm
    INC A
    DJNZ NextInstrument
    EI
    RET
.endproc

;; Finds the word in <SlotWork> for this ROM's slot.
;; In:    B = the high byte of an address in the page this ROM is in
;; Out:   HL = the word's address
;; Keeps: BC
.proc FindSlotWork
    CALL FindSlot
    AND $0F
    LD L,A
    RLCA
    RLCA
    RLCA
    RLCA
    AND $30
    OR L
    AND $3C                             ; four for each secondary slot, and one for each page: page 1
    OR 1
    RLCA
    LD E,A
    LD D,0
    LD HL,SlotWork
    ADD HL,DE
    RET
.endproc

;; Finds the slot that is in a page now.
;; In:    B = the high byte of an address in the page
;; Out:   A = the slot, as <Bios::SelectSlot> takes it
;; Keeps: BC, DE, HL
.proc FindSlot
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,B
    RLCA
    RLCA
    AND 3
    LD B,A
    IN A,[SlotSelect]
    CALL ShiftPageDown
    AND 3
    LD E,A
    LD D,0
    LD HL,ExpandedSlots
    ADD HL,DE
    LD A,[HL]
    AND $80                             ; whether the slot has secondary slots
    OR E
    JP P,Done
    LD E,A
    INC HL                              ; its secondary slot register's copy, 4 bytes on
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    RLCA
    RLCA
    CALL ShiftPageDown
    AND $0C
    OR E
    Done:
    POP HL
    POP DE
    POP BC
    RET
.endproc

; retrocore: ignore=keeps:BC -- INC B and DEC B leave B as it was
;; Shifts a slot register right until a page's two bits are in place.
;; In:    A = the register, B = the page
;; Out:   A = the register shifted by twice the page
;; Keeps: BC, DE, HL
.proc ShiftPageDown
    INC B
    DEC B
    RET Z
    PUSH BC
    Next:
    RRCA
    RRCA
    DJNZ Next
    POP BC
    RET
.endproc

;; Turns on the FM chip of an FM-PAC cartridge if no slot has a built-in one.
;; Built-in ones always answer; a cartridge's answers only after bit 0 of its <FmPacControl> is set, so that two don't
;; play at once.
;;
;; The search changes the slot at $4000, where this ROM is, so <EnableFmCode> is copied to the work area and runs there.
;; In:    IY = the work area
.proc EnableFmChip
    LD HL,EnableFmCode
    PUSH IY
    POP DE
    LD BC,StartSong - EnableFmCode
    LDIR
    LD BC,MusicHeader
    CALL FindSlot
    JP [IY]
.endproc

;; Looks for a built-in FM chip, and turns on a cartridge's if there is none. This runs in the work area at IY, so its
;; calls are made by adding to that address.
;; In:    A = this ROM's slot, IY = where this is
.proc EnableFmCode
    PUSH AF
    PUSH IY
    POP DE
    LD HL,EnableFmCode::Searched - EnableFmCode ; the return address
    ADD HL,DE
    PUSH HL
    LD HL,FmMarks - EnableFmCode
    ADD HL,DE
    LD IX,FindMark - EnableFmCode
    ADD IX,DE
    JP [IX]
    Searched:
    CP $FF
    JR NZ,Restore
    PUSH IY
    POP DE
    LD HL,EnableFmCode::TurnOn - EnableFmCode
    ADD HL,DE
    PUSH HL
    LD HL,FmMarks + 8 - EnableFmCode
    ADD HL,DE
    JP [IX]

    ; The slot that has the mark is still at $4000. If none had it, that is the last one tried.
    TurnOn:
    LD A,[FmPacControl]
    OR 1
    LD [FmPacControl],A
    Restore:
    POP AF
    LD HL,MusicHeader
    CALL Bios::SelectSlot
    RET
.endproc

;; Looks in all slots for 8 characters at <FmMark>. This runs in the work area, too.
;; In:    HL = the characters
;; Out:   A = the slot, which is left at $4000, or $FF if there is none
.proc FindMark
    EX DE,HL
    LD HL,ExpandedSlots
    LD C,0
    LD B,4
    NextPrimary:
    PUSH BC
    PUSH HL
    LD A,[HL]
    AND $80
    OR C
    LD C,A
    LD B,1                              ; how many secondary slots
    RLCA
    JR NC,NextSecondary
    LD B,4
    NextSecondary:
    PUSH BC
    PUSH DE
    LD A,C
    LD H,$40
    CALL Bios::SelectSlot
    POP DE
    PUSH DE
    LD HL,FmMark
    LD B,8
    NextCharacter:
    LD A,[DE]
    INC DE
    CP [HL]
    INC HL
    JR NZ,Different
    DJNZ NextCharacter
    Different:
    POP DE
    POP BC
    JR Z,Found
    LD A,C
    ADD A,4                             ; the next secondary slot
    LD C,A
    DJNZ NextSecondary
    POP HL
    POP BC
    INC HL
    INC C
    DJNZ NextPrimary
    LD A,$FF
    RET
    Found:
    LD A,C
    POP HL
    POP BC
    RET
.endproc

;; The marks of a built-in FM chip and of Panasonic's cartridge, the FM-PAC, which <FindMark> looks for.
FmMarks:
    .byte "APRLOPLL"
    .byte "PAC2OPLL"

;; Starts a song. It lets interrupts come.
;; In:    HL = the song, A = how many times to play it, 1 to 254, or 0 for without end
;; Also: MSTART (MSXDP)
.proc StartSong
    DI
    PUSH HL
    PUSH AF
    LD BC,MusicHeader
    CALL FindSlotWork
    LD A,[HL]
    INC HL
    LD H,[HL]
    AND $FE
    LD L,A
    PUSH HL
    POP IY

    ; IX = the first part.
    LD DE,SONG_FIRST_PART
    ADD HL,DE
    PUSH HL
    POP IX
    POP AF
    OR A
    JR NZ,HaveRepeats
    DEC A
    HaveRepeats:
    LD [IY + SONG_REPEATS],A
    POP HL
    LD A,[HL]
    CP $12
    JP NZ,Rhythm
    LD A,$0E
    LD E,0
    CALL WriteSongFm
    LD B,9
    LD [IY + SONG_RHYTHM],0
    JP HaveCount
    Rhythm:
    LD B,7                              ; the rhythm and six voices
    LD [IY + SONG_RHYTHM],$FF
    HaveCount:
    LD [IY + SONG_PARTS],0
    PUSH HL

    ; The start of each part: the offset, 0 for a part without data, and the song's address.
    NextPart:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JP NZ,HasData
    LD [IX + PART_START],0
    LD [IX + PART_START + 1],0
    JP PartDone
    HasData:
    EX [SP],HL
    EX DE,HL                            ; DE = the song, HL = the offset
    ADD HL,DE
    LD [IX + PART_START],L
    LD [IX + PART_START + 1],H
    LD [IX + PART_USED],1
    EX DE,HL
    EX [SP],HL
    INC [IY + SONG_PARTS]
    PartDone:
    LD DE,PART_SIZE
    ADD IX,DE
    DJNZ NextPart
    POP HL
    CALL RewindSong
    EI
    RET
.endproc

;; Puts all parts of the song at their start.
;; In:    IY = the work area
.proc RewindSong
    PUSH IY
    POP IX
    LD DE,SONG_FIRST_PART
    ADD IX,DE
    LD B,9
    LD A,[IY + SONG_RHYTHM]
    OR A
    JP Z,NextVoice

    ; The rhythm, which has no key to turn off.
    LD L,[IX + PART_START]
    LD H,[IX + PART_START + 1]
    LD [IX + PART_PLACE],L
    LD [IX + PART_PLACE + 1],H
    LD [IX + PART_TICKS],1
    LD [IX + PART_TICKS + 1],0
    CALL SetSongRhythm
    LD DE,PART_SIZE
    ADD IX,DE
    LD B,6
    NextVoice:
    LD L,[IX + PART_START]
    LD H,[IX + PART_START + 1]
    LD [IX + PART_PLACE],L
    LD [IX + PART_PLACE + 1],H
    LD [IX + PART_TICKS],1
    LD [IX + PART_TICKS + 1],0
    LD [IX + PART_KEY_OFF],0
    LD [IX + PART_KEY_OFF + 1],0
    LD [IX + PART_LEGATO],0
    LD [IX + PART_GATE],8

    ; No sustain, and the key off. Parts go from the highest channel down.
    LD A,FM_KEY - 1
    ADD A,B
    CALL ReadSongFm
    AND $CF
    LD E,A
    LD A,FM_KEY - 1
    ADD A,B
    CALL WriteSongFm
    LD DE,PART_SIZE
    ADD IX,DE
    DJNZ NextVoice
    LD A,[IY + SONG_PARTS]
    LD [IY + SONG_PARTS_LEFT],A
    RET
.endproc

;; Sets the chip's registers for the rhythm.
;; In:    IY = the work area
.proc SetSongRhythm
    LD HL,SongRhythmRegisters
    Next:
    LD A,[HL]
    CP $FF
    RET Z
    INC HL
    LD E,[HL]
    INC HL
    CALL WriteSongFm
    JP Next
.endproc

;; Pairs of a register and its value for the rhythm, until $FF.
SongRhythmRegisters:
    .byte $0E, $20                      ; rhythm on
    .byte $16, $20, $17, $50, $18, $C0  ; the frequencies of the drums, the numbers that Yamaha gives
    .byte $26, $05, $27, $05, $28, $01
    .byte $36, $03, $37, $33, $38, $33  ; the volumes
    .byte $FF

;; Stops the song. It lets interrupts come. <TestSong> goes on saying that it plays, since what is left of the repeats
;; stays.
;; Also: MSTOP (MSXDP)
.proc StopSong
    DI
    LD BC,MusicHeader
    CALL FindSlotWork
    LD A,[HL]
    INC HL
    LD H,[HL]
    AND $FE
    LD L,A
    PUSH HL
    POP IY
    LD DE,SONG_FIRST_PART
    ADD HL,DE
    PUSH HL
    POP IX
    LD B,9
    LD A,[IY + SONG_RHYTHM]
    OR A
    JP Z,NextVoice
    LD A,$0E                            ; all drums off
    LD E,$20
    CALL WriteSongFm
    LD [IX + PART_PLACE],0
    LD [IX + PART_PLACE + 1],0
    LD DE,PART_SIZE
    ADD IX,DE
    LD B,6
    NextVoice:
    LD [IX + PART_PLACE],0
    LD [IX + PART_PLACE + 1],0
    LD A,FM_KEY - 1
    ADD A,B
    CALL ReadSongFm
    AND $EF                             ; all but the key
    LD E,A
    LD A,FM_KEY - 1
    ADD A,B
    CALL WriteSongFm
    LD DE,PART_SIZE
    ADD IX,DE
    DJNZ NextVoice
    EI
    RET
.endproc

;; Copies a voice of <RomVoices> to memory.
;; In:    A = the voice, 0 to 63, HL = where to put its 8 bytes
;; Keeps: BC, DE, HL
;; Also: RDDATA (MSXDP)
.proc CopyRomVoice
    PUSH BC
    PUSH DE
    PUSH HL
    EX DE,HL
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD BC,RomVoices
    ADD HL,BC
    LD BC,8
    LDIR
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Plays one tick of the song. A program calls this from its timer hook.
;; Keeps: AF, BC, DE, HL, IX, IY
;; Also: OPLDRV (MSXDP)
.proc PlaySongTick
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    LD BC,MusicHeader
    CALL FindSlotWork
    LD A,[HL]
    INC HL
    LD H,[HL]
    AND $FE
    LD L,A
    PUSH HL
    POP IY
    LD DE,SONG_FIRST_PART
    ADD HL,DE
    PUSH HL
    POP IX
    PlayParts:
    LD B,9
    LD A,[IY + SONG_RHYTHM]
    OR A
    JP Z,NextVoice

    ; The rhythm part, if it hasn't ended.
    LD L,[IX + PART_PLACE]
    LD H,[IX + PART_PLACE + 1]
    LD A,L
    OR H
    JP Z,RhythmDone
    LD E,[IX + PART_TICKS]
    LD D,[IX + PART_TICKS + 1]
    DEC DE
    LD A,E
    OR D
    CALL Z,PlaySongRhythm
    LD [IX + PART_TICKS],E
    LD [IX + PART_TICKS + 1],D
    RhythmDone:
    LD DE,PART_SIZE
    ADD IX,DE
    LD B,6
    NextVoice:
    LD E,[IX + PART_KEY_OFF]
    LD D,[IX + PART_KEY_OFF + 1]
    LD A,E
    OR D
    JP Z,KeyDone
    DEC DE
    LD A,E
    OR D
    LD [IX + PART_KEY_OFF],E
    LD [IX + PART_KEY_OFF + 1],D
    CALL Z,EndSongNote
    KeyDone:
    LD L,[IX + PART_PLACE]
    LD H,[IX + PART_PLACE + 1]
    LD A,L
    OR H
    JP Z,VoiceDone
    LD E,[IX + PART_TICKS]
    LD D,[IX + PART_TICKS + 1]
    DEC DE
    LD A,E
    OR D
    CALL Z,PlaySongData
    LD [IX + PART_TICKS],E
    LD [IX + PART_TICKS + 1],D
    VoiceDone:
    LD DE,PART_SIZE
    ADD IX,DE
    DJNZ NextVoice
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Turns the key of a part's channel off, unless legato is on.
;; In:    B = the channel, 1 to 9, IX = the part, IY = the work area
;; Keeps: BC, D, HL
.proc EndSongNote
    LD A,[IX + PART_LEGATO]
    OR A
    RET NZ
    LD A,FM_KEY - 1
    ADD A,B
    CALL ReadSongFm
    AND $EF
    LD E,A
    LD A,FM_KEY - 1
    ADD A,B
    JP WriteSongFm
.endproc

;; Goes on with a voice part's data, up to the next note.
;;
;; A byte below $60 is a note and its length follows, $60 to $6F is a volume and $70 to $7F an instrument. $80 to $86
;; are commands, and $FF is the end.
;; In:    B = the channel, 1 to 9, HL = the data, IX = the part, IY = the work area
;; Out:   DE = the ticks to the next note, or nothing of use when the part has ended
;; Keeps: B
.proc PlaySongData
    LD A,[HL]
    INC HL
    CP SONG_END
    JP Z,EndSongPart
    CP $60
    JP C,PlaySongNote
    CP $70
    JP C,SetSongVolume
    CP $80
    JP C,SetSongInstrument
    JP Z,SongSustainOn
    CP SONG_SUSTAIN_OFF
    JP Z,SongSustainOff
    CP SONG_ROM_VOICE
    JP Z,SetSongRomVoice
    CP SONG_USER_VOICE
    JP Z,SetSongUserVoice
    CP SONG_LEGATO_OFF
    JP Z,SongLegatoOff
    CP SONG_LEGATO_ON
    JP Z,SongLegatoOn
    CP SONG_GATE
    JP Z,SetSongGate
    JP PlaySongData                     ; any other is left out
.endproc

;; Ends a part. When the last one ends, the song starts again if it is to be repeated.
;; In:    IX = the part, IY = the work area, and the stack as <PlaySongTick> has it
.proc EndSongPart
    LD [IX + PART_PLACE],0
    LD [IX + PART_PLACE + 1],0
    LD A,[IX + PART_USED]
    OR A
    RET Z                               ; the part has no data
    DEC [IY + SONG_PARTS_LEFT]
    RET NZ                              ; other parts still play

    ; All parts have ended. One pass is done.
    LD A,[IY + SONG_REPEATS]
    CP $FF
    JP Z,Again
    OR A
    RET Z
    DEC A
    LD [IY + SONG_REPEATS],A
    RET Z
    Again:
    POP HL                              ; drop the return address
    CALL RewindSong
    PUSH IY
    POP IX
    LD DE,SONG_FIRST_PART
    ADD IX,DE
    JP PlaySongTick::PlayParts
.endproc

;; Plays a note of a song.
;; In:    A = the note, 1 to 95 from the lowest C, or 0 for a rest; and as for <PlaySongData>
;; Out:   DE = its ticks
;; Keeps: B
.proc PlaySongNote
    LD C,A
    CALL ReadSongLength
    LD [IX + PART_PLACE],L
    LD [IX + PART_PLACE + 1],H
    LD A,C
    OR A                                ; a rest
    RET Z

    ; The key goes off after gate / 8 of the ticks, 0 for all.
    PUSH DE
    LD A,[IX + PART_GATE]
    AND 7
    JP NZ,Part
    LD H,E                              ; PART_KEY_OFF is stored from H, and the byte after it from L
    LD L,D
    JP HaveKeyOff
    Part:
    RRCA
    RRCA
    RRCA
    PUSH BC
    LD HL,0

    ; A and HL = 8 bits of the gate times the ticks: the high byte of the product is in A.
    LD B,8
    NextBit:
    ADD HL,HL
    RLA
    JP NC,NoCarry
    ADD HL,DE
    ADC A,0
    NoCarry:
    DJNZ NextBit
    POP BC
    LD L,A
    OR H
    JP NZ,HaveKeyOff
    LD H,1                              ; at least one tick
    LD L,0
    HaveKeyOff:
    LD [IX + PART_KEY_OFF],H
    LD [IX + PART_KEY_OFF + 1],L

    ; C = the octave in bits 1 to 3, HL = the note's word in the table.
    DEC C
    LD L,C
    LD H,0
    LD A,$0C
    CALL DivideWord
    LD C,L
    SLA C
    LD A,H
    ADD A,A
    LD E,A
    LD D,0
    LD HL,SongNotes
    ADD HL,DE
    LD A,FM_FREQUENCY - 1
    ADD A,B
    LD E,[HL]
    INC HL
    CALL WriteSongFm
    LD A,FM_KEY - 1
    ADD A,B
    CALL ReadSongFm
    AND $20                             ; keep the sustain
    OR [HL]
    OR C
    OR $10                              ; the key on
    LD E,A
    LD A,FM_KEY - 1
    ADD A,B
    CALL WriteSongFm
    POP DE
    RET
.endproc

;; Divides.
;; In:    HL = the number, A = what to divide it by
;; Out:   L = the quotient, H = the remainder
;; Keeps: BC, DE
.proc DivideWord
    PUSH BC
    LD B,8
    OR A
    LD C,A
    NextBit:
    ADC HL,HL
    LD A,H
    JP C,Subtract
    CP C
    JP C,PutBit
    Subtract:
    SUB C
    LD H,A
    OR A
    PutBit:
    CCF
    DJNZ NextBit
    RL L
    POP BC
    RET
.endproc

;; A song's data from $60 on: sets the volume, 0 the loudest.
;; In:    A = the byte; and as for <PlaySongData>
.proc SetSongVolume
    AND $0F
    LD C,A
    LD A,FM_VOLUME - 1
    ADD A,B
    CALL ReadSongFm
    AND $F0
    OR C
    LD E,A
    LD A,FM_VOLUME - 1
    ADD A,B
    CALL WriteSongFm
    JP PlaySongData
.endproc

;; A song's data from $70 on: sets the instrument, one of the chip's 15, or 0 for the voice last loaded.
;; In:    A = the byte; and as for <PlaySongData>
.proc SetSongInstrument
    AND $0F
    RLCA
    RLCA
    RLCA
    RLCA
    LD C,A
    LD A,FM_VOLUME - 1
    ADD A,B
    CALL ReadSongFm
    AND $0F
    OR C
    LD E,A
    LD A,FM_VOLUME - 1
    ADD A,B
    CALL WriteSongFm
    JP PlaySongData
.endproc

;; A song's data $80: lets notes fade slowly. It takes what <PlaySongData> does.
.proc SongSustainOn
    LD A,FM_KEY - 1
    ADD A,B
    CALL ReadSongFm
    OR $20
    LD E,A
    LD A,FM_KEY - 1
    ADD A,B
    CALL WriteSongFm
    JP PlaySongData
.endproc

;; A song's data $81: lets notes end at their voice's own rate. It takes what <PlaySongData> does.
.proc SongSustainOff
    LD A,FM_KEY - 1
    ADD A,B
    CALL ReadSongFm
    AND $DF
    LD E,A
    LD A,FM_KEY - 1
    ADD A,B
    CALL WriteSongFm
    JP PlaySongData
.endproc

;; A song's data $82: makes one of <RomVoices> the user's voice, instrument 0. Its number follows. It takes what
;; <PlaySongData> does.
.proc SetSongRomVoice
    LD A,[HL]
    INC HL
    AND $7F
    CALL LoadRomVoice
    JP PlaySongData
.endproc

;; Loads one of <RomVoices> into the chip's registers 0 to 7, which define instrument 0.
;; In:    A = the voice, 0 to 63, IY = the work area
;; Keeps: BC, HL
.proc LoadRomVoice
    INC A
    PUSH HL
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,RomVoices
    ADD HL,DE
    LD A,7
    Next:
    DEC HL
    LD E,[HL]
    CALL WriteSongFm
    DEC A
    JP P,Next
    POP HL
    RET
.endproc

;; A song's data $83: loads the user's voice from 8 bytes. Their address follows. It takes what <PlaySongData> does.
.proc SetSongUserVoice
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    LD C,8
    XOR A
    Next:
    LD E,[HL]
    INC HL
    CALL WriteSongFm
    INC A
    DEC C
    JP NZ,Next
    POP HL
    JP PlaySongData
.endproc

;; A song's data $86: sets how much of a note's ticks its key stays on, in eighths. The number follows. It takes what
;; <PlaySongData> does.
.proc SetSongGate
    LD A,[HL]
    INC HL
    LD [IX + PART_GATE],A
    JP PlaySongData
.endproc

;; A song's data $85: leaves the key on between notes. It takes what <PlaySongData> does.
.proc SongLegatoOn
    LD [IX + PART_LEGATO],$FF
    JP PlaySongData
.endproc

;; A song's data $84: turns the key off after each note. It takes what <PlaySongData> does.
.proc SongLegatoOff
    LD [IX + PART_LEGATO],0
    JP PlaySongData
.endproc

;; Goes on with the rhythm part's data, up to the next beat.
;;
;; A byte with bit 7 is a volume, which follows, for the drums of its bits 0 to 4: the hi-hat, the cymbal, the tom-tom,
;; the snare drum and the bass drum. Other bytes have the drums of a beat in the same bits, with bit 5 set, and the
;; length follows.
;; In:    HL = the data, IX = the part, IY = the work area
;; Out:   DE = the ticks to the next beat, or nothing of use when the part has ended
.proc PlaySongRhythm
    LD A,[HL]
    INC HL
    CP SONG_END
    JP Z,EndSongPart
    OR A
    JP P,Beat

    ; C = the volume, B = the same in the high half.
    LD D,A
    LD A,[HL]
    INC HL
    AND $0F
    LD C,A
    RLA
    RLA
    RLA
    RLA
    LD B,A

    ; The hi-hat, whose volume is where that channel's instrument would be.
    RR D
    JR NC,Cymbal
    LD A,$37
    CALL ReadSongFm
    AND $0F
    OR B
    LD E,A
    LD A,$37
    CALL WriteSongFm
    Cymbal:
    RR D
    JR NC,TomTom
    LD A,$38
    CALL ReadSongFm
    AND $F0
    OR C
    LD E,A
    LD A,$38
    CALL WriteSongFm
    TomTom:
    RR D
    JR NC,SnareDrum
    LD A,$38
    CALL ReadSongFm
    AND $0F
    OR B
    LD E,A
    LD A,$38
    CALL WriteSongFm
    SnareDrum:
    RR D
    JR NC,BassDrum
    LD A,$37
    CALL ReadSongFm
    AND $F0
    OR C
    LD E,A
    LD A,$37
    CALL WriteSongFm
    BassDrum:
    RR D
    JR NC,VolumeDone
    LD A,$36
    LD E,C
    CALL WriteSongFm
    VolumeDone:
    JP PlaySongRhythm
    Beat:
    LD C,A

    ; Turn the keys of the beat's drums off and on again.
    XOR $1F
    LD E,A
    LD A,$0E
    CALL ReadSongFm
    AND E
    LD E,A
    LD A,$0E
    CALL WriteSongFm
    CALL ReadSongFm
    LD E,A
    LD A,C
    OR E
    LD E,A
    LD A,$0E
    CALL WriteSongFm
    CALL ReadSongLength
    LD [IX + PART_PLACE],L
    LD [IX + PART_PLACE + 1],H
    RET
.endproc

;; Reads a length: bytes of $FF and one other, which are all added up.
;; In:    HL = the data
;; Out:   DE = the length, HL = the data after it
;; Keeps: BC
.proc ReadSongLength
    LD DE,0
    Next:
    LD A,[HL]
    INC HL
    CP $FF
    JR NZ,Last
    INC D                               ; adding 255 is adding 256 less 1
    DEC DE
    JR Next
    Last:
    ADD A,E
    LD E,A
    LD A,D
    ADC A,0
    LD D,A
    RET
.endproc

;; Starts a song from a table of addresses at $8010, as a cartridge would have it there. Nothing refers to this.
;; In:    A = the song from 1 on, or 0 to stop, B = how many times to play it
.proc StartSongByNumber
    OR A
    JP Z,StopSong
    DEC A
    ADD A,A
    LD D,0
    LD E,A
    LD HL,CARTRIDGE_SONGS
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,B
    JP StartSong
.endproc

;; Tells whether a song plays.
;; Out:   A = how many times it still has to play, $FF for without end, or 0 when it is over
;; Keeps: BC, HL
;; Also: TSTBGM (MSXDP)
.proc TestSong
    PUSH BC
    PUSH HL
    LD BC,MusicHeader
    CALL FindSlotWork
    LD A,[HL]
    INC HL
    LD H,[HL]
    AND $FE
    LD L,A
    LD BC,SONG_REPEATS
    ADD HL,BC
    LD A,[HL]
    POP HL
    POP BC
    RET
.endproc
