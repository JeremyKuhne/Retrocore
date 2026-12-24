; retrocore: style=strict
;; TOS: WHERE THE VARIABLES ARE
;;
;; The addresses of TOS's own variables that each version has elsewhere: the compiler and the linker laid them out anew
;; each time. What the variables are for is in Tos.Memory.asm, which takes their addresses from <At>.

;; The address of a variable that a version doesn't have.
ABSENT = 0

;; Gives a variable that only TOS 1.00 and 1.02 have the address that it has in the version to build.
;;
;; Parameters:
;; - name = the variable
;; - v100 = its address in TOS 1.00
;; - v102 = its address in TOS 1.02
.macro Place1 name, v100, v102
    .if TOS_VERSION = $100
        name = v100
    .elseif TOS_VERSION = $102
        name = v102
    .endif
.endmacro

;; Gives a variable the address that it has in the version to build.
;;
;; Parameters:
;; - name = the variable
;; - v100 = its address in TOS 1.00
;; - v102 = its address in TOS 1.02
;; - v104 = its address in TOS 1.04
;; - v106 = its address in TOS 1.06 and 1.62
;; - v205 = its address in TOS 2.05
;; - v206 = its address in TOS 2.06
.macro Place name, v100, v102, v104, v106, v205, v206
    .if TOS_VERSION = $100
        name = v100
    .elseif TOS_VERSION = $102
        name = v102
    .elseif TOS_VERSION = $104
        name = v104
    .elseif TOS_VERSION < $200
        name = v106
    .elseif TOS_VERSION = $205
        name = v205
    .else
        name = v206
    .endif
.endmacro

;; Gives a variable that only TOS 2.05 and 2.06 have the address that it has in the version to build.
;;
;; Parameters:
;; - name = the variable
;; - v205 = its address in TOS 2.05
;; - v206 = its address in TOS 2.06
.macro Place2 name, v205, v206
    .if TOS_VERSION = $205
        name = v205
    .elseif TOS_VERSION = $206
        name = v206
    .endif
.endmacro

