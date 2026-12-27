; retrocore: style=strict

;; The settings of the solo and the poly screens, and the programs that draw their lines.
;;
;; Each line is a <Row>. A line's program is a list of <RowDrawing> operations, which <DrawRow> runs in a buffer. One
;; without <RowLink> or <RowEnd> goes on with the program after it.

;; The lines of the solo screen, from the top.
SoloRows:
    SettingRow FirstVoiceText, ValueKind::VOICE, Setting::VOICES, $2F, ROW_WRAPS
    SettingRow SecondVoiceText, ValueKind::VOICE, Setting::VOICES+1, $2F, ROW_WRAPS
    SettingRow VolumeText, ValueKind::LEVEL, Setting::VOLUME, $0D, 0
    SettingRow BalanceText, ValueKind::SLIDER, Setting::BALANCE, $0C, 0
    SettingRow DetuneText, ValueKind::LEVEL, Setting::DETUNE, $0D, 0
    SettingRow FirstOctaveText, ValueKind::CHOICE_OF_3, Setting::OCTAVES, 2, 1
    SettingRow SecondOctaveText, ValueKind::CHOICE_OF_3, Setting::OCTAVES+1, 2, 0
    DividerRow
    SettingRow SustainText, ValueKind::CHOICE_OF_2, Setting::SUSTAIN, 1, 0
    SettingRow TriggerText, ValueKind::CHOICE_OF_2, Setting::TRIGGER, 1, 0
    SettingRow PortamentoText, ValueKind::CHOICE_OF_2, Setting::PORTAMENTO, 1, 0
    SettingRow PortamentoModeText, ValueKind::CHOICE_OF_2, Setting::PORTAMENTO_MODE, 1, 0
    SettingRow PortamentoRateText, ValueKind::SLIDER, Setting::PORTAMENTO_RATE, $0C, 0
    DividerRow
    SettingRow SpeedText, ValueKind::SLIDER, Setting::LFO_RATE, $0C, 0
    SettingRow TremoloText, ValueKind::LEVEL, Setting::TREMOLO, $0D, 0
    SettingRow VibratoText, ValueKind::LEVEL, Setting::VIBRATO, $0D, 0
    DividerRow
    SettingRow PatternText, ValueKind::PATTERN, Setting::RHYTHM, 5, ROW_WRAPS
    SettingRow BassText, ValueKind::BASS, Setting::BASS, 2, ROW_WRAPS
    SettingRow ChordText, ValueKind::CHORD, Setting::CHORD, 4, ROW_WRAPS
    SettingRow VolumeText, ValueKind::LEVEL, Setting::RHYTHM_VOLUME, $0D, 0
    SettingRow ChordKeysText, ValueKind::CHOICE_OF_2, Setting::CHORD_KEYS, 1, 0
    SettingRow StartModeText, ValueKind::CHOICE_OF_2, Setting::SYNC_START, 1, 0
    DividerRow
    SettingRow TempoText, ValueKind::SLIDER, Setting::TEMPO, $0C, ROW_OWN_CLOCK
    SettingRow TransposeText, ValueKind::SLIDER, Setting::TRANSPOSE, $0C, 0
    SettingRow TuningText, ValueKind::TUNING, Setting::TUNING, $40, 0
    SettingRow MidiChannelText, ValueKind::CHANNEL, Setting::MIDI_CHANNEL, $10, ROW_WRAPS
    SettingRow ClockText, ValueKind::CHOICE_OF_2, Setting::CLOCK, 1, 0

