; retrocore: style=strict

;; Defining instruments and buffers, and giving instruments channels and queues.

;; Says where the event buffer is, for recording: S-call $02.
;; In: DE = its address, or 0 for none; BC = its size
;; Out: A = 0, carry = clear
.proc DefineEventBuffer
    LD A,Midb::EVENT_BUFFER
    LD HL,[MidbPointer]
    CALL StoreField
    LD D,B
    LD E,C
    LD A,Midb::EVENT_SIZE
    LD HL,[MidbPointer]
    CALL StoreField
    RST ReturnOk
.endproc

;; Says where the user's voices are: S-call $03.
;; In: DE = the address, or 0 for none
;; Out: A = 0, carry = clear
.proc DefineUserVoices
    LD A,Midb::USER_VOICES
    LD HL,[MidbPointer]
    CALL StoreField
    RST ReturnOk
.endproc

;; Clears the event buffer's first 32 bytes and marks the start of its events: S-call $04.
;;
;; It puts <EVENTS_END> at the start of the events, but the two bytes before that are the address left in DE, of
;; <Midb::EVENT_BUFFER>'s high byte, and only its first byte is a $FF.
;; Out: A = 0, carry = clear
.proc ClearEventBuffer
    LD HL,[MidbPointer]
    LD E,Midb::EVENT_BUFFER
    RST FetchField
    EX DE,HL
    LD A,H
    OR L
    JR Z,Done
    XOR A
    LD B,EVENT_HEADER_SIZE
    NextByte:
    LD [HL],A
    INC HL
    DJNZ NextByte
    LD A,$FF
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],A
    Done:
    RST ReturnOk
.endproc

;; Defines an instrument, or gives it up: S-call $00.
;; In: B = the instrument; DE = the address of its <Idb>, or 0 to give it up
;; Out: A = 0, carry = clear
.proc DefineInstrument
    LD A,B
    ADD A,A
    LD HL,[InstrumentsPointer]
    CALL StoreField
    LD A,D
    OR E
    JR Z,Done

    ; Clear it, but for the range of the keys, the volume and the sustain.
    PUSH DE
    POP IY
    LD [IY+Idb::HIGHEST_KEY],0
    LD BC,.sizeof(Idb)-1
    LD H,D
    LD L,E
    INC DE
    LDIR
    LD [IY+Idb::HIGHEST_KEY],$7F
    LD [IY+Idb::VOLUME],$C0
    LD [IY+Idb::SUSTAIN],3
    Done:
    RST ReturnOk
.endproc

;; Gives the sound chip's channels to instruments: S-call $09.
;; In: B, C, D, E = the instruments of channels 0 to 7, four bits each, channel 0's in bits 4 to 7 of B
;; Out: A = 0, carry = clear
.proc AssignChannels
    LD HL,[ChannelsPointer]
    LD A,B
    CALL StoreTwo
    LD A,C
    CALL StoreTwo
    LD A,D
    CALL StoreTwo
    LD A,E
    CALL StoreTwo
    CALL Damp
    LD DE,%1111111                      ; the queues of <Play>
    CALL Play

    ; Find each instrument's channels.
    LD BC,INSTRUMENTS<<8
    LD HL,[InstrumentsPointer]
    NextInstrument:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    JR Z,NoInstrument
    PUSH DE
    POP IY
    PUSH BC
    PUSH HL
    LD A,C
    CALL FindChannels
    POP HL
    POP BC
    NoInstrument:
    INC C
    DJNZ NextInstrument

    ; Give each channel its instrument.
    LD IY,[ChannelsPointer]
    LD BC,$0800
    NextChannel:
    LD A,C
    CALL FindChannel
    LD A,[IY]
    ADD A,A
    LD HL,[InstrumentsPointer]
    LD E,A
    RST FetchField
    EX DE,HL
    LD [IX+Channel::INSTRUMENT],L
    LD [IX+Channel::INSTRUMENT+1],H
    INC IY
    INC C
    DJNZ NextChannel
    CALL FindParts

    ; Load the voices again, but not their oscillator.
    LD BC,INSTRUMENTS<<8
    NextVoice:
    PUSH BC
    CALL FindInstrument::InC
    JR C,NoVoice
    BIT 7,[IY+Idb::VOICE+Voice::TREMOLO]
    PUSH AF
    RES 7,[IY+Idb::VOICE+Voice::TREMOLO]
    LD B,C
    PUSH IY
    CALL LoadVoice
    POP IY
    POP AF
    JR Z,NoVoice
    SET 7,[IY+Idb::VOICE+Voice::TREMOLO]
    NoVoice:
    POP BC
    INC C
    DJNZ NextVoice
    RST ReturnOk
.endproc

