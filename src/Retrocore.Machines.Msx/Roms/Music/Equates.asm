; retrocore: style=strict

;; WHAT THE FM MUSIC ROM NEEDS THAT THE FIRST MSX DOESN'T HAVE
;;
;; The FM chip, the player's variables, and the layouts of its data.

; The FM chip, a YM2413 (OPLL), and its registers.

;; Chooses a register of the FM chip.
FmRegister = $7C
;; Writes the register chosen.
FmData = $7D
;; Bit 0 of this byte, in the slot of an FM-PAC cartridge or one like it, lets its FM chip answer at the ports.
FmPacControl = $7FF6
;; The register with the rhythm's bit, <FM_RHYTHM_ON>, and the drums' keys in bits 0 to 4: the hi-hat, the cymbal, the
;; tom-tom, the snare drum and the bass drum.
FM_RHYTHM = $0E
;; The bit of <FM_RHYTHM> that makes channels 7 to 9 drums.
FM_RHYTHM_ON = $20
;; The first of the nine registers with the low 8 bits of a channel's frequency.
FM_FREQUENCY = $10
;; The first of the nine registers with a channel's sustain in bit 5, its key in bit 4, its octave in bits 1 to 3, and
;; the highest bit of its frequency.
FM_KEY = $20
;; The first of the nine registers with a channel's instrument, 0 for the user's, in the high half, and its volume in
;; the low half, 0 the loudest and 3 dB a step.
FM_VOLUME = $30
;; The number of channels.
FM_CHANNELS = 9
;; The number of channels that can play notes while there is a rhythm.
FM_RHYTHM_CHANNELS = 6
;; The number of instruments, with the user's.
INSTRUMENT_COUNT = 16
;; The bits of all drums in <FM_RHYTHM>.
ALL_DRUMS = $1F

; The work area of a song of the FM BIOS, after a copy of the chip's registers.

;; $FF if the first part is the rhythm, or 0 if all are for notes.
SONG_RHYTHM = 57
;; How many times the song still has to play, $FF for without end.
SONG_REPEATS = 58
;; How many parts have data.
SONG_PARTS = 59
;; How many parts still play.
SONG_PARTS_LEFT = 60
;; The first part's block. The others follow.
SONG_FIRST_PART = 61

; A part's block.

;; The address of the part's data, 0 for none.
PART_START = 0
;; The address of the data that comes next, or 0 when the part has ended.
PART_PLACE = 2
;; The ticks to the next note or beat.
PART_TICKS = 4
;; The ticks until the key goes off, or 0.
PART_KEY_OFF = 6
;; How many eighths of a note the key stays on.
PART_GATE = 8
;; $FF if the key stays on between notes.
PART_LEGATO = 9
;; 1 if the part has data, or had in a song before.
PART_USED = 10
;; The size of the block.
PART_SIZE = 11

; The commands in a part's data.

;; Lets notes fade slowly.
SONG_SUSTAIN_ON = $80
;; Lets notes end at their voice's own rate.
SONG_SUSTAIN_OFF = $81
;; Loads a voice of the ROM. Its number follows.
SONG_ROM_VOICE = $82
;; Loads a voice from memory. Its address follows.
SONG_USER_VOICE = $83
;; Turns the key off after each note.
SONG_LEGATO_OFF = $84
;; Leaves the key on between notes.
SONG_LEGATO_ON = $85
;; Sets <PART_GATE>. The number follows.
SONG_GATE = $86
;; The end of the part.
SONG_END = $FF
;; The table of songs of <StartSongByNumber>.
CARTRIDGE_SONGS = $8010

; The player's variables, which are where BASIC has the queues of `PLAY` (<VoiceQueueA>).

;; The routine that <CallMusicDriver> calls, which nothing here sets.
MusicDriver = $F975
;; The ticks of a whole note at a tempo of 1.
TempoTicks = $F97A
;; This ROM's slot.
MusicSlot = $F97C
;; The address of the work area, below the top of memory.
MusicWork = $F97D
;; The mode of the `PLAY` that is worked on, as in <QUEUE_MODE>. It is always 0.
PlayMode = $F97F
;; The <PlayMode> that was last put in the queue.
PlayModeSent = $F980
;; The mode that the player has got from the queue.
TickMode = $F981
;; The rhythm's last voice. <IgnoreRhythmNote> reads it, but nothing uses it.
UnusedInstrument = $F982
;; $FF while the player works on an interrupt.
MusicBusy = $F983
;; The number of FM strings for notes.
StringCount = $F984
;; The number of channels of each of those strings, 9 bytes.
StringChannels = $F985
;; The mode of `CALL MUSIC`: bit 0 for the rhythm.
MusicMode = $F98E
;; A bit for each string, 2 bytes.
AllStrings = $F98F
;; The number of all strings.
StringTotal = $F991
;; The number of FM strings, with the rhythm's.
FmStringTotal = $F992
;; What <PlayStringCount> is when all strings have ended.
StringsDone = $F993
;; The size of a queue less 1.
QueueMask = $F994
;; A bit for each string that plays, 2 bytes.
StringsPlaying = $F995
;; How many `PLAY` statements wait in the queues.
PlaysReady = $F997
;; Not 0 if `PLAY` waits for its music.
PlayWaits = $F998
;; The interrupts that came while the player was busy.
MissedTicks = $F999
;; The string that the player works on.
TickString = $F99A
;; The address of the queues' states, 6 bytes each: the place last put, the place last got, an unused byte, the size
;; less 1, and the address.
MusicQueues = $F99B
;; The pitch of `CALL PITCH`, in 256ths of a semitone.
MusicPitch = $F99D
;; The transposition of `CALL TRANSPOSE`, in 256ths of a semitone.
MusicTranspose = $F99F
;; The address of <Temperament>.
TemperamentPlace = $F9A1
;; The distance of each note from C on from that of equal temperament, in 256ths of a semitone, 12 bytes.
Temperament = $F9A3
;; The ticks to the next packet of each PSG string, 2 bytes each.
PsgWaits = $F9AF
;; What <HookTimer> had before, 5 bytes.
SavedTimerHook = $F9BB
;; A copy of the FM chip's registers, $39 bytes.
FmRegisters = $F9C0
;; The user's voice, number 63, 32 bytes as in <Voices>.
UserVoice = $F9F9
;; For each string, the parts of a tick that its notes' lengths have left over, in 32nds.
TickFractions = $FA19
;; Not 0 if a `PLAY` has just started.
PlayStarted = $FA26
;; The FM channels' blocks, <CHANNEL_SIZE> bytes each.
FmChannels = $FA27
;; The volumes of the hi-hat, the cymbal, the tom-tom, the snare drum and the bass drum, 0 the loudest and 3 dB a step.
DrumVolumes = $FAB7