;; The lines of the poly screen.
PolyRows:
    SettingRow FirstVoiceText, ValueKind::VOICE, Setting::POLY_VOICES, $2F, ROW_WRAPS
    SettingRow PolyVoiceText2, ValueKind::VOICE, Setting::POLY_VOICES+1, $2F, ROW_WRAPS|ROW_SECOND
    SettingRow PolyVoiceText3, ValueKind::VOICE, Setting::POLY_VOICES+2, $2F, ROW_WRAPS|ROW_THIRD
    SettingRow PolyVoiceText4, ValueKind::VOICE, Setting::POLY_VOICES+3, $2F, ROW_WRAPS|ROW_FOURTH
    SettingRow PolyVolumeText1, ValueKind::LEVEL, Setting::POLY_VOLUMES, $0D, 0
    SettingRow PolyVolumeText2, ValueKind::LEVEL, Setting::POLY_VOLUMES+1, $0D, ROW_SECOND
    SettingRow PolyVolumeText3, ValueKind::LEVEL, Setting::POLY_VOLUMES+2, $0D, ROW_THIRD
    SettingRow PolyVolumeText4, ValueKind::LEVEL, Setting::POLY_VOLUMES+3, $0D, ROW_FOURTH
    DividerRow
    SettingRow PlayModeText, ValueKind::CHOICE_OF_3, Setting::PLAY_MODE, 2, 0
    SettingRow SustainText, ValueKind::CHOICE_OF_2, Setting::POLY_SUSTAIN, 1, 0
    SettingRow DetuneText, ValueKind::LEVEL, Setting::POLY_DETUNE, $0D, ROW_DUAL
    SettingRow FirstOctaveText, ValueKind::CHOICE_OF_3, Setting::POLY_OCTAVES, 2, 0
    SettingRow PolyOctaveText2, ValueKind::CHOICE_OF_3, Setting::POLY_OCTAVES+1, 2, ROW_SECOND
    DividerRow
    SettingRow SpeedText, ValueKind::SLIDER, Setting::LFO_RATE, $0C, 0
    SettingRow TremoloText, ValueKind::LEVEL, Setting::TREMOLO, $0D, 0
    SettingRow VibratoText, ValueKind::LEVEL, Setting::VIBRATO, $0D, 0
    DividerRow
    SettingRow TempoText, ValueKind::SLIDER, Setting::TEMPO, $0C, ROW_OWN_CLOCK
    SettingRow TransposeText, ValueKind::SLIDER, Setting::TRANSPOSE, $0C, 0
    SettingRow TuningText, ValueKind::TUNING, Setting::TUNING, $40, 0
    SettingRow PolyChannelText1, ValueKind::CHANNEL_1, Setting::POLY_MIDI, $10, ROW_WRAPS
    SettingRow PolyChannelText2, ValueKind::CHANNEL_2, Setting::POLY_MIDI+1, $10, ROW_WRAPS|ROW_SINGLE
    SettingRow PolyChannelText3, ValueKind::CHANNEL_3, Setting::POLY_MIDI+2, $10, ROW_WRAPS
    SettingRow PolyChannelText4, ValueKind::CHANNEL_4, Setting::POLY_MIDI+3, $10, ROW_WRAPS
    SettingRow ClockText, ValueKind::CHOICE_OF_2, Setting::CLOCK, 1, 0

;; The line of the transposition.
TransposeText:
    RowText $F0, $18, "TRANSPOSE"

;; The marks of a pitch: a flat at the left and a sharp at the right.
PitchMarks:
    .byte RowDrawing::TEXT, $F0, $59, 1, 6
    .byte RowDrawing::TEXT, $F0, $CA, 1, 7
    RowLink SliderBoxes

;; The line of the tuning.
TuningText:
    RowText $F0, $18, "TUNING"
    RowLink PitchMarks

;; The line of the tempo.
TempoText:
    RowDimText $F0, $18, "TEMPO"

;; The marks of a speed: `s` for slow and `f` for fast.
SpeedMarks:
    RowText $F0, $59, "s"
    RowText $F0, $CA, "f"

;; The 13 places of a slider, with the middle one marked.
SliderBoxes:
    RowBoxes $F0, $60, 2, 5, 4, $0D, 8
    RowFill $F0, $90, 1, $95, 7
    RowEnd

;; The line of the clock.
ClockText:
    RowText $F0, $18, "CLOCK"
    RowText $F0, $63, "intern"
    RowText $F0, $A9, "midi"
    RowLink TwoChoiceBoxes

;; The line of the low frequency oscillator's speed.
SpeedText:
    RowText $F0, $18, "SPEED"
    RowLink SpeedMarks

;; The line of the vibrato.
VibratoText:
    RowText $F0, $18, "VIBRATO"
    RowLink LevelBoxes

;; The line of the tremolo.
TremoloText:
    RowText $F0, $18, "TREMOLO"
    RowLink LevelBoxes

;; The line of the first voice.
FirstVoiceText:
    RowText $F0, $18, "VOICE  #1"

;; The two boxes of a value that is a number and a text.
WideBox:
    RowColor 4, $60, 0, $70, 7
    RowColor 4, $78, 0, $C7, 7
    RowEnd

;; The line of the second voice.
SecondVoiceText:
    RowText $F0, $42, "#2"
    RowLink WideBox

;; The line of a volume.
VolumeText:
    RowText $F0, $18, "VOLUME"

;; The 13 places of a level, with 0 at the left and a plus sign at the right.
LevelBoxes:
    RowText $F0, $59, "0"
    RowText $F0, $CA, "+"
    RowBoxes $F0, $60, 2, 5, 4, $0D, 8
    RowEnd

;; The line of the balance of the two voices.
BalanceText:
    RowText $F0, $18, "BALANCE"
    RowText $F0, $59, "1"
    RowText $F0, $CA, "2"
    RowLink SliderBoxes

;; The line of the detune.
DetuneText:
    RowDimText $F0, $18, "DETUNE"
    RowLink LevelBoxes

;; The line of the trigger.
TriggerText:
    RowText $F0, $18, "TRIGGER"
    RowText $F0, $65, "multi"
    RowText $F0, $A3, "single"
    RowLink TwoChoiceBoxes

;; The line of the sustain.
SustainText:
    RowText $F0, $18, "SUSTAIN"
    RowLink OffOnChoices

;; The line of the portamento.
PortamentoText:
    RowText $F0, $18, "PORTAMENTO"
    RowLink OffOnChoices

;; The line of the portamento's mode.
PortamentoModeText:
    RowText $F0, $2A, "MODE"
    RowText $F0, $62, "finger"
    RowText $F0, $A8, "full"
    RowLink TwoChoiceBoxes

