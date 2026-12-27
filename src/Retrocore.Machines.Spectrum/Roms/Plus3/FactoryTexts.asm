; retrocore: style=strict

;; The texts of the factory's tests.

;; The question after a tone.
ToneText:
    .byte "Press [ENTER] if you heard the  tone, else press [SPACE]",TEXT_END

;; The failed tests, which <FailedTexts> puts in the order of the results. The colors.
ColorsFailedText:
    .byte "colour test failed",Control::ENTER
    .byte TEXT_END

;; The loudspeaker.
SpeakerFailedText:
    .byte "ULA sound test failed",Control::ENTER
    .byte TEXT_END

;; SYMBOL SHIFT and A.
SymbolShiftAFailedText:
    .byte "Symshft/A key test failed",Control::ENTER
    .byte TEXT_END

;; The ULA.
UlaFailedText:
    .byte "ULA test failed",Control::ENTER
    .byte TEXT_END

;; The RS232 port.
SerialFailedText:
    .byte "RS232 test failed",Control::ENTER
    .byte TEXT_END

;; The sound chip, General Instrument's.
SoundChipFailedText:
    .byte "GI sound test failed",Control::ENTER
    .byte TEXT_END

;; The RAM without ROM.
LayoutsFailedText:
    .byte "All-RAM page test failed",Control::ENTER
    .byte TEXT_END

;; The joysticks.
JoystickFailedText:
    .byte "Joystick test failed",Control::ENTER
    .byte TEXT_END

;; ROMs 0 and 1.
FirstRomFailedText:
    .byte "IC 7 checksum failed",Control::ENTER
    .byte TEXT_END

;; ROMs 2 and 3.
SecondRomFailedText:
    .byte "IC 8 checksum failed",Control::ENTER
    .byte TEXT_END

;; The disk drive.
DiskFailedText:
    .byte "Disk tests failed",Control::ENTER
    .byte TEXT_END

;; The second screen.
SecondScreenFailedLine:
    .byte "Second Screen test failed",Control::ENTER
    .byte TEXT_END

;; The output for the tape.
TapeOutputFailedText:
    .byte "Cassette Output failed",Control::ENTER
    .byte TEXT_END

;; The tape's input.
TapeInputFailedText:
    .byte "Cassette Input failed",Control::ENTER
    .byte TEXT_END

;; The printer's busy line.
PrinterBusyFailedText:
    .byte "Printer BUSY test failed",Control::ENTER
    .byte TEXT_END

;; The printer's data.
PrinterDataFailedText:
    .byte "Printer DATA test failed",Control::ENTER
    .byte TEXT_END

;; The texts for the bits of the results, from bit 0, the last test, on.
FailedTexts:
    .word TapeInputFailedText, DiskFailedText, PrinterDataFailedText, PrinterBusyFailedText
    .word SecondScreenFailedLine, TapeOutputFailedText, JoystickFailedText, SpeakerFailedText
    .word SerialFailedText, UlaFailedText, SymbolShiftAFailedText, SoundChipFailedText
    .word LayoutsFailedText, SecondRomFailedText, FirstRomFailedText, ColorsFailedText

;; Nothing uses this text or the next one.
RomFailedTextStale:
    .byte Control::AT,5,5,Control::FLASH,1,"ROM TEST FAILED"
    .byte Control::FLASH,0,Control::ENTER
    .byte TEXT_END

;; Nothing uses this text.
RamFailedTextStale:
    .byte Control::AT,5,5,Control::FLASH,1,"RAM TEST FAILED"
    .byte Control::FLASH,0,Control::ENTER
    .byte TEXT_END

;; The picture of the keyboard. <KeyPlaces> has where each key is.
KeyboardText:
    .byte Control::AT,2,0," >>> SPECTRUM KEYBOARD TEST <<< ",Control::ENTER
    .byte Control::ENTER
    .byte Control::INVERSE,1,"                                 t i 1 2 3 4 5 6 7 8 9 0   b    "
    .byte "                                 d g   Q W E R T Y U I O P      "
    .byte "                                 e e   A S D F G H J K L   e    "
    .byte "                                 c c   Z X C V B N M .     c    "
    .byte "                                 s ; ",'"'," < >     S     ^ v , s                                          "
    .byte "                          "
    .byte Control::INVERSE,0,Control::AT,20,5,Control::FLASH,1,"TEST ALL THE KEYS"
    .byte Control::FLASH,0,TEXT_END

