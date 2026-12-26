; retrocore: style=strict

;; YAMAHA'S PROGRAM FOR THE CX5M'S FM UNIT ($0000-$7FFF)
;;
;; The 32K ROM of Yamaha's SFG-05, the CX5M's music unit, copyright 1984 and version M5.00.013, for a unit with the
;; sound chip YM2151. It has two halves, a driver and the program that BASIC's `CALL MUSIC` starts. This file
;; assembles all of it from the modules below, in the order of their addresses.
;;
;; The unit sits in a slot. A program switches the ROM into a page and calls the driver through the entries at its
;; start (from <RealtimeEntry> on), which the manual calls the Music BIOS:
;;
;; - The setup calls (<Setup>, with <SetupCall>) define up to 13 instruments, each a voice with channels of the
;;   sound chip and a queue of notes, and read and write files.
;; - The realtime calls (<CallRealtime>, with <RealtimeCall>) put notes in the queues, and run the recorder and the
;;   accompaniment. <Play> plays what the queues have.
;; - <KeyboardEntry> scans the music keyboard, and <SendMidi> and <Receive> are MIDI's.
;; - What the driver knows is in a <Midb> for all and an <Idb> for each instrument, in memory that <StartDriver> is
;;   given.
;;
;; The program of `CALL MUSIC` is <StartFromBasic>. It runs without BASIC, on the graphics screen: <ShowSoloScreen>
;; plays the music keyboard with two voices, chords and a rhythm, <ShowPolyScreen> plays four voices from MIDI, and
;; there are screens for voices and files. Its variables are where BASIC has those of `PLAY`.
;;
;; The driver's modules, in the lower half:
;;
;; - `Equates.asm`: the ports, constants, structures and variables of both halves.
;; - `Vectors.asm` ($0000): the restarts, the interrupts' addresses and the entries. `Slots.asm` ($014A).
;; - `SoundChip.asm`, `Levels.asm`, `KeyCodes.asm`, `Notes.asm`, `Instruments.asm` and `Voices.asm`: instruments and
;;   how their notes sound.
;; - `Play.asm`, `Queues.asm`, `Record.asm`, `Rhythm.asm`, `Accompaniment.asm` and `RhythmPatterns.asm`: notes over
;;   time.
;; - `Speech.asm`, `Keyboard.asm`, `Files.asm`, `FileDriver.asm`, `Cartridge.asm` and `Printer.asm`: other devices.
;; - `Calls.asm`, `Interrupts.asm`, `Midi.asm`, `ClockInterrupt.asm` and `MidiSetup.asm`: the calls and the
;;   interrupts.
;; - `FactoryVoices.asm` ($3680): the 48 voices. The unit's registers hide the ROM's last bytes in each half.
;;
;; Those of the program:
;;
;; - `SlotSwitch.asm` ($4000): its entries, and BASIC's ROM and MSX-DOS in place of the driver.
;; - `MonitorSetup.asm`, `MonitorSettings.asm` and `ComputerKeys.asm`, in the lower half: its memory and keys.
;; - `Rows.asm`, `Layout.asm`, `FileMenus.asm` and the macros in `DrawingMacros.asm`: what the screens look like.
;; - `Arithmetic.asm`, `Video.asm`, `KeyFilter.asm`, `Drawing.asm`, `Programs.asm`, `RowDrawing.asm`,
;;   `Scrolling.asm` and `Values.asm`: drawing them.
;; - `Main.asm`, `Settings.asm`, `VoiceScreen.asm`, `FileScreen.asm` and `FileActions.asm`: the screens' keys.
;; - `Recorder.asm`, `TrackFile.asm`, `RhythmControl.asm`, `MidiReceive.asm`, `Events.asm` and
;;   `MonitorInterrupts.asm`: the recorder, MIDI and the interrupts.
;;
;; Yamaha's SFG-05 Music BIOS Reference Manual (MBIOSM) describes the driver's calls and blocks; its names are under
;; `Also:` and in backquotes. Nothing describes the rest: its names are ours.


.cpu Z80
.org $0000

.include "FmUnit/Equates.asm"
.include "FmUnit/DrawingMacros.asm"
.include "FmUnit/Vectors.asm"
.include "FmUnit/Slots.asm"
.include "FmUnit/SoundChip.asm"
.include "FmUnit/Levels.asm"
.include "FmUnit/KeyCodes.asm"
.include "FmUnit/Notes.asm"
.include "FmUnit/Instruments.asm"
.include "FmUnit/Voices.asm"
.include "FmUnit/Play.asm"
.include "FmUnit/Queues.asm"
.include "FmUnit/Record.asm"
.include "FmUnit/Rhythm.asm"
.include "FmUnit/Accompaniment.asm"
.include "FmUnit/RhythmPatterns.asm"
.include "FmUnit/Speech.asm"
.include "FmUnit/Keyboard.asm"
.include "FmUnit/Files.asm"
.include "FmUnit/FileDriver.asm"
.include "FmUnit/Cartridge.asm"
.include "FmUnit/Calls.asm"
.include "FmUnit/Interrupts.asm"
.include "FmUnit/Midi.asm"
.include "FmUnit/ClockInterrupt.asm"
.include "FmUnit/MidiSetup.asm"
.include "FmUnit/Printer.asm"
.include "FmUnit/MonitorSetup.asm"
.include "FmUnit/MonitorSettings.asm"
.include "FmUnit/ComputerKeys.asm"
.include "FmUnit/FactoryVoices.asm"
.include "FmUnit/SlotSwitch.asm"
.include "FmUnit/Rows.asm"
.include "FmUnit/Layout.asm"
.include "FmUnit/Arithmetic.asm"
.include "FmUnit/Video.asm"
.include "FmUnit/KeyFilter.asm"
.include "FmUnit/Drawing.asm"
.include "FmUnit/Programs.asm"
.include "FmUnit/RowDrawing.asm"
.include "FmUnit/Scrolling.asm"
.include "FmUnit/Values.asm"
.include "FmUnit/Settings.asm"
.include "FmUnit/Main.asm"
.include "FmUnit/VoiceScreen.asm"
.include "FmUnit/Recorder.asm"
.include "FmUnit/TrackFile.asm"
.include "FmUnit/RhythmControl.asm"
.include "FmUnit/MidiReceive.asm"
.include "FmUnit/Events.asm"
.include "FmUnit/MonitorInterrupts.asm"
.include "FmUnit/FileScreen.asm"
.include "FmUnit/FileMenus.asm"
.include "FmUnit/FileActions.asm"