;; Notes the channels that an instrument has.
;; In: A = the instrument; IY = its <Idb>
.proc FindChannels
    LD BC,$0800
    LD D,C
    LD HL,[ChannelsPointer]
    LD IX,ChannelPointers
    NextChannel:
    CP [HL]
    SCF
    CCF
    JR NZ,NotMine

    ; The last one found is the channel of an instrument with one.
    INC D
    PUSH HL
    LD L,[IX]
    LD H,[IX+1]
    LD [IY+Idb::ONE_CHANNEL],L
    LD [IY+Idb::ONE_CHANNEL+1],H
    POP HL
    SCF                                 ; carry = set for the instrument's
    NotMine:
    RR C
    INC HL
    INC IX
    INC IX
    DJNZ NextChannel
    LD [IY+Idb::CHANNELS],C
    LD [IY+Idb::CHANNEL_TURN],1
    LD [IY+Idb::GLIDE],0
    DEC D
    JR NZ,ClearKeys
    LD [IY+Idb::GLIDE],2
    ClearKeys:
    LD [IY+Idb::KEY],0
    LD [IY+Idb::OLDER_KEY],0
    RET
.endproc

;; Finds the accompaniment's parts that can play: chords need channels 3 and 4 for <CHORD_INSTRUMENT>, the bass channel
;; 5, and the percussion channels 6 and 7.
;;
;; An instrument without an address is looked for at 0, where <Copyright> has a space in the place of
;; <Idb::CHANNELS>, so the bass seems to have its channel then.
;; Out: Work::PARTS = the parts
;; Keeps: IX
.proc FindParts
    PUSH IX
    LD DE,CHORD_INSTRUMENT*2
    LD IX,[InstrumentsPointer]
    ADD IX,DE
    LD B,0
    LD L,[IX]
    LD H,[IX+1]
    PUSH HL
    POP IY
    LD A,[IY+Idb::CHANNELS]
    AND $18
    CP $18
    JR NZ,Bass
    SET 0,B
    Bass:
    INC IX
    INC IX
    LD L,[IX]
    LD H,[IX+1]
    PUSH HL
    POP IY
    LD A,[IY+Idb::CHANNELS]
    AND $20
    JR Z,Drums
    SET 1,B
    Drums:
    INC IX
    INC IX
    LD L,[IX]
    LD H,[IX+1]
    PUSH HL
    POP IY
    LD A,[IY+Idb::CHANNELS]
    AND $40
    LD D,A
    INC IX
    INC IX
    LD L,[IX]
    LD H,[IX+1]
    PUSH HL
    POP IY
    OR [IY+Idb::CHANNELS]
    AND $80
    OR D
    CP $C0
    JR NZ,Store
    SET 2,B
    Store:
    LD A,Work::PARTS
    LD HL,[WorkPointer]
    RST AddToPointer
    LD [HL],B
    POP IX
    RET
.endproc

;; Stores the two halves of a byte in two bytes.
;; In: A = the byte, the first in bits 4 to 7; HL = where
;; Out: HL = after them
;; Keeps: BC, DE
.proc StoreTwo
    PUSH AF
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    LD [HL],A
    INC HL
    POP AF
    AND $0F
    LD [HL],A
    INC HL
    RET
.endproc

;; Chooses the queue an instrument plays and the MIDI channel it sends to: S-call $0A.
;; In: B = the instrument; D = the queue, with bit 7 set; E = the MIDI channel, with bit 7 set, or less for none
;; Out: A = 0, carry = clear
.proc LinkInstrument
    PUSH DE
    CALL FindInstrument::InB
    POP DE
    JR C,Done
    LD [IY+Idb::QUEUE],D
    LD [IY+Idb::MIDI_CHANNEL],E
    CALL StopInstrument
    Done:
    RST ReturnOk
.endproc

;; Sets how an instrument plays: S-call $12.
;; In: B = the instrument; C = the <Idb::MODE>
;; Out: A = 0, carry = clear
.proc SetMode
    CALL FindInstrument::InB
    JR C,Done
    LD HL,Idb::RELEASE
    ADD HL,DE
    LD A,C
    AND %10000111
    LD [IY+Idb::MODE],A
    CALL LoadRelease
    Done:
    RST ReturnOk
.endproc

;; Loads an instrument's release rates: its voice's, or the sustain's if the mode says so. The voice's operators go to
;; the sound chip in the order 1, 3, 2, 4.
;; In: IY = the <Idb>; HL = its <Idb::RELEASE>
.proc LoadRelease
    LD C,Sound::RELEASE
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_1+Operator::RELEASE]
    BIT 0,[IY+Idb::MODE]
    CALL NZ,UseSustain
    CALL Load
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_3+Operator::RELEASE]
    BIT 0,[IY+Idb::MODE]
    CALL NZ,UseSustain
    CALL Load
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_2+Operator::RELEASE]
    BIT 0,[IY+Idb::MODE]
    CALL NZ,UseSustain
    CALL Load
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_4+Operator::RELEASE]
    BIT 0,[IY+Idb::MODE]
    CALL NZ,UseSustain
    ;; Loads and stores one operator's: A is its rate and C the first channel's register, which goes 8 on.
    Load:
    LD [HL],A
    INC HL
    LD D,[IY+Idb::CHANNELS]
    LD B,8
    NextChannel:
    RR D
    CALL C,WriteKey::Register
    INC C
    DJNZ NextChannel
    RET
.endproc

;; Takes the sustain's rate in place of the voice's.
;; In: A = the sustain level and the rate; IY = the <Idb>
;; Out: A = the same level with <Idb::SUSTAIN>
.proc UseSustain
    AND $F0
    OR [IY+Idb::SUSTAIN]
    RET
.endproc