;; The line of the portamento's speed.
PortamentoRateText:
    RowText $F0, $2A, "RATE"
    RowText $F0, $59, "f"
    RowText $F0, $CA, "s"
    RowLink SliderBoxes

;; The line of the first voice's octave.
FirstOctaveText:
    RowText $F0, $18, "OCTAVE #1"
    RowLink OctaveChoices

;; The line of the second voice's octave.
SecondOctaveText:
    RowText $F0, $42, "#2"

;; The three choices of an octave.
OctaveChoices:
    RowText $F0, $64, "down"
    RowText $F0, $82, "normal"
    RowText $F0, $B2, "up"

;; The boxes of three choices. <ShowChoice> copies them to color the one chosen.
ThreeChoiceBoxes:
    RowColor 4, $60, 0, $7F, 7
    RowColor 4, $80, 0, $A7, 7
    RowColor 4, $A8, 0, $C7, 7
    RowEnd

;; The line of the rhythm's pattern.
PatternText:
    RowColor 4, $78, 0, $C7, 7
    RowText $F0, $18, "R.PATTERN"
    RowEnd

;; The line of the bass's voice.
BassText:
    RowText $F0, $24, "BASS"
    RowLink NameBox

;; The line of the chords' voice.
ChordText:
    RowText $F0, $24, "CHORD"

;; The box of a value that is a name.
NameBox:
    RowColor 4, $78, 0, $C7, 7
    RowEnd

;; The line of the setting for chords on the music keyboard.
ChordKeysText:
    RowText $F0, $18, "CHORD-MK"
    RowLink OffOnChoices

;; The line of how the rhythm starts.
StartModeText:
    RowText $F0, $18, "START.MODE"
    RowText $F0, $62, "normal"
    RowText $F0, $A8, "sync"
    RowLink TwoChoiceBoxes

;; The line of the MIDI channel.
MidiChannelText:
    RowText $F0, $18, "MIDI CH."
    RowLink WideBox

;; The line of the poly mode's second voice. Lines of voices that aren't there are dimmed.
PolyVoiceText2:
    RowDimText $F0, $42, "#2"
    RowLink WideBox

;; The line of the third voice.
PolyVoiceText3:
    RowDimText $F0, $42, "#3"
    RowLink WideBox

;; The line of the fourth voice.
PolyVoiceText4:
    RowDimText $F0, $42, "#4"
    RowLink WideBox

;; The line of the first voice's volume.
PolyVolumeText1:
    RowText $F0, $18, "VOLUME #1"
    RowLink LevelBoxes

;; The line of the second voice's volume.
PolyVolumeText2:
    RowDimText $F0, $42, "#2"
    RowLink LevelBoxes

;; The line of the third voice's volume.
PolyVolumeText3:
    RowDimText $F0, $42, "#3"
    RowLink LevelBoxes

;; The line of the fourth voice's volume.
PolyVolumeText4:
    RowDimText $F0, $42, "#4"
    RowLink LevelBoxes

;; The line of the play mode.
PlayModeText:
    RowText $F0, $18, "PLAY MODE"
    RowText $F0, $61, "singl"
    RowText $F0, $85, "split"
    RowText $F0, $AC, "dual"
    RowLink ThreeChoiceBoxes

;; The line of the second voice's octave.
PolyOctaveText2:
    RowDimText $F0, $42, "#2"
    RowLink OctaveChoices

;; The line of the first voice's MIDI channel.
PolyChannelText1:
    RowText $F0, $18, "MIDI CH. #1"
    RowLink WideBox

;; The line of the second voice's MIDI channel.
PolyChannelText2:
    RowDimText $F0, $4E, "#2"
    RowLink WideBox

;; The line of the third voice's MIDI channel.
PolyChannelText3:
    RowText $F0, $4E, "#3"
    RowLink WideBox

;; The line of the fourth voice's MIDI channel.
PolyChannelText4:
    RowText $F0, $4E, "#4"
    RowLink WideBox

;; The choices of a switch.
OffOnChoices:
    RowText $F0, $6B, "off"
    RowText $F0, $AF, "on"

;; The boxes of two choices. <ShowChoice> copies them to color the one chosen.
TwoChoiceBoxes:
    RowColor 4, $60, 0, $87, 7
    RowColor 4, $A0, 0, $C7, 7
    RowEnd

;; A line between two groups of settings.
DividerText:
    RowFill 0, 0, 0, 1, 1
    RowFill 0, $D6, 0, $D7, 1
    RowColor 4, 2, 1, $D5, 1
    RowEnd

;; The bar of a level or a slider. <ClearBar> copies it to set its color and its end.
LevelBar:
    RowColor $F5, $60, 0, $C7, 7
    RowEnd

;; The three boxes of a line of the voice screen's list.
VoiceNameBoxes:
    RowColor 4, 8, 0, $47, 7
    RowColor 4, $50, 0, $8F, 7
    RowColor 4, $98, 0, $D7, 7
    RowEnd

;; A number and a name of the voice screen's list. <ShowVoiceNames> copies it to fill them in.
VoiceNameText:
    RowText $F0, $0B, "00"
    RowText $F0, $1C, "XXXXXXX"
    RowEnd