; A channel's block.

;; The register of <FM_FREQUENCY> of the channel.
CHANNEL_REGISTER = 0
;; The volume of the last note, 0 the loudest and 3 dB a step.
CHANNEL_VOLUME = 1
;; The volume that is added to it, 0 the loudest and 3 dB a step. Channel 7's is for the drums.
CHANNEL_FINE_VOLUME = 2
;; The pitch of the last note, 2 bytes.
CHANNEL_PITCH = 3
;; The pitch and transposition of the statements together, 2 bytes.
CHANNEL_TRANSPOSE = 5
;; The transposition of the voice, 2 bytes.
CHANNEL_VOICE_TRANSPOSE = 7
;; The size of the block.
CHANNEL_SIZE = 16

; A string's block. It is like that of BASIC's voices, from <VOICE_STRING> on; the player uses some bytes of it for the
; FM strings that BASIC's packet has in it.

;; The drums that had an accent the last time.
STRING_ACCENTS = 8
;; The length of the notes of a tuplet, or 0.
STRING_TUPLET = 9
;; The volume of drums without an accent, 0 to 30, 0 the loudest.
STRING_DRUM_VOLUME = 10
;; The volume of drums with an accent, 0 to 30, 0 the loudest.
STRING_ACCENT_VOLUME = 12
;; The pitch of the last note, 2 bytes.
STRING_PITCH = 13
;; How many eighths of a note are heard.
STRING_GATE = 38
;; The size of an FM string's block.
STRING_SIZE = 39

; The work area at <MusicWork>.

;; The size of the work area.
MUSIC_WORK_SIZE = 807
;; The queues' states.
WORK_QUEUE_TABLES = 0
;; The queues.
WORK_QUEUES = 72
;; The FM strings' blocks.
WORK_STRINGS = 456

; The commands in the FM strings' queues, beside notes and rests.

;; A rest. The ticks follow.
QUEUE_REST = 0
;; Sets the volume. It follows.
QUEUE_VOLUME = $81
;; Writes to a register of the FM chip. Its number and the value follow.
QUEUE_REGISTER = $82
;; Waits. The ticks follow.
QUEUE_WAIT = $83
;; Sets the voice. Its number follows.
QUEUE_VOICE = $84
;; Sets a volume that is added to the others. It follows.
QUEUE_FINE_VOLUME = $85
;; Sets the volume of drums with an accent. It follows.
QUEUE_ACCENT_VOLUME = $86
;; Joins the next note to the last.
QUEUE_TIE = $87
;; Chooses the FM chip, or <MusicDriver> with bit 0 set.
QUEUE_MODE = $88
;; Plays the drums in its low 5 bits. Those with an accent follow, and the ticks.
QUEUE_DRUMS = $C0
;; Ends the string.
QUEUE_END = $FF

; A voice of <Voices>.

;; The number of voices, with the user's.
FM_VOICE_COUNT = 64
;; The number of the user's voice.
USER_VOICE = 63
;; The size of a voice.
FM_VOICE_SIZE = 32
;; Its transposition.
FM_VOICE_TRANSPOSE = 8
;; Its feedback.
FM_VOICE_FEEDBACK = 10
;; Its first operator.
FM_VOICE_OPERATOR_0 = 16

; Other values.

;; Any number of spaces in <StatementNames>.
STATEMENT_SPACES = $FF
;; How many <Temperaments> there are.
TEMPERAMENT_COUNT = 22
;; Where <PlayFmStatement> puts <CallCintCode>, for <ReadMacroVariableNumber>.
CALL_CINT_PLACE = $F5DE
;; Where BASIC's `PLAY` goes on after <HookPlayStatement>.
BASIC_PLAY_RETURN = $73E8
;; The top of the memory that the disk system leaves free.
;; Also: HIMSAV (MSX2TH)
DiskMemoryTop = $F349

.if MODEL = MODEL_FSA1ST
; The MSX turbo R's timer, which counts at the same speed with both CPUs.

;; Counts ticks of 3.911 us. A write sets both halves to 0.
SystemTimer = $E6
;; Its high half, which counts units of 1.0013 ms.
SystemTimerHigh = $E7
;; The most milliseconds that <WaitMilliseconds> waits between two looks at the keys.
LONGEST_WAIT = 128
;; A number of `CALL PCMPLAY` or `CALL PCMREC` while <SplitAddress> splits it, 8 bytes.
SplitValue = $FABC
;; The end of the player's variables.
PlayerVariablesEnd = SplitValue + 8
.else
;; The end of the player's variables.
PlayerVariablesEnd = $FABC
.endif