;; What to do for <TestSymbolShiftA>.
SymbolShiftAText:
    .byte Control::AT,5,5,Control::INVERSE,1," SYM SHFT/A  TEST "
    .byte Control::AT,10,5,"   Press "
    .byte Control::AT,12,5,Control::FLASH,1,"SYM SHFT/A"
    .byte Control::FLASH,0,Control::AT,14,5," for 1 sec "
    .byte Control::INVERSE,0,TEXT_END

;; The first text, under the colored stripes.
TitleText:
    .byte Control::AT,9,0,Control::INVERSE,1," SPECTRUM +3 test program V 4.0  AMSTRAD 1987...  by RG/CL/VO "
    .byte Control::ENTER
    .byte "        Check TV tuning         connect the loopback connector! ",Control::ENTER
    .byte "Press [ENTER] if colour is OK,  press [SPACE] if it is not      ",Control::ENTER
    .byte Control::FLASH,1,Control::ENTER
    .byte "TAKE CARE - THESE TESTS CORRUPT DISKS, AND REQUIRE FACTORY TEST "
    .byte "EQUIPMENT! "
    .byte Control::INVERSE,0,"YOU HAVE BEEN WARNED!"
    .byte Control::INVERSE,0,Control::FLASH,0,TEXT_END

;; The title of <TestUla>.
UlaText:
    .byte Control::AT,5,5,Control::INVERSE,1," ULA TEST "
    .byte Control::INVERSE,0,Control::ENTER
    .byte TEXT_END

;; The title of the RAM's test.
RamText:
    .byte Control::AT,5,7,Control::INVERSE,1,"RAM DATA TESTS"
    .byte Control::AT,10,5,".. STARTING NOW .."
    .byte Control::INVERSE,0,Control::ENTER
    .byte TEXT_END

;; The title of <TestSoundChip>.
SoundChipText:
    .byte Control::AT,5,5,Control::INVERSE,1," GI SOUND TEST ",Control::ENTER
    .byte Control::ENTER
    .byte Control::INVERSE,0,TEXT_END

;; The title of <TestSpeaker>.
SpeakerText:
    .byte Control::AT,5,5,Control::INVERSE,1," ULA SOUND TEST ",Control::ENTER
    .byte Control::ENTER
    .byte Control::INVERSE,0,TEXT_END
    .byte 0                             ; not used

;; The title of <TestTapeOutput>.
TapeOutputText:
    .byte Control::AT,5,5,Control::INVERSE,1,"CASSETTE OUTPUT TEST"
    .byte Control::INVERSE,0,Control::ENTER
    .byte Control::ENTER
    .byte TEXT_END
    .byte 0                             ; not used

;; The title and the picture of <TestJoysticks>. <JoystickPlaces> has where each direction is.
JoystickText:
    .byte Control::AT,0,10,Control::INVERSE,1,"JOYSTICK TEST"
    .byte Control::INVERSE,0,Control::ENTER
    .byte Control::ENTER
    .byte "Move both joysticks and press",Control::ENTER
    .byte "the FIRE buttons until the",Control::ENTER
    .byte "letters below are wiped out",Control::ENTER
    .byte Control::ENTER
    .byte "Press [SPACE] to give up.",Control::ENTER
    .byte Control::ENTER
    .byte Control::ENTER
    .byte Control::ENTER
    .byte "+-----J1-----------J2------+",Control::ENTER
    .byte "!                          !",Control::ENTER
    .byte "!     UP           UP      !",Control::ENTER
    .byte "!                          !",Control::ENTER
    .byte "!  LF FI RI     LF FI RI   !",Control::ENTER
    .byte "!                          !",Control::ENTER
    .byte "!     DN           DN      !",Control::ENTER
    .byte "!                          !",Control::ENTER
    .byte "+--------------------------+",Control::ENTER
    .byte TEXT_END

;; The end, if nothing has failed.
AllPassedText:
    .byte Control::AT,5,5," ALL TESTS PASSED ",Control::ENTER
    .byte TEXT_END

;; The text above the <FailedTexts>.
FailedText:
    .byte Control::AT,0,0,Control::FLASH,1," TEST FAILED, because:- ",Control::ENTER
    .byte Control::FLASH,0,Control::ENTER
    .byte TEXT_END

;; The question after <TestSoundChip>.
FourSoundsText:
    .byte "press [ENTER] if you heard four sounds, else press [SPACE].     ",TEXT_END
