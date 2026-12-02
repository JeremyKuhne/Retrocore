# The 64's kernal: rename table

Every name Commodore's listings of the 64's three kernals give (`KERNAL_C64_01`, `-02` and `-03` in mist64/cbmsrc, the
bibliography's K64R1, K64R2 and K64R3), with its name in `C64/Kernal*.asm`, by file. The table is generated from the
builds: each row's new name is the definition the 64's build of the latest revision that has the name resolves it to,
and "Listings" names the listings that give it there, or give the same-named constant in their revision's branch (SIXTY,
-01's jiffy count). "Against the VIC-20" says whether the VIC-20's kernal
([Vic20KernalRenames.md](Vic20KernalRenames.md)) gives the same old name the same new name, another (with the VIC-20's),
or has no such old name ("64 only"). The decisions are in [C64.md](C64.md) (C64-D4 to C64-D8).

## Kernal.Equates.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| AUTODN | `Editor::ScrollDownOff` | K64R1, K64R2, K64R3 | same |
| BAD | `Tape::BadBytes` | K64R1, K64R2, K64R3 | same |
| BAUDOF | `Rs232::BitTime` | K64R1, K64R2, K64R3 | same |
| BDF | `TAPE_DATA` | K64R1, K64R2, K64R3 | same |
| BDFH | `TAPE_DATA_HEADER` | K64R1, K64R2, K64R3 | same |
| BITCI | `Rs232::ReceiveBitCount` | K64R1, K64R2, K64R3 | same |
| BITNUM | `Rs232::WordBits` | K64R1, K64R2, K64R3 | same |
| BITTS | `Rs232::SendBitCount` | K64R1, K64R2, K64R3 | same |
| BLF | `TAPE_PROGRAM` | K64R1, K64R2, K64R3 | same |
| BLNCT | `Editor::BlinkCountdown` | K64R1, K64R2, K64R3 | same |
| BLNON | `Editor::CursorShown` | K64R1, K64R2, K64R3 | same |
| BLNSW | `Editor::BlinkOff` | K64R1, K64R2, K64R3 | same |
| BLUE | `COLOUR_BLUE` | K64R1, K64R2, K64R3 | same |
| BSOUR | `Serial::BufferedCharacter` | K64R1, K64R2, K64R3 | same |
| BSOUR1 | `Serial::ReceivedByte` | K64R1, K64R2, K64R3 | same |
| BUF | `InputBuffer` | K64R1, K64R2, K64R3 | same |
| BUFPT | `Tape::BufferIndex` | K64R1, K64R2, K64R3 | same |
| BUFSZ | `TAPE_BUFFER_SIZE` | K64R1, K64R2, K64R3 | same |
| C3P0 | `Serial::CharacterWaiting` | K64R1, K64R2, K64R3 | same |
| CAS1 | `CassetteMotorMode` | K64R1, K64R2, K64R3 | same |
| CASTON | `Tape::TimerAControl` | K64R1, K64R2, K64R3 | 64 only |
| CBINV | `BreakVector` | K64R1, K64R2, K64R3 | same |
| CBIT | `START_BIT_LATENCY` | K64R1, K64R2, K64R3 | same |
| CINV | `IrqVector` | K64R1, K64R2, K64R3 | same |
| CKERR | `STATUS_CHECKSUM_ERROR` | K64R1, K64R2, K64R3 | same |
| CMP0 | `Tape::TimeCorrection` | K64R1, K64R2, K64R3 | same |
| CNTDN | `Tape::SyncCountdown` | K64R1, K64R2, K64R3 | same |
| COLM | `KeyboardColumns` | K64R1, K64R2, K64R3 | same |
| COLOR | `TextColour` | K64R1, K64R2, K64R3 | same |
| COUNT | `Serial::BitCount` | K64R1, K64R2, K64R3 | same |
| CR | `CARRIAGE_RETURN` | K64R1, K64R2, K64R3 | 64 only |
| CRSW | `Editor::InputFromScreen` | K64R1, K64R2, K64R3 | same |
| D1CRA | `Cia1ControlA` | K64R1, K64R2, K64R3 | 64 only |
| D1CRB | `Cia1ControlB` | K64R1, K64R2, K64R3 | 64 only |
| D1DDRA | `Cia1DirectionA` | K64R1, K64R2, K64R3 | VIC-20: `Via1DirectionA` |
| D1DDRB | `Cia1DirectionB` | K64R1, K64R2, K64R3 | VIC-20: `Via1DirectionB` |
| D1ICR | `Cia1InterruptControl` | K64R1, K64R2, K64R3 | 64 only |
| D1PRA | `Cia1PortA` | K64R1, K64R2, K64R3 | 64 only |
| D1PRB | `Cia1PortB` | K64R1, K64R2, K64R3 | 64 only |
| D1SDR | `Cia1SerialData` | K64R1, K64R2, K64R3 | 64 only |
| D1T1H | `Cia1TimerAHigh` | K64R1, K64R2, K64R3 | VIC-20: `Via1Timer1High` |
| D1T1L | `Cia1TimerA` | K64R1, K64R2, K64R3 | VIC-20: `Via1Timer1` |
| D1T2H | `Cia1TimerBHigh` | K64R1, K64R2, K64R3 | VIC-20: `Via1Timer2High` |
| D1T2L | `Cia1TimerB` | K64R1, K64R2, K64R3 | VIC-20: `Via1Timer2` |
| D1TOD1 | `Cia1TimeOfDayTenths` | K64R1, K64R2, K64R3 | 64 only |
| D1TODH | `Cia1TimeOfDayHours` | K64R1, K64R2, K64R3 | 64 only |
| D1TODM | `Cia1TimeOfDayMinutes` | K64R1, K64R2, K64R3 | 64 only |
| D1TODS | `Cia1TimeOfDaySeconds` | K64R1, K64R2, K64R3 | 64 only |
| D2CRA | `Cia2ControlA` | K64R1, K64R2, K64R3 | 64 only |
| D2CRB | `Cia2ControlB` | K64R1, K64R2, K64R3 | 64 only |
| D2DDRA | `Cia2DirectionA` | K64R1, K64R2, K64R3 | VIC-20: `Via2DirectionA` |
| D2DDRB | `Cia2DirectionB` | K64R1, K64R2, K64R3 | VIC-20: `Via2DirectionB` |
| D2ICR | `Cia2InterruptControl` | K64R1, K64R2, K64R3 | 64 only |
| D2PRA | `Cia2PortA` | K64R1, K64R2, K64R3 | 64 only |
| D2PRB | `Cia2PortB` | K64R1, K64R2, K64R3 | 64 only |
| D2SDR | `Cia2SerialData` | K64R1, K64R2, K64R3 | 64 only |
| D2T1H | `Cia2TimerAHigh` | K64R1, K64R2, K64R3 | VIC-20: `Via2Timer1High` |
| D2T1L | `Cia2TimerA` | K64R1, K64R2, K64R3 | VIC-20: `Via2Timer1` |
| D2T2H | `Cia2TimerBHigh` | K64R1, K64R2, K64R3 | VIC-20: `Via2Timer2High` |
| D2T2L | `Cia2TimerB` | K64R1, K64R2, K64R3 | VIC-20: `Via2Timer2` |
| D2TOD1 | `Cia2TimeOfDayTenths` | K64R1, K64R2, K64R3 | 64 only |
| D2TODH | `Cia2TimeOfDayHours` | K64R1, K64R2, K64R3 | 64 only |
| D2TODM | `Cia2TimeOfDayMinutes` | K64R1, K64R2, K64R3 | 64 only |
| D2TODS | `Cia2TimeOfDaySeconds` | K64R1, K64R2, K64R3 | 64 only |
| D6510 | `ProcessorPortDirection` | K64R1, K64R2, K64R3 | 64 only |
| DATA | `Editor::Character` | K64R1, K64R2, K64R3 | same |
| DELAY | `Editor::RepeatDelay` | K64R1, K64R2, K64R3 | same |
| DFLTN | `InputDevice` | K64R1, K64R2, K64R3 | same |
| DFLTO | `OutputDevice` | K64R1, K64R2, K64R3 | same |
| DIFF | `Tape::BlockSyncSaved` | K64R1, K64R2, K64R3 | same |
| DPSW | `Tape::ByteMarkerSeen` | K64R1, K64R2, K64R3 | same |
| EAH | `EndAddressHigh` | K64R1, K64R2, K64R3 | same |
| EAL | `EndAddress` | K64R1, K64R2, K64R3 | same |
| ENABL | `Rs232::EnabledInterrupts` | K64R1, K64R2, K64R3 | 64 only |
| EOT | `TAPE_END_OF_TAPE` | K64R1, K64R2, K64R3 | same |
| FA | `Device` | K64R1, K64R2, K64R3 | same |
| FAT | `FileDevices` | K64R1, K64R2, K64R3 | same |
| FIRT | `Tape::Dipole` | K64R1, K64R2, K64R3 | same |
| FNADR | `FileName` | K64R1, K64R2, K64R3 | same |
| FNLEN | `FileNameLength` | K64R1, K64R2, K64R3 | same |
| FSBLK | `Tape::BlockCount` | K64R1, K64R2, K64R3 | same |
| GDBLN | `Editor::CharacterUnderCursor` | K64R1, K64R2, K64R3 | same |
| GDCOL | `Editor::ColourUnderCursor` | K64R1, K64R2, K64R3 | same |
| HIBASE | `ScreenPage` | K64R1, K64R2, K64R3 | same |
| IBASIN | `CharacterInVector` | K64R1, K64R2, K64R3 | same |
| IBSOUT | `CharacterOutVector` | K64R1, K64R2, K64R3 | same |
| ICHKIN | `SelectInputVector` | K64R1, K64R2, K64R3 | same |
| ICKOUT | `SelectOutputVector` | K64R1, K64R2, K64R3 | same |
| ICLALL | `CloseAllFilesVector` | K64R1, K64R2, K64R3 | same |
| ICLOSE | `CloseVector` | K64R1, K64R2, K64R3 | same |
| ICLRCH | `ResetChannelsVector` | K64R1, K64R2, K64R3 | same |
| IGETIN | `GetInputVector` | K64R1, K64R2, K64R3 | same |
| ILOAD | `LoadVector` | K64R1, K64R2, K64R3 | same |
| INBIT | `Rs232::ReceivedBit` | K64R1, K64R2, K64R3 | same |
| INDX | `Editor::LineEnd` | K64R1, K64R2, K64R3 | same |
| INSRT | `Editor::Inserts` | K64R1, K64R2, K64R3 | same |
| IOPEN | `OpenVector` | K64R1, K64R2, K64R3 | same |
| IRQTMP | `Tape::SavedIrq` | K64R1, K64R2, K64R3 | same |
| ISAVE | `SaveVector` | K64R1, K64R2, K64R3 | same |
| ISTOP | `TestStopKeyVector` | K64R1, K64R2, K64R3 | same |
| KEYD | `KeyboardBuffer` | K64R1, K64R2, K64R3 | same |
| KEYLOG | `KeyTableSetup` | K64R1, K64R2, K64R3 | same |
| KEYTAB | `Editor::KeyTable` | K64R1, K64R2, K64R3 | same |
| KIKA26 | `Tape::InterruptFlags` | K64R1, K64R2, K64R3 | 64 only |
| KOUNT | `Editor::RepeatInterval` | K64R1, K64R2, K64R3 | same |
| LA | `LogicalFile` | K64R1, K64R2, K64R3 | same |
| LAT | `FileNumbers` | K64R1, K64R2, K64R3 | same |
| LBERR | `STATUS_LONG_BLOCK` | K64R1, K64R2, K64R3 | same |
| LDTB1 | `Editor::LineLinks` | K64R1, K64R2, K64R3 | same |
| LDTND | `OpenFileCount` | K64R1, K64R2, K64R3 | same |
| LINTMP | `Editor::LinkSave` | K64R1, K64R2, K64R3 | same |
| LINZ0 | `ScreenRow0` | K64R1, K64R2, K64R3 | 64 only |
| LINZ1 | `ScreenRow1` | K64R1, K64R2, K64R3 | 64 only |
| LINZ10 | `ScreenRow10` | K64R1, K64R2, K64R3 | 64 only |
| LINZ11 | `ScreenRow11` | K64R1, K64R2, K64R3 | 64 only |
| LINZ12 | `ScreenRow12` | K64R1, K64R2, K64R3 | 64 only |
| LINZ13 | `ScreenRow13` | K64R1, K64R2, K64R3 | 64 only |
| LINZ14 | `ScreenRow14` | K64R1, K64R2, K64R3 | 64 only |
| LINZ15 | `ScreenRow15` | K64R1, K64R2, K64R3 | 64 only |
| LINZ16 | `ScreenRow16` | K64R1, K64R2, K64R3 | 64 only |
| LINZ17 | `ScreenRow17` | K64R1, K64R2, K64R3 | 64 only |
| LINZ18 | `ScreenRow18` | K64R1, K64R2, K64R3 | 64 only |
| LINZ19 | `ScreenRow19` | K64R1, K64R2, K64R3 | 64 only |
| LINZ2 | `ScreenRow2` | K64R1, K64R2, K64R3 | 64 only |
| LINZ20 | `ScreenRow20` | K64R1, K64R2, K64R3 | 64 only |
| LINZ21 | `ScreenRow21` | K64R1, K64R2, K64R3 | 64 only |
| LINZ22 | `ScreenRow22` | K64R1, K64R2, K64R3 | 64 only |
| LINZ23 | `ScreenRow23` | K64R1, K64R2, K64R3 | 64 only |
| LINZ24 | `ScreenRow24` | K64R1, K64R2, K64R3 | 64 only |
| LINZ3 | `ScreenRow3` | K64R1, K64R2, K64R3 | 64 only |
| LINZ4 | `ScreenRow4` | K64R1, K64R2, K64R3 | 64 only |
| LINZ5 | `ScreenRow5` | K64R1, K64R2, K64R3 | 64 only |
| LINZ6 | `ScreenRow6` | K64R1, K64R2, K64R3 | 64 only |
| LINZ7 | `ScreenRow7` | K64R1, K64R2, K64R3 | 64 only |
| LINZ8 | `ScreenRow8` | K64R1, K64R2, K64R3 | 64 only |
| LINZ9 | `ScreenRow9` | K64R1, K64R2, K64R3 | 64 only |
| LLEN | `SCREEN_COLUMNS` | K64R1, K64R2, K64R3 | same |
| LNMX | `Editor::LineLength` | K64R1, K64R2, K64R3 | same |
| LSTP | `Editor::InputColumn` | K64R1, K64R2, K64R3 | same |
| LSTSHF | `Editor::LastShiftKeys` | K64R1, K64R2, K64R3 | same |
| LSTX | `Editor::LastKey` | K64R1, K64R2, K64R3 | same |
| LSXP | `Editor::InputRow` | K64R1, K64R2, K64R3 | same |
| M51AJB | `Rs232::HalfBitTime` | K64R1, K64R2, K64R3 | 64 only |
| M51CDR | `Rs232::Command` | K64R1, K64R2, K64R3 | same |
| M51CTR | `Rs232::Control` | K64R1, K64R2, K64R3 | same |
| MAXCHR | `LONGEST_LINE` | K64R1, K64R2, K64R3 | same |
| MEMSIZ | `MemoryEnd` | K64R1, K64R2, K64R3 | same |
| MEMSTR | `MemoryStart` | K64R1, K64R2, K64R3 | same |
| MEMUSS | `LoadAddress` | K64R1, K64R2, K64R3 | same |
| MODE | `CaseSwitchLock` | K64R1, K64R2, K64R3 | same |
| MSGFLG | `MessageMode` | K64R1, K64R2, K64R3 | same |
| MYCH | `Tape::ByteBuffer` | K64R1, K64R2, K64R3 | same |
| NDX | `KeyboardBufferCount` | K64R1, K64R2, K64R3 | same |
| NLINES | `SCREEN_ROWS` | K64R1, K64R2, K64R3 | same |
| NMINV | `NmiVector` | K64R1, K64R2, K64R3 | same |
| NWRAP | `ROWS_PER_LINE` | K64R1, K64R2, K64R3 | same |
| NXTBIT | `Rs232::NextBit` | K64R1, K64R2, K64R3 | same |
| OCHAR | `Tape::OutputCharacter` | K64R1, K64R2, K64R3 | same |
| PALNTS | `PalSystem` | K64R2, K64R3 | 64 only |
| PCNTR | `Tape::BitCount` | K64R1, K64R2, K64R3 | same |
| PLF | `TAPE_PROGRAM_FIXED` | K64R1, K64R2, K64R3 | same |
| PNT | `Editor::Line` | K64R1, K64R2, K64R3 | same |
| PNTR | `Editor::Column` | K64R1, K64R2, K64R3 | same |
| PRP | `Tape::ByteErrors` | K64R1, K64R2, K64R3 | same |
| PRTY | `Tape::Parity` | K64R1, K64R2, K64R3 | same |
| PTR1 | `Tape::FirstPassErrors` | K64R1, K64R2, K64R3 | same |
| PTR2 | `Tape::SecondPassErrors` | K64R1, K64R2, K64R3 | same |
| QTSW | `Editor::QuoteMode` | K64R1, K64R2, K64R3 | same |
| R2D2 | `Serial::EndOfFile` | K64R1, K64R2, K64R3 | same |
| R6510 | `ProcessorPort` | K64R1, K64R2, K64R3 | 64 only |
| RDFLG | `Tape::ReadMode` | K64R1, K64R2, K64R3 | same |
| RER | `Tape::ReadError` | K64R1, K64R2, K64R3 | same |
| REZ | `Tape::ZeroesCount` | K64R1, K64R2, K64R3 | same |
| RIBUF | `Rs232::InputBuffer` | K64R1, K64R2, K64R3 | same |
| RIDATA | `Rs232::ReceivedByte` | K64R1, K64R2, K64R3 | same |
| RIDBE | `Rs232::InputEnd` | K64R1, K64R2, K64R3 | same |
| RIDBS | `Rs232::InputStart` | K64R1, K64R2, K64R3 | same |
| RINONE | `Rs232::WaitingForStart` | K64R1, K64R2, K64R3 | same |
| RIPRTY | `Rs232::ReceivedParity` | K64R1, K64R2, K64R3 | same |
| ROBUF | `Rs232::OutputBuffer` | K64R1, K64R2, K64R3 | same |
| RODATA | `Rs232::SendByte` | K64R1, K64R2, K64R3 | same |
| RODBE | `Rs232::OutputEnd` | K64R1, K64R2, K64R3 | same |
| RODBS | `Rs232::OutputStart` | K64R1, K64R2, K64R3 | same |
| ROPRTY | `Rs232::SendParity` | K64R1, K64R2, K64R3 | same |
| ROWS | `KeyboardRows` | K64R1, K64R2, K64R3 | same |
| RPTFLG | `KeyRepeat` | K64R1, K64R2, K64R3 | same |
| RSSTAT | `Rs232::Status` | K64R1, K64R2, K64R3 | same |
| RVS | `Editor::Reverse` | K64R1, K64R2, K64R3 | same |
| SA | `SecondaryAddress` | K64R1, K64R2, K64R3 | same |
| SAH | `StartAddressHigh` | K64R1, K64R2, K64R3 | same |
| SAL | `StartAddress` | K64R1, K64R2, K64R3 | same |
| SAT | `FileSecondaryAddresses` | K64R1, K64R2, K64R3 | same |
| SBERR | `STATUS_SHORT_BLOCK` | K64R1, K64R2, K64R3 | same |
| SFDX | `Editor::KeyDown` | K64R1, K64R2, K64R3 | same |
| SHCNH | `Tape::ShortCountHigh` | K64R1, K64R2, K64R3 | same |
| SHCNL | `Tape::ShortCountLow` | K64R1, K64R2, K64R3 | same |
| SHFLAG | `ShiftKeys` | K64R1, K64R2, K64R3 | same |
| SIDREG | `SidRegisters` | K64R1, K64R2, K64R3 | 64 only |
| SIXTY | `JIFFY_TIMER_COUNT` | K64R1, K64R2, K64R3 | same |
| SIXTYP | `JIFFY_TIMER_COUNT_PAL` | K64R2, K64R3 | 64 only |
| SNSW1 | `Tape::SyncFound` | K64R1, K64R2, K64R3 | same |
| SPERR | `STATUS_SECOND_PASS_ERROR` | K64R1, K64R2, K64R3 | same |
| STAH | `Tape::LoadAddressHigh` | K64R1, K64R2, K64R3 | same |
| STAL | `Tape::LoadAddress` | K64R1, K64R2, K64R3 | same |
| STATUS | `IoStatus` | K64R1, K64R2, K64R3 | same |
| STKEY | `StopKeyRow` | K64R1, K64R2, K64R3 | same |
| STUPID | `Tape::TimeoutPending` | K64R1, K64R2, K64R3 | 64 only |
| SVXT | `Tape::TimingAdjust` | K64R1, K64R2, K64R3 | same |
| SYNO | `Tape::BlockSync` | K64R1, K64R2, K64R3 | same |
| T1 | `Temporary1` | K64R1, K64R2, K64R3 | same |
| T2 | `Tape::Temporary2` | K64R1, K64R2, K64R3 | same |
| TAPE1 | `TapeBuffer` | K64R1, K64R2, K64R3 | same |
| TBLX | `Editor::Row` | K64R1, K64R2, K64R3 | same |
| TBUFFR | `TapeBufferArea` | K64R1, K64R2, K64R3 | same |
| TEMP | `Tape::Temporary` | K64R1, K64R2, K64R3 | same |
| TIME | `JiffyClock` | K64R1, K64R2, K64R3 | same |
| TIMOUT | `Serial::TimeoutFlag` | K64R1, K64R2, K64R3 | same |
| TIMRB | `CIA_TIMER_ONE_SHOT_START` | K64R1, K64R2, K64R3 | 64 only |
| TMP0 | `Startup::Pointer` | K64R1, K64R2, K64R3 | same |
| TMP2 | `Startup::Temporary` | K64R1, K64R2, K64R3 | same |
| USER | `Editor::ColourLine` | K64R1, K64R2, K64R3 | same |
| VERCK | `VerifyFlag` | K64R1, K64R2, K64R3 | same |
| VICCOL | `ColourMemory` | K64R1, K64R2, K64R3 | same |
| VICREG | `VicRegisters` | K64R1, K64R2, K64R3 | same |
| VICSCN | `ScreenMemory` | K64R1, K64R2, K64R3 | same |
| WHITE | `COLOUR_WHITE` | K64R1, K64R2, K64R3 | same |
| XMAX | `KeyboardBufferSize` | K64R1, K64R2, K64R3 | same |
| XSAV | `SavedX` | K64R1, K64R2, K64R3 | same |

## Kernal.PatchArea.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| BAUDOP | `Rs232::PalBaudRates` | K64R2, K64R3 | 64 only |
| CPATCH | `Editor::ClearCharacterColour` | K64R2, K64R3 | 64 only |
| FPAT00 | `Tape::WaitForKeyOrTimeout::Wait` | K64R2, K64R3 | 64 only |
| FPAT01 | `Tape::WaitForKeyOrTimeout::Done` | K64R2, K64R3 | 64 only |
| FPATCH | `Tape::WaitForKeyOrTimeout` | K64R2, K64R3 | 64 only |
| PRTYP | `Rs232::BeginByte` | K64R3 | 64 only |

## Kernal.Editor.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| BACK | `Editor::CheckRowBack::Back` | K64R1, K64R2, K64R3 | same |
| BAK1UP | `ScreenOut::Delete` | K64R1, K64R2, K64R3 | same |
| BAKBAK | `ScreenOut::LeftToPreviousRow` | K64R1, K64R2, K64R3 | same |
| BK1 | `ScreenOut::PointColours` | K64R1, K64R2, K64R3 | 64 only |
| BK15 | `ScreenOut::CloseUp` | K64R1, K64R2, K64R3 | same |
| BK2 | `ScreenOut::BlankLast` | K64R1, K64R2, K64R3 | same |
| BKLN | `Editor::BackUpRow` | K64R1, K64R2, K64R3 | same |
| BKLN1 | `Editor::BackUpRow::Previous` | K64R1, K64R2, K64R3 | same |
| BMT1 | `Editor::InsertLine::FindLastRow` | K64R1, K64R2, K64R3 | same |
| BMT2 | `Editor::InsertLine::LastRowFound` | K64R1, K64R2, K64R3 | 64 only |
| CHK1A | `Editor::CheckColour::Next` | K64R1, K64R2, K64R3 | same |
| CHK1B | `Editor::CheckColour::Found` | K64R1, K64R2, K64R3 | same |
| CHKBAK | `Editor::CheckRowBack` | K64R1, K64R2, K64R3 | same |
| CHKCOL | `Editor::CheckColour` | K64R1, K64R2, K64R3 | same |
| CHKDWN | `Editor::CheckRowForward` | K64R1, K64R2, K64R3 | same |
| CHKLUP | `Editor::CheckRowBack::Next` | K64R1, K64R2, K64R3 | same |
| CINT | `Editor::Initialize` | K64R1, K64R2, K64R3 | same |
| CKIT | `Editor::ScanKeyboard::NextKey` | K64R1, K64R2, K64R3 | same |
| CKIT1 | `Editor::ScanKeyboard::Shifts` | K64R1, K64R2, K64R3 | same |
| CKIT2 | `Editor::ScanKeyboard::StoreKey` | K64R1, K64R2, K64R3 | same |
| CKIT3 | `Editor::ScanKeyboard::BufferKey` | K64R1, K64R2, K64R3 | 64 only |
| CKUT | `Editor::ScanKeyboard::RowDone` | K64R1, K64R2, K64R3 | same |
| CLEAR1 | `Editor::ClearScreen::NextRow` | K64R1, K64R2, K64R3 | same |
| CLP1 | `Editor::Input::Return` | K64R1, K64R2, K64R3 | same |
| CLP2 | `Editor::Input::LineDone` | K64R1, K64R2, K64R3 | same |
| CLP21 | `Editor::Input::EndOfLine` | K64R1, K64R2, K64R3 | same |
| CLP2A | `Editor::Input::EchoReturn` | K64R1, K64R2, K64R3 | same |
| CLP5 | `Editor::Input::FindLineEnd` | K64R1, K64R2, K64R3 | same |
| CLP6 | `Editor::Input::LineEndFound` | K64R1, K64R2, K64R3 | same |
| CLP7 | `Editor::Input::NotPi` | K64R1, K64R2, K64R3 | same |
| CLR10 | `Editor::ClearRow::Next` | K64R1, K64R2, K64R3 | same |
| CLRLN | `Editor::ClearRow` | K64R1, K64R2, K64R3 | same |
| CLSR | `Editor::ClearScreen` | K64R1, K64R2, K64R3 | same |
| CNC3 | `ScreenOut::Quoted` | K64R1, K64R2, K64R3 | 64 only |
| CNC3X | `ScreenOut::NoInserts` | K64R1, K64R2, K64R3 | same |
| COLR1 | `ScreenOut::Colour` | K64R1, K64R2, K64R3 | same |
| COLTAB | `Editor::ColourCodes` | K64R1, K64R2, K64R3 | same |
| CONTRL | `Editor::ControlKeys` | K64R1, K64R2, K64R3 | same |
| CURS10 | `ScreenOut::DownColumn` | K64R1, K64R2, K64R3 | same |
| DNLINE | `Editor::CheckRowForward::Down` | K64R1, K64R2, K64R3 | same |
| DSPP | `Editor::Display` | K64R1, K64R2, K64R3 | same |
| DSPP2 | `Editor::Display::AtCursor` | K64R1, K64R2, K64R3 | same |
| DWNBYE | `Editor::CheckRowForward::Done` | K64R1, K64R2, K64R3 | same |
| DWNCHK | `Editor::CheckRowForward::Next` | K64R1, K64R2, K64R3 | same |
| FINDST | `Editor::AdvanceCursor::FindLineStart` | K64R1, K64R2, K64R3 | same |
| FINPUT | `Editor::FindInputRow` | K64R3 | 64 only |
| FINPUX | `Editor::FindInputRow::Done` | K64R3 | 64 only |
| FINX | `Editor::AdvanceCursor::LineStartFound` | K64R1, K64R2, K64R3 | same |
| FNDEND | `Editor::PlaceCursor::FindLineEnd` | K64R1, K64R2, K64R3 | same |
| FNDSTR | `Editor::PlaceCursor::FindLineStart` | K64R1, K64R2, K64R3 | same |
| GOTDWN | `ScreenOut::DownToNextLine` | K64R1, K64R2, K64R3 | same |
| INITV | `Editor::InitializeVic` | K64R1, K64R2, K64R3 | same |
| INS1 | `ScreenOut::OpenGap` | K64R1, K64R2, K64R3 | same |
| INS2 | `ScreenOut::MoveRight` | K64R1, K64R2, K64R3 | same |
| INS3 | `ScreenOut::InsertRow` | K64R1, K64R2, K64R3 | same |
| INSEXT | `ScreenOut::InsertDone` | K64R1, K64R2, K64R3 | same |
| IOBASE | `Editor::IoBase` | K64R1, K64R2, K64R3 | VIC-20: `KernalIoBase` |
| JPL2 | `ScreenOut::ShiftedDone` | K64R1, K64R2, K64R3 | same |
| JPL3 | `ScreenOut::DownDone` | K64R1, K64R2, K64R3 | same |
| JPL4 | `ScreenOut::SetColumn` | K64R1, K64R2, K64R3 | same |
| JPL5 | `Editor::CarriageReturn::Done` | K64R1, K64R2, K64R3 | 64 only |
| KEEPIT | `ScreenOut::Shifted` | K64R1, K64R2, K64R3 | 64 only |
| KEY | `Interrupts::Jiffy` | K64R1, K64R2, K64R3 | same |
| KEY3 | `Interrupts::Jiffy::PlayDown` | K64R1, K64R2, K64R3 | same |
| KEY4 | `Interrupts::Jiffy::Cassette` | K64R1, K64R2, K64R3 | same |
| KEY5 | `Interrupts::Jiffy::Blink` | K64R1, K64R2, K64R3 | same |
| KEYCOD | `Editor::KeyTables` | K64R1, K64R2, K64R3 | same |
| KEYLG2 | `Editor::SelectKeyTable::NotCaseSwitch` | K64R1, K64R2, K64R3 | same |
| KL2 | `Interrupts::Jiffy::Scan` | K64R1, K64R2, K64R3 | same |
| KL24 | `Interrupts::Jiffy::SetMotor` | K64R1, K64R2, K64R3 | same |
| KPREND | `Interrupts::Jiffy::Return` | K64R1, K64R2, K64R3 | 64 only |
| LDTB2 | `Editor::RowStarts` | K64R1, K64R2, K64R3 | same |
| LEXIT | `Editor::CaseCodes::StoreLock` | K64R1, K64R2, K64R3 | 64 only |
| LOCK | `Editor::CaseCodes::Lock` | K64R1, K64R2, K64R3 | same |
| LOOP2 | `Editor::ShowCharacter::Finish` | K64R1, K64R2, K64R3 | same |
| LOOP3 | `Editor::Input::WaitForKey` | K64R1, K64R2, K64R3 | same |
| LOOP4 | `Editor::Input` | K64R1, K64R2, K64R3 | same |
| LOOP5 | `Editor::Input::NextCharacter` | K64R1, K64R2, K64R3 | same |
| LOP2 | `Editor::ShowCharacter::RestoreRegisters` | K64R1, K64R2, K64R3 | same |
| LOP5 | `Editor::Input::ReadScreen` | K64R1, K64R2, K64R3 | same |
| LOP51 | `Editor::Input::Convert` | K64R1, K64R2, K64R3 | 64 only |
| LOP52 | `Editor::Input::CheckGraphic` | K64R1, K64R2, K64R3 | same |
| LOP53 | `Editor::Input::Converted` | K64R1, K64R2, K64R3 | same |
| LOP54 | `Editor::Input::CheckShift` | K64R1, K64R2, K64R3 | same |
| LOWER | `Editor::CaseCodes` | K64R1, K64R2, K64R3 | same |
| LP1 | `Editor::TakeKey::Shift` | K64R1, K64R2, K64R3 | same |
| LP2 | `Editor::TakeKey` | K64R1, K64R2, K64R3 | same |
| LP21 | `Editor::Input::CursorRestored` | K64R1, K64R2, K64R3 | same |
| LP22 | `Editor::Input::NotRun` | K64R1, K64R2, K64R3 | same |
| LP23 | `Editor::Input::TypeRun` | K64R1, K64R2, K64R3 | same |
| LPS1 | `Editor::ClearScreen::NextLink` | K64R1, K64R2, K64R3 | same |
| LPS2 | `Editor::ClearScreen::SamePage` | K64R1, K64R2, K64R3 | same |
| MLP4 | `Editor::ScrollUp::Delay` | K64R1, K64R2, K64R3 | same |
| MLP42 | `Editor::ScrollUp::Done` | K64R1, K64R2, K64R3 | same |
| MODE1 | `Editor::UnshiftedKeys` | K64R1, K64R2, K64R3 | same |
| MODE2 | `Editor::ShiftedKeys` | K64R1, K64R2, K64R3 | same |
| MODE3 | `Editor::CommodoreKeys` | K64R1, K64R2, K64R3 | same |
| NC1 | `ScreenOut::NotReverseOn` | K64R1, K64R2, K64R3 | same |
| NC2 | `ScreenOut::NotHome` | K64R1, K64R2, K64R3 | same |
| NC3 | `Editor::ShowCharacter::Reversed` | K64R1, K64R2, K64R3 | same |
| NC3W | `ScreenOut::NotQuoted` | K64R1, K64R2, K64R3 | same |
| NCTRL | `Editor::SelectKeyTable::NotControl` | K64R1, K64R2, K64R3 | same |
| NCX2 | `ScreenOut::NotRight` | K64R1, K64R2, K64R3 | same |
| NCZ2 | `ScreenOut::RightDone` | K64R1, K64R2, K64R3 | same |
| NEWLIN | `Editor::InsertLine` | K64R1, K64R2, K64R3 | same |
| NEWLX | `Editor::InsertLine::ScrollDown` | K64R1, K64R2, K64R3 | same |
| NJT1 | `ScreenOut::NotReturn` | K64R1, K64R2, K64R3 | same |
| NJT8 | `ScreenOut::ToScreenCode` | K64R1, K64R2, K64R3 | same |
| NJT9 | `ScreenOut::Show` | K64R1, K64R2, K64R3 | same |
| NOTKAT | `Editor::SelectKeyTable::NotControl` | K64R1, K64R2, K64R3 | 64 only |
| NOTONE | `Editor::Input::SaveScreenCode` | K64R1, K64R2, K64R3 | 64 only |
| NTCN | `ScreenOut::Control` | K64R1, K64R2, K64R3 | same |
| NTCN1 | `ScreenOut::NotDelete` | K64R1, K64R2, K64R3 | same |
| NVS | `Editor::ShowCharacter::UseInsert` | K64R1, K64R2, K64R3 | same |
| NVS1 | `Editor::ShowCharacter::Show` | K64R1, K64R2, K64R3 | same |
| NXLN | `Editor::NextLine` | K64R1, K64R2, K64R3 | same |
| NXLN1 | `Editor::NextLine::CheckRow` | K64R1, K64R2, K64R3 | same |
| NXLN2 | `Editor::NextLine::NextRow` | K64R1, K64R2, K64R3 | same |
| NXT1 | `Editor::CarriageReturn` | K64R1, K64R2, K64R3 | same |
| NXT2 | `ScreenOut::NotUp` | K64R1, K64R2, K64R3 | same |
| NXT3 | `Editor::ShowCharacter::Unshifted` | K64R1, K64R2, K64R3 | same |
| NXT33 | `Editor::ShowCharacter` | K64R1, K64R2, K64R3 | same |
| NXT6 | `ScreenOut::NotReverseOff` | K64R1, K64R2, K64R3 | same |
| NXT61 | `ScreenOut::NotLeft` | K64R1, K64R2, K64R3 | same |
| NXTD | `Editor::Home` | K64R1, K64R2, K64R3 | same |
| NXTX | `ScreenOut::Shifted` | K64R1, K64R2, K64R3 | same |
| NXTX1 | `ScreenOut::NotPi` | K64R1, K64R2, K64R3 | same |
| NXTXA | `ScreenOut::NotPi` | K64R1, K64R2, K64R3 | 64 only |
| OUTHRE | `Editor::CaseCodes::Done` | K64R1, K64R2, K64R3 | same |
| PANIC | `Editor::ResetDevices` | K64R1, K64R2, K64R3 | same |
| PLOT | `Editor::Plot` | K64R1, K64R2, K64R3 | VIC-20: `KernalPlot` |
| PLOT10 | `Editor::Plot::Read` | K64R1, K64R2, K64R3 | same |
| PRT | `ScreenOut` | K64R1, K64R2, K64R3 | same |
| PULIND | `Editor::ScrollUp::RestorePointers` | K64R1, K64R2, K64R3 | 64 only |
| PUTQUE | `Editor::ScanKeyboard::PutInBuffer` | K64R1, K64R2, K64R3 | 64 only |
| PX4 | `Editor::InitializeVic::Next` | K64R1, K64R2, K64R3 | same |
| QTSWC | `Editor::ToggleQuote` | K64R1, K64R2, K64R3 | same |
| QTSWL | `Editor::ToggleQuote::Done` | K64R1, K64R2, K64R3 | same |
| REKEY | `Editor::ScanKeyboard::Decode` | K64R1, K64R2, K64R3 | same |
| REPDO | `Interrupts::Jiffy::SetCountdown` | K64R1, K64R2, K64R3 | 64 only |
| RPT10 | `Editor::ScanKeyboard::SameKey` | K64R1, K64R2, K64R3 | same |
| RPT20 | `Editor::ScanKeyboard::Repeat` | K64R1, K64R2, K64R3 | same |
| RPT40 | `Editor::ScanKeyboard::CountInterval` | K64R1, K64R2, K64R3 | same |
| RUNTB | `Editor::RunKeyText` | K64R1, K64R2, K64R3 | same |
| SCCL | `ScreenOut::ShiftedColour` | K64R1, K64R2, K64R3 | same |
| SCD10 | `Editor::InsertLine::NextRow` | K64R1, K64R2, K64R3 | same |
| SCD20 | `Editor::CopyRow::Next` | K64R1, K64R2, K64R3 | same |
| SCN20 | `Editor::ScanKeyboard::NextColumn` | K64R1, K64R2, K64R3 | same |
| SCN22 | `Editor::ScanKeyboard::ReadRows` | K64R1, K64R2, K64R3 | 64 only |
| SCN30 | `Editor::ScanKeyboard::NextRow` | K64R1, K64R2, K64R3 | same |
| SCNKEY | `Editor::ScanKeyboard` | K64R1, K64R2, K64R3 | VIC-20: `KernalScanKeyboard` |
| SCNOUT | `Editor::ScanKeyboard::ToStoreKey` | K64R1, K64R2, K64R3 | same |
| SCNRTS | `Editor::ScanKeyboard::Done` | K64R1, K64R2, K64R3 | same |
| SCOLOR | `Editor::SetColourPointer` | K64R1, K64R2, K64R3 | same |
| SCR10 | `Editor::ScrollUp::NextRow` | K64R1, K64R2, K64R3 | same |
| SCR40 | `Editor::InsertLine::ClearOpenedRow` | K64R1, K64R2, K64R3 | same |
| SCR41 | `Editor::ScrollUp::ClearBottom` | K64R1, K64R2, K64R3 | same |
| SCRD19 | `Editor::InsertLine::StoreLink` | K64R1, K64R2, K64R3 | same |
| SCRD21 | `Editor::InsertLine::NextLink` | K64R1, K64R2, K64R3 | same |
| SCRD22 | `Editor::InsertLine::Done` | K64R1, K64R2, K64R3 | same |
| SCRL3 | `Editor::ScrollUp::StoreLink` | K64R1, K64R2, K64R3 | same |
| SCRL5 | `Editor::ScrollUp::NextLink` | K64R1, K64R2, K64R3 | same |
| SCRLIN | `Editor::CopyRow` | K64R1, K64R2, K64R3 | same |
| SCRO0 | `Editor::ScrollUp::Again` | K64R1, K64R2, K64R3 | same |
| SCROL | `Editor::ScrollUp` | K64R1, K64R2, K64R3 | same |
| SCRORG | `Editor::ScreenSize` | K64R1, K64R2, K64R3 | same |
| SETPNT | `Editor::SetLinePointer` | K64R1, K64R2, K64R3 | same |
| SHFLOG | `Editor::SelectKeyTable` | K64R1, K64R2, K64R3 | same |
| SHFOUT | `Editor::SelectKeyTable::Done` | K64R1, K64R2, K64R3 | same |
| SPCK2 | `Editor::ScanKeyboard::KeyFound` | K64R1, K64R2, K64R3 | same |
| STDONE | `Editor::PlaceCursor::Done` | K64R1, K64R2, K64R3 | same |
| STOK | `Editor::PlaceCursor::LineStartFound` | K64R1, K64R2, K64R3 | same |
| STUPT | `Editor::PlaceCursor` | K64R1, K64R2, K64R3 | same |
| SWITCH | `Editor::SelectKeyTable::SwitchCase` | K64R1, K64R2, K64R3 | 64 only |
| TOFROM | `Editor::ColourPointers` | K64R1, K64R2, K64R3 | same |
| TVIC | `Editor::VicSetup` | K64R1, K64R2, K64R3 | same |
| UHUH | `ScreenOut::ShiftedControl` | K64R1, K64R2, K64R3 | same |
| ULSET | `Editor::CaseCodes::SetCharacterSet` | K64R1, K64R2, K64R3 | 64 only |
| UNLOCK | `Editor::CaseCodes::Unlock` | K64R1, K64R2, K64R3 | same |
| UP2 | `ScreenOut::NotInsertMode` | K64R1, K64R2, K64R3 | same |
| UP5 | `ScreenOut::ShiftedNotReturn` | K64R1, K64R2, K64R3 | same |
| UP6 | `ScreenOut::ShowShifted` | K64R1, K64R2, K64R3 | same |
| UP9 | `ScreenOut::NotInsert` | K64R1, K64R2, K64R3 | same |
| UPALIN | `ScreenOut::UpToPreviousLine` | K64R1, K64R2, K64R3 | same |
| UPPER | `Editor::CaseCodes::Shifted` | K64R1, K64R2, K64R3 | same |
| VPAN | `Editor::ResetScreen` | K64R1, K64R2, K64R3 | same |
| WLGRTS | `Editor::AdvanceCursor::Done` | K64R1, K64R2, K64R3 | same |
| WLOG10 | `Editor::AdvanceCursor::LineFull` | K64R1, K64R2, K64R3 | same |
| WLOG20 | `Editor::AdvanceCursor::GrowLine` | K64R1, K64R2, K64R3 | same |
| WLOG30 | `Editor::AdvanceCursor::JoinRow` | K64R1, K64R2, K64R3 | same |
| WLOGIC | `Editor::AdvanceCursor` | K64R1, K64R2, K64R3 | same |

## Kernal.Serial.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| ACP00 | `Serial::ReceiveByte::WaitForClock` | K64R1, K64R2, K64R3 | same |
| ACP00A | `Serial::ReceiveByte::WaitForTalker` | K64R1, K64R2, K64R3 | same |
| ACP00B | `Serial::ReceiveByte::TimedOut` | K64R1, K64R2, K64R3 | same |
| ACP00C | `Serial::ReceiveByte::Eoi` | K64R1, K64R2, K64R3 | same |
| ACP01 | `Serial::ReceiveByte::ReadBits` | K64R1, K64R2, K64R3 | same |
| ACP03 | `Serial::ReceiveByte::WaitClockHigh` | K64R1, K64R2, K64R3 | same |
| ACP03A | `Serial::ReceiveByte::WaitClockLow` | K64R1, K64R2, K64R3 | same |
| ACP04 | `Serial::ReceiveByte::Done` | K64R1, K64R2, K64R3 | same |
| ACPTR | `Serial::ReceiveByte` | K64R1, K64R2, K64R3 | VIC-20: `KernalReceiveByte` |
| CI2 | `Serial::SendByte::SendPrevious` | K64R1, K64R2, K64R3 | same |
| CI4 | `Serial::SendByte::Buffer` | K64R1, K64R2, K64R3 | same |
| CIOUT | `Serial::SendByte` | K64R1, K64R2, K64R3 | VIC-20: `KernalSendByte` |
| CLKHI | `Serial::ReleaseClock` | K64R1, K64R2, K64R3 | same |
| CLKLO | `Serial::PullClock` | K64R1, K64R2, K64R3 | same |
| CSBERR | `Serial::BusError::SetStatus` | K64R1, K64R2, K64R3 | same |
| DATAHI | `Serial::ReleaseData` | K64R1, K64R2, K64R3 | same |
| DATALO | `Serial::PullData` | K64R1, K64R2, K64R3 | same |
| DEBPIA | `Serial::ReadLines` | K64R1, K64R2, K64R3 | same |
| DLABYE | `Serial::ReleaseLines` | K64R1, K64R2, K64R3 | same |
| DLAD00 | `Serial::ReleaseLines::Delay` | K64R1, K64R2, K64R3 | same |
| DLADLH | `Serial::ReleaseLines::ClockAndData` | K64R1, K64R2, K64R3 | same |
| EOIACP | `Serial::ReceiveByte::StartTimer` | K64R1, K64R2, K64R3 | same |
| FRMERR | `Serial::BusError::Timeout` | K64R1, K64R2, K64R3 | same |
| ISOUR | `Serial::SendBufferedByte` | K64R1, K64R2, K64R3 | same |
| ISOURA | `Serial::SendCommandByte` | K64R1, K64R2, K64R3 | same |
| ISR01 | `Serial::SendBufferedByte::NextBit` | K64R1, K64R2, K64R3 | same |
| ISR02 | `Serial::SendBufferedByte::EoiReleased` | K64R1, K64R2, K64R3 | same |
| ISR03 | `Serial::SendBufferedByte::EoiAcknowledged` | K64R1, K64R2, K64R3 | same |
| ISR04 | `Serial::SendBufferedByte::WaitAccepted` | K64R1, K64R2, K64R3 | same |
| ISRCLK | `Serial::SendBufferedByte::ClockBit` | K64R1, K64R2, K64R3 | same |
| ISRHI | `Serial::SendBufferedByte::BitOne` | K64R1, K64R2, K64R3 | same |
| LIST1 | `Serial::Listen::SendCommand` | K64R1, K64R2, K64R3 | same |
| LIST2 | `Serial::Listen::NoneWaiting` | K64R1, K64R2, K64R3 | same |
| LIST5 | `Serial::Listen::PullAtn` | K64R1, K64R2, K64R3 | same |
| LISTN | `Serial::Listen` | K64R1, K64R2, K64R3 | same |
| NODEV | `Serial::BusError` | K64R1, K64R2, K64R3 | same |
| NOEOI | `Serial::SendBufferedByte::WaitReady` | K64R1, K64R2, K64R3 | same |
| SCATN | `Serial::ReleaseAtn` | K64R1, K64R2, K64R3 | same |
| SECND | `Serial::SendSecondary` | K64R1, K64R2, K64R3 | same |
| TALK | `Serial::Talk` | K64R1, K64R2, K64R3 | VIC-20: `KernalTalk` |
| TKATN | `Serial::TurnAround` | K64R1, K64R2, K64R3 | same |
| TKATN1 | `Serial::TurnAround::WaitForTalker` | K64R1, K64R2, K64R3 | same |
| TKSA | `Serial::SendTalkSecondary` | K64R1, K64R2, K64R3 | VIC-20: `KernalSendTalkSecondary` |
| UNLSN | `Serial::Unlisten` | K64R1, K64R2, K64R3 | VIC-20: `KernalUnlisten` |
| UNTLK | `Serial::Untalk` | K64R1, K64R2, K64R3 | VIC-20: `KernalUntalk` |
| W1MS | `Serial::WaitOneMillisecond` | K64R1, K64R2, K64R3 | same |
| W1MS1 | `Serial::WaitOneMillisecond::Wait` | K64R1, K64R2, K64R3 | same |

## Kernal.Rs232.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| BIT010 | `Rs232::CountWordBits::NotSeven` | K64R1, K64R2, K64R3 | same |
| BIT020 | `Rs232::CountWordBits::Done` | K64R1, K64R2, K64R3 | same |
| BITCNT | `Rs232::CountWordBits` | K64R1, K64R2, K64R3 | same |
| BREAKE | `Rs232::ReceiveBit::Break` | K64R1, K64R2, K64R3 | same |
| BSI010 | `Rs232::CharacterIn::Empty` | K64R1, K64R2, K64R3 | same |
| BSI232 | `Rs232::CharacterIn` | K64R1, K64R2, K64R3 | same |
| BSO100 | `Rs232::CharacterOut::StartSending` | K64R1, K64R2, K64R3 | 64 only |
| BSO110 | `Rs232::CharacterOut::StartSender` | K64R1, K64R2, K64R3 | same |
| BSO120 | `Rs232::CharacterOut::Done` | K64R1, K64R2, K64R3 | 64 only |
| BSO232 | `Rs232::CharacterOut` | K64R1, K64R2, K64R3 | same |
| BSOBAD | `Rs232::WaitForRoom` | K64R1, K64R2, K64R3 | 64 only |
| CKDSRX | `Rs232::SelectOutput::DsrError` | K64R1, K64R2, K64R3 | same |
| CKI010 | `Rs232::SelectInput::WaitOutputDone` | K64R1, K64R2, K64R3 | same |
| CKI020 | `Rs232::SelectInput::WaitCarrier` | K64R1, K64R2, K64R3 | same |
| CKI080 | `Rs232::SelectInput::EnableStartBit` | K64R1, K64R2, K64R3 | same |
| CKI100 | `Rs232::SelectInput::FullDuplex` | K64R1, K64R2, K64R3 | same |
| CKI110 | `Rs232::SelectInput::Done` | K64R1, K64R2, K64R3 | 64 only |
| CKI232 | `Rs232::SelectInput` | K64R1, K64R2, K64R3 | same |
| CKO020 | `Rs232::SelectOutput::WaitInputDone` | K64R1, K64R2, K64R3 | same |
| CKO030 | `Rs232::SelectOutput::WaitClearToSendOff` | K64R1, K64R2, K64R3 | same |
| CKO040 | `Rs232::SelectOutput::WaitClearToSend` | K64R1, K64R2, K64R3 | same |
| CKO100 | `Rs232::SelectOutput::Done` | K64R1, K64R2, K64R3 | same |
| CKO232 | `Rs232::SelectOutput` | K64R1, K64R2, K64R3 | same |
| CTSERR | `Rs232::SendError::ClearToSendLost` | K64R1, K64R2, K64R3 | same |
| DSRERR | `Rs232::SendError` | K64R1, K64R2, K64R3 | same |
| ERR232 | `Rs232::ReceiveBit::RecordError` | K64R1, K64R2, K64R3 | 64 only |
| FRAMEE | `Rs232::ReceiveBit::FrameError` | K64R1, K64R2, K64R3 | same |
| OENABL | `Rs232::SwitchInterrupts` | K64R1, K64R2, K64R3 | 64 only |
| RECERR | `Rs232::ReceiveBit::Overrun` | K64R1, K64R2, K64R3 | same |
| RSODNE | `Rs232::SendError::StopSending` | K64R1, K64R2, K64R3 | same |
| RSP232 | `Rs232::Pause` | K64R1, K64R2, K64R3 | same |
| RSPEXT | `Rs232::SendNextBit::StopBits` | K64R1, K64R2, K64R3 | same |
| RSPNO | `Rs232::SendNextBit::NoParity` | K64R1, K64R2, K64R3 | same |
| RSPOFF | `Rs232::Pause::WaitDone` | K64R1, K64R2, K64R3 | same |
| RSPOK | `Rs232::Pause::Done` | K64R1, K64R2, K64R3 | same |
| RSR018 | `Rs232::ReceiveBit::NoParity` | K64R1, K64R2, K64R3 | same |
| RSR020 | `Rs232::ReceiveBit::StopBit` | K64R1, K64R2, K64R3 | same |
| RSR030 | `Rs232::ReceiveBit::StoreByte` | K64R1, K64R2, K64R3 | same |
| RSR031 | `Rs232::ReceiveBit::Align` | K64R1, K64R2, K64R3 | same |
| RSR032 | `Rs232::ReceiveBit::Store` | K64R1, K64R2, K64R3 | same |
| RSR050 | `Rs232::ReceiveBit::Even` | K64R1, K64R2, K64R3 | same |
| RSR060 | `Rs232::ReceiveBit::CheckStop` | K64R1, K64R2, K64R3 | same |
| RSRABL | `Rs232::ReceiveBit::Rearm` | K64R1, K64R2, K64R3 | same |
| RSRCVR | `Rs232::ReceiveBit` | K64R1, K64R2, K64R3 | same |
| RSREXT | `Rs232::ReceiveBit::Return` | K64R1, K64R2, K64R3 | same |
| RSRSXT | `Rs232::ReceiveBit::StopSampling` | K64R1, K64R2, K64R3 | 64 only |
| RSRTRT | `Rs232::ReceiveBit::StartBit` | K64R1, K64R2, K64R3 | same |
| RST005 | `Rs232::SendNextBit::Parity` | K64R1, K64R2, K64R3 | same |
| RST010 | `Rs232::SendNextBit::ParityBit` | K64R1, K64R2, K64R3 | same |
| RST030 | `Rs232::SendNextBit::Even` | K64R1, K64R2, K64R3 | same |
| RST040 | `Rs232::SendNextBit::Fixed` | K64R1, K64R2, K64R3 | same |
| RST050 | `Rs232::SendNextBit::StopBit` | K64R1, K64R2, K64R3 | same |
| RST060 | `Rs232::StartByte::NoHandshake` | K64R1, K64R2, K64R3 | same |
| RST070 | `Rs232::StartByte::SetCount` | K64R1, K64R2, K64R3 | 64 only |
| RST080 | `Rs232::StartByte::NextByte` | K64R1, K64R2, K64R3 | 64 only |
| RSTBGN | `Rs232::StartByte` | K64R1, K64R2, K64R3 | same |
| RSTEXT | `Rs232::SendNextBit::SetBit` | K64R1, K64R2, K64R3 | same |
| RSTRAB | `Rs232::SendNextBit` | K64R1, K64R2, K64R3 | same |
| RSWEXT | `Rs232::SendNextBit::Flip` | K64R1, K64R2, K64R3 | same |

## Kernal.Channels.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| BN10 | `Channels::CharacterIn::NotKeyboard` | K64R1, K64R2, K64R3 | same |
| BN20 | `Channels::CharacterIn::NotScreen` | K64R1, K64R2, K64R3 | same |
| BN30 | `Channels::CharacterIn::FromSerial` | K64R1, K64R2, K64R3 | same |
| BN31 | `Channels::CharacterIn::EndOfInput` | K64R1, K64R2, K64R3 | VIC-20: `Channels::CharacterIn::Done` |
| BN32 | `Channels::CharacterIn::Done` | K64R1, K64R2, K64R3 | VIC-20: `Channels::CharacterIn::Return` |
| BN33 | `Channels::CharacterIn::Return` | K64R1, K64R2, K64R3 | 64 only |
| BN35 | `Channels::CharacterIn::ReceiveByte` | K64R1, K64R2, K64R3 | same |
| BN50 | `Channels::CharacterIn::FromRs232` | K64R1, K64R2, K64R3 | same |
| BO10 | `Channels::CharacterOut::NotScreen` | K64R1, K64R2, K64R3 | same |
| BO20 | `Channels::CharacterOut::NotSerial` | K64R1, K64R2, K64R3 | same |
| BO50 | `Channels::CharacterOut::ToRs232` | K64R1, K64R2, K64R3 | same |
| BREAK | `Channels::Save::Break` | K64R1, K64R2, K64R3 | same |
| CASOUT | `Channels::CharacterOut::ToTape` | K64R1, K64R2, K64R3 | same |
| CK10 | `Channels::SelectOutput::NotKeyboard` | K64R1, K64R2, K64R3 | same |
| CK15 | `Channels::SelectOutput::OnTape` | K64R1, K64R2, K64R3 | same |
| CK20 | `Channels::SelectOutput::NotOutputFile` | K64R1, K64R2, K64R3 | same |
| CK30 | `Channels::SelectOutput::SetDevice` | K64R1, K64R2, K64R3 | same |
| CK40 | `Channels::SelectOutput::SerialDevice` | K64R1, K64R2, K64R3 | same |
| CK5 | `Channels::SelectOutput::Found` | K64R1, K64R2, K64R3 | same |
| CK50 | `Channels::SelectOutput::SendSecondary` | K64R1, K64R2, K64R3 | same |
| CK60 | `Channels::SelectOutput::CheckPresent` | K64R1, K64R2, K64R3 | same |
| CLALL2 | `Channels::ResetChannels::Defaults` | K64R1, K64R2, K64R3 | same |
| CLN232 | `Rs232::ResetPort` | K64R1, K64R2, K64R3 | 64 only |
| CLS010 | `Channels::Close::InputFreed` | K64R1, K64R2, K64R3 | same |
| CLS020 | `Channels::Close::Deallocate` | K64R1, K64R2, K64R3 | same |
| CLSEI | `Channels::CloseSerialFile` | K64R1, K64R2, K64R3 | same |
| CLSEI2 | `Channels::CloseSerialFile::Done` | K64R1, K64R2, K64R3 | same |
| CUNLSN | `Channels::CloseSerialFile::Unlisten` | K64R1, K64R2, K64R3 | 64 only |
| EREXIT | `Channels::Error::Return` | K64R1, K64R2, K64R3 | same |
| ERROR1 | `Channels::Error::TooManyFiles` | K64R1, K64R2, K64R3 | same |
| ERROR2 | `Channels::Error::FileOpen` | K64R1, K64R2, K64R3 | same |
| ERROR3 | `Channels::Error::FileNotOpen` | K64R1, K64R2, K64R3 | same |
| ERROR4 | `Channels::Error::FileNotFound` | K64R1, K64R2, K64R3 | same |
| ERROR5 | `Channels::Error::DeviceNotPresent` | K64R1, K64R2, K64R3 | same |
| ERROR6 | `Channels::Error::NotInputFile` | K64R1, K64R2, K64R3 | same |
| ERROR7 | `Channels::Error::NotOutputFile` | K64R1, K64R2, K64R3 | same |
| ERROR8 | `Channels::Error::MissingFileName` | K64R1, K64R2, K64R3 | same |
| ERROR9 | `Channels::Error::IllegalDevice` | K64R1, K64R2, K64R3 | same |
| GN10 | `Channels::GetInput::NotKeyboard` | K64R1, K64R2, K64R3 | same |
| GN20 | `Channels::GetInput::Done` | K64R1, K64R2, K64R3 | 64 only |
| GN232 | `Channels::GetInput::FromRs232` | K64R1, K64R2, K64R3 | same |
| JLTLK | `Channels::FindFile::FileInA` | K64R1, K64R2, K64R3 | same |
| JTG10 | `Channels::CharacterIn::FromBuffer` | K64R1, K64R2, K64R3 | same |
| JTG35 | `Channels::CharacterIn::TapeCharacter` | K64R1, K64R2, K64R3 | same |
| JTG36 | `Channels::CharacterIn::TapeError` | K64R1, K64R2, K64R3 | same |
| JTG37 | `Channels::CharacterIn::TapeReturn` | K64R1, K64R2, K64R3 | same |
| JTGET | `Channels::CharacterIn::NextTapeByte` | K64R1, K64R2, K64R3 | same |
| JTP10 | `Channels::CharacterOut::Store` | K64R1, K64R2, K64R3 | same |
| JX050 | `Channels::Close::Found` | K64R1, K64R2, K64R3 | same |
| JX115 | `Channels::Close::OnTape` | K64R1, K64R2, K64R3 | same |
| JX117 | `Channels::Close::LastBlockWritten` | K64R1, K64R2, K64R3 | 64 only |
| JX120 | `Channels::Close::SerialDevice` | K64R1, K64R2, K64R3 | same |
| JX150 | `Channels::Close::RemoveEntry` | K64R1, K64R2, K64R3 | same |
| JX170 | `Channels::Close::Done` | K64R1, K64R2, K64R3 | same |
| JX175 | `Channels::Close::Return` | K64R1, K64R2, K64R3 | 64 only |
| JX310 | `Channels::SelectInput::Found` | K64R1, K64R2, K64R3 | same |
| JX315 | `Channels::SelectInput::OnTape` | K64R1, K64R2, K64R3 | same |
| JX320 | `Channels::SelectInput::SetDevice` | K64R1, K64R2, K64R3 | same |
| JX330 | `Channels::SelectInput::SerialDevice` | K64R1, K64R2, K64R3 | same |
| JX340 | `Channels::SelectInput::SendSecondary` | K64R1, K64R2, K64R3 | same |
| JX350 | `Channels::SelectInput::CheckPresent` | K64R1, K64R2, K64R3 | same |
| JX600 | `Channels::FindFile::Next` | K64R1, K64R2, K64R3 | same |
| JX750 | `Channels::ResetChannels::CheckInput` | K64R1, K64R2, K64R3 | same |
| JXRMV | `Channels::Close::Remove` | K64R1, K64R2, K64R3 | same |
| JZ100 | `Channels::FetchFile` | K64R1, K64R2, K64R3 | same |
| JZ101 | `Channels::FetchFile::Done` | K64R1, K64R2, K64R3 | same |
| LD10 | `Channels::Load::BadDevice` | K64R1, K64R2, K64R3 | same |
| LD100 | `Channels::Load::OnTape` | K64R1, K64R2, K64R3 | same |
| LD102 | `Channels::Load::NotRs232` | K64R1, K64R2, K64R3 | same |
| LD104 | `Channels::Load::Buffer` | K64R1, K64R2, K64R3 | same |
| LD110 | `Channels::PrintSearching::NextCharacter` | K64R1, K64R2, K64R3 | same |
| LD112 | `Channels::Load::Search` | K64R1, K64R2, K64R3 | same |
| LD115 | `Channels::PrintSearching::Done` | K64R1, K64R2, K64R3 | same |
| LD150 | `Channels::Load::AnyHeader` | K64R1, K64R2, K64R3 | same |
| LD170 | `Channels::Load::HeaderFound` | K64R1, K64R2, K64R3 | same |
| LD177 | `Channels::Load::Fixed` | K64R1, K64R2, K64R3 | same |
| LD178 | `Channels::Load::Relocatable` | K64R1, K64R2, K64R3 | same |
| LD179 | `Channels::Load::SetEnd` | K64R1, K64R2, K64R3 | same |
| LD180 | `Channels::Load::Success` | K64R1, K64R2, K64R3 | same |
| LD190 | `Channels::Load::Done` | K64R1, K64R2, K64R3 | same |
| LD20 | `Channels::Load::NotKeyboard` | K64R1, K64R2, K64R3 | same |
| LD25 | `Channels::Load::SerialDevice` | K64R1, K64R2, K64R3 | same |
| LD30 | `Channels::Load::Loading` | K64R1, K64R2, K64R3 | 64 only |
| LD40 | `Channels::Load::NextByte` | K64R1, K64R2, K64R3 | same |
| LD410 | `Channels::PrintLoading::Print` | K64R1, K64R2, K64R3 | same |
| LD45 | `Channels::Load::Receive` | K64R1, K64R2, K64R3 | same |
| LD50 | `Channels::Load::Store` | K64R1, K64R2, K64R3 | same |
| LD60 | `Channels::Load::Advance` | K64R1, K64R2, K64R3 | same |
| LD64 | `Channels::Load::CheckEnd` | K64R1, K64R2, K64R3 | same |
| LD90 | `Channels::Load::NotFound` | K64R1, K64R2, K64R3 | same |
| LOAD | `Channels::LoadThroughVector` | K64R1, K64R2, K64R3 | VIC-20: `KernalLoad` |
| LOADSP | `Channels::LoadToAddress` | K64R1, K64R2, K64R3 | same |
| LODING | `Channels::PrintLoading` | K64R1, K64R2, K64R3 | same |
| LOOKUP | `Channels::FindFile` | K64R1, K64R2, K64R3 | same |
| LUKING | `Channels::PrintSearching` | K64R1, K64R2, K64R3 | same |
| MEMTCF | `Rs232::Open::LowerMemoryTop` | K64R1, K64R2, K64R3 | same |
| MS1 | `Channels::Messages` | K64R1, K64R2, K64R3 | same |
| MS10 | `Channels::LoadingMessage` | K64R1, K64R2, K64R3 | same |
| MS11 | `Channels::SavingMessage` | K64R1, K64R2, K64R3 | same |
| MS17 | `Channels::FoundMessage` | K64R1, K64R2, K64R3 | same |
| MS18 | `Channels::OkMessage` | K64R1, K64R2, K64R3 | same |
| MS21 | `Channels::VerifyingMessage` | K64R1, K64R2, K64R3 | same |
| MS5 | `Channels::SearchingMessage` | K64R1, K64R2, K64R3 | same |
| MS6 | `Channels::ForMessage` | K64R1, K64R2, K64R3 | same |
| MS7 | `Channels::PressPlayMessage` | K64R1, K64R2, K64R3 | same |
| MS8 | `Channels::PressRecordMessage` | K64R1, K64R2, K64R3 | same |
| MSG | `Channels::PrintControlMessage::Always` | K64R1, K64R2, K64R3 | same |
| MSG10 | `Channels::PrintControlMessage::Done` | K64R1, K64R2, K64R3 | same |
| NBASIN | `Channels::CharacterIn` | K64R1, K64R2, K64R3 | same |
| NBSOUT | `Channels::CharacterOut` | K64R1, K64R2, K64R3 | same |
| NCHKIN | `Channels::SelectInput` | K64R1, K64R2, K64R3 | same |
| NCKOUT | `Channels::SelectOutput` | K64R1, K64R2, K64R3 | same |
| NCLALL | `Channels::CloseAll` | K64R1, K64R2, K64R3 | same |
| NCLOSE | `Channels::Close` | K64R1, K64R2, K64R3 | same |
| NCLRCH | `Channels::ResetChannels` | K64R1, K64R2, K64R3 | same |
| NGETIN | `Channels::GetInput` | K64R1, K64R2, K64R3 | same |
| NLOAD | `Channels::Load` | K64R1, K64R2, K64R3 | same |
| NOPEN | `Channels::Open` | K64R1, K64R2, K64R3 | same |
| NSAVE | `Channels::Save` | K64R1, K64R2, K64R3 | same |
| NSTOP | `Channels::TestStopKey` | K64R1, K64R2, K64R3 | same |
| OP100 | `Channels::Open::NotOpen` | K64R1, K64R2, K64R3 | same |
| OP110 | `Channels::Open::AddEntry` | K64R1, K64R2, K64R3 | same |
| OP150 | `Channels::Open::OnTape` | K64R1, K64R2, K64R3 | same |
| OP152 | `Channels::Open::NotRs232` | K64R1, K64R2, K64R3 | same |
| OP155 | `Channels::Open::Buffer` | K64R1, K64R2, K64R3 | same |
| OP160 | `Channels::Open::NotFound` | K64R1, K64R2, K64R3 | same |
| OP170 | `Channels::Open::AnyFile` | K64R1, K64R2, K64R3 | same |
| OP171 | `Channels::Open::SetBuffer` | K64R1, K64R2, K64R3 | same |
| OP172 | `Channels::Open::SetIndex` | K64R1, K64R2, K64R3 | same |
| OP175 | `Channels::Open::Success` | K64R1, K64R2, K64R3 | same |
| OP180 | `Channels::Open::Done` | K64R1, K64R2, K64R3 | same |
| OP200 | `Channels::Open::Write` | K64R1, K64R2, K64R3 | same |
| OP35 | `Channels::OpenSerialFile::SendName` | K64R1, K64R2, K64R3 | same |
| OP40 | `Channels::OpenSerialFile::NextCharacter` | K64R1, K64R2, K64R3 | same |
| OP45 | `Channels::OpenSerialFile::Unlisten` | K64R1, K64R2, K64R3 | same |
| OP98 | `Channels::Open::NotKeyboard` | K64R1, K64R2, K64R3 | same |
| OPENI | `Channels::OpenSerialFile` | K64R1, K64R2, K64R3 | same |
| OPN010 | `Rs232::Open::BaudTime` | K64R1 | same |
| OPN015 | `Rs232::Open::AddLatency` | K64R1 | 64 only |
| OPN020 | `Rs232::Open::CopyParameters` | K64R1, K64R2, K64R3 | same |
| OPN025 | `Rs232::Open::Bits` | K64R1, K64R2, K64R3 | same |
| OPN026 | `Rs232::Open::PalRate` | K64R2, K64R3 | 64 only |
| OPN027 | `Rs232::Open::StoreRate` | K64R2, K64R3 | 64 only |
| OPN028 | `Rs232::Open::BitTime` | K64R2, K64R3 | 64 only |
| OPN030 | `Rs232::Open::CheckDsr` | K64R1, K64R2, K64R3 | 64 only |
| OPN050 | `Rs232::Open::ResetBuffers` | K64R1, K64R2, K64R3 | same |
| OPN055 | `Rs232::Open::TakeInputPage` | K64R1, K64R2, K64R3 | 64 only |
| OPN060 | `Rs232::Open::TakeOutputPage` | K64R1, K64R2, K64R3 | same |
| OPN232 | `Rs232::Open` | K64R1, K64R2, K64R3 | same |
| OUTFN | `Channels::PrintSearching::PrintName` | K64R1, K64R2, K64R3 | same |
| RDTIM | `Clock::Read` | K64R1, K64R2, K64R3 | VIC-20: `KernalReadClock` |
| RSTOA | `Channels::CharacterOut::Success` | K64R1, K64R2, K64R3 | 64 only |
| RSTOR | `Channels::CharacterOut::Restore` | K64R1, K64R2, K64R3 | same |
| RSTOR1 | `Channels::CharacterOut::Done` | K64R1, K64R2, K64R3 | same |
| SAVE | `Channels::SaveThroughVector` | K64R1, K64R2, K64R3 | VIC-20: `KernalSave` |
| SAVESP | `Channels::SaveRange` | K64R1, K64R2, K64R3 | same |
| SAVING | `Channels::PrintSaving` | K64R1, K64R2, K64R3 | same |
| SETTIM | `Clock::Set` | K64R1, K64R2, K64R3 | VIC-20: `KernalSetClock` |
| SPMSG | `Channels::PrintControlMessage` | K64R1, K64R2, K64R3 | same |
| STOP2 | `Channels::TestStopKey::Done` | K64R1, K64R2, K64R3 | same |
| SV10 | `Channels::Save::BadDevice` | K64R1, K64R2, K64R3 | same |
| SV100 | `Channels::SaveToTape` | K64R1, K64R2, K64R3 | same |
| SV102 | `Channels::SaveToTape::NotRs232` | K64R1, K64R2, K64R3 | same |
| SV105 | `Channels::SaveToTape::ChooseHeader` | K64R1, K64R2, K64R3 | 64 only |
| SV106 | `Channels::SaveToTape::WriteHeader` | K64R1, K64R2, K64R3 | same |
| SV110 | `Channels::SaveToTape::Success` | K64R1, K64R2, K64R3 | same |
| SV115 | `Channels::SaveToTape::Done` | K64R1, K64R2, K64R3 | same |
| SV20 | `Channels::Save::NotKeyboard` | K64R1, K64R2, K64R3 | same |
| SV25 | `Channels::Save::SerialDevice` | K64R1, K64R2, K64R3 | same |
| SV30 | `Channels::Save::NextByte` | K64R1, K64R2, K64R3 | same |
| SV40 | `Channels::Save::Advance` | K64R1, K64R2, K64R3 | same |
| SV50 | `Channels::Save::Unlisten` | K64R1, K64R2, K64R3 | same |
| UD20 | `Clock::Tick::Count` | K64R1, K64R2, K64R3 | 64 only |
| UD30 | `Clock::Tick::CheckWrap` | K64R1, K64R2, K64R3 | same |
| UD60 | `Clock::Tick::ReadStopRow` | K64R1, K64R2, K64R3 | same |
| UD70 | `Clock::Tick::ReadShiftRows` | K64R1, K64R2, K64R3 | 64 only |
| UD80 | `Clock::Tick::StoreRow` | K64R1, K64R2, K64R3 | 64 only |
| UD90 | `Clock::Tick::Done` | K64R1, K64R2, K64R3 | 64 only |
| UDTIM | `Clock::Tick` | K64R1, K64R2, K64R3 | VIC-20: `KernalTickClock` |

## Kernal.Tape.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| BLNK2 | `Tape::WriteHeader::Blank` | K64R1, K64R2, K64R3 | same |
| BSIV | `Tape::SetIrqVector` | K64R1, K64R2, K64R3 | same |
| CMPSTE | `Tape::CompareAddresses` | K64R1, K64R2, K64R3 | same |
| CS10 | `Tape::KeysDown` | K64R1, K64R2, K64R3 | same |
| CS25 | `Tape::KeysDown::Done` | K64R1, K64R2, K64R3 | same |
| CS30 | `Tape::WaitForPlay::Prompt` | K64R1, K64R2, K64R3 | same |
| CS40 | `Tape::WaitForPlay::Wait` | K64R1, K64R2, K64R3 | same |
| CSTE1 | `Tape::WaitForPlay` | K64R1, K64R2, K64R3 | same |
| CSTE2 | `Tape::WaitForRecord` | K64R1, K64R2, K64R3 | same |
| FAF | `Tape::FindFile` | K64R1, K64R2, K64R3 | same |
| FAF20 | `Tape::FindFile::Compare` | K64R1, K64R2, K64R3 | same |
| FAF30 | `Tape::FindFile::Found` | K64R1, K64R2, K64R3 | same |
| FAF40 | `Tape::FindFile::Done` | K64R1, K64R2, K64R3 | same |
| FAH | `Tape::FindHeader` | K64R1, K64R2, K64R3 | same |
| FAH40 | `Tape::FindHeader::Done` | K64R1, K64R2, K64R3 | same |
| FAH45 | `Tape::FindHeader::Success` | K64R1, K64R2, K64R3 | same |
| FAH50 | `Tape::FindHeader::Found` | K64R1, K64R2, K64R3 | same |
| FAH55 | `Tape::FindHeader::PrintName` | K64R1, K64R2, K64R3 | same |
| FAH56 | `Tape::FindHeader::Pause` | K64R1, K64R2, K64R3 | 64 only |
| INCR | `Tape::NextAddress::Done` | K64R1, K64R2, K64R3 | same |
| INCSAL | `Tape::NextAddress` | K64R1, K64R2, K64R3 | same |
| JRAD2 | `Tape::ReadInterrupt::ToLongLong` | K64R1, K64R2, K64R3 | same |
| JTP20 | `Tape::NextBufferByte` | K64R1, K64R2, K64R3 | same |
| LDAD1 | `Tape::BufferBounds` | K64R1, K64R2, K64R3 | same |
| NEWCH | `Tape::NewByte` | K64R1, K64R2, K64R3 | same |
| RAD2 | `Tape::ReadInterrupt::LongLong` | K64R1, K64R2, K64R3 | same |
| RAD2X | `Tape::ReadInterrupt::ByteMarker` | K64R1, K64R2, K64R3 | same |
| RAD2Y | `Tape::ReadInterrupt::EndOfByte` | K64R1, K64R2, K64R3 | same |
| RAD3 | `Tape::ReadInterrupt::SecondHalf` | K64R1, K64R2, K64R3 | same |
| RAD4 | `Tape::ReadInterrupt::DataBit` | K64R1, K64R2, K64R3 | same |
| RAD5 | `Tape::ReadInterrupt::Servo` | K64R1, K64R2, K64R3 | same |
| RADBK | `Tape::ReadInterrupt::Return` | K64R1, K64R2, K64R3 | same |
| RADJ | `Tape::ReadInterrupt::FinishByte` | K64R1, K64R2, K64R3 | same |
| RADK | `Tape::ReadInterrupt::HandBack` | K64R1, K64R2, K64R3 | same |
| RADKX | `Tape::ReadInterrupt::TimedOut` | K64R1, K64R2, K64R3 | 64 only |
| RADL | `Tape::ReadInterrupt::One` | K64R1, K64R2, K64R3 | same |
| RADP | `Tape::ReadInterrupt::CheckParity` | K64R1, K64R2, K64R3 | same |
| RADQ2 | `Tape::ReadInterrupt::PassByte` | K64R1, K64R2, K64R3 | same |
| RADX2 | `Tape::ReadInterrupt::Short` | K64R1, K64R2, K64R3 | same |
| RBLK | `Tape::ReadHeader` | K64R1, K64R2, K64R3 | same |
| RD10 | `Tape::ReadInterrupt::Exit` | K64R1, K64R2, K64R3 | same |
| RD12 | `Tape::ReadInterrupt::WaitForSync` | K64R1, K64R2, K64R3 | same |
| RD15 | `Tape::ReadInterrupt::HandleByte` | K64R1, K64R2, K64R3 | same |
| RD160 | `Tape::ReadInterrupt::BlockEnd` | K64R1, K64R2, K64R3 | same |
| RD161 | `Tape::ReadInterrupt::SetMode` | K64R1, K64R2, K64R3 | same |
| RD167 | `Tape::ReadInterrupt::NextPass` | K64R1, K64R2, K64R3 | same |
| RD175 | `Tape::ReadInterrupt::AllRead` | K64R1, K64R2, K64R3 | same |
| RD180 | `Tape::ReadInterrupt::ToReturn` | K64R1, K64R2, K64R3 | same |
| RD20 | `Tape::ReadInterrupt::Mode` | K64R1, K64R2, K64R3 | same |
| RD200 | `Tape::ReadInterrupt::Countdown` | K64R1, K64R2, K64R3 | same |
| RD22 | `Tape::ReadInterrupt::CheckBlock` | K64R1, K64R2, K64R3 | same |
| RD300 | `Tape::ResetAddress` | K64R1, K64R2, K64R3 | same |
| RD40 | `Tape::ReadInterrupt::IgnoreBytes` | K64R1, K64R2, K64R3 | same |
| RD52 | `Tape::ReadInterrupt::CheckRetry` | K64R1, K64R2, K64R3 | same |
| RD55 | `Tape::ReadInterrupt::SecondPassError` | K64R1, K64R2, K64R3 | same |
| RD58 | `Tape::ReadInterrupt::SecondPass` | K64R1, K64R2, K64R3 | same |
| RD59 | `Tape::ReadInterrupt::StoreByte` | K64R1, K64R2, K64R3 | same |
| RD60 | `Tape::ReadInterrupt::Loading` | K64R1, K64R2, K64R3 | same |
| RD70 | `Tape::ReadInterrupt::CheckEnd` | K64R1, K64R2, K64R3 | same |
| RD80 | `Tape::ReadInterrupt::LogError` | K64R1, K64R2, K64R3 | same |
| RD90 | `Tape::ReadInterrupt::Advance` | K64R1, K64R2, K64R3 | same |
| RDBK | `Tape::ReadInterrupt::CheckTimer` | K64R1, K64R2, K64R3 | same |
| RDBK2 | `Tape::ReadInterrupt::ReturnFromMarker` | K64R1, K64R2, K64R3 | same |
| READ | `Tape::ReadInterrupt` | K64R1, K64R2, K64R3 | same |
| RJDJ | `Tape::ReadInterrupt::ClassifyPulse` | K64R1, K64R2, K64R3 | same |
| ROUT1 | `Tape::ReadInterrupt::CompareHalves` | K64R1, K64R2, K64R3 | same |
| ROUT2 | `Tape::ReadInterrupt::Slower` | K64R1, K64R2, K64R3 | same |
| SRER | `Tape::ReadInterrupt::SetError` | K64R1, K64R2, K64R3 | same |
| STKY | `Tape::AllWritten` | K64R1, K64R2, K64R3 | same |
| STOP3 | `Tape::CheckStop::ReleaseIrq` | K64R1, K64R2, K64R3 | same |
| STOP4 | `Tape::CheckStop::Done` | K64R1, K64R2, K64R3 | same |
| STT1 | `Tape::SetTimeout` | K64R1, K64R2, K64R3 | same |
| STT2 | `Tape::SetTimeout::Scale` | K64R1, K64R2, K64R3 | same |
| STT3 | `Tape::SetTimeout::WaitTimer` | K64R1, K64R2, K64R3 | same |
| STT4 | `Tape::SetTimeout::Resume` | K64R1, K64R2, K64R3 | 64 only |
| TAPE | `Tape::Run` | K64R1, K64R2, K64R3 | same |
| TAPEH | `Tape::WriteHeader` | K64R1, K64R2, K64R3 | same |
| TH20 | `Tape::WriteHeader::CopyName` | K64R1, K64R2, K64R3 | same |
| TH30 | `Tape::WriteHeader::Write` | K64R1, K64R2, K64R3 | same |
| TH40 | `Tape::WriteHeader::Done` | K64R1, K64R2, K64R3 | same |
| TNIF | `Tape::Finish` | K64R1, K64R2, K64R3 | same |
| TNIQ | `Tape::Finish::Done` | K64R1, K64R2, K64R3 | same |
| TNOF | `Tape::MotorOff` | K64R1, K64R2, K64R3 | same |
| TP32 | `Tape::Run::Delay` | K64R1, K64R2, K64R3 | same |
| TP35 | `Tape::Run::DelayInner` | K64R1, K64R2, K64R3 | same |
| TP40 | `Tape::Run::WaitDone` | K64R1, K64R2, K64R3 | same |
| TRD | `Tape::ReadBlock` | K64R1, K64R2, K64R3 | same |
| TSTOP | `Tape::CheckStop` | K64R1, K64R2, K64R3 | same |
| TWRT | `Tape::WriteBlock` | K64R1, K64R2, K64R3 | same |
| TWRT2 | `Tape::WriteBlock::WithLeader` | K64R1, K64R2, K64R3 | same |
| TWRT3 | `Tape::WriteBlock::Begin` | K64R1, K64R2, K64R3 | same |
| VPRTY | `Tape::ReadInterrupt::Checksum` | K64R1, K64R2, K64R3 | same |
| WBLK | `Tape::WriteBuffer` | K64R1, K64R2, K64R3 | same |
| WREND | `Tape::WriteData::Trailer` | K64R1, K64R2, K64R3 | same |
| WRITE | `Tape::WritePulse` | K64R1, K64R2, K64R3 | same |
| WRNC | `Tape::WriteData::BlockDone` | K64R1, K64R2, K64R3 | same |
| WRT1 | `Tape::WritePulse::Time` | K64R1, K64R2, K64R3 | same |
| WRT2 | `Tape::WriteData::NextBit` | K64R1, K64R2, K64R3 | same |
| WRT3 | `Tape::WriteData::Return` | K64R1, K64R2, K64R3 | same |
| WRT4 | `Tape::WriteData::ParityBit` | K64R1, K64R2, K64R3 | same |
| WRT6 | `Tape::WriteData::DataByte` | K64R1, K64R2, K64R3 | same |
| WRT61 | `Tape::WriteData::CountByte` | K64R1, K64R2, K64R3 | same |
| WRT7 | `Tape::WriteData::FetchByte` | K64R1, K64R2, K64R3 | same |
| WRTBK | `Tape::WriteData::ToReturn` | K64R1, K64R2, K64R3 | same |
| WRTL3 | `Tape::WriteData` | K64R1, K64R2, K64R3 | same |
| WRTN | `Tape::WriteData::Interrupt` | K64R1, K64R2, K64R3 | same |
| WRTN1 | `Tape::WriteData::NotLong` | K64R1, K64R2, K64R3 | same |
| WRTN2 | `Tape::WriteData::DataBit` | K64R1, K64R2, K64R3 | same |
| WRTS | `Tape::WriteData::NextByte` | K64R1, K64R2, K64R3 | same |
| WRTS1 | `Tape::WriteData::NextCount` | K64R1, K64R2, K64R3 | 64 only |
| WRTW | `Tape::WritePulse::Long` | K64R1, K64R2, K64R3 | same |
| WRTX | `Tape::WritePulse::TimeHigh` | K64R1, K64R2, K64R3 | same |
| WRTZ | `Tape::WriteLeader` | K64R1, K64R2, K64R3 | same |
| ZZZ | `Tape::BufferAddress` | K64R1, K64R2, K64R3 | same |

## Kernal.Startup.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| A0IN1 | `Startup::FindCartridge::Next` | K64R1, K64R2, K64R3 | same |
| A0IN2 | `Startup::FindCartridge::Done` | K64R1, K64R2, K64R3 | same |
| A0INT | `Startup::FindCartridge` | K64R1, K64R2, K64R3 | same |
| BSIT | `Tape::InterruptHandlers` | K64R1, K64R2, K64R3 | same |
| GETTOP | `Startup::MemoryTop::Read` | K64R1, K64R2, K64R3 | same |
| IO010 | `Startup::InitializeIo::NtscTimer` | K64R2, K64R3 | 64 only |
| IO020 | `Startup::InitializeIo::SetTimerHigh` | K64R2, K64R3 | 64 only |
| IOINIT | `Startup::InitializeIo` | K64R1, K64R2, K64R3 | same |
| IOKEYS | `Startup::InitializeIo::StartJiffyTimer` | K64R1, K64R2, K64R3 | same |
| MEMBOT | `Startup::MemoryBottom` | K64R1, K64R2, K64R3 | VIC-20: `KernalMemoryBottom` |
| MEMTOP | `Startup::MemoryTop` | K64R1, K64R2, K64R3 | VIC-20: `KernalMemoryTop` |
| MOVOS1 | `Startup::RestoreVectors::Next` | K64R1, K64R2, K64R3 | same |
| MOVOS2 | `Startup::RestoreVectors::Store` | K64R1, K64R2, K64R3 | same |
| RAMTAS | `Startup::TestMemory` | K64R1, K64R2, K64R3 | same |
| RAMTBT | `Startup::TestMemory::SeekTop` | K64R1, K64R2, K64R3 | 64 only |
| RAMTZ0 | `Startup::TestMemory::ClearPages` | K64R1, K64R2, K64R3 | same |
| RAMTZ1 | `Startup::TestMemory::NextPage` | K64R1, K64R2, K64R3 | VIC-20: `Startup::TestMemory::NextAddress` |
| RAMTZ2 | `Startup::TestMemory::Check` | K64R1, K64R2, K64R3 | same |
| READSS | `Channels::ReadStatus` | K64R1, K64R2, K64R3 | same |
| READST | `Channels::ReadStatus::ReadIoStatus` | K64R1, K64R2, K64R3 | VIC-20: `KernalReadStatus` |
| RESTOR | `Startup::RestoreVectors` | K64R1, K64R2, K64R3 | VIC-20: `KernalRestoreVectors` |
| SETBOT | `Startup::MemoryBottom::SetBottom` | K64R1, K64R2, K64R3 | same |
| SETLFS | `Channels::SetFile` | K64R1, K64R2, K64R3 | VIC-20: `KernalSetFile` |
| SETMSG | `Channels::ReadStatus::SetMessages` | K64R1, K64R2, K64R3 | VIC-20: `KernalSetMessages` |
| SETNAM | `Channels::SetFileName` | K64R1, K64R2, K64R3 | VIC-20: `KernalSetFileName` |
| SETTMO | `Serial::SetTimeout` | K64R1, K64R2, K64R3 | VIC-20: `KernalSetTimeout` |
| SETTOP | `Startup::MemoryTop::SetTop` | K64R1, K64R2, K64R3 | same |
| SIZE | `Startup::TestMemory::TopFound` | K64R1, K64R2, K64R3 | 64 only |
| START | `Startup::Reset` | K64R1, K64R2, K64R3 | same |
| START1 | `Startup::Reset::NoCartridge` | K64R1, K64R2, K64R3 | same |
| TBLA0E | `Startup::CARTRIDGE_SIGNATURE_LENGTH` | K64R1, K64R2, K64R3 | same |
| TBLA0R | `Startup::CartridgeSignature` | K64R1, K64R2, K64R3 | same |
| UDST | `Channels::ReadStatus::SetStatus` | K64R1, K64R2, K64R3 | same |
| VECTOR | `Startup::RestoreVectors::Copy` | K64R1, K64R2, K64R3 | VIC-20: `KernalCopyVectors` |
| VECTSE | `Startup::RAM_VECTORS_SIZE` | K64R1, K64R2, K64R3 | same |
| VECTSS | `Startup::DefaultVectors` | K64R1, K64R2, K64R3 | same |

## Kernal.Interrupts.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| BAUDO | `Rs232::BaudRates` | K64R1, K64R2, K64R3 | same |
| FLNMI | `Interrupts::StartBitTimer` | K64R1, K64R2, K64R3 | 64 only |
| NMI | `Interrupts::Nmi` | K64R1, K64R2, K64R3 | same |
| NMIRTI | `Interrupts::NmiHandler::EnableAndReturn` | K64R1, K64R2, K64R3 | VIC-20: `Interrupts::NmiHandler::Return` |
| NNMI | `Interrupts::NmiHandler` | K64R1, K64R2, K64R3 | same |
| NNMI10 | `Interrupts::NmiHandler::ReadFlags` | K64R1, K64R2, K64R3 | 64 only |
| NNMI18 | `Interrupts::NmiHandler::RestoreKey` | K64R1, K64R2, K64R3 | 64 only |
| NNMI19 | `Interrupts::NmiHandler::StopKey` | K64R1, K64R2, K64R3 | same |
| NNMI20 | `Interrupts::NmiHandler::Rs232Bits` | K64R1, K64R2, K64R3 | same |
| NNMI22 | `Interrupts::NmiHandler::StartBit` | K64R1, K64R2, K64R3 | 64 only |
| NNMI25 | `Interrupts::NmiHandler::NextBit` | K64R1, K64R2, K64R3 | 64 only |
| NNMI30 | `Interrupts::NmiHandler::ReceiveTimer` | K64R1, K64R2, K64R3 | same |
| NNMI40 | `Interrupts::NmiHandler::StartBitEdge` | K64R1, K64R2, K64R3 | same |
| NNMI42 | `Interrupts::StartBitTimer::SetBaudTimer` | K64R1 | VIC-20: `Interrupts::NmiHandler::SetBaudTimer` |
| NNMI50 | `Interrupts::StartBitTimer::SetTimerHigh` | K64R1 | 64 only |
| P0010 | `Startup::InitializeEditor::WaitForLine` | K64R2, K64R3 | 64 only |
| PCINT | `Startup::InitializeEditor` | K64R2, K64R3 | 64 only |
| PIOKEY | `Startup::StartJiffyInterrupt` | K64R2, K64R3 | 64 only |
| POPEN | `Rs232::SetBitTime` | K64R2, K64R3 | 64 only |
| PREND | `Interrupts::NmiHandler::Return` | K64R1, K64R2, K64R3 | same |
| PULS | `Interrupts::Irq` | K64R1, K64R2, K64R3 | same |
| PULS1 | `Interrupts::Irq::NotBreak` | K64R1, K64R2, K64R3 | same |
| SIMIRQ | `Interrupts::SimulateIrq` | K64R1, K64R2, K64R3 | 64 only |
| T2NMI | `Interrupts::SampleBit` | K64R1, K64R2, K64R3 | 64 only |
| TIMB | `Interrupts::NmiHandler::Break` | K64R1, K64R2, K64R3 | same |

## Kernal.JumpTable.asm

| Old name | New name | Listings | Against the VIC-20 |
| --- | --- | --- | --- |
| BASIN | `KernalCharacterIn` | K64R1, K64R2, K64R3 | same |
| BSOUT | `KernalCharacterOut` | K64R1, K64R2, K64R3 | same |
| CHKIN | `KernalSelectInput` | K64R1, K64R2, K64R3 | same |
| CKOUT | `KernalSelectOutput` | K64R1, K64R2, K64R3 | same |
| CLALL | `KernalCloseAll` | K64R1, K64R2, K64R3 | same |
| CLOSE | `KernalClose` | K64R1, K64R2, K64R3 | same |
| CLRCH | `KernalResetChannels` | K64R1, K64R2, K64R3 | same |
| GETIN | `KernalGetInput` | K64R1, K64R2, K64R3 | same |
| JIOBAS | `KernalIoBase` | K64R1, K64R2, K64R3 | same |
| JPLOT | `KernalPlot` | K64R1, K64R2, K64R3 | same |
| JSCROG | `KernalScreenSize` | K64R1, K64R2, K64R3 | same |
| OPEN | `KernalOpen` | K64R1, K64R2, K64R3 | same |
| STOP | `KernalTestStopKey` | K64R1, K64R2, K64R3 | same |