;; The variables' addresses.
.scope At

    ; How much further up the variables of the VDI are than in TOS 1.04.
    Place VDI_SHIFT, -$01A2, -$0142, 0, $40, -$040C, -$01D8

    ; The BIOS: the start, and a copy of the ROM's header.
    Place AutoReturn, $093A, $0980, $0980, $09C0, $0A0A, $0A0C
    Place AutoPattern, $093E, $0984, $0984, $09C4, $0A0E, $0A10
    Place AutoName, $0942, $0988, $0988, $09C8, $0A12, $0A14
    Place AutoMatch, $0946, $098C, $098C, $09CC, $0A16, $0A18
    Place AutoPath, $0972, $09B8, $09B8, $09F8, $0A42, $0A44

    ; Printing the screen.
    Place ScreenJob, $0992, $09D8, $09D8, $0A18, $0A62, $0A64

    ; The floppy drives.
    Place RetriesLeft, $09B0, $09F6, $09F6, $0A36, $13AC, $15B4
    Place ProtectedNow, $09B2, $09F8, $09F8, $0A38, $13AE, $15B6
    Place ProtectedSince, $09B4, $09FA, $09FA, $0A3A, $13B0, $15B8
    Place LastUses, $09B6, $09FC, $09FC, $0A3C, $13B2, $15BA
    Place MotorOn, $09BE, $0A04, $0A04, $0A44, $13BA, $15C6
    Place DrivesOff, $09C0, $0A06, $0A06, $0A46, $13BC, $15C8
    Place FloppyDrive, $09C2, $0A08, $0A08, $0A48, $13BE, $15CA
    Place FloppyTrack, $09C4, $0A0A, $0A0A, $0A4A, $13C0, $15CC
    Place FloppySector, $09C6, $0A0C, $0A0C, $0A4C, $13C2, $15CE
    Place FloppySide, $09C8, $0A0E, $0A0E, $0A4E, $13C4, $15D0
    Place FloppyCount, $09CA, $0A10, $0A10, $0A50, $13C6, $15D2
    Place FloppyBuffer, $09CC, $0A12, $0A12, $0A52, $13C8, $15D4
    Place FormatSectors, $09D4, $0A16, $0A16, $0A56, $13CC, $15D8
    Place FormatInterleave, $09D6, $0A18, $0A18, $0A58, $13CE, $15DA
    Place FormatFill, $09D8, $0A1A, $0A1A, $0A5A, $13D0, $15DC
    Place FormatOrder, ABSENT, $0A1C, $0A1C, $0A5C, $13D2, $15DE
    Place DmaHighCleared, $09DA, $0A20, $0A20, $0A60, $13D6, ABSENT
    Place UsualError, $09DE, $0A24, $0A24, $0A64, $13DA, $15E2
    Place FloppyError, $09E0, $0A26, $0A26, $0A66, $13DC, $15E4
    Place FloppyRegisters, $09E2, $0A28, $0A28, $0A68, $13DE, $15E6
    Place DriveStates, $0A06, $0A4C, $0A4C, $0A8C, $1402, $160A

    ; The clock chip.
    Place ClockDigits, ABSENT, $0E94, $0A54, $0A94, $0A90, $0C96
    Place OtherClockDigits, ABSENT, $0EA1, $0A61, $0AA1, $0A9D, $0CA3

    ; The serial, keyboard and MIDI ports.
    Place SerialSpeed, ABSENT, ABSENT, $0A6E, $0AAE, $0CCC, ABSENT
    Place ReceivedBytes, $0A0E, $0A54, $0A70, $0AB0, $0AAA, $0CB4
    Place BytesToSend, $0B0E, $0B54, $0B70, $0BB0, $0BAA, $0DB4
    Place Serial, $0D8E, $0C54, $0C70, $0CB0, $0CAA, $0EB4
    Place KeyQueue, $0DB0, $0C76, $0C92, $0CD2, $0CCE, $0ED8
    Place KeyboardKeys, $0C0E, $0C84, $0CA0, $0CE0, $0CDC, $0EE6
    Place Midi, $0DBE, $0D84, $0DA0, $0DE0, $0DDC, $0FE6
    Place MidiBytes, $0D0E, $0D92, $0DAE, $0DEE, $0DEA, $0FF4

    ; The routines that `Kbdvbase` gives the addresses of.
    Place MidiRoutine, $0DCC, $0E12, $0E2E, $0E6E, $0E6E, $1078
    Place KeyboardErrorRoutine, $0DD0, $0E16, $0E32, $0E72, $0E72, $107C
    Place MidiErrorRoutine, $0DD4, $0E1A, $0E36, $0E76, $0E76, $1080
    Place StatusRoutine, $0DD8, $0E1E, $0E3A, $0E7A, $0E7A, $1084
    Place MouseRoutine, $0DDC, $0E22, $0E3E, $0E7E, $0E7E, $1088
    Place TimeRoutine, $0DE0, $0E26, $0E42, $0E82, $0E82, $108C
    Place JoystickRoutine, $0DE4, $0E2A, $0E46, $0E86, $0E86, $1090
    Place MidiSystem, $0DE8, $0E2E, $0E4A, $0E8A, $0E8A, $1094
    Place KeyboardSystem, $0DEC, $0E32, $0E4E, $0E8E, $0E8E, $1098
    Place ReportKind, $0DF0, $0E36, $0E52, $0E92, $0E92, $109C
    Place ReportLeft, $0DF1, $0E37, $0E53, $0E93, $0E93, $109D
    Place StatusReport, $0DF2, $0E38, $0E54, $0E94, $0E94, $10A0
    Place AbsoluteMouseReport, $0DF9, $0E3F, $0E5B, $0E9B, $0E9B, $10A7
    Place MouseReport, $0DFE, $0E44, $0E60, $0EA0, $0EA0, $10AC
    Place TimeReport, $0E01, $0E47, $0E63, $0EA3, $0EA3, $10AF
    Place JoystickReport, $0E07, $0E4D, $0E69, $0EA9, $0EA9, $10B5
    Place KeyboardTime, $0E0A, $0E50, $0E6C, $0EAC, $0EAC, $10B8
    Place TimeToSet, $0E0E, $0E54, $0E70, $0EB0, $0EB0, $10BC
    Place TimeDigits, $0E12, $0E58, $0E74, $0EB4, $0EB4, $10C0
    Place KeyMouseReport, $0E18, $0E5E, $0E7A, $0EBA, $0EBA, $10C6
    Place ShiftKeys, $0E1B, $0E61, $0E7D, $0EBD, $0EBD, $10C9
    Place Keys, $0E1C, $0E62, $0E7E, $0EBE, $0EBE, $10CA
    Place MouseCommand, $0E28, $0E6E, $0E8A, $0ECA, $0ECA, $10D6
    Place RepeatedKey, $0E39, $0E7F, $0E9B, $0EDB, $0EDB, $10E7
    Place DelayLeft, $0E3A, $0E80, $0E9C, $0EDC, $0EDC, $10E8
    Place RateLeft, $0E3B, $0E81, $0E9D, $0EDD, $0EDD, $10E9
    Place RepeatDelay, $0E3C, $0E82, $0E9E, $0EDE, $0EDE, $10EA
    Place RepeatRate, $0E3D, $0E83, $0E9F, $0EDF, $0EDF, $10EB
    Place PrinterFailed, $0E3E, $0E84, $0EA0, $0EE0, $0EE0, $10EC
    Place TickBits, $0E42, $0E88, $0EA4, $0EE4, $0EE4, $10F0

    ; The sound list, the printer and more.
    Place SoundPlace, $0E44, $0E8A, $0EA6, $0EE6, $0EE6, $10F2
    Place SoundDelay, $0E48, $0E8E, $0EAA, $0EEA, $0EEA, $10F6
    Place SoundValue, $0E49, $0E8F, $0EAB, $0EEB, $0EEB, $10F7
    Place PrinterSettings, $0E4A, $0E90, $0EAC, $0EEC, $0EEC, $10F8
    Place TimeAwaited, $0E4C, $0E92, $0EAE, $0EEE, $0EEE, $10FA
    Place RandomSeed, $29B8, $2A4A, $0EB0, $0EF0, $2FA8, $31DC

    ; Printing a picture (<PrintPicture>).
    Place ToPrinterPort, $29BC, $2A4E, $0EB4, $0EF4, $2FAC, $31E0
    Place PrintByte, $414C, $68EE, $0EB6, $0EF6, $2FAE, $31E2
    Place ColorBlue, $4150, $68F2, $0EB8, $0EF8, $2FB2, $31E6
    Place BandIsEmpty, $41B6, $6958, $0EBA, $0EFA, $3BB4, $3DE8
    Place UsesBiosMasks, $4DBA, $755C, $0EBC, $0EFC, $3BB6, $3DEA
    Place DotHues, $4E1A, $75BC, $0EBE, $0EFE, $3BBA, $3DEE
    Place ChangeDelay, $29B4, $2A46, $0EC6, $0F06, $3FD6, $420A
    Place BandColumns, $4DBC, $755E, $0ECA, $0F0A, $3FE0, $4214
    Place DiskStates, $4DB8, $755A, $0ECC, $0F0C, $3FE2, $4216
    Place BandWords, $4E10, $75B2, $0ECE, $0F0E, $3FE6, $421A
    Place GraphicsLow, $4E16, $75B8, $0ED0, $0F10, $3FE8, $421C
    Place GraphicsHigh, $4E18, $75BA, $0ED2, $0F12, $3FEA, $421E
    Place DriveInUse, $5622, $7DC4, $0ED4, $0F14, $3FEE, $4222
    Place LineWords, $5626, $7DC8, $0ED6, $0F16, $3FF0, $4224
    Place BandPlace, $5648, $7DEA, $0ED8, $0F18, $3FF2, $4226
    Place PlanePlace, $574E, $7EF0, $0EDC, $0F1C, $3FF6, $422A
    Place PrintPass, $5782, $7F24, $0EE0, $0F20, $3FFA, $422E
    Place DotPlace, $58EC, $808E, $0EE2, $0F22, $4130, $4364
    Place ColorGreen, $5FE8, $878A, $0EE6, $0F26, $4138, $436C
    Place ColumnPlace, $5FEA, $878C, $0EE8, $0F28, $413A, $436E
    Place PlaneValue, $6024, $87C6, $0EEC, $0F2C, $413E, $4372
    Place DotColor, $6030, $87D2, $0EEE, $0F2E, $4140, $4374
    Place InkBit, $608C, $882E, $0EF0, $0F30, $4144, $4378
    Place Ribbon, $60A2, $8844, $0EF2, $0F32, $4146, $437A
    Place PrintColumn, $16A6, $1706, $0EF4, $0F34, $143C, $1670
    Place ColorRed, $5624, $7DC6, $0EF6, $0F36, $578C, $59D8
    Place Job, $29BE, $2A50, $0EF8, $0F38, $5AE6, $5D32
    Place DriveBpbs, $4DCE, $7570, $0F16, $0F56, $5B14, $5D60
    Place LinesDone, $16A8, $1708, $0F56, $0F96, $143E, $1672
    Place ColorHues, $5628, $7DCA, $0F58, $0F98, $635A, $65AE
    Place Planes, $56F8, $7E9A, $0F78, $0FB8, $641A, $666E
    Place FirstBit, $574C, $7EEE, $0F7A, $0FBA, $641C, $6670
    Place Color, $574A, $7EEC, $0F7C, $0FBC, $642A, $667E
    Place IsColorPrinter, $575E, $7F00, $0F7E, $0FBE, $642C, $6680
    Place ColorPeaks, $5760, $7F02, $0F80, $0FC0, $642E, $6682
    Place IsEpson, $5780, $7F22, $0FA0, $0FE0, $644E, $66A2
    Place DotMasks, $5784, $7F26, $0FA2, $0FE2, $6450, $66A4
    Place DriveErrors, $58C0, $8062, $0FAA, $0FEA, $6458, $66AC
    Place BandLines, $5FE0, $8782, $0FAE, $0FEE, $64C6, $671A
    Place DotPeaks, $5FEE, $8790, $0FB0, $0FF0, $64CA, $671E
    Place IsHighResolution, $5FE6, $8788, $0FB8, $0FF8, $64C8, $671C
    Place IsMediumResolution, $5FE4, $8786, $0FBA, $0FFA, $64D2, $6726
    Place LeavesDot, $5FF6, $8798, $0FBC, $0FFC, $64D4, $6728
    Place FullBandLines, $5FF8, $879A, $0FBE, $0FFE, $64DA, $672E
    Place ColumnBit, $6028, $87CA, $0FC0, $1000, $64E4, $6738
    Place NeedleValue, $6026, $87C8, $0FC2, $1002, $64E2, $6736
    Place ColumnBytes, $6022, $87C4, $0FC4, $1004, $64E0, $6734
    Place OddByte, $6000, $87A2, $0FC6, $1006, $64DE, $6732
    Place ColorLevels, $6002, $87A4, $0FC8, $1008, $64E8, $673C
    Place IsDraft, $5FFE, $87A0, $0FE8, $1028, $64E6, $673A
    Place IsDaisyWheel, $609C, $883E, $0FEA, $102A, $6616, $686A
    Place IsLowResolution, $609A, $883C, $0FEC, $102C, $6614, $6868
    Place WasFullBand, $60A0, $8842, $0FEE, $102E, $666A, $68BE
    Place DiskBuffer, $167A, $16DA, $181C, $185C, $1410, $1644

    ; GEMDOS. The start's and each program's supervisor stack goes down from <FirstStackEnd>, a call's from
    ; <GemdosStackEnd>.
    Place BiosReturn, $0E50, $0EB0, $0FF2, $1032, $277E, $29B2
    Place SavedStatus, $0E58, $0EB8, $0FFA, $103A, $2786, $29BA
    Place GemdosStackEnd, $166E, $16CE, $1810, $1850, $2F9C, $31D0
    Place OldTimerRoutine, $1672, $16D2, $1814, $1854, $2FA0, $31D4
    Place OldTrap2, $1676, $16D6, $1818, $1858, $2FA4, $31D8
    Place TickedTime, $415A, $68FC, $2B88, $2BC8, $2FB0, $31E4
    Place FirstStackEnd, $4DB8, $755A, $378A, $37CA, $3BB4, $3DE8
    Place CurrentTime, $4E0E, $75B0, $378A, $37CA, $3BB8, $3DEC
    Place OwnMemoryRoot, $56FA, $7E9C, $378C, $37CC, $3BC2, $3DF6
    Place AddedMemory, ABSENT, ABSENT, $379C, $37DC, $3BD2, $3E06
    Place TypedKeys, $5C1E, $83C0, $37DC, $381C, $3C12, $3E46
    Place Groups, ABSENT, ABSENT, $3B9C, $3BDC, $3FD2, $4206
    Place Columns, $4152, $68F4, $3BA0, $3BE0, $3FDA, $420E
    Place TableSector, ABSENT, ABSENT, $3BA6, $3BE6, $3FE4, $4218
    Place TableSectorChanges, ABSENT, ABSENT, $3BA8, $3BE8, $3FEC, $4220
    Place TableDisk, ABSENT, ABSENT, $3CDE, $3D1E, $4134, $4368
    Place TableSectorIsOld, ABSENT, ABSENT, $3CE2, $3D22, $4142, $4376
    Place OwnMemory, $29DC, $2A6E, $3CE4, $3D24, $414C, $4380
    Place Remainder, ABSENT, ABSENT, $52C4, $5304, $4148, $437C
    Place Tries, $4158, $68FA, $52C8, $5308, $572C, $5978
    Place LastError, $4E12, $75B4, $5324, $5364, $5788, $59D4
    Place Memory, $56EC, $7E8E, $5328, $5368, $578E, $59DA
    Place Handles, $58F0, $8092, $5334, $5374, $579A, $59E6
    Place CurrentProgram, $602C, $87CE, $5622, $5662, $5A88, $5CD4
    Place TypedCounts, $4DCA, $756C, $5680, $56C0, $5B04, $5D50
    Place StartReturnPoint, $4DBE, $7560, $5684, $56C4, $5B08, $5D54
    Place TableBuffer, $4E22, $75C4, $5690, $56D0, $5B54, $5DA8
    Place TableBuffer2, $5022, $77C4, $5890, $58D0, $5D54, $5FA8
    Place FileBuffer, $5222, $79C4, $5A90, $5AD0, $5F54, $61A8
    Place FileBuffer2, $5422, $7BC4, $5C90, $5CD0, $6154, $63A8
    Place CallCount, ABSENT, ABSENT, $5E90, $5ED0, $6354, $65A8
    Place TableSectorBytes, ABSENT, ABSENT, $5E92, $5ED2, $6356, $65AA
    Place Directories, $564C, $7DEE, $5E96, $5ED6, $637A, $65CE
    Place CallReturnPoint, $5752, $7EF4, $5F36, $5F76, $641E, $6672
    Place DirectoryUses, $58C4, $8066, $5F42, $5F82, $645C, $66B0
    Place Disks, $5BDE, $8380, $5F6A, $5FAA, $6484, $66D8
    Place UsedDrives, $5FE2, $8784, $5FAA, $5FEA, $64C4, $6718
    Place TickedLong, $5FFA, $879C, $5FAC, $5FEC, $64D6, $672A
    Place ErrorDrive, $602A, $87CC, $5FB0, $5FF0, $64DC, $6730
    Place FirstProgram, ABSENT, ABSENT, $5FB2, $5FF2, $6508, $675C
    Place TypedStarts, $608E, $8830, $60B2, $60F2, $6608, $685C
    Place CurrentDate, $609E, $8840, $60BE, $60FE, $6618, $686C
    Place TableBuffers, $60A4, $8846, $60C0, $6100, $661A, $686E
    Place TableBuffers2, $60B8, $885A, $60D4, $6114, $662E, $6882
    Place FileBuffers, $60CC, $886E, $60E8, $6128, $6642, $6896
    Place FileBuffers2, $60E0, $8882, $60FC, $613C, $6656, $68AA
    Place TypedEnds, $60F4, $8896, $6110, $6150, $666C, $68C0

    ; The VDI's room for drawing, which the text's effects, the polygons' edges and the contour fill share.
    Place TextLength, $16A6, $1706, $0EF4, $0F34, $143C, $1670
    Place TextLines, $16A8, $1708, $0F56, $0F96, $143E, $1672

    ; The VDI: the line-A variables. The word $A000 returns the address of <ScreenPlanes>, and the documents count from
    ; it.
    Place FirstWorkstation, $578C, $7F2E, $3BAA, $3BEA, $3FFC, $4230
    Place MiddleFont, $415C, $68FE, $52CA, $530A, $572E, $597A
    Place LargeFont, $6032, $87D4, $5626, $5666, $5A8C, $5CD8

    ; The AES: calls and interrupts.
    Place SystemEnd, $6100, $8900, $611C, $615C, $6678, $68CC
    Place GemStack, $618E, $898E, $61A6, $61E6, $6702, $6954
    Place GemData, $73E0, $9C58, $745E, $74A2, $916E, $9458
    Place LinkPlaces, $9F88, $C804, $A79A, $A7DE, $C708, $CB0C
    Place GemdosReturn, $6100, $8900, $611E, $615E, $667A, $68CC
    Place SwitchA0, ABSENT, ABSENT, $63C8, $6408, $6C80, $6ED6
    Place SwitchStatus, $6194, $8994, $63C8, $640C, $6C84, $6EDA
    Place GemStatus, $6196, $8996, $63CA, $640E, $6C86, $6EDC
    Place SwitchStatus2, $6198, $8998, $63CC, $6410, $6C88, $6EDE
    Place DispatcherStack, $641A, $8C1A, $664E, $6692, $6F0A, $7160
    Place CallReturn, ABSENT, $8C1E, $6652, $6696, $6F0E, $7164
    Place GemdosReturn2, ABSENT, $8C22, $6656, $669A, $6F12, $7168
    Place OldErrorRoutine, $641E, $8C26, $665A, $669E, $6860, $6AB2
    Place StackBeforeError, ABSENT, ABSENT, $665E, $66A2, $6864, $6ABA
    Place OldGemTrap, $6422, $8C2A, $6662, $66A6, $6868, $6ABE
    Place StackBeforeProgram, $6426, $8C2E, $6666, $66AA, $686C, $6AC2
    Place StackBeforeDrawing, $642E, $8C36, $666E, $66B2, ABSENT, ABSENT
    Place DivisionRemainder, $6436, $8C3E, $6672, $66B6, $6874, $6ACA
    Place StackBeforeAlert, $643A, $8C42, $6676, $66BA, $6878, $6ACE
    Place ErrorStack, $6C3E, $9446, $6A7A, $6ABE, $6C7C, $6ED2
    Place PointerRoutine, $6C72, $947A, $6B02, $6B46, $6F16, $716C
    Place TickRoutine, $6C76, $947E, $6B06, $6B4A, $6F1A, $7170
    Place OldTickRoutine, $6C82, $948A, $6B12, $6B56, $6F26, $717C
    Place FileTextDrawing, $642A, $8C32, $666A, $66AE, ABSENT, ABSENT
    Place TickLength, $A096, $C91A, $6E18, $6E5C, $733A, $75DA
    Place GemdosAnswer, $A094, $C918, $6E20, $6E64, $73C4, $7664
    Place GemdosFailed, $7082, $98EC, $742A, $746E, $9136, $9420
    Place CallStack, $6432, $8C3A, $70BC, $7100, $78BA, $7BA4

    ; The AES: the start, and the programs that it runs.
    Place NextResolution, $6108, $8908, $6122, $6162, $667E, $68D0
    Place ChangesResolution, $610A, $890A, $6124, $6164, $6680, $68D2
    Place ReadsDesktopFile, $6192, $8992, $61AA, $61EA, $6706, $6958
    Place StartFolder, ABSENT, ABSENT, $61AC, $61EC, $6780, $69D2
    Place StepIsSent, ABSENT, $97FE, $6FEE, $7032, $76CC, ABSENT
    Place RunsProgram, $7036, $98A0, $7006, $704A, $7766, $7A4E
    Place FromCartridge, ABSENT, $C890, $6DE0, $6E24, $7302, $75A2
    Place GemEnvironment, $A0A2, $C924, $6E28, $6E6C, $7452, $76F2
    Place FirstStart, ABSENT, ABSENT, $708A, $70CE, $789C, $7B86
    Place WantsGraphics, $6EA2, $96F4, $6F0C, $6F50, $75C4, $7864
    Place InGraphics, $72C2, $9B2A, $A7C4, $A808, $C73A, $CB3E
    Place AutoStartsGem, ABSENT, ABSENT, $A7C2, $A806, $C72C, $CB30
    Place AutoStartProgram, ABSENT, ABSENT, $6E8C, $6ED0, $752E, $77CE
    Place ProgramPath, $9F20, $C79E, $6D88, $6DCC, $7260, $74B6
    Place ProgramCommand, $9FAE, $C82A, $6DC2, $6E06, $72AA, $7500
    Place SearchedPath, $9F84, $C800, $6DB6, $6DFA, $7292, $74E8
    Place GemGlobals, $6FB0, $9806, $700A, $704E, $776C, $7A54

    ; The AES: the processes and what they wait for.
    Place ReadyList, $739E, $9C16, $745A, $749E, $916A, $9454
    Place WaitingList, $9EAA, $C726, $A78E, $A7D2, $C6F8, $CAFC
    Place CurrentProcess, $9F16, $C794, $A792, $A7D6, $C6FC, $CB00
    Place ProcessCount, $9E04, $C680, $A81C, $A860, $C7FA, $CBFE
    Place KeepsProcess, $9E02, $C67E, $A81E, $A862, $C7FC, $CC00
    Place RunsPendingCalls, $9E32, $C6AE, $A820, $A864, $C800, $CC04
    Place CurrentInput, $6FA8, $97FA, $725E, $72A2, $8F68, $9252
    Place ScreenManager, $72D2, $9B3A, $A7CC, $A810, $C776, $CB7A
    Place KeyboardOwner, $726E, $9AD8, $7052, $7096, $77CC, $7AB4
    Place MouseOwner, $7292, $9AFA, $7060, $70A4, $77D8, $7AC0
    Place ButtonsNow, $7266, $9AD0, $7040, $7084, $77B0, $7A98
    Place ClickedButtons, $9F1A, $C798, $6DB2, $6DF6, $7286, $74DC
    Place ClickTicks, $9E4E, $C6CA, $6CEC, $6D30, $711E, $7374
    Place ClickCount, $9EB0, $C72C, $6D56, $6D9A, $7184, $73DA
    Place FreeEvents, $9DFE, $C676, $A782, $A7C6, $C6F2, $CAF6
    Place FinishedEvents, $9FCE, $C84A, $A7BE, $A802, $C724, $CB28
    Place LinkDistance, $6FA4, $97F6, $6FF8, $703C, $76D6, $79BE
    Place TimerEvents, $73A2, $9C1A, $7456, $749A, $9166, $9450
    Place PendingCount, $A084, $C906, $70E8, $712C, $8974, $8C5E
    Place PendingIn, $9E34, $C6B0, $A78C, $A7D0, $C6F6, $CAFA
    Place PendingOut, $7386, $9BF2, $7454, $7498, $9164, $944E
    Place ScreenLock, $7286, $9AEE, $706A, $70AE, $7862, $7B4A
    Place ScreenLockAddress, $9FC2, $C83E, $6DD0, $6E14, $72DE, $7534
    Place PrintAlert, ABSENT, ABSENT, $A81A, $A85E, $C7F6, $CBFA
    Place BadCallAlert, ABSENT, ABSENT, $A7CA, $A80E, $C744, $CB48
    Place IsRecording, $9F1C, $C79A, $6DB0, $6DF4, $728A, $74E0
    Place RecordRoom, $6ED6, $9728, $6F14, $6F58, $75F0, $78DA
    Place RecordAddress, $6E9C, $96EE, $6E52, $6E96, $75BC, $785C

    ; The AES: the screen.
    Place GemScreenWidth, $6FB4, $980A, $7008, $704C, $7764, $7A4C
    Place GemScreenHeight, $9F12, $C78E, $6D90, $6DD4, $723E, $7494
    Place ScreenPlaneCount, $A090, $C914, $6E1A, $6E5E, $7338, $75D8
    Place TextColumns, $A08E, $C912, $6E24, $6E68, $73CC, $766C
    Place TextRows, $7338, $9BA2, $7080, $70C4, $787E, $7B66
    Place LetterWidth, $9FB6, $C832, $6DCE, $6E12, $72B8, $750E
    Place LetterHeight, $9DFA, $C672, $6CE2, $6D26, $7116, $736C
    Place SmallLetterWidth, $6FA2, $97F4, $6FF0, $7034, $76CA, $79B4
    Place SmallLetterHeight, $9FC6, $C842, $6DDE, $6E22, $72EE, $758E
    Place BoxWidth, $726C, $9AD6, $705A, $709E, $77D2, $7ABA
    Place BoxHeight, $6EB0, $9702, $6F18, $6F5C, $75EA, $788A
    Place LetterInkWidth, $7390, $9C08, $70BA, $70FE, $78B4, $7B9E
    Place1 FloppyBufferEnd, $09D0, ABSENT
    Place1 AlertMarginWidth, $7272, ABSENT
    Place LetterBaseline, $7268, $9AD2, $7058, $709C, $77BA, $7AA2
    Place SmallInkWidth, $7392, $9C0A, $70B8, $70FC, $78B2, $7B9C
    Place SmallBaseline, $726A, $9AD4, $7056, $709A, $77B8, $7AA0
    Place ScreenArea, $703A, $98A4, $702C, $7070, $777A, $7A62
    Place DesktopArea, $7042, $98AC, $700E, $7052, $7770, $7A58
    Place MenuBarArea, $6ECA, $971C, $6F1E, $6F62, $75F2, $78DC
    Place NoArea, $72C8, $9B30, $7074, $70B8, $7872, $7B5A
    Place CenterArea, $9FE2, $C862, $6E08, $6E4C, $72FA, $759A
    Place ClipX, $6D64, $95B6, $6F0E, $6F52, $75C2, $7862
    Place ClipY, $6EB2, $9704, $6F16, $6F5A, $75E8, $7888
    Place ClipWidth, $6D66, $95B8, $6E8A, $6ECE, $7518, $77B8
    Place ClipHeight, $9F60, $C7DE, $6DBE, $6E02, $72A6, $74FC
    Place LineColorNow, $A082, $C904, $6E12, $6E56, $732E, $75CE
    Place TextColorNow, $6EC8, $971A, $6F26, $6F6A, $75FA, $78E4
    Place FillColorNow, $A092, $C916, $6E22, $6E66, $73CA, $766A
    Place WriteModeNow, $9FCC, $C848, $6DD8, $6E1C, $72E2, $7538
    Place FontNow, $6FB6, $980C, $7000, $7044, $775C, $7A44
    Place FillKindNow, $7284, $9AEC, $A7C8, $A80C, $C73E, $CB42
    Place FillPatternNow, $7038, $98A2, $7016, $705A, $7778, $7A60
    Place SourceForm, $733E, $9BA6, $A7D0, $A814, $C77E, $CB82
    Place TargetForm, $7372, $9BDE, $A7EC, $A830, $C7BE, $CBC2
    Place MenuSave, $73CC, $9C44, $A804, $A848, $C7DE, $CBE2
    Place MenuSaveBytes, $A09E, $C920, $6E1C, $6E60, $73C6, $7666
    Place IconToDraw, $9EC4, $C740, $6D22, $6D66, $7154, $73AA
    Place GadgetPicture, $9EB6, $C732, $6D44, $6D88, $7176, $73CC
    Place TitleTree, $9FA4, $C820, $6DC6, $6E0A, $72AE, $7504
    Place BusyShape, $9E2E, $C6AA, $6D06, $6D4A, $7120, $7376
    Place ArrowShape, $9EE6, $C762, $6D5E, $6DA2, $718C, $73E2
    Place SelectorTitle, ABSENT, ABSENT, $6D64, $6DA8, $7236, $748C

    ; The AES: the calls of the VDI.
    Place VdiHandle, $9EEA, $C766, $6D5C, $6DA0, $718A, $73E0
    Place VdiControl, $9F62, $C7E0, $A828, $A86C, $C818, $CC1C
    Place VdiWords, $6D68, $95BA, $715E, $71A2, $8E64, $914E
    Place VdiWordsAddress, $9FC8, $C844, $6DDA, $6E1E, $72EA, $758A
    Place VdiPoints, $705A, $98C4, $742C, $7470, $9138, $9422
    Place VdiAnsweredPoints, $7252, $9ABC, $6C6A, $6CAE, $708C, $72E2
    Place GemLastColumn, $A010, $C892, $70EA, $712E, $897E, $8C68
    Place GemLastLine, $A012, ABSENT, $70EC, $7130, $8980, $8C6A
    Place GemScaling, $A014, $C896, $70EE, $7132, $8982, $8C6C
    Place GemPixelWidth, $A016, ABSENT, $70F0, $7134, ABSENT, ABSENT
    Place GemPixelHeight, $A018, ABSENT, $70F2, $7136, ABSENT, ABSENT
    Place ColorCount, $A02A, $C8AC, $7104, $7148, $8998, $8C82
    Place SmallFontHeight, $A06C, $C8EE, $7146, $718A, $89DA, $8CC4
    Place NormalFontHeight, $A070, $C8F2, $714A, $718E, $89DE, $8CC8

    ; The Desktop.
    Place DesktopState, $9E2A, $C6A6, $A788, $A7CC, ABSENT, ABSENT
    Place DesktopId, $9F14, $C790, $6DB4, $6DF8, $7268, ABSENT
    Place DesktopGlobals, $6E68, $96BA, $6E6C, $6EB0, $747A, $771A
    Place IconDrives, $9FD4, $C850, $6DD4, $6E18, $72E6, $7586
    Place NoDrives, $9FAC, $C828, $6DC0, $6E04, $72A8, $74FE
    Place DesktopBuffer, $9FB2, $C82E, $A7B6, $A7FA, ABSENT, ABSENT
    Place DesktopWindows, $9FDE, $C85E, $A7BA, $A7FE, ABSENT, ABSENT
    Place FolderDepth, $9FB8, $C834, $A786, $A7CA, ABSENT, ABSENT
    Place OpenedWindows, ABSENT, ABSENT, $63C6, $6406, ABSENT, ABSENT
    Place WindowPlaces, ABSENT, ABSENT, $7098, $70DC, ABSENT, ABSENT
    Place WorkSource, ABSENT, ABSENT, $622C, $626C, ABSENT, ABSENT
    Place WorkTarget, ABSENT, ABSENT, $62AC, $62EC, ABSENT, ABSENT
    Place FolderNow, ABSENT, ABSENT, $632C, $636C, ABSENT, ABSENT
    Place NameNow, ABSENT, ABSENT, $633C, $637C, ABSENT, ABSENT
    Place RefreshedPath, ABSENT, ABSENT, $634C, $638C, ABSENT, ABSENT
    Place DiscardedMessages, $8F80, $B7F8, $8FFE, $9042, $AD0E, ABSENT
    Place HeldKeys, ABSENT, ABSENT, $70C2, $7106, ABSENT, ABSENT
    Place TicksPassed, $6C86, $948E, $6B16, $6B5A, $6F2A, $7180
    Place TicksLeft, $6C8A, $9492, $6B1A, $6B5E, $6F2E, $7184
    Place TickCount, ABSENT, ABSENT, $6B1E, $6B62, $6F32, $7188
    Place GemMouseX, $7394, $9C0C, $6CDE, $6D22, $7110, $7366
    Place GemMouseY, $7396, $9C0E, $6CE0, $6D24, $7112, $7368
    Place GemButtons, $A086, $C90A, $A84C, $A890, $C8AC, $CCB0
    Place GemClicks, $7290, $9AF8, $A7C6, $A80A, $C73C, $CB40
    Place MouseXBefore, $739A, $9C12, $7094, $70D8, $78B6, $7BA0
    Place MouseYBefore, $73A6, $9C1E, $70C0, $7104, $891E, $8C08
    Place ButtonsBefore, $7398, $9C10, $7096, $70DA, $78B8, $7BA2
    Place ClicksBefore, $6EDC, $972E, $6FEC, $7030, $76C4, $79AE
    Place ButtonChanges, $9FBA, $C836, $A848, $A88C, $C87C, $CC80
    Place AnsweredButtons, $A086, $C792, $70E0, $7124, $8964, $8C4E
    Place1 AlertMarginHeight, $7352, ABSENT
    Place1 AlertHalfRow, $9F7A, ABSENT
    Place1 AlertGap, $A098, ABSENT
    Place ClickWaiters, $9FD2, $C84E, $6DD6, $6E1A, $72E4, $753A
    Place FirstAccessory, $6ED2, $9724, $6F1A, $6F5E, $75FC, $78E6
    Place AccessoryCount, $9E06, $C682, $6CE4, $6D28, $7118, $736E
    Place AccessoryPages, $7358, $9BC4, $6CBA, $6CFE, $70E6, $733C
    Place AccessoryRecords, $9E36, $C6B2, $6CEE, $6D32, $7124, $737A
    Place AccessoryNameCount, $9E08, $C684, $6CE8, $6D2C, $711C, $7372
    Place AccessoryNames, $9E52, $C6CE, $6D0A, $6D4E, $713C, $7392
    Place AccessoryOwners, $A0AE, $C930, $6E2C, $6E70, $7456, $76F6
    Place FirstAccessoryLine, $7354, $9BC0, $6CB8, $6CFC, $70E4, $733A
    Place ManagerMessage, $704A, $98B4, $701A, $705E, $7784, $7A6C
    Place TopWindow, $7370, $9BDC, $708C, $70D0, $78A2, $7B8C
    Place BorderTree, $6EA4, $96F6, $6E4A, $6E8E, $752A, $77CA
    Place BorderObjects, $7084, $98EE, $7262, $72A6, $8F6E, $9258
    Place WindowTree, $72C4, $9B2C, $7066, $70AA, $785C, $7B44
    Place WindowObjects, $6EE2, $9734, $6F28, $6F6C, $7600, $78EA
    Place StopsWindows, $A0BE, $C940, $6E26, $6E6A, $7450, $76F0
    Place WasUncovered, $A0BC, $C93E, $6E3C, $6E80, $7470, $7710
    Place OwnDesktop, $A0C0, $C942, $6E38, $6E7C, $746C, $770C
    Place OwnDesktopObject, $724C, $9AB6, $703A, $707E, $77A6, $7A8E
    Place TitleText, $9F28, $C7A6, $6D68, $6DAC, $7240, $7496
    Place InfoText, $9F44, $C7C2, $6D92, $6DD6, $726A, $74C0
    Place ClickTime, $9EEC, $C768, $6D62, $6DA6, $723A, $7490
    Place ClickSpeed, $9F1E, $C79C, $6DAE, $6DF2, $7288, $74DE
    Place SkippedClicks, $9E50, $C6CC, $6CEA, $6D2E, ABSENT, ABSENT
    Place MenuTree, $72BE, $9B26, $705C, $70A0, $77D4, $7ABC
    Place MenuTitlesArea, $A0A6, $C928, $6E3E, $6E82, $7472, $7712
    Place LeavesMenu, $6E86, $96D8, $6E62, $6EA6, $75B2, $7852
    Place MenuArea, $6E88, $96DA, $6E64, $6EA8, $75B4, $7854
    Place MenuProcess, $6EDE, $9730, $6FE8, $702C, $76C0, $79AA
    Place MenusObject, $9E0A, $C686, $6CE6, $6D2A, $711A, $7370
    Place OwnedArea, $6C56, $945E, $6C7E, $6CC2, $70AA, $7300
    Place AreaOwner, $7032, $989C, $6FFC, $7040, $775E, $7A46
    Place MouseIsShown, ABSENT, $9B6E, $707C, $70C0, $787A, $7B62
    Place WasMouseShown, ABSENT, $C908, $A84A, $A88E, $C8AA, $CCAE
    Place MouseHides, $9FEA, $C86A, $6E06, $6E4A, $72F8, $7598
    Place MouseHidesBefore, ABSENT, $9BBA, $7082, $70C6, $7894, $7B7C
    Place DialogDepth, $6C48, $9450, $702A, $706E, $7794, $7A7C
    Place MenuBefore, $6C4A, $9452, $6A7E, $6AC2, $6716, $6968
    Place OwnedAreaBefore, $6C4E, $9456, $6A82, $6AC6, $671A, $696C
    Place MouseOwnerBefore, $6C56, $945E, $6A8A, $6ACE, $6722, $6974
    Place KeyboardOwnerBefore, $6C5A, $9462, $6A8E, $6AD2, $6726, $6978
    Place VdiAnswerWords, $6EB4, $9706, $6C56, $6C9A, $7076, $72CC
    Place ShiftKeysNow, $9EAE, $C72A, $A822, $A866, $C806, $CC0A
    Place PlaysEvents, ABSENT, $9800, $6FF6, $703A, $76DA, $79C2
    Place OldMoveRoutine, ABSENT, $9BBC, $7084, $70C8, $7898, $7B80
    Place PlayStartX, ABSENT, $C852, $70E4, $7128, $8970, $8C5A
    Place PlayStartY, ABSENT, $C854, $70E6, $712A, $8972, $8C5C
    Place FreePieces, $9FA8, $C824, $A796, $A7DA, $C704, $CB08
    Place CoveringPiece, $6E90, $96E2, $6E56, $6E9A, $751E, $77BE
    Place CoveringArea, $6E94, $96E6, $6E5A, $6E9E, $7522, $77C2
    Place KeptMouseShape, ABSENT, $9560, $6C00, $6C44, $7010, $7266
    Place FoundResource, $6C44, $944C, $6A94, $6AD8, $6712, $6964
    Place SelectorTree, $6ED8, $972A, $6F10, $6F54, $75EC, $788C
    Place SelectorArea, $7388, $9C00, $A7E4, $A828, $C7D2, $CBD6
    Place SelectorDrive, ABSENT, ABSENT, $6AEC, $6B30, $677E, $69D0
    Place MostNames, ABSENT, ABSENT, $703C, $7080, $77A8, $7A90
    Place SelectorNames, $9EB2, $C72E, $6D52, $6D96, $7186, $73DC
    Place SelectorPath, $9F84, $C800, $6D8C, $6DD0, $7264, $74BA
    Place SelectorPattern, ABSENT, ABSENT, $6E4E, $6E92, $75AE, $784E
    Place SelectorName, ABSENT, ABSENT, $6D58, $6D9C, $7190, $73E6
    Place FirstName, ABSENT, ABSENT, $7088, $70CC, $789E, $7B88
    Place2 ViewerRows, $78A0, $7B8A
    Place NameCount, ABSENT, ABSENT, $7038, $707C, $77A4, $7A8C
    Place ShownPath, $9F84, $C800, $6AE8, $6B2C, $677A, $69CC
    Place PathEndText, $7306, $9B70, $6AC0, $6B04, $6752, $69A4
    Place PatternWithSlash, ABSENT, ABSENT, $6A98, $6ADC, $672A, $697C
    Place SelectorMemory, ABSENT, ABSENT, $A844, $A888, $C87E, $CC82
    Place SelectorMatch, $9FBC, $C838, $6DCA, $6E0E, $72BA, $7510
    Place KeepsName, ABSENT, ABSENT, $7018, $705C, $7782, $7A6A
    Place ShowsGraphics, $A088, $C90C, $6E10, $6E54, $732C, $75CC
    Place OldButtonRoutine, $9F80, $C7FC, $6DBA, $6DFE, $72A2, $74F8
    Place OldMouseRoutine, $A09A, $C91C, $6E14, $6E58, $7334, $75D4
    Place VdiArrays, $6C5E, $9466, $6AEE, $6B32, $684C, $6A9E
    Place KeptShape, ABSENT, $9564, $6C04, $6C48, $7014, $726A
    Place MouseStack, $6C7A, $9482, $6B0A, $6B4E, $6F1E, $7174
    Place TimerStack, $6C7E, $9486, $6B0E, $6B52, $6F22, $7178
    Place CartridgeProgram, $724E, $9AB8, $7034, $7078, $77A0, $7A88
    Place CartridgeMatch, $6EA8, $96FA, $6E46, $6E8A, $751A, $77BA
    Place FieldDetails, $73A8, $9C20, $70C4, $7108, $8926, $8C10
    Place ResourceOwner, $6FAC, $9802, $6FF2, $7036, $76D2, $79BA
    Place ResourceNow, $73C4, $9C3C, $A800, $A844, $C7DA, $CBDE
    Place HeaderRoom, $9FEC, $C86C, $6DE2, $6E26, $7304, $75A4
    Place RedrawMessage, $7274, $9ADC, $7042, $7086, $77BC, $7AA4
    Place BarStep, ABSENT, ABSENT, $6BE2, $6C26, $7066, $72BC
    Place BarWidth, ABSENT, ABSENT, $6BE4, $6C28, $7068, $72BE
    Place RenewedPath, $FD495E, $FD5B88, $6BE6, $6C2A, $6FF6, $724C
    Place RenewedDrive, ABSENT, ABSENT, $6BEE, $6C32, $6FFE, $7254
    Place KeptParametersRoutine, ABSENT, ABSENT, $6BF0, $6C34, $7000, $7256
    Place KeptMediaRoutine, ABSENT, ABSENT, $6BF4, $6C38, $7004, $725A
    Place KeptSectorsRoutine, ABSENT, ABSENT, $6BF8, $6C3C, $7008, $725E
    Place AskBiosReturn, $6D5C, $95AE, $6C4E, $6C92, $705E, $72B4
    Place AskXbiosReturn, $6D60, $95B2, $6C52, $6C96, $7062, $72B8
    Place MouseStackEnd, $6CEA, $94F2, $6B7E, $6BC2, $6F92, $71E8
    Place TimerStackEnd, $6D4A, $9552, $6BDE, $6C22, $6FF2, $7248
    Place ResourceMemory, ABSENT, ABSENT, $7002, $7046, $7768, $7A50
    Place AesResourceSize, ABSENT, ABSENT, $7064, $70A8, $7860, $7B48
    Place SettingsSize, ABSENT, ABSENT, $707E, $70C2, $7880, $7B68
    Place DesktopResourceSize, ABSENT, ABSENT, $708E, $70D2, $78AA, $7B94
    Place DesktopResource, ABSENT, ABSENT, $7090, $70D4, $78AC, $7B96
    Place IsAesResourceReady, $73C8, $9C40, $70E2, $7126, $8968, $8C52
    Place IsDesktopResourceReady, $7356, $9BC2, $A818, $A85C, $C7F2, $CBF6
    Place AesResource, ABSENT, ABSENT, $A824, $A868, $C80E, $CC12
    Place RomSettings, ABSENT, ABSENT, $A840, $A884, $C854, $CC58
    Place GemMemoryEnd, $A100, $CA00, $A84E, $A892, $C8AE, $CCB2

    ; Only in TOS 2.05 and 2.06.

    ; The start and the hard disks.
    Place2 BootPreference, $0A00, $0A00
    Place2 HasSoundDma, ABSENT, $0A02
    Place2 IsPlainSt, ABSENT, $0A03
    Place2 StatusMove, $0A02, $0A04
    Place2 NextCommandTime, $0A8A, $0A82
    Place2 DiskCommand, $0A80, $0A86
    Place2 DiskWrites, $0A8F, $0A90
    Place2 DiskIdentity, ABSENT, $0A92

    ; The memory test at the start.
    Place2 MemoryTestStep, ABSENT, $1626
    Place2 MemoryTestPlace, ABSENT, $162A
    Place2 MemoryTestStart, ABSENT, $162E
    Place2 MemoryTestLimit, ABSENT, $1632
    Place2 MemoryTestEnd, ABSENT, $1636
    Place2 MemoryPerColumn, ABSENT, $163A
    Place2 MemoryInColumn, ABSENT, $163E
    Place2 MemoryIsBad, ABSENT, $1642

    ; The floppy drives, and copies for memory that the DMA chip can't reach.
    Place2 DeselectTime, ABSENT, $15C2
    Place2 SeekTries, $140E, $161A
    Place2 LowBuffer, $13A8, $161C
    Place2 CopyPlace, ABSENT, $1620
    Place2 CopyCount, ABSENT, $1624
    Place2 SectorSums, ABSENT, $5960

    ; The clock's alarm, and the serial ports.
    Place2 WakeTime, ABSENT, $0CB0
    Place2 SerialDeviceTable, $0EF0, $10FC
    Place2 SerialDeviceCount, $0EF4, $1100
    Place2 CurrentSerialDevice, $0EF6, $1102
    Place2 SetPortRoutine, $0EF8, $1104
    Place2 PortQueue, $0EFC, $1108
    Place2 SerialDevices, $0F00, $110C
    Place2 ControllerPortA, $1160, $136C
    Place2 ControllerPortB, $1384, $1590
    Place2 ControllerInputA, $0F60, $116C
    Place2 ControllerOutputA, $1060, $126C
    Place2 ControllerInputB, $1184, $1390
    Place2 ControllerOutputB, $1284, $1490

    ; The keyboard.
    Place2 KeyRoutine, $0E6A, $1074
    Place2 TypedNumber, ABSENT, $109E

    ; The AES.
    Place2 EmptyTail, $6708, $695A
    Place2 GemExecMode, $670A, $695C
    Place2 GemProgramFlags, $670C, $695E
    Place2 TopWindowColors, $6800, $6A52
    Place2 LowWindowColors, $6826, $6A78
    Place2 ErrorRoutineBefore, ABSENT, $6AB6
    Place2 AccessoriesLoaded, $72B2, $7508
    Place2 MouseShapeNow, ABSENT, $753C
    Place2 MouseShapeBefore, ABSENT, $7890
    Place2 ErrorAlertShows, $77D0, $7AB8
    Place2 SkipsAccessories, ABSENT, $7B84
    Place2 GoesToWait, $8F6C, $9256
    Place2 AlertProcess, $9160, $944A
    Place2 PausedList, $C700, $CB04

    ; The Desktop: the desktop and its icons.
    Place2 DesktopTreeAddress, $72F0, $7590
    Place2 DesktopMenu, $72F4, $7594
    Place2 IconTreeObjects, $729E, $74F4
    Place2 IconShapeCount, $7882, $7B6A
    Place2 DesktopObjectCount, $77AC, $7A94
    Place2 DesktopIcons, $C728, $CB2C
    Place2 OwnIconResource, $76CE, $79B6
    Place2 IconCellSize, $73BC, $765C
    Place2 IconCellWidth, $73C0, $7660
    Place2 IconCellHeight, $73C2, $7662
    Place2 PathRoom, $73CE, $766E
    Place2 IconSize, $895C, $8C46
    Place2 IconWidth, $8960, $8C4A
    Place2 IconHeight, $8962, $8C4C
    Place2 IconOutline, $C830, $CC34
    Place2 IconOutlineEnd, $C83C, $CC40
    Place2 IconOutlineBottom, $C842, $CC46
    Place2 TextOutline, $C858, $CC5C
    Place2 TextOutlineRight, $C85C, $CC60
    Place2 TextOutlineBottom, $C862, $CC66
    Place2 RedrawButton, $7296, $74EC

    ; The Desktop: its windows.
    Place2 DesktopWindowMemory, $C732, $CB36
    Place2 FolderLevels, $732A, $75CA
    Place2 DesktopPath, $7466, $7706
    Place2 WindowList, $89F4, $8CDE
    Place2 FirstDesktopWindow, $7462, $7702
    Place2 WindowIterator, $C8A6, $CCAA
    Place2 DesktopSpace, $70A2, $72F8
    Place2 WindowCellWidth, $7072, $72C8
    Place2 WindowCellHeight, $7074, $72CA

    ; The Desktop: what is selected.
    Place2 SelectedWindow, $8F64, $924E
    Place2 SelectionIsInWindow, $C8A2, $CCA6
    Place2 HasSelection, $8956, $8C40
    Place2 SelectedObject, $C7BA, $CBBE
    Place2 ObjectIsInWindow, $C812, $CC16
    Place2 WindowOfSelection, $8976, $8C60
    Place2 HasSelectedObject, $78B0, $7B9A
    Place2 NextSelected, $77AE, $7A96
    Place2 LastSelected, $89F2, $8CDC
    Place2 FoldersSelected, $8920, $8C0A
    Place2 OutlinePoints, $728E, $74E4

    ; The Desktop: files.
    Place2 DesktopSearch, $C746, $CB4A
    Place2 FoundItem, $C75A, $CB5E
    Place2 SourcePath, $C80A, $CC0E
    Place2 SourceLength, $C7F8, $CBFC
    Place2 SourceRoom, $C7F4, $CBF8
    Place2 TargetPath, $C814, $CC18
    Place2 TargetLength, $C802, $CC06
    Place2 TargetRoom, $C7FE, $CC02
    Place2 OperationNow, $C77C, $CB80
    Place2 FoldersLeft, $8922, $8C0C
    Place2 FilesLeft, $77B4, $7A9C
    Place2 BytesLeft, $8958, $8C42
    Place2 ItemNameNow, $7886, $7B6E
    Place2 FoldersDeep, $7332, $75D2
    Place2 IsAborted, $7330, $75D0
    Place2 WasRenamed, $C77A, $CB7E
    Place2 ShowsProgress, $744E, $76EE
    Place2 CopyDialogTree, $897A, $8C64
    Place2 KeepsDates, $75C0, $7860
    Place2 AsksForNames, $72E8, $7588
    Place2 ChangedDrives, $72BE, $7514
    Place2 IconPathsChanged, $72B6, $750C

    ; The Desktop: its settings.
    Place2 ShowsText, $C808, $CC0C
    Place2 SortsBy, $C8A4, $CCA8
    Place2 FitsToWindow, $787C, $7B64
    Place2 AsksToDelete, $723C, $7492
    Place2 AsksToCopy, $77B2, $7A9A
    Place2 OverwritesUnasked, $78A4, $7B8E
    Place2 UsesOwnFolder, $7234, $748A
    Place2 PassesFullPath, $7870, $7B58
    Place2 BlitterIsOn, $72B4, $750A
    Place2 UsesCaches, $7114, $736A
    Place2 ResolutionSetting, $746A, $770A
    Place2 KeptSetting, $7762, $7A4A
    Place2 WindowBackground, $7896, $7B7E
    Place2 DesktopBackgrounds, $896A, $8C54
    Place2 WindowBackgrounds, $70FE, $7354
    Place2 ScreenColorCount, $7328, $75C8
    Place2 MenuKeys, $75CA, $786A
    Place2 AutoProgram, $77DC, $7AC4
    Place2 SettingLines, $78BE, $7BA8
    Place2 SettingsPath, $7498, $7738
    Place2 SettingsCopy, $C72E, $CB32
    Place2 NewSettings, $7796, $7A7E
    Place2 SettingsChanged, $728C, $74E2
    Place2 WindowsInOrder, $C882, $CC86

    ; The Desktop: installed programs.
    Place2 ProgramList, $78A6, $7B90
    Place2 FreePrograms, $75C6, $7866
    Place2 ProgramCount, $C804, $CC08
    Place2 ProgramMemory, $76C6, $79B0
    Place2 KeptPaths, $786C, $7B54
    Place2 NextKeptPath, $C740, $CB44
    Place2 KeptPathsEnd, $C736, $CB3A

    ; The Desktop: other things.
    Place2 EndReasonNow, $C7BC, $CBC0
    Place2 DesktopNumber, $7268, $74BE
    Place2 CommandText, $733C, $75DC
    Place2 CommandTail, $76DC, $79C4
    Place2 AlertTextWithValues, $7194, $73EA
    Place2 ProcessorNumber, $8966, $8C50
    Place2 IsWithoutTtVideo, $70A0, $72F6
    Place2 ResolutionsAllowed, $779A, $7A82
    Place2 MenuIsShown, $708A, $72E0
    Place2 DesktopReturn, $706A, $72C0

    ; TOS 1.00 and 1.02: GEMDOS.
    Place1 OwnMemoryNext, $414E, $68F0
    Place1 OwnMemoryLeft, $5FDE, $8780

    ; TOS 1.00 and 1.02: the AES.
    Place1 ProgramNameHidden, $6EA0, $96F2
    Place1 MouseArea, $72D6, $9B3E
    Place1 CallWasAdded, $73CA, $9C42
    Place1 StartsGraphics, $9FC0, $C83C
    Place1 StartedGraphics, $A0BA, $C93C
    Place1 TitleDetails, $9F24, $C7A2

    ; TOS 1.00 and 1.02: the file selector.
    Place1 SelectorLine, $7296, $9AFE
    Place1 SelectorText, $72DE, $9B46
    Place1 SelectorPlaces, $9F7C, $C7F8

    ; TOS 1.00 and 1.02: the resources, and the program that formats and copies disks.
    Place1 IsDiskResourceNew, $739C, $9C14
    Place1 TreeOffset, $733A, $9BA4
    Place1 ResourceParts, $9EEE, $C76A
    Place1 KeptDesktopArray, $9E0C, $C688
    Place1 KeptDiskArray, $9E6E, $C6EA
    Place1 KeptAesArray, $9E8C, $C708
    Place1 DiskDialogs, $A0C4, $C946
    Place1 DiskTexts, $6EAC, $96FE
    Place1 DiskTitle, $9E6A, $C6E6
    Place1 BarsX, $A08A, $C90E
    Place1 BarsY, $A08C, $C910

    ; TOS 1.00 and 1.02: showing and printing a file.
    Place1 CharacterPlace, $733C, $9556
    Place1 IsLastPart, ABSENT, $9558
    Place1 CharacterEnd, ABSENT, $955A

    ; TOS 1.00 and 1.02: the Desktop.
    Place1 ChosenResolution, $610C, $890C
    Place1 UnusedAtStart, $6104, $8904
    Place1 KeptPath, $6FB8, $980E
    Place1 KeptDrive, $72D0, $9B38
    Place1 CartridgeTitle, ABSENT, $9888
    Place1 DeepestFolder, $9DFC, $C674
    Place1 ListedFiles, $9FDE, $C67A

    ; TOS 1.00: showing a file.
    Place1 PageKey, $6D4E, ABSENT
    Place1 BackspacesLeft, $6D50, ABSENT
    Place1 LinesLeft, $6D52, ABSENT

    ; TOS 1.00: return addresses, longs.
    Place1 BusyXbiosReturn, $6D54, ABSENT
    Place1 BusyBiosReturn, $6D58, ABSENT

.endscope
