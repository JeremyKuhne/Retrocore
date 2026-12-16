# 4040 DOS rename table

The rename table for the 4040's DOS 2.0, step 3 of [the method](../ConvertingSources.md): every name in Commodore's
listing of the first revision (D4040) and the name the SDK's source gives it. The decisions are in the log,
[Dos4040.md](Dos4040.md). Where the 1541's DOS, which descends from this one, has the same name for the same code,
the source takes the 1541's settled name ([Dos1541Renames.md](Dos1541Renames.md)) unless it doesn't fit this drive
(E3). The rows were made by script from the sources as converted, so they give the names the source has.

The controller's ROM (901466-04), the format routine at `$D000` and the GCR PROM have no listing, so they have no rows:
their names are the SDK's.

The columns:

- **#**: the row's number, for reference in reviews.
- **Old**: the name in Commodore's listing (D4040).
- **Address**: where the first revision's build puts it, with the second revision's address after `2:` where it
  moved, or a constant's value; `(1 only)` marks a label only the first revision has.
- **New**: the source's name: a top-level name, a scope member (`Bam::AllocateNext`), a local (`Routine::Local`), a
  constant, or DROP for an equate nothing uses.
- **Kind**: routine (a `.proc`), local (a label inside one), table (a label on data or code outside a routine),
  location or constant.
- **Documents (checked)**: the documents that give the old name for this address: D4040 (assembled by script, see
  [the bibliography](../Bibliography.md)).
- **Used in**: the listing's files whose lines use the name.
- **Reason**: the first sentence of the definition's documentation in the source. Where a routine's comment runs on
  past the label, the cell ends at "..." and the sentence goes on in a later comment of the routine or table (usually
  the next row's); a blank cell is a label whose comment has only its old name.

| # | Old | Address | New | Kind | Documents (checked) | Used in | Reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | ID | $1000 | `ControllerId` | location | D4040 | dskint, erproc | The controller's ID byte, which the controller writes at its reset (it sees it as $0400): <CONTROLLER_2040> for the 2040's and 4040's controllers, <CONTROLLER_2030> for the controller the listing calls the 2030's. |
| 2 | JOBS | $1003 | `JobQueue` | location | D4040 | dskint, duplct, idle, jobs, opchnl, tst2, tst3 | The job queue, a byte per buffer, 15 of them (the controller sees it at $0403): a job code (`JOB_`) with the drive in bit 0, which the controller replaces with its result, below $80, when it is done: 1 for success, 2 and up for an error, which the DOS reports as messages 20 to 29. |
| 3 | HDRS | $1021 | `JobHeaders` | location | D4040 | autoit, erproc, jobs, tst2, tsutil | The jobs' headers, eight bytes a buffer (the controller sees them at $0421): the disk ID's two bytes, the track, then the sector; the rest is the controller's. |
| 4 | NUMSEC | $1099 | `SectorsPerTrack` | location | D4040 | dskint, tstfnd | The controller's table, which the start-up copies from <ControllerTables> (the controller sees it at $0499): the sectors on a track in each of the four zones, innermost first (17, 18, 19 and 21 for tracks 31-35, 25-30, 18-24 and 1-17), then the gap the format writes after a header, the smallest gap count it accepts after each sector, and the format's letter (<FormatType>). |
| 5 | VERNUM | $109F | `FormatType` | location | D4040 | duplct, jobs, new | The format's letter, the controller table's last byte: "A" (<FORMAT_2040>), which NEW writes in the BAM and a disk must have to be written. |
| 6 | VNMI | $10F0 | `NmiVector` | location | D4040 | dskint, vector | The address <Startup::Reinitialize> jumps to, which the start-up sets to <Startup::Reset::Initialize>: UI and U9 reach it through <UserCommandVectors>, and a program can point it elsewhere. |
| 7 | BUFS | $1100 | `Buffers` | location | D4040 | dskint, duplct | Buffer 0, where the data buffers start. |
| 8 | BAM0 | $4100 | `Drive0Bam` | location | D4040 | jobs | Drive 0's BAM, buffer 12: the first sector of track 18. |
| 9 | BAM1 | $4200 | `Drive1Bam` | location | D4040 | jobs | Drive 1's BAM, buffer 13. |
| 10 | BMPNT | = $02 | `BamPointer` | location | D4040 | block, duplct, frets, new, tst2, tstfnd, verdir | A pointer to the BAM entry of the track being allocated or freed, in its drive's BAM buffer. |
| 11 | TEMP | = $04 | `Temporary` | location | D4040 | block, chksum, close, copyall, dskint, duplct, erproc, fndrel, frets, idle, lookup, lstdir, memrw, parsex, ssutil, trnsfr, tst2, tst3, tst4, tstflg, tstfnd | The temporaries every family uses, six bytes from $04, to hold a value between nearby instructions. |
| 12 | T0 | = $04 | `Temporary` | location | D4040 | verdir | The temporaries every family uses, six bytes from $04, to hold a value between nearby instructions. |
| 13 | T1 | = $05 | `Temporary1` | location | D4040 | addrel, close, getact, ssutil, verdir | Temporary's second byte. |
| 14 | T2 | = $06 | `Temporary2` | location | D4040 | addrel, close, ssutil, verdir | Temporary's third byte. |
| 15 | T3 | = $07 | `Temporary3` | location | D4040 | addrel, close, ssutil | Temporary's fourth byte. |
| 16 | T4 | = $08 | `Temporary4` | location | D4040 | addrel, close, ssutil | Temporary's fifth byte. |
| 17 | IP | = $0A | `Pointer` | location | D4040 | block, dskint | A general pointer, two bytes: the start-up's ROM and RAM tests, and the user commands' jump. |
| 18 | LSNACT | = $0E | `Listening` | location | D4040 | erproc, ieee | Non-zero while the drive is addressed to listen. |
| 19 | TLKACT | = $0F | `Talking` | location | D4040 | erproc, ieee | Non-zero while the drive is addressed to talk. |
| 20 | DRVNUM | = $12 | `DriveNumber` | location | D4040 | addfil, autoit, block, close, copyall, duplct, frets, lookup, lstdir, new, opchnl, open, parsex, record, rename, setdrv, ssutil, trnsfr, tst2, tst3, tst4, tstfnd, tsutil, verdir | The drive the DOS is working on, 0 or 1. |
| 21 | TRACK | = $13 | `Track` | location | D4040 | addfil, addrel, block, close, duplct, erproc, jobs, lookup, new, newss, opchnl, open, parsex, record, rel1, rename, scrtch, ssutil, tst2, tst4, tstfnd, tsutil, verdir | The track of the block being worked on. |
| 22 | SECTOR | = $14 | `Sector` | location | D4040 | addfil, addrel, block, close, duplct, erproc, jobs, lookup, new, newss, opchnl, open, parsex, record, rename, scrtch, ssutil, tst2, tst4, tstfnd, tsutil, verdir | The sector of the block being worked on. |
| 23 | LINDX | = $15 | `Channel` | location | D4040 | addfil, addrel, block, close, fndrel, getact, idle, ieee, lstdir, newss, nulbuf, opchnl, open, record, rel1, rel2, rel3, rel4, rename, ssend, ssutil, trnsfr, tst2, tst3, tst4, tstflg, tsutil | The channel being worked on, 0-7: the index into the tables with an entry per channel (<ChannelBuffer> and on). |
| 24 | SA | = $16 | `SecondaryAddress` | location | D4040 | addfil, block, close, erproc, ieee, lstdir, opchnl, open, record, rename, trnsfr, tst2, tst3, tst4 | The secondary address being worked on: 0-15 from the bus, 32 until one is sent, or an internal one. |
| 25 | ORGSA | = $17 | `SecondaryCommand` | location | D4040 | erproc, ieee, parsex, tst2 | The secondary byte as received under ATN: the address with $60 for data, $E0 for CLOSE or $F0 for OPEN. |
| 26 | DATA | = $18 | `DataByte` | location | D4040 | ieee, lstdir, memrw, rel1, rel2, rel3, rename, tst2, tst4 | The byte being received, sent or moved. |
| 27 | R0 | = $19 | `Work0` | location | D4040 | addrel, block, close, scrtch | The first of five work bytes several families use. |
| 28 | R1 | = $1A | `Work1` | location | D4040 | addrel, newss, rel4 | The second work byte. |
| 29 | R2 | = $1B | `Work2` | location | D4040 | addrel, newss, rel4 | The third work byte. |
| 30 | R3 | = $1C | `Work3` | location | D4040 | newss, record | The fourth work byte. |
| 31 | R4 | = $1D | `Work4` | location | D4040 | newss, record | The fifth work byte. |
| 32 | DIRBUF | = $27 | `BufferPointer` | location | D4040 | addfil, addrel, copyall, lookup, new, newss, nulbuf, open, record, rel4, scrtch, ssend, sstest, ssutil, trnsfr, tst2, tst4, tsutil, verdir | A pointer into a buffer: a directory entry, a side sector, the BAM sector's name. |
| 33 | BUFTAB | = $29 | `BufferPositions` | location | D4040 | block, dskint, erproc, lstdir, new, opchnl, open, parsex, rel1, rel2, rel3, ssutil, trnsfr, tst2, tst4, tsutil | A pointer per buffer, 16 of them, whose low byte is the position in it: the data buffers, the BAMs, then the command buffer and the error message. |
| 34 | CB | = $45 | `CommandPointer` | location | D4040 | erproc, memrw, parsex, setdrv, tst4 | <BufferPositions>' entry for the command buffer, the parser's place in it; the next pointer, the error message's, is used as CB+2. |
| 35 | BUF0 | = $49 | `ChannelBuffer` | location | D4040 | block, dskint, getact, newss, opchnl, rel2, tst2, tst3 | Each channel's buffer number, 8 entries; bit 7 set while inactive or none, bit 6 while dirty. |
| 36 | BUF1 | = $51 | `ChannelSecondBuffer` | location | D4040 | dskint, getact, opchnl, tst2, tst3 | Each channel's second buffer, for double buffering, as <ChannelBuffer>; eight bytes after it, so <ActiveBufferSlot> indexes both. |
| 37 | NBKL | = $59 | `ChannelBlocks` | location | D4040 | close, opchnl, tst2 | A sequential or program file's channel: the blocks written, low byte, for its entry. |
| 38 | RECL | = $59 | `ChannelRecord` | location | D4040 | fndrel, record, rel1 | A relative file's channel: its record number, low byte. |
| 39 | NBKH | = $61 | `ChannelBlocksHigh` | location | D4040 | close, opchnl, tst2 | <ChannelBlocks>' high byte. |
| 40 | RECH | = $61 | `ChannelRecordHigh` | location | D4040 | fndrel, record, rel1 | <ChannelRecord>'s high byte. |
| 41 | NR | = $69 | `ChannelNextRecord` | location | D4040 | addrel, nulbuf, opchnl, rel1, rel2, rel4, tsutil | A relative file's channel: where its next record starts in the buffer, 0 for none. |
| 42 | RS | = $71 | `ChannelRecordSize` | location | D4040 | addrel, fndrel, nulbuf, opchnl, record, rel4 | A relative file's channel: its record size. |
| 43 | SS | = $79 | `ChannelSideSector` | location | D4040 | dskint, newss, opchnl, ssend, ssutil, tst3, tsutil | A relative file's channel: its side sector's buffer number, $FF for none. |
| 44 | RECPTR | = $82 | `RecordOffset` | location | D4040 | addrel, fndrel, record | The position within the record that P set. |
| 45 | SSNUM | = $83 | `SideSectorNumber` | location | D4040 | addrel, close, fndrel, ssend, sstest | Which side sector lists the record's block, 0-5. |
| 46 | SSIND | = $84 | `SideSectorIndex` | location | D4040 | addrel, close, fndrel, ssend, sstest, ssutil | Where in that side sector the block's pointer is. |
| 47 | RELPTR | = $85 | `BlockOffset` | location | D4040 | addrel, fndrel, record | Where in its data block the record starts, or after a P with a byte position, the wanted byte (the position's offset added). |
| 48 | FILENT | = $86 | `FileNameEntry` | location | D4040 | addfil, lookup, open, parsex, rename, tstflg | For each file name, where its directory entry was found, in one byte: the entry's place in its sector in bits 5-7 (its offset divided by 32), the directory sector in bits 0-4. |
| 49 | FILDAT | = $8B | `FileNameDrive` | location | D4040 | addfil, copyall, copysetup, duplct, lookup, new, open, parsex, rename, scrtch, setdrv, tstflg | For each file name, its drive in bit 0, bit 7 set when it was the default, with the entry's type and flags once found. |
| 50 | FILTYP | = $90 | `ChannelFileType` | location | D4040 | block, close, opchnl, open, record, ssutil, tst2, tstflg | Each channel's drive in bit 0 and file type in bits 1-3, with the RELATIVE_ flags in bits 5-7. |
| 51 | CHNRDY | = $98 | `ChannelStatus` | location | D4040 | block, dskint, erproc, ieee, lstdir, opchnl, open, record, rel3, rename, tst2, tst4 | Each channel's readiness, the CHANNEL_ bits: to talk, to listen, more to send. |
| 52 | EOIFLG | = $A0 | `MoreBytes` | location | D4040 | ieee, rel2, rename, tst2 | 0 when the byte just received or read was the last (EOI or end of file), non-zero otherwise: a byte taken from the bus leaves <IEEE_EOI_IN>'s bit here. |
| 53 | JOBNUM | = $A1 | `JobNumber` | location | D4040 | addfil, autoit, block, close, erproc, jobs, new, ssutil, tst2, tst4, tsutil | The buffer whose job is being set up or waited for. |
| 54 | LINTAB | = $A2 | `SecondaryChannels` | location | D4040 | block, close, dskint, idle, opchnl, open, rename, tst2, tst3, tstflg | Each secondary address's channel, 0-18: bit 7 set for writing, bit 6 for a channel that does both, $FF for none. |
| 55 | CHNDAT | = $B5 | `ChannelByte` | location | D4040 | block, erproc, ieee, opchnl, open, rel3, tst4 | Each channel's next byte to send, fetched ahead. |
| 56 | LSTCHR | = $BD | `ChannelLastByte` | location | D4040 | block, erproc, lstdir, memrw, opchnl, rel1, rel3, rel4, tst2, tst4 | Each channel's position of the last byte in its buffer, where reading ends. |
| 57 | TYPE | = $C5 | `FileType` | location | D4040 | addfil, erproc, opchnl, open, parsex, rename, tst4 | The type of the file being opened. |
| 58 | CMDBUF | $4300 | `CommandBuffer` | location | D4040 | block, copyall, copysetup, dskint, lookup, memrw, new, open, parsex, record, setdrv, trnsfr | The command channel's text, and an OPEN's name: <COMMAND_LENGTH_MAX> bytes, which <Commands::ClearBuffer> clears. |
| 59 | CMD | $433C | `JobCommand` | location | D4040 | duplct, jobs, ssutil, tst2, tst4, tstfnd, tsutil | The job code being set up, and a sector number meanwhile. |
| 60 | BUFUSE | $433E | `BuffersInUse` | location | D4040 | block, dskint, tst3 | A bit per buffer, two bytes, set while in use: buffer n is bit n. |
| 61 | DSKID | $4340 | `DiskId` | location | D4040 | autoit, duplct, new, tst2 | Each drive's disk ID, two bytes a drive, which the jobs' headers take. |
| 62 | SECINC | $4344 | `SectorInterleave` | location | D4040 | dskint, tst4, tstfnd | The sectors between a file's blocks that the free-block search skips; 10 from the start-up. |
| 63 | ENTFND | $4345 | `EntryFound` | location | D4040 | lookup, scrtch, trnsfr, tstflg | The directory search's last match, the file name's number, or $FF. |
| 64 | DIRLST | $4346 | `ListingActive` | location | D4040 | close, lstdir, tst4 | Set while a channel reads the directory as a program. |
| 65 | CMDWAT | $4347 | `CommandWaiting` | location | D4040 | idle, tst2 | Set when the command channel's text is complete, for the idle loop to run. |
| 66 | LINUSE | $4348 | `FreeChannels` | location | D4040 | dskint, tst3 | A bit per channel, set while it is free. |
| 67 | LBUSED | $4349 | `ActiveBufferSlot` | location | D4040 | getact, newss, rel2 | Which entry of <ChannelBuffer> or <ChannelSecondBuffer> (its index plus 8) holds the active buffer. |
| 68 | REC | $434B | `RecordSize` | location | D4040 | addfil, lookup, opchnl, open, parsex, rename | The record size of the relative file being opened or found. |
| 69 | TRKSS | $434C | `SideSectorTrack` | location | D4040 | addfil, opchnl, open | The track of the relative file's first side sector. |
| 70 | SECSS | $434D | `SideSectorSector` | location | D4040 | addfil, opchnl, open | Its sector. |
| 71 | LSTJOB | $434E | `LastJobs` | location | D4040 | addfil, close, idle, jobs, lstdir, opchnl, tst2, tst3, tstflg, tsutil | The last job each buffer was given, 14 entries (the data buffers and the BAMs), for retries and its drive (bit 0). |
| 72 | DIRENT | $436B | `ChannelEntry` | location | D4040 | addfil, close, open, tstflg | Each channel's directory entry, to update at CLOSE, packed as <FileNameEntry> packs it. |
| 73 | ERWORD | $4373 | `PendingError` | location | D4040 | block, erproc, parsex, record, rel2 | A command's held error, which a command that fails a check can set before it is reported (the parser's clashing bits, a relative record's overflow), and B-A's work byte; the error recovery clears it. |
| 74 | WLINDX | $4375 | `WriteChannel` | location | D4040 | close, open | The channel of the file being written. |
| 75 | NBTEMP | $4377 | `BlockTotal` | location | D4040 | addrel, lstdir, trnsfr | Two bytes: a block count, a file's in the listing or the free total. |
| 76 | CMDSIZ | $4379 | `CommandLength` | location | D4040 | block, copyall, copysetup, memrw, new, open, parsex, setdrv, trnsfr | The length of the command in the command buffer. |
| 77 | CMDNUM | $437A | `CommandNumber` | location | D4040 | block, erproc, open, parsex | The command's index in the command table. |
| 78 | LIMIT | $437C | `StringEnd` | location | D4040 | lookup, trnsfr | The end of a name in the command buffer, its last index plus one. |
| 79 | F1CNT | $437D | `FirstStreamEnd` | location | D4040 | block, copyall, copysetup, open, parsex, rename, setdrv | The number of names before "=". |
| 80 | F2CNT | $437E | `SecondStreamEnd` | location | D4040 | copyall, copysetup, lookup, open, parsex, rename, setdrv | The number of names in all. |
| 81 | F2PTR | $437F | `SecondStreamStart` | location | D4040 | block, lookup, open, parsex, rename, setdrv | The number of the first name after "=". |
| 82 | FILTBL | $4380 | `FileNameStart` | location | D4040 | addfil, copyall, copysetup, lookup, new, open, parsex, rename, setdrv | For each file name, where it starts in the command buffer, with the end after the last (6 entries). |
| 83 | FILTRK | $4386 | `FileNameTrack` | location | D4040 | addfil, block, copyall, lookup, open, parsex, rename, scrtch | For each file name, the track of its file's first block once found, 0 if none. |
| 84 | FILSEC | $438B | `FileNameSector` | location | D4040 | addfil, block, lookup, open, parsex, scrtch | For each file name, its file's first sector; the block commands' numbers too. |
| 85 | PATFLG | $4390 | `PatternFlag` | location | D4040 | lookup, parsex | Counts "*" and "?" while a name is parsed. |
| 86 | DRVCNT | $4392 | `DriveSearches` | location | D4040 | autoit, copyall, lookup | The drives still to search. |
| 87 | LSTDRV | $4394 | `LastDrive` | location | D4040 | open, parsex, setdrv | The last drive used without an error, the default. |
| 88 | DELSEC | $4397 | `FreeEntrySector` | location | D4040 | addfil, copyall, lookup | The sector of the first free directory entry seen, 0 if none. |
| 89 | DELIND | $4398 | `FreeEntryIndex` | location | D4040 | addfil, copyall, lookup, verdir | That entry's offset. |
| 90 | INDEX | $439A | `EntryOffset` | location | D4040 | close, copyall, lookup, open | The offset of the directory entry being looked at. |
| 91 | TYPFLG | $439C | `MatchType` | location | D4040 | lookup, open, parsex, setdrv | The file type a search must match, 0 for any. |
| 92 | JOBRTN | $439E | `JobErrorReturn` | location | D4040 | autoit, tst2 | Set to return a job's error to the caller instead of reporting it. |
| 93 | ERRBUF | $43DC | `ErrorBuffer` | location | D4040 | dskint, erproc, tst4 | The error message, buffer 15, which the error channel reads: the page's last 36 bytes. |
| 94 | IEEEDI | $0200 | `Riot1PortA` | location | D4040 | ieee | RIOT 1's port A: the bus's data lines, read. |
| 95 | PADD1 | $0201 | `Riot1DirectionA` | location | D4040 |  | RIOT 1's port A direction register: never written, so all inputs from the reset. |
| 96 | IEEEDO | $0202 | `Riot1PortB` | location | D4040 | dskint, ieee | RIOT 1's port B: the bus's data lines, driven. |
| 97 | PBDD1 | $0203 | `Riot1DirectionB` | location | D4040 | dskint | RIOT 1's port B direction register: all outputs, from the start-up. |
| 98 | PAD2 | $0280 | `Riot2PortA` | location | D4040 | dskint, erproc, ieee | RIOT 2's port A, the bus's handshakes: the IEEE_ bits from <IEEE_ATN_ACKNOWLEDGE> to <IEEE_ATN_IN>. |
| 99 | PADD2 | $0281 | `Riot2DirectionA` | location | D4040 | dskint | RIOT 2's port A direction register: $1F, PA0-PA4 out, from the start-up. |
| 100 | PBD2 | $0282 | `Riot2PortB` | location | D4040 | dskint, duplct, erproc, frets, idle, ieee | RIOT 2's port B: the device number's jumpers on PB0-PB2 (the unit is device 8 plus their number), the LEDs on PB3-PB5 (<LED_DRIVE1>, <LED_DRIVE0>, <LED_ERROR>), and NDAC and NRFD read on PB6 and PB7 (<IEEE_NDAC_IN>, <IEEE_NRFD_IN>), which BIT takes into overflow and negative. |
| 101 | PBDD2 | $0283 | `Riot2DirectionB` | location | D4040 | dskint | RIOT 2's port B direction register: the three LEDs' bits out, from the start-up. |
| 102 | ATNND | $0284 | `Riot2FallingEdge` | location | D4040 |  | RIOT 2: a write sets PA7's edge detection to falling edges, without its interrupt; a read reads the timer. |
| 103 | ATNPD | $0285 | `Riot2RisingEdge` | location | D4040 |  | RIOT 2: a write sets PA7's edge detection to rising edges, without its interrupt; a read reads the interrupt flags, clearing PA7's. |
| 104 | ATNNE | $0286 | `Riot2FallingEdgeInterrupt` | location | D4040 |  | RIOT 2: a write sets PA7's edge detection to falling edges, with its interrupt; a read reads the timer. |
| 105 | ATNPE | $0287 | `Riot2RisingEdgeInterrupt` | location | D4040 | dskint, ieee | RIOT 2: a write sets PA7's edge detection to rising edges, with its interrupt, so ATN being pulled interrupts (<Startup::BumpBothDrives> sets it); a read reads the interrupt flags, which clears PA7's (<Ieee::AtnInterrupt>). |
| 106 | ATNA | = $01 | `IEEE_ATN_ACKNOWLEDGE` | constant | D4040 | ieee | PA0, ATN's acknowledge: the DOS sets it while it serves ATN and clears it once ATN is gone, and the gates hold the handshake until it matches ATN. |
| 107 | DACO | = $02 | `IEEE_NDAC_OUT` | constant | D4040 | ieee | PA1, inverted: set to pull NDAC low (data not accepted), clear to let it go (accepted). |
| 108 | RFDO | = $04 | `IEEE_NRFD_OUT` | constant | D4040 | dskint, erproc, ieee | PA2: set to let NRFD go (ready for data), clear to pull it low (not ready). |
| 109 | EOIO | = $08 | `IEEE_EOI_OUT` | constant | D4040 | dskint, ieee | PA3: clear to pull EOI low, which marks the byte sent as the last. |
| 110 | DAVO | = $10 | `IEEE_DAV_OUT` | constant | D4040 | dskint, erproc, ieee | PA4: clear to pull DAV low (data valid), set to let it go. |
| 111 | EOII | = $20 | `IEEE_EOI_IN` | constant | D4040 | ieee | PA5: EOI, set while high; clear when the byte on the bus is the last. |
| 112 | DAVI | = $40 | `IEEE_DAV_IN` | constant | D4040 |  | PA6: DAV, set while high; clear while the talker has a byte on the bus. |
| 113 | ATNI | = $80 | `IEEE_ATN_IN` | constant | D4040 |  | PA7: ATN, inverted: set while the PET holds ATN low. |
| 114 | LED1 | = $08 | `LED_DRIVE1` | constant | D4040 | dskint, duplct, frets, idle | PB3: drive 1's LED. |
| 115 | LED0 | = $10 | `LED_DRIVE0` | constant | D4040 | dskint, duplct, frets, idle | PB4: drive 0's LED. |
| 116 | ERRLED | = $20 | `LED_ERROR` | constant | D4040 | dskint, erproc, frets | PB5: the error LED, lit from a failed command until the next command starts, the error message has been read or the DOS is reinitialized, and with the drive LEDs to blink a self-test's failure. |
| 117 | NDACI | = $40 | `IEEE_NDAC_IN` | constant | D4040 |  | PB6: NDAC, set while high: every listener has accepted the byte. |
| 118 | NRFDI | = $80 | `IEEE_NRFD_IN` | constant | D4040 |  | PB7: NRFD, set while high: every listener is ready for a byte. |
| 119 | NOTRDY | = $00 | `CHANNEL_NOT_READY` | constant | D4040 | tst4 | <ChannelStatus>: nothing more to send, after the last byte. |
| 120 | RDYLST | = $01 | `CHANNEL_LISTEN` | constant | D4040 | dskint, opchnl, open | <ChannelStatus>'s bit 0: the channel accepts bytes. |
| 121 | EOISND | = $08 | `CHANNEL_MORE` | constant | D4040 | rename, tst4 | <ChannelStatus>'s bit 3: set while the byte to send is not the last, so it goes without EOI (<IEEE_EOI_OUT>'s bit). |
| 122 | EOIOUT | = $80 | `CHANNEL_TALK_LAST` | constant | D4040 | lstdir, tst2, tst4 | <ChannelStatus>'s bit 7 alone: the channel has one byte left, to send with EOI. |
| 123 | RDYTLK | = $88 | `CHANNEL_TALK` | constant | D4040 | dskint, erproc, lstdir, opchnl, tst4 | <ChannelStatus> for a channel with more to send. |
| 124 | RNDRDY | = $89 | `CHANNEL_RANDOM` | constant | D4040 | block, record, rel3, tst4 | <ChannelStatus> for a channel both ways, more to send. |
| 125 | RNDEOI | = $81 | `CHANNEL_RANDOM_LAST` | constant | D4040 | rel3, tst4 | <ChannelStatus> for a channel both ways whose next byte is the last. |
| 126 | SEQTYP | = $01 | `TYPE_SEQUENTIAL` | constant | D4040 | open | File type 1, SEQ. |
| 127 | PRGTYP | = $02 | `TYPE_PROGRAM` | constant | D4040 | open, rename | File type 2, PRG. |
| 128 | USRTYP | = $03 | `TYPE_USER` | constant | D4040 |  | File type 3, USR. |
| 129 | RELTYP | = $04 | `TYPE_RELATIVE` | constant | D4040 | addfil, close, opchnl, open, tst2 | File type 4, REL. |
| 130 | DIRTYP | = $07 | `TYPE_DIRECT` | constant | D4040 | block, close, tst4 | The file type of a direct-access channel, opened on "#". |
| 131 | TYPMSK | = $0E | `TYPE_MASK` | constant | D4040 | open, rename | The type's bits as <ChannelFileType> holds them, bits 1-3, past the drive's. |
| 132 | NTYPES | = $05 | `TYPE_COUNT` | constant | D4040 | open, setdrv | The five letters of the type tables, D, S, P, U and R or L. |
| 133 | MXCHNS | = $08 | `CHANNEL_COUNT` | constant | D4040 | dskint, getact | The eight channels, the length of the tables with an entry per channel: 0-5 for files, then the command channel and the error channel. |
| 134 | CMDCHN | = $06 | `COMMAND_CHANNEL` | constant | D4040 | dskint, tst2 | The command channel's channel number, which secondary address 15 writes to. |
| 135 | ERRCHN | = $07 | `MESSAGE_CHANNEL` | constant | D4040 | dskint, erproc, memrw, tst4 | The error channel's channel number, which reading secondary address 15 reaches. |
| 136 | BFCNT | = $0C | `BUFFER_COUNT` | constant | D4040 | dskint, idle | The twelve data buffers. |
| 137 | BAMJOB | = $0C | `BAM_BUFFER` | constant | D4040 | block, close, new, tst2 | The first BAM buffer's number, 12, after the data buffers; drive 1's is 13. |
| 138 | CBPTR | = $1C | `COMMAND_BUFFER_SLOT` | constant | D4040 | erproc, open, parsex | The command buffer's pointer's offset in <BufferPositions>, 2 x 14: two bytes for each data buffer and BAM, then the command buffer's. |
| 139 | MXFILS | = $05 | `FILE_NAME_COUNT` | constant | D4040 | block, parsex | The length of the file name tables (<FileNameStart> and the others). |
| 140 | CMDLEN | = $3A | `COMMAND_LENGTH_MAX` | constant | D4040 | parsex | The longest command, 58 characters, the command buffer's size; in revision 2, which stores up to 59, a longer one is a 32 SYNTAX ERROR. |
| 141 | CTBSIZ | = $07 | `CONTROLLER_TABLE_SIZE` | constant | D4040 | dskint | The bytes in each row of <ControllerTables>, as many as <SectorsPerTrack> takes. |
| 142 | MAXTRK | = $24 | `TRACK_LIMIT` | constant | D4040 | close, duplct, jobs, tstfnd | One more than the last track, 35. |
| 143 | CMDSA | = $0F | `COMMAND_SECONDARY` | constant | D4040 | dskint, tst2 | Secondary address 15, the command and error channel. |
| 144 | ERRSA | = $10 | `MESSAGE_SECONDARY` | constant | D4040 | dskint, tst2 | The internal secondary address the error channel is entered under: reading 15 is switched to it. |
| 145 | IRSA | = $11 | `INTERNAL_READ_SECONDARY` | constant | D4040 | addfil, open, rename, trnsfr, tst4 | The secondary address of the DOS's own read channel (directory and copying). |
| 146 | IWSA | = $12 | `INTERNAL_WRITE_SECONDARY` | constant | D4040 | rename, tst2, tst4 | The secondary address of the DOS's own write channel. |
| 147 | MAXSA | = $12 | `LAST_SECONDARY` | constant | D4040 | dskint, tst2, tstflg | The highest secondary address in <SecondaryChannels>; higher ones are taken modulo 16. |
| 148 | OVRFLO | = $20 | `RELATIVE_OVERFLOW` | constant | D4040 | record, rel1, rel2 | <ChannelFileType>'s flag for a record written past its size. |
| 149 | GETFLG | = $40 | `RELATIVE_READING` | constant | D4040 | record, rel1, rel3 | <ChannelFileType>'s flag, set once a relative record has been read from and cleared at the next record and by P. |
| 150 | LRF | = $80 | `RELATIVE_LAST_RECORD` | constant | D4040 | addrel, open, record, rel1, rel2, rel3, rename | <ChannelFileType>'s flag for a relative file at its last record; for any other file it means the file's end is reached. |
| 151 | CR | = $0D | `CARRIAGE_RETURN` | constant | D4040 | close, parsex, rel1, rel3, tst4 | 13, RETURN, which ends a command and a relative record's data. |
| 152 | SSIOFF | = $10 | `SIDE_SECTOR_POINTERS` | constant | D4040 | addrel, close, newss, opchnl, ssend | The offset in a side sector of its data blocks' track-and-sector pairs, after its link, its number, the record size and the links to the six side sectors. |
| 153 | ID2040 | = $0F | `CONTROLLER_2040` | constant | D4040 | dskint | <ControllerId> for the 2040's and 4040's controllers (901466-04 writes it). |
| 154 | ID2030 | = $64 | `CONTROLLER_2030` | constant | D4040 | dskint | <ControllerId> for the controller the listing calls the 2030's, which takes <ControllerTables>' second row. |
| 155 | FM2040 | = $41 | `FORMAT_2040` | constant | D4040 | romtbl | "A", the format letter of 2040 and 4040 disks, <ControllerTables>' first row's. |
| 156 | FM2030 | = $42 | `FORMAT_2030` | constant | D4040 | romtbl | "B", the second row's format letter, for the 2030's controller. |
| 157 | READ | = $80 | `JOB_READ` | constant | D4040 | duplct, ssutil, tst2, tst4, tsutil | Job code $80: read the header's block into the buffer. |
| 158 | WRITE | = $90 | `JOB_WRITE` | constant | D4040 | close, duplct, jobs, ssutil, tst2, tst4, tsutil | Job code $90: write the buffer to its header's block. |
| 159 | WVERFY | = $A0 | `JOB_VERIFY` | constant | D4040 |  | Job code $A0: compare the header's block with the buffer, after a write. |
| 160 | SEEK | = $B0 | `JOB_SEEK` | constant | D4040 | tst2 | Job code $B0: find the track and read a header there. |
| 161 | BUMP | = $C0 | `JOB_BUMP` | constant | D4040 | tst2 | Job code $C0: knock the head against track 1's stop to find it. |
| 162 | JUMPC | = $D0 | `JOB_JUMP` | constant | D4040 | dskint | Job code $D0: run the code in the buffer at once. |
| 163 | EXEC | = $E0 | `JOB_EXECUTE` | constant | D4040 | duplct | Job code $E0: run the code in the buffer once its track is reached. |
| 164 | BADSYN | = $30 | `ERROR_SYNTAX` | constant | D4040 | block, copysetup, open, parsex | 30 SYNTAX ERROR: the command's form is wrong. |
| 165 | BADCMD | = $31 | `ERROR_INVALID_COMMAND` | constant | D4040 | block, memrw, parsex | 31 SYNTAX ERROR: no such command. |
| 166 | LONGLN | = $32 | `ERROR_LINE_TOO_LONG` | constant | D4040 | parsex | 32 SYNTAX ERROR: the command is too long. |
| 167 | BADFN | = $33 | `ERROR_INVALID_NAME` | constant | D4040 | new, open | 33 SYNTAX ERROR: a pattern where a single name is needed. |
| 168 | NOFILE | = $34 | `ERROR_NO_NAME` | constant | D4040 | parsex | 34 SYNTAX ERROR: no file name, or a comma before the colon. |
| 169 | NOREC | = $50 | `ERROR_RECORD_NOT_PRESENT` | constant | D4040 | addrel, open, rel3 | 50 RECORD NOT PRESENT. |
| 170 | RECOVF | = $51 | `ERROR_RECORD_OVERFLOW` | constant | D4040 | record, rel2 | 51 OVERFLOW IN RECORD. |
| 171 | BIGFIL | = $52 | `ERROR_FILE_TOO_LARGE` | constant | D4040 | addrel | 52 `FILE TOO LARGE`: the side sectors are full. |
| 172 | FILOPN | = $60 | `ERROR_FILE_OPEN` | constant | D4040 | open | 60 `WRITE FILE OPEN`. |
| 173 | FILNOP | = $61 | `ERROR_FILE_NOT_OPEN` | constant | D4040 | tst2 | 61 `FILE NOT OPEN`. |
| 174 | FLNTFD | = $62 | `ERROR_FILE_NOT_FOUND` | constant | D4040 | open, rename | 62 `FILE NOT FOUND`. |
| 175 | FLEXST | = $63 | `ERROR_FILE_EXISTS` | constant | D4040 | open, rename | 63 `FILE EXISTS`. |
| 176 | MISTYP | = $64 | `ERROR_FILE_TYPE_MISMATCH` | constant | D4040 | open, record, rename | 64 `FILE TYPE MISMATCH`. |
| 177 | NOBLK | = $65 | `ERROR_NO_BLOCK` | constant | D4040 | block | 65 NO BLOCK: B-A's block is in use. |
| 178 | BADTS | = $66 | `ERROR_ILLEGAL_TRACK_SECTOR` | constant | D4040 | jobs | 66 ILLEGAL TRACK OR SECTOR. |
| 179 | NOCHNL | = $70 | `ERROR_NO_CHANNEL` | constant | D4040 | block, record, tst3 | 70 NO CHANNEL: no free channel or buffer. |
| 180 | DIRERR | = $71 | `ERROR_DIRECTORY` | constant | D4040 | tstfnd | 71 `DIR ERROR`: the BAM's count and map disagree. |
| 181 | DSKFUL | = $72 | `ERROR_DISK_FULL` | constant | D4040 | tstfnd | 72 DISK FULL. |
| 182 | CBMV2 | = $73 | `ERROR_DOS_VERSION` | constant | D4040 | jobs | 73 `CBM DOS V2`: the start-up message, and the error for writing a disk of another format. |
| 183 | AUTOFG | $10F3 | `Bam::AutoInitializeOff` | location | D4040 | lookup | Non-zero to stop a changed disk being initialized on its next use; the start-up's RAM test clears it, and only a memory write sets it. |
| 184 | LSTSEC | $433D | `Bam::LastSector` | location | D4040 | tstfnd | The free-block search's limit on the track: its count of sectors, one past the highest (the search tries that sector too, which doesn't exist). |
| 185 | DOSVER | = $02 | `Commands::DOS_VERSION` | constant | D4040 | new | The DOS version, 2, which NEW writes in the BAM beside the format's letter. |
| 186 | USRJMP | = $00 | `Commands::UserVectorsPointer` | location | D4040 | block | A pointer to the U commands' jump table, <UserCommandVectors> from the start-up and U0. |
| 187 | F1PTR | = $81 | `Commands::NameIndex` | location | D4040 | block, parsex, setdrv | The file name being set up, or the block command's next parameter. |
| 188 | STRSIZ | $433A | `Commands::StringLength` | location | D4040 | trnsfr | The length of the name being moved from the command buffer. |
| 189 | CHAR | $437B | `Commands::Character` | location | D4040 | parsex | The command letter, or the character the parser looks for. |
| 190 | IMAGE | $4391 | `Commands::Structure` | location | D4040 | copysetup, parsex, setdrv, tst2 | The command's shape as parsed, checked against its pattern in <CommandPatterns>: bit 7 a pattern in the first names, bit 6 more than one first name, bit 5 first names given, bits 3, 2 and 1 the same for the second names, bit 0 no second names (bit 4 is never set). |
| 191 | NCMDS | = $0B | `Commands::COUNT` | constant | D4040 | parsex | The command table's eleven letters. |
| 192 | VAL | = $01 | `Commands::VALIDATE` | constant | D4040 | erproc | V's index in the command table, which the error handler checks. |
| 193 | PCMD | = $08 | `Commands::FIRST_PARSED` | constant | D4040 | parsex | The first command that the parser tags with names (R, S and N, indexes 8-10 of the command table); C, index 7, parses itself. |
| 194 | LDCMD | = $0B | `Commands::LOAD_STRUCTURE` | constant | D4040 | open | The index of LOAD's pattern, after the commands' in <CommandPatterns>. |
| 195 | NBCMDS | = $06 | `Commands::BLOCK_SUBCOMMAND_COUNT` | constant | D4040 | block | The six letters of the block commands' table, A, F, R, W, E and P. |
| 196 | DIRLEN | = $18 | `Directory::BLOCK_COUNT_END` | constant | D4040 | trnsfr | <ListingLine>'s starting column for the spacing after a line's block count: 24 for a count below 10, 23 for 10 to 99, and 22 for 100 or more, so the names line up. |
| 197 | NBSIZ | = $1B | `Directory::LISTING_TEXT_LENGTH` | constant | D4040 | trnsfr | The listing line's text that is blanked before each entry. |
| 198 | DRVFLG | $4393 | `Directory::DriveSearchFlag` | location | D4040 | copyall, lookup, trnsfr | Set while the search goes on to the other drive. |
| 199 | FOUND | $4395 | `Directory::Found` | location | D4040 | copyall, lookup | Set once every name has been found. |
| 200 | DIRSEC | $4396 | `Directory::SearchSector` | location | D4040 | copyall, lookup | The directory sector being searched. |
| 201 | LSTBUF | $4399 | `Directory::LastBlock` | location | D4040 | copyall, lookup | 0 at the directory's last block. |
| 202 | FILCNT | $439B | `Directory::EntriesLeft` | location | D4040 | copyall, lookup | The entries left in the directory sector. |
| 203 | NAMBUF | $41B4 | `Directory::ListingLine` | location | D4040 | lstdir, trnsfr | The listing line being built, 36 bytes in drive 0's BAM buffer after the BAM's own (from its byte 180). |
| 204 | MSGLEN | = $0C | `Directory::BLOCKS_FREE_LENGTH` | constant | D4040 | trnsfr | The length of the listing's last line, `BLOCKS FREE`. |
| 205 | ERRTOK | = $C4 | `Errors::WORDS_OFFSET` | constant | D4040 | erproc | Where the words' texts start in the message table, which the copy searches from to expand a word's token. |
| 206 | ERREND | = $F9 | `Errors::MESSAGES_LENGTH` | constant | D4040 | erproc | The message table's length, where the search for a message or a word stops. |
| 207 | WTMODE | = $01 | `Files::MODE_WRITE` | constant | D4040 | open | OPEN's mode W, write. |
| 208 | APMODE | = $02 | `Files::MODE_APPEND` | constant | D4040 | open | OPEN's mode A, append. |
| 209 | MDMODE | = $03 | `Files::MODE_MODIFY` | constant | D4040 | open | OPEN's mode M, modify (read a file not closed). |
| 210 | NMODES | = $04 | `Files::MODE_COUNT` | constant | D4040 | open | The four letters of the mode table, R, W, A and M. |
| 211 | PRGTRK | = $11 | `Files::LastProgramTrack` | location | D4040 | open | The first track of the last program loaded, for LOAD "*". |
| 212 | TEMPSA | $433B | `Files::SavedSecondary` | location | D4040 | open | OPEN's secondary address, kept while it parses. |
| 213 | PRGSEC | $4374 | `Files::LastProgramSector` | location | D4040 | open | The first sector of the last program loaded. |
| 214 | MODE | $439D | `Files::Mode` | location | D4040 | open | OPEN's mode, one of MODE_ (read 0). |
| 215 | NMIFLG | $10F2 | `Idle::NmiDebounce` | location | D4040 | idle | Cleared before each command; nothing reads it. |
| 216 | UNLSN | = $3F | `Ieee::UNLISTEN` | constant | D4040 | ieee | The bus's UNLISTEN command. |
| 217 | LSNADR | = $0C | `Ieee::ListenAddress` | location | D4040 | dskint, ieee | The drive's LISTEN command, $20 plus the device number, 8 plus the jumpers. |
| 218 | TLKADR | = $0D | `Ieee::TalkAddress` | location | D4040 | dskint, ieee | The drive's TALK command, $40 plus the device number. |
| 219 | ADRSED | = $10 | `Ieee::Addressed` | location | D4040 | ieee | Non-zero while the drive is the one addressed by the last LISTEN or TALK, so the secondary addresses that follow are its own. |
| 220 | REVCNT | $435C | `Jobs::Retries` | location | D4040 | dskint, jobs, tst2 | A failed job's recovery: bits 0-4 the tries of a job, bits 0-5 the recoveries after a bump, bit 7 set for none. |
| 221 | ERRCNT | $435D | `Jobs::ErrorCounts` | location | D4040 | jobs, tst2 | Each buffer's tries left for its job, 14 entries. |
| 222 | NSSL | = $06 | `Relative::SIDE_SECTOR_COUNT` | constant | D4040 | addrel, sstest | The most side sectors a relative file has. |
| 223 | NSSP | = $78 | `Relative::POINTERS_PER_SIDE_SECTOR` | constant | D4040 | ssutil | The 120 data blocks one side sector lists. |
| 224 | RESULT | = $1E | `Relative::Product` | location | D4040 | fndrel | Four bytes: the record number times the record size plus the offset, the record's place in the file. |
| 225 | ACCUM | = $22 | `Relative::Accumulator` | location | D4040 | fndrel | Five bytes the multiplication and division work in. |
| 226 | LXINT | = $3F | `Startup::FREE_CHANNELS` | constant | D4040 | dskint | <FreeChannels> at reset: channels 0-5 free, the command and error channels taken. |
| 227 | CODE | $D000 | `FormatCode` | table | D4040 | duplct | The format routine's bytes in the DOS's ROM, which <Commands::Format> copies, with the 96 bytes after them, to buffers 0 to 2 ($1100-$13FF, the controller's $0500-$07FF) for the controller to run as an execute job. |
| 228 | DCHKSM | $D2A0 | `LowRomChecksum` | table | D4040 | chksum | The $D000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>) comes to the chip's first page, $D0. |
| 229 | CMDTBL | $D2A1 | `CommandLetters` | table | D4040 | parsex | The commands' letters, IVDMBUPCRSN; the parser's command number is the index: I initialize, V validate, D duplicate, M memory, B block, U user, P position, C copy, R rename, S scratch, N new. |
| 230 | CJUMPL | $D2AC | `CommandRoutinesLow` | table | D4040 | parsex | Each command's routine, low bytes. |
| 231 | CJUMPH | $D2B7 | `CommandRoutinesHigh` | table | D4040 | parsex | And high bytes. |
| 232 | STRUCT | $D2BB | `PATTERN_ORIGIN` | constant | D4040 | parsex | Where <CommandPatterns> would start if it held a pattern for command 0, so that the command's number indexes the table (LOAD's is <Commands::LOAD_STRUCTURE>, 11): the table's address less 7, copy's number. |
| 233 | TRKTBL | $D2C7 | `ZoneLastTracks` | table | D4040 |  | The last track of each zone, 17, 24, 30 and 35. |
| 234 | MODLST | $D2CB | `FileModes` | table | D4040 | open | OPEN's modes: R, W, A, M. |
| 235 | TPLST | $D2CF | `OpenTypeLetters` | table | D4040 | open | The types OPEN takes: D, S, P, U, L. |
| 236 | TYPLST | $D2D4 | `TypeFirstLetters` | table | D4040 | setdrv, trnsfr | The types' names' first letters, DSPUR (DEL, SEQ, PRG, USR, REL)... |
| 237 | TP1LST | $D2D9 | `TypeSecondLetters` | table | D4040 | trnsfr | ...second, EERSE... |
| 238 | TP2LST | $D2DE | `TypeThirdLetters` | table | D4040 | trnsfr | ...and third, LQGRL. |
| 239 | ER00 | $D2E3 | `BitZero` | table | D4040 | nulbuf | 0: BIT clears negative and overflow and sets zero. |
| 240 | ER0 | $D2E4 | `BitNeither` | table | D4040 | sstest, ssutil | $3F: BIT clears negative and overflow. |
| 241 | ER1 | $D2E5 | `BitOverflow` | table | D4040 | sstest, ssutil | $7F: overflow set, negative clear. |
| 242 | ER2 | $D2E6 | `BitNegative` | table | D4040 | sstest | $BF: negative set, overflow clear. |
| 243 | ER3 | $D2E7 | `BitBoth` | table | D4040 | sstest | $FF: negative and overflow set. |
| 244 | IPBM | $D2E8 | `BamPages` | table | D4040 | block, close, lstdir, trnsfr, tstfnd | Each drive's BAM page: $41 for drive 0 (<Drive0Bam>), $42 for drive 1 (<Drive1Bam>). |
| 245 | SECTRK | $D2EA | `ControllerTables` | table | D4040 | dskint | The controllers' tables, a row of <CONTROLLER_TABLE_SIZE> bytes each, one of which the start-up copies to <SectorsPerTrack> (<Startup::SetControllerTables>): the sectors on a track in each zone, innermost first, then the gap after a header, the smallest gap count after each sector, and the format's letter. |
| 246 | TABJMP | $D2F8 | `Format::Stop` | routine | D4040 | dskint | The controller's stop: 6504 code that <Startup::Reset> copies, with the bytes after it, to buffer 0 and runs as a jump job before it tests the shared RAM. |
| 247 | ROM1 | $D2F8 | `Format::Stop` | routine | D4040 |  | The controller's stop: 6504 code that <Startup::Reset> copies, with the bytes after it, to buffer 0 and runs as a jump job before it tests the shared RAM. |
| 248 | PEZRO | $D301 | `Startup::BlinkFault` | routine | D4040 | dskint | Shows a self-test's failure, forever: it blinks all three LEDs (the error LED and both drives') the error number plus one times, a third of a second on and a third off at 1 MHz, stays dark three periods more, and blinks it again. |
| 249 | PERR | $D304 | `Startup::BlinkFault::Numbered` | local | D4040 | dskint | Blinks <FaultNumber>. |
| 250 | PE20 | $D307 | `Startup::BlinkFault::Again` | local | D4040 | dskint | The number again, for each round. |
| 251 | PE30 | $D308 | `Startup::BlinkFault::Blink` | local | D4040 | dskint | One blink: all three LEDs on for 256 counts of 256. |
| 252 | PD10 | $D30E | `Startup::BlinkFault::OnOuter` | local | D4040 | dskint | Counts A up to 0, Y times (256 once Y is 0). |
| 253 | PD20 | $D30F | `Startup::BlinkFault::OnInner` | local | D4040 | dskint | The count up. |
| 254 | PE40 | $D319 | `Startup::BlinkFault::Pause` | local | D4040 | dskint | Then as long off. |
| 255 | PD11 | $D31A | `Startup::BlinkFault::OffOuter` | local | D4040 | dskint | Counts A up to 0, 256 times. |
| 256 | PD21 | $D31B | `Startup::BlinkFault::OffInner` | local | D4040 | dskint | The count up. |
| 257 | DSKINT | $D32B | `Startup::Reset` | routine | D4040 | vector | Starts the DOS from power-on, the processor's reset: sets the RIOTs' ports, tests the zero page, the ROMs, the controller and the shared RAM (blinking the LEDs forever at a failure, <BlinkFault>), then sets up the DOS's tables. |
| 258 | PU10 | $D348 | `Startup::Reset::FillZeroPage` | local | D4040 | dskint | The zero page test: each byte is first set to its own address... |
| 259 | PU20 | $D34E | `Startup::Reset::CheckZeroPageByte` | local | D4040 | dskint | ...then counted up to $FF, checked, and one more to 0, so the zero page ends clear (<FaultNumber> 0 with it). |
| 260 | PU30 | $D351 | `Startup::Reset::CountUp` | local | D4040 | dskint | Increments the byte until Y, one ahead of it, wraps. |
| 261 | RM10 | $D362 | `Startup::Reset::TestRom` | local | D4040 | dskint | Tests a 4 KB ROM chip, from the one at $F000 down to $D000: sums its bytes from its last page down, adding each carry back in, and the sum must be the chip's first page (its checksum byte makes it so). |
| 262 | RT10 | $D36E | `Startup::Reset::NextPage` | local | D4040 | dskint | The chip's next page down. |
| 263 | RT20 | $D370 | `Startup::Reset::AddByte` | local | D4040 | dskint | Adds the page's bytes. |
| 264 | PERR2 | $D37D | `Startup::Reset::ToBlinkFault` | local | D4040 | dskint | Blinks <FaultNumber> if not equal. |
| 265 | RCON1 | $D383 | `Startup::Reset::CopyStop` | local | D4040 | dskint | The controller's test: <Format::Stop>'s page to buffer 0 (Y is 0)... |
| 266 | CDELAY | $D393 | `Startup::Reset::WaitForController` | local | D4040 | dskint | Waits about a tenth of a second for the job's byte to clear: X counts from $D0 (the last ROM's page) down past $80, a pass of 256 counts each. |
| 267 | CR20 | $D3A0 | `Startup::Reset::TestRam` | local | D4040 | dskint | The shared RAM's test, its four 1 KB chips from $1000. |
| 268 | CR30 | $D3A2 | `Startup::Reset::NextChip` | local | D4040 | dskint | Tests the chip at page A. |
| 269 | RAMTST | $D3A6 | `Startup::Reset::FillChip` | local | D4040 |  | Fills its four pages with each byte's offset plus its page... |
| 270 | RA10 | $D3A8 | `Startup::Reset::FillRam` | local | D4040 | dskint | Fills a byte, and the next page after 256. |
| 271 | RA30 | $D3B8 | `Startup::Reset::CheckRamPage` | local | D4040 | dskint | ...then, from the top down, checks each byte, writes its inverse and checks that, and leaves it 0. |
| 272 | RA40 | $D3BA | `Startup::Reset::CheckRamByte` | local | D4040 | dskint | Checks a byte, downward. |
| 273 | DIAGOK | $D3DC | `Startup::Reset::Initialize` | local | D4040 | dskint | The set-up, which UI and U9 enter through <NmiVector>: a new stack, and the LEDs off. |
| 274 | INTTAB | $D3F4 | `Startup::Reset::SetBufferPointers` | local | D4040 |  | Sets <BufferPositions>: each data and BAM buffer's pointer to its page's start, from <BufferPages>... |
| 275 | INTT1 | $D3F8 | `Startup::Reset::NextBuffer` | local | D4040 | dskint | Sets buffer Y's pointer, at X. |
| 276 | DSKIN1 | $D41F | `Startup::Reset::ClearChannelTable` | local | D4040 | dskint | Clears an entry of <SecondaryChannels>. |
| 277 | DSKIN2 | $D426 | `Startup::Reset::FreeBuffers` | local | D4040 | dskint | Frees a channel's buffers and side sector. |
| 278 | SETSEC | $D46B | `Startup::SetControllerTables` | routine | D4040 |  | Copies the controller's table for the controller's ID to <SectorsPerTrack>, and sets the start-up message, 73, with <Track> and <Sector> 0. |
| 279 | SETS10 | $D474 | `Startup::SetControllerTables::Check2030` | local | D4040 |  | Or the 2030's, the second row. |
| 280 | SETS20 | $D47A | `Startup::SetControllerTables::Unknown` | local | D4040 |  | Neither: blinks the next error number. |
| 281 | SETS30 | $D47F | `Startup::SetControllerTables::Known` | local | D4040 | dskint | Copies the row from X. |
| 282 | SETS40 | $D481 | `Startup::SetControllerTables::CopyTable` | local | D4040 | dskint | Copies a byte. |
| 283 | SETERR | $D48D | `Startup::SetControllerTables::PowerOnMessage` | local | D4040 |  | The start-up message, 73, `CBM DOS V2`, for the error channel. |
| 284 | PONBMP | $D492 | `Startup::BumpBothDrives` | routine | D4040 |  | Bumps both drives' heads, to find track 1 (each job's header's track is set to 1), and lets ATN interrupt; the bumps run while the idle loop waits. |
| 285 | IDLE | $D4A7 (2: $D4A6) | `Idle::Loop` | routine | D4040 | erproc, ieee | The idle loop, where the DOS waits for the bus: it runs a command waiting from the command channel or an OPEN's name, then, forever, lights each drive's LED while a file is open on it (on secondary addresses 0-14) or a job of the job queue runs on it. |
| 286 | IDLE2 | $D4B8 (2: $D4B7) | `Idle::Loop::Scan` | local | D4040 | idle | The LEDs' scan, with ATN's interrupt on. |
| 287 | FILO1 | $D4C3 (2: $D4C2) | `Idle::Loop::CheckSecondary` | local | D4040 | idle | Counts a secondary address's open file on its drive: the drive of its active buffer's last job. |
| 288 | FILO2 | $D4DB (2: $D4DA) | `Idle::Loop::NextSecondary` | local | D4040 | idle | The next secondary address down. |
| 289 | TSTFIL | $D4DF (2: $D4DE) | `Idle::Loop::ScanJobs` | local | D4040 |  | Counts each job still running, on its drive, in the data buffers' entries. |
| 290 | FIL5 | $D4E1 (2: $D4E0) | `Idle::Loop::CheckJob` | local | D4040 | idle | Counts buffer Y's job if it is running (bit 7 set). |
| 291 | FIL6 | $D4EB (2: $D4EA) | `Idle::Loop::NextJob` | local | D4040 | idle | The next buffer down. |
| 292 | FILO3 | $D4FC (2: $D4FB) | `Idle::Loop::CheckDrive1` | local | D4040 | idle | Drive 1's LED. |
| 293 | FILO4 | $D504 (2: $D503) | `Idle::Loop::SetLeds` | local | D4040 | idle | Writes the LEDs, and scans again. |
| 294 | ATNIRQ | $D50B (2: $D50A) | `Ieee::AtnInterrupt` | routine | D4040 | vector | The ATN interrupt, the IRQ, which takes the PET's commands. |
| 295 | ATN10 | $D51E (2: $D51D) | `Ieee::AtnInterrupt::Acknowledge` | local | D4040 | ieee | Ready for a command byte: ATNA set to match ATN, NRFD let go (ready), NDAC held low (not yet accepted). |
| 296 | ATN20 | $D526 (2: $D525) | `Ieee::AtnInterrupt::WaitForCommand` | local | D4040 | ieee | Waits for a byte (DAV low) while ATN is held; when ATN goes, the commands are over. |
| 297 | ATN30 | $D52F (2: $D52E) | `Ieee::AtnInterrupt::NextCommand` | local | D4040 | ieee | Takes the byte: NRFD low (busy), EOI's state, the byte inverted from the data lines, then NDAC let go (accepted). |
| 298 | DCDE | $D54A (2: $D549) | `Ieee::AtnInterrupt::DecodeCommand` | local | D4040 |  | Decodes the command by its kind, bits 5 and 6 (Y is 0 for the flags cleared). |
| 299 | DCDE20 | $D55E (2: $D55D) | `Ieee::AtnInterrupt::ListenCommand` | local | D4040 | ieee | LISTEN: its own makes it the listener; <UNLISTEN> stops it listening; any other only unaddresses it. |
| 300 | DCDE30 | $D56A (2: $D569) | `Ieee::AtnInterrupt::Unaddressed` | local | D4040 | ieee | No longer addressed: the secondary addresses that follow aren't its. |
| 301 | DCDE40 | $D56F (2: $D56E) | `Ieee::AtnInterrupt::OwnListen` | local | D4040 | ieee | Its own LISTEN: listening, not talking. |
| 302 | DCDE50 | $D573 (2: $D572) | `Ieee::AtnInterrupt::DefaultSecondary` | local | D4040 | ieee | Addressed, with no secondary address yet. |
| 303 | DCDE60 | $D57D (2: $D57C) | `Ieee::AtnInterrupt::TalkCommand` | local | D4040 | ieee | TALK: any TALK or UNTALK stops it talking; its own makes it the talker, and stops it listening. |
| 304 | DCDE70 | $D58B (2: $D58A) | `Ieee::AtnInterrupt::SecondaryByte` | local | D4040 | ieee | A secondary address, its own once addressed: the byte, its address, and CLOSE's at once. |
| 305 | DCDE80 | $D5A2 (2: $D5A1) | `Ieee::AtnInterrupt::CommandDone` | local | D4040 | ieee | Waits for the PET to let DAV go, then takes the next command. |
| 306 | ATN40 | $D5A2 (2: $D5A1) | `Ieee::AtnInterrupt::CommandDone` | local | D4040 | ieee | Waits for the PET to let DAV go, then takes the next command. |
| 307 | ATN50 | $D5AA (2: $D5A9) | `Ieee::AtnInterrupt::AtnReleased` | local | D4040 | ieee | ATN is gone. |
| 308 | ATN60 | $D5BD (2: $D5BC) | `Ieee::AtnInterrupt::NotListening` | local | D4040 | ieee | Otherwise ATNA cleared and NDAC let go, and the talker talks. |
| 309 | ATN70 | $D5CD (2: $D5CC) | `Ieee::AtnInterrupt::ToIdle` | local | D4040 | ieee |  |
| 310 | LISTEN | $D5D0 (2: $D5CF) | `Ieee::Listen` | routine | D4040 | ieee | Listens: takes each byte the PET sends, as a listener, for the channel the secondary address writes to (or an OPEN's name), and stores it (<Files::AcceptByte>), until ATN interrupts it. |
| 311 | LSN10 | $D5D8 (2: $D5D7) | `Ieee::Listen::WaitForByte` | local | D4040 | ieee | Waits for the byte (DAV low). |
| 312 | LSN15 | $D5E7 (2: $D5E6) | `Ieee::Listen::NotWriting` | local | D4040 | ieee | So does an OPEN's name. |
| 313 | LSN20 | $D5EF (2: $D5EE) | `Ieee::Listen::NoChannel` | local | D4040 |  | No channel: secondary address 1's bytes are dropped. |
| 314 | LSN21 | $D5F5 (2: $D5F4) | `Ieee::Listen::Refuse` | local | D4040 | ieee | Any other's byte is refused: waits for the PET to let DAV go, then lets NDAC go, and returns. |
| 315 | LSN25 | $D603 (2: $D602) | `Ieee::Listen::Discard` | local | D4040 | ieee | Drops bytes until ATN: NRFD low and NDAC let go (accepted)... |
| 316 | LSN26 | $D613 (2: $D612) | `Ieee::Listen::DiscardReady` | local | D4040 | ieee | ...then, once DAV is high, NDAC low and NRFD let go (ready). |
| 317 | LSN28 | $D628 (2: $D627) | `Ieee::Listen::DiscardNext` | local | D4040 | ieee | Waits for DAV high, as it already is, so the loop runs freely: NDAC is let go again at once, before the PET has put the next byte, which the PET then finds accepted as soon as it pulls DAV. |
| 318 | LSN30 | $D630 (2: $D62F) | `Ieee::Listen::NextByte` | local | D4040 | ieee | Takes the byte: NRFD low (busy), EOI's state, the byte inverted from the data lines, then, with interrupts off, NDAC let go (accepted). |
| 319 | LSN40 | $D64C (2: $D64B) | `Ieee::Listen::WaitForRelease` | local | D4040 | ieee | Waits for the PET to let DAV go, holds NDAC low for the next byte, and stores this one. |
| 320 | LSTRTN | $D65C (2: $D65B) | `Ieee::Listen::ToListen` | local | D4040 |  | Interrupts on, and the next byte. |
| 321 | TALK | $D660 (2: $D65F) | `Ieee::Talk` | routine | D4040 | ieee | Talks: sends the bytes of the channel the secondary address reads, as the talker, each fetched ahead (<Files::NextByte>), the last with EOI, until the channel has no more, ATN interrupts it, or no listener is left. |
| 322 | TALK1 | $D665 (2: $D664) | `Ieee::Talk::NextByte` | local | D4040 | ieee | Sends the channel's next byte, if it has one (status bit 7). |
| 323 | NOTLK | $D66B (2: $D66A) | `Ieee::Talk::NotReady` | local | D4040 | ieee |  |
| 324 | TLK10 | $D66C (2: $D66B) | `Ieee::Talk::WaitForListeners` | local | D4040 | ieee | Waits for every listener to be ready (NRFD high), puts the byte on the data lines, and pulls DAV, with EOI unless the status's <CHANNEL_MORE> bit, EOI's own bit, is set. |
| 325 | TLK20 | $D682 (2: $D681) | `Ieee::Talk::WaitForTaken` | local | D4040 | ieee | Waits for the listeners to start taking it (NRFD low). |
| 326 | TLK30 | $D694 (2: $D693) | `Ieee::Talk::FetchNext` | local | D4040 | ieee | Fetches the next byte meanwhile. |
| 327 | TLK35 | $D697 (2: $D696) | `Ieee::Talk::WaitForAccepted` | local | D4040 | ieee | Waits for every listener to accept it (NDAC high). |
| 328 | TLKRTN | $D69C (2: $D69B) | `Ieee::Talk::ReleaseLines` | local | D4040 |  | Lets the data lines, DAV and EOI go. |
| 329 | TLK40 | $D6A9 (2: $D6A8) | `Ieee::Talk::WaitForNextCycle` | local | D4040 | ieee | Waits for the listeners to pull NDAC low again, then sends the next. |
| 330 | NXTTS | $D6B0 (2: $D6AF) | `Bam::AllocateNext` | routine | D4040 | addrel, newss, opchnl, tst2 | Finds the next free block for a file after the active buffer's block, marks it used in the BAM (<MarkUsed>) and returns it in <Track> and <Sector>. |
| 331 | NXTDS | $D6B7 (2: $D6B6) | `Bam::AllocateNext::Search` | local | D4040 | tst4 | Points <BamPointer> at the drive's BAM: revision 1 does it here, revision 2 calls <SetPointer>, which does the same. |
| 332 | NXT1 | $D6C2 (2: $D6B9) | `Bam::AllocateNext::TestTrack` | local | D4040 | tstfnd | Does the track have a free sector? If not, the next track away from the directory: on the directory's track itself the disk is full. |
| 333 | NXTERR | $D6E7 (2: $D6DE) | `Bam::AllocateNext::DiskFull` | local | D4040 | tstfnd | 72 DISK FULL. |
| 334 | NXT2 | $D6EC (2: $D6E3) | `Bam::AllocateNext::Downward` | local | D4040 | tstfnd | Below the directory: the track before, until track 0; then on from the track after the directory's, upward, as the next pass. |
| 335 | FNDNXT | $D6FE (2: $D6F5) | `Bam::AllocateNext::TrackHasRoom` | local | D4040 | tstfnd | The track has free sectors: the first sector to try is <SectorInterleave> past the block's. |
| 336 | FNDN3 | $D723 (2: $D71A) | `Bam::AllocateNext::FromSectorZero` | local | D4040 | tstfnd | From sector 0. |
| 337 | FNDN0 | $D727 (2: $D71E) | `Bam::AllocateNext::FindSector` | local | D4040 | tstfnd | The track's bits, shifted to just before <Sector> (<LoadTrack>). |
| 338 | FNDN1 | $D72A (2: $D721) | `Bam::AllocateNext::TestSector` | local | D4040 | tstfnd | Is the sector free? If so it is taken. |
| 339 | FNDN5 | $D739 (2: $D730) | `Bam::AllocateNext::NextSector` | local | D4040 | tstfnd | The next sector, up to the one numbered as the count; after it, round to sector 0 (where the bits are loaded again). |
| 340 | FNDN2 | $D744 (2: $D73B) | `Bam::AllocateNext::Found` | local | D4040 | tstfnd | Free: marked used (<MarkUsed>), which returns. |
| 341 | INTTS | $D747 (2: $D73E) | `Bam::AllocateFirst` | routine | D4040 | opchnl | Finds the first free block for a new file, marks it used in the BAM (<MarkUsed>) and returns it in <Track> and <Sector>: the lowest free sector on the free track nearest the directory's, trying the track below it before the track the same distance above (17, 19, 16, 20 and so on). |
| 342 | LOOP | $D74E (2: $D745) | `Bam::AllocateFirst::TestPair` | local | D4040 | tstfnd | The track below, then its mirror above the directory (36 less it): the first with a free sector, its BAM offset in Y, is used. |
| 343 | FNDSEC | $D76C (2: $D763) | `Bam::AllocateFirst::FindSector` | local | D4040 | tstfnd | The track, from its BAM offset; its bits loaded from sector 0 (<LoadTrack>). |
| 344 | FND1 | $D778 (2: $D76F) | `Bam::AllocateFirst::TestSector` | local | D4040 | tstfnd | Each sector in turn, until one is free; after 256 tries, 71 DIR ERROR. |
| 345 | FND3 | $D786 (2: $D77D) | `Bam::AllocateFirst::Found` | local | D4040 | tstfnd | Free: marked used (<MarkUsed>), which returns. |
| 346 | SETBMP | $D789 (2: $D780) | `Bam::SetPointer` | routine | D4040 | duplct, frets, new, tstfnd, verdir | Points <BamPointer> at the BAM of the drive in <DriveNumber>, the page <BamPages> gives it. |
| 347 | AVAIL | $D795 (2: $D78C) | `Bam::LoadTrack` | routine | D4040 | block, tstfnd | Loads the BAM's entry for <Track> into <Temporary> to <Temporary>+3, checks it (<CheckTrackCount>), and shifts the sector bits right <Sector> times, so that the next <LoadTrack::ShiftOnce> gives <Sector>'s bit. |
| 348 | AV1 | $D7A0 (2: $D797) | `Bam::LoadTrack::CopyBits` | local | D4040 | tstfnd | Each bit byte, to <Temporary>+2 down to <Temporary>. |
| 349 | AV2 | $D7B1 (2: $D7A8) | `Bam::LoadTrack::ShiftOnce` | local | D4040 | block, tstfnd | One shift, through the carry. |
| 350 | AV3 | $D7B3 (2: $D7AA) | `Bam::LoadTrack::Shift` | local | D4040 | tstfnd | Y shifts. |
| 351 | AV4 | $D7BC (2: $D7B3) | `Bam::LoadTrack::Done` | local | D4040 | tstfnd | Done. |
| 352 | AVCK | $D7BD (2: $D7B4) | `Bam::CheckTrackCount` | routine | D4040 | close, tstfnd | Checks a track's BAM entry, as <LoadTrack> loaded it: the bits set in <Temporary> to <Temporary>+2 must number its free count, <Temporary>+3. |
| 353 | AVCK3 | $D7C3 (2: $D7BA) | `Bam::CheckTrackCount::CountBit` | local | D4040 | tstfnd | A bit set: counted. |
| 354 | AVCK4 | $D7C4 (2: $D7BB) | `Bam::CheckTrackCount::NextBit` | local | D4040 | tstfnd | Each bit of the byte, until none is left. |
| 355 | AVCK5 | $D7C9 (2: $D7C0) | `Bam::CheckTrackCount::NextByte` | local | D4040 | tstfnd | The next byte, <Temporary>+2 down to <Temporary>. |
| 356 | AVCK6 | $D7DA (2: $D7D1) | `Bam::CheckTrackCount::Done` | local | D4040 | tstfnd | The counts agree. |
| 357 | MAXSEC | $D7DB (2: $D7D2) | `SectorsOnTrack` | routine | D4040 | duplct, jobs, tstfnd, verdir | Gives the number of sectors on a track, by its speed zone: tracks 1 to 17 have the most, 31 to 35 the fewest. |
| 358 | MAX1 | $D7DD (2: $D7D4) | `SectorsOnTrack::Zone` | local | D4040 | tstfnd | Each zone's end, from the outermost zone in: the track is in the first zone whose end it is below. |
| 359 | TRKNUM | $D7E7 (2: $D7DE) | `ZoneLimits` | table | D4040 | tstfnd | The first track past each speed zone, innermost zone first, for <SectorsOnTrack>: 36 for tracks 31 to 35, 31 for 25 to 30, 25 for 18 to 24 and 18 for 1 to 17. |
| 360 | ERRTAB | $D7EB (2: $D7E2) | `Errors::Messages` | table | D4040 | erproc | The error messages, as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text, whose first and last bytes have bit 7 set, with tokens (the `WORD_` constants) for words that messages share. |
| 361 | MOVERR | $D8E4 (2: $D8DB) | `Errors::CopyMessage` | routine | D4040 | erproc | Finds an error's entry in <Messages> and copies its text to the message being built, with each token expanded to a space and its word: it calls itself, from <Words>, for each. |
| 362 | MER5 | $D8EF (2: $D8E6) | `Errors::CopyMessage::Found` | local | D4040 | erproc | Found: past the entry's other numbers, to its text's first byte, which has bit 7 set. |
| 363 | MER6 | $D8F7 (2: $D8EE) | `Errors::CopyMessage::PutByte` | local | D4040 | erproc | Each byte of the text but the last, bit 7 off: a token is expanded, a character put as it is. |
| 364 | MER65 | $D8FE (2: $D8F5) | `Errors::CopyMessage::NextByte` | local | D4040 | erproc | The next byte; the last, with bit 7 set, is kept on the stack while it is put, as the sign to stop. |
| 365 | MER70 | $D910 (2: $D907) | `Errors::CopyMessage::Token` | local | D4040 | erproc | A token that is not the last byte: kept on the stack with bit 7 clear, as the sign to go on after its word. |
| 366 | MER7 | $D911 (2: $D908) | `Errors::CopyMessage::ExpandToken` | local | D4040 | erproc | A space, then the token's word, copied by a call to this routine from <Words>, with X kept in <Temporary>+3. |
| 367 | ERROR | $D925 (2: $D91C) | `Errors::JobError` | routine | D4040 | autoit, duplct, tst2 | Sets the message for a job that failed, then ends the command like <Abort>, so it never returns. |
| 368 | ERR1 | $D93E (2: $D935) | `Errors::JobError::Convert` | local | D4040 | erproc | The code plus $20, less 2: 20 to 29 in BCD. |
| 369 | ERR2 | $D95B (2: $D952) | `Errors::JobError::NotValidating` | local | D4040 | erproc | Not validating: the number back, and on into <Abort>. |
| 370 | CMDER2 | $D95C (2: $D953) | `Errors::Abort` | routine | D4040 | block, close, jobs, parsex, ssend, tstfnd | Sets the message for an error, with the current track and sector, and ends the command with <Recover>: it never returns. |
| 371 | CMDER3 | $D95F (2: $D956) | `Errors::Recover` | routine | D4040 | erproc | Ends a failed command and goes idle: it never returns. |
| 372 | TLKERR | $D98C (2: $D983) | `Errors::Recover::WhileTalking` | local | D4040 |  | Talking: the read channel, and DAV let go, so the computer does not take another byte. |
| 373 | LSNERR | $D999 (2: $D990) | `Errors::Recover::WhileListening` | local | D4040 | erproc | Listening: the write channel, NRFD let go and the ATN acknowledge cleared, so the bus is not left waiting on the drive and the hardware answers the next ATN. |
| 374 | TLERR | $D9A6 (2: $D99D) | `Errors::Recover::FreeChannel` | local | D4040 | erproc | Frees the channel in <Channel> unless its file is a relative or direct one, whose type <Files::ChannelType> gives as <TYPE_RELATIVE> or above. |
| 375 | ERR10 | $D9AE (2: $D9A5) | `Errors::Recover::ToIdle` | local | D4040 | erproc | On to the idle loop, which never returns. |
| 376 | HEXDEC | $D9B1 (2: $D9A8) | `Errors::PutDecimal` | routine | D4040 | erproc | Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like <PutBcd>. |
| 377 | HEX0 | $D9B5 (2: $D9AC) | `Errors::PutDecimal::Count` | local | D4040 | erproc | One count up, for each unit of the number. |
| 378 | HEX5 | $D9C0 (2: $D9B7) | `Errors::PutDecimal::Converted` | local | D4040 | erproc | The count is done: binary mode again. |
| 379 | BCDDEC | $D9C1 (2: $D9B8) | `Errors::PutBcd` | routine | D4040 | erproc | Puts a BCD number's two digits, as characters, at the message's end. |
| 380 | BCD2 | $D9CA (2: $D9C1) | `Errors::PutDigit` | routine | D4040 | erproc | Puts a digit's character at the message's end. |
| 381 | OKERR | $D9D2 (2: $D9C9) | `Errors::SetOk` | routine | D4040 | parsex | Turns the error LED off (<TurnOffErrorLed>) and sets the message 00, OK,00,00, as <SetMessage> does. |
| 382 | ERRTS0 | $D9D7 (2: $D9CE) | `Errors::SetMessageWithoutBlock` | routine | D4040 | dskint, tst4 | Sets the message for an error with no block: its track and sector are 0. |
| 383 | ERRMSG | $D9DD (2: $D9D4) | `Errors::SetMessage` | routine | D4040 | erproc, parsex | Builds the error message "nn,TEXT,tt,ss" in <ErrorBuffer>, with the current track and sector, and makes the error channel ready to talk it. |
| 384 | ERMSG2 | $D9FA (2: $D9F1) | `Errors::SetMessage::TrackAndSector` | local | D4040 |  | The track, then the sector, each after a comma. |
| 385 | FRETS | $DA1C (2: $DA13) | `Bam::MarkFree` | routine | D4040 | block, scrtch | Marks the block <Track> and <Sector> free in <DriveNumber>'s BAM: sets its bit and adds 1 to the track's count of free blocks. |
| 386 | FRERTS | $DA34 (2: $DA2B) | `Bam::MarkFree::Done` | local | D4040 | frets | Returns: carry set when the block was already free, clear after the count's ADC. |
| 387 | SETLDS | $DA35 (2: $DA2C) | `TurnOnActivityLed` | routine | D4040 | block, lookup, new, open, setdrv, tst2, tst4 | Lights the activity LED of the drive in <DriveNumber> and turns the other drive's off, in RIOT 2's port B (<Riot2PortB>), whose bits 3 and 4 drive the two LEDs on the 4040's front panel. |
| 388 | LEDS0 | $DA44 (2: $DA3B) | `TurnOnActivityLed::Drive0` | local | D4040 | frets | Drive 0: lights its LED. |
| 389 | LEDS1 | $DA47 (2: $DA3E) | `TurnOnActivityLed::Store` | local | D4040 | frets | Writes the LED bits to <Riot2PortB>. |
| 390 | ERROFF | $DA4B (2: $DA42) | `Errors::TurnOffErrorLed` | routine | D4040 | erproc, parsex, tst4 | Turns the error LED off: clears its bit in RIOT 2's port B (<Riot2PortB>). |
| 391 | STDIR | $DA54 (2: $DA4B) | `Directory::StartListing` | routine | D4040 | open | Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer. |
| 392 | DIR1 | $DA9F (2: $DA96) | `Directory::StartListing::FillBuffer` | local | D4040 | lstdir | Puts the lines of the next entries into the active buffer, until it is full or the entries end. |
| 393 | DIR10 | $DAC2 (2: $DAB9) | `Directory::StartListing::BufferFull` | local | D4040 | lstdir | Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active and the channel is ready to talk, and A is <DataByte>. |
| 394 | DIR3 | $DAD8 (2: $DACF) | `Directory::StartListing::LastLine` | local | D4040 | lstdir | Puts in the last line, `BLOCKS FREE` with the drive's free blocks as its number, then the program's end, three zeros: the line's own, and the zero link that no next line follows. |
| 395 | MOVBUF | $DB0C (2: $DB03) | `Directory::PutLineText` | routine | D4040 | lstdir | Puts the 27 bytes of the listing line's text, from <ListingLine>, into the active buffer. |
| 396 | MOVB1 | $DB0E (2: $DB05) | `Directory::PutLineText::Loop` | local | D4040 | lstdir | Puts each byte. |
| 397 | GETDIR | $DB1A (2: $DB11) | `Directory::NextListingByte` | routine | D4040 | tst4 | Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready for the lines after it. |
| 398 | GETD3 | $DB20 (2: $DB17) | `Directory::NextListingByte::BufferEnd` | local | D4040 | lstdir | The byte was the buffer's last: if the listing ends in this buffer, its status says the byte is the last, and otherwise the next lines are put in. |
| 399 | GD1 | $DB31 (2: $DB28) | `Directory::NextListingByte::Refill` | local | D4040 | lstdir | Puts the next lines in the buffer, and gives the byte. |
| 400 | NUMFRE | $DB34 (2: $DB2E) | `Bam::CopyFreeBlocks` | routine | D4040 | addrel, trnsfr | Adds up the free blocks of <DriveNumber>'s disk, from the free count of each track in its BAM (<BamPages>), and puts the sum in <BlockTotal>. |
| 401 | NUMF1 | $DB42 (2: $DB3C) | `Bam::CopyFreeBlocks::Add` | local | D4040 | lstdir | Adds the track's count, carrying into X. |
| 402 | NUMF2 | $DB48 (2: $DB42) | `Bam::CopyFreeBlocks::NextTrack` | local | D4040 | lstdir | On to the next track's count, past the directory track, to the last track. |
| 403 | PARSXQ | $DB5B (2: $DB55) | `Commands::Execute` | routine | D4040 | idle | Runs the string in <CommandBuffer>, which the PET sent to the command channel, or which came with an OPEN as a file name. |
| 404 | PS05 | $DB6B (2: $DB65) | `Commands::Execute::CommandChannel` | local | D4040 | parsex | A command: the tables are cleared and the length set (<Prepare>), and the first letter goes to <Character>. |
| 405 | PS10 | $DB75 (2: $DB6F) | `Commands::Execute::Search` | local | D4040 | parsex | Looks for the letter in <CommandLetters>, from the last; none matches, and the command is a 31 SYNTAX ERROR. |
| 406 | PS20 | $DB85 (2: $DB7F) | `Commands::Execute::Found` | local | D4040 | parsex | Found: <CommandNumber> = the command's index. |
| 407 | PS30 | $DB8F (2: $DB89) | `Commands::Execute::Dispatch` | local | D4040 | parsex | Jumps to the handler's address from <CommandRoutinesLow> and <CommandRoutinesHigh>, through <Temporary>. |
| 408 | ENDCMD | $DB9F (2: $DB99) | `Commands::Finish` | routine | D4040 | block, close, copyall, duplct, new, open, record, rename, tst2, verdir | Ends a command successfully. |
| 409 | SCREND | $DBA9 (2: $DBA3) | `Commands::Finish::Report` | local | D4040 | scrtch | The scratch command ends here: message A with <Track> as the count and Y as the sector. |
| 410 | CLRCB | $DBBE (2: $DBB8) | `Commands::ClearBuffer` | routine | D4040 | erproc, parsex | Zeroes the <CommandBuffer>'s bytes, all <COMMAND_LENGTH_MAX> of them. |
| 411 | CLRB2 | $DBC2 (2: $DBBC) | `Commands::ClearBuffer::Loop` | local | D4040 | parsex | Each byte, from the last. |
| 412 | CMDERR | $DBC9 (2: $DBC3) | `Commands::Fail` | routine | D4040 | addrel, block, copysetup, memrw, new, open, parsex, record, rel2, rel3, rename, tst2, tst3, tstfnd | Ends a command with error A: track and sector 0 in the message, then the error channel's handling in <Errors::Abort>, which lights the error LED, frees the internal channels and goes back to the idle loop. |
| 413 | SIMPRS | $DBD2 (2: $DBCC) | `Commands::ParseDriveOnly` | routine | D4040 | open, tst2, verdir | Finds the drive of a string that names at most a drive (I, V, and OPEN of "$" read as a file). |
| 414 | SP10 | $DBE3 (2: $DBDD) | `Commands::ParseDriveOnly::ToFindDrive` | local | D4040 | parsex | Jumps to <FindDrive>. |
| 415 | PRSCLN | $DBE6 (2: $DBE0) | `Commands::FindColon` | routine | D4040 | copysetup, open, parsex | Scans the string from its start for ':' (<ScanFor>). |
| 416 | TAGCMD | $DBEF (2: $DBE9) | `Commands::ParseNames` | routine | D4040 | parsex | Works out the names of a string with ':' and perhaps '=': each name's start in <FileNameStart>, the counts in <FirstStreamEnd> and <SecondStreamEnd>, <SecondStreamStart>, and <Structure>, the string's shape. |
| 417 | TC25 | $DBF4 (2: $DBEE) | `Commands::ParseNames::NoName` | local | D4040 | parsex | No ':', or a ',' before it: 34 SYNTAX ERROR, no file given. |
| 418 | TC30 | $DBF9 (2: $DBF3) | `Commands::ParseNames::AfterColon` | local | D4040 | copysetup, parsex | With Y past the ':' and X its commas, as <FindColon> leaves them (C comes here): <FileNameStart> = the place before the ':', where the drive is. |
| 419 | TC35 | $DC01 (2: $DBFB) | `Commands::ParseNames::Equals` | local | D4040 | open | With <FileNameStart> set (<Files::LoadDirectory> comes here): scans on for '='. |
| 420 | TC40 | $DC0B (2: $DC05) | `Commands::ParseNames::FirstNames` | local | D4040 | parsex | Sets <Structure>'s bit 5 and bit 0, with bit 6. |
| 421 | TC50 | $DC29 (2: $DC23) | `Commands::ParseNames::SecondNames` | local | D4040 | parsex | Y = 0 means no '='. |
| 422 | TC60 | $DC46 (2: $DC40) | `Commands::ParseNames::CountSecond` | local | D4040 | parsex | Bit 2 if there is more than one second name. |
| 423 | TC70 | $DC4D (2: $DC47) | `Commands::ParseNames::SecondGiven` | local | D4040 | parsex | Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2. |
| 424 | TC75 | $DC55 (2: $DC4F) | `Commands::ParseNames::Check` | local | D4040 | parsex | <Structure> against the command's byte of <CommandPatterns>: a bit in both is a syntax error. |
| 425 | TC80 | $DC61 (2: $DC5B) | `Commands::ParseNames::BadSyntax` | local | D4040 | parsex | <PendingError> = the clashing bits; 30 SYNTAX ERROR. |
| 426 | PARSE | $DC69 (2: $DC63) | `Commands::ScanFor` | routine | D4040 | block, copysetup, open, parsex | Scans <CommandBuffer> from Y to <CommandLength> for the character A. |
| 427 | PR10 | $DC6C (2: $DC66) | `Commands::ScanFor::Next` | local | D4040 | parsex | The next character; the string's end is the not-found case. |
| 428 | PR20 | $DC81 (2: $DC7B) | `Commands::ScanFor::Pattern` | local | D4040 | parsex | '*' or '?': <PatternFlag> counts it. |
| 429 | PR25 | $DC84 (2: $DC7E) | `Commands::ScanFor::Comma` | local | D4040 | parsex | A ',' ends a name: the next one's start goes into <FileNameStart>+1,X, and the name just ended is marked if it had a pattern. |
| 430 | PR28 | $DC9B (2: $DC95) | `Commands::ScanFor::NextName` | local | D4040 | parsex | X on; at <FILE_NAME_COUNT>-1 names it stops as not found. |
| 431 | PR30 | $DCA0 (2: $DC9A) | `Commands::ScanFor::NotFound` | local | D4040 | parsex | Not found: Y = 0. |
| 432 | PR35 | $DCA2 (2: $DC9C) | `Commands::ScanFor::Found` | local | D4040 | parsex | The last name's end, <CommandLength>, goes into <FileNameStart>+1,X, with its pattern mark. |
| 433 | PR40 | $DCB4 (2: $DCAE) | `Commands::ScanFor::Return` | local | D4040 | parsex | A = Y, with zero set if it is 0. |
| 434 | CMDSET | $DCB6 (2: $DCB0) | `Commands::Prepare` | routine | D4040 | open, parsex, record | Sets <CommandLength> from the command buffer's count (the low byte of <CommandPointer>), without a RETURN at the end (or one before the last character). |
| 435 | CS07 | $DCCD (2: $DCC7) | `Commands::Prepare::Whole` | local | D4040 | parsex | No RETURN: the whole count. |
| 436 | CS08 | $DCCE (2: $DCC8) | `Commands::Prepare::SetSize` | local | D4040 | parsex | <CommandLength> = Y, and the length is checked. |
| 437 | CMDRST | $DCDF (2: $DCD9) | `Commands::Prepare::ClearTables` | local | D4040 | open, parsex | Clears the buffer's count, <RecordSize>, <FileType>, <MatchType>, <NameIndex>, <SecondStreamStart>, <FirstStreamEnd>, <SecondStreamEnd>, <PatternFlag> and <PendingError>, and the <FILE_NAME_COUNT> entries of each file name table (<FileNameStart>, <FileNameEntry>, <FileNameDrive>, <FileNameTrack> and <FileNameSector>). |
| 438 | CS10 | $DCFF (2: $DCF9) | `Commands::Prepare::ClearEntry` | local | D4040 | parsex | Each table's entry X-1, from the last. |
| 439 | ONEDRV | $DD10 (2: $DD0A) | `Commands::SetFirstDrive` | routine | D4040 | new, open | Takes only the first name, for N and OPEN, whose ',' parts are not names: <FirstStreamEnd> = <SecondStreamEnd>, and <SecondStreamEnd> and <SecondStreamStart> = 1. |
| 440 | ALLDRS | $DD1E (2: $DD18) | `Commands::SetDrives` | routine | D4040 | copysetup, open, rename, scrtch | Sets each name's drive, for names 0 to <SecondStreamEnd>-1: <DriveOfName>'s drive goes into <FileNameDrive>, bit 7 set if it was not given, and <FileNameStart> is moved past its ':'. |
| 441 | AD10 | $DD23 (2: $DD1D) | `Commands::SetDrives::Next` | local | D4040 | setdrv | Each name, <NameIndex> keeping the index, and Y the drive it defaults to. |
| 442 | SETDRV | $DD3A (2: $DD34) | `Commands::DriveOfName` | routine | D4040 | setdrv | Finds the drive in a name. |
| 443 | SD20 | $DD48 (2: $DD42) | `Commands::DriveOfName::Default` | local | D4040 | setdrv | The default drive, not marked as defaulted. |
| 444 | SD22 | $DD49 (2: $DD43) | `Commands::DriveOfName::Number` | local | D4040 | setdrv | Bit 0 is the drive ('0' or '1', or the default). |
| 445 | SD24 | $DD4B (2: $DD45) | `Commands::DriveOfName::Return` | local | D4040 | setdrv | Y = the drive, A = the place. |
| 446 | SD40 | $DD4E (2: $DD48) | `Commands::DriveOfName::Colon` | local | D4040 | setdrv | A ':' after the first character: the character before it, '0' or '1', is the drive. |
| 447 | SD50 | $DD5D (2: $DD57) | `Commands::DriveOfName::NoColon` | local | D4040 | setdrv | No ':' after the name: the default drive with bit 7 set, defaulted. |
| 448 | SETANY | $DD64 (2: $DD5E) | `Commands::FindDrive` | routine | D4040 | parsex | Sets <DriveNumber> for a command with at most a drive, from the character at <FileNameStart> or else the string's last character, '0' or '1'. |
| 449 | SA05 | $DD6C (2: $DD66) | `Commands::FindDrive::Try` | local | D4040 | setdrv | Tests the character at Y; the next try is the last character. |
| 450 | SA10 | $DD7F (2: $DD79) | `Commands::FindDrive::Default` | local | D4040 | setdrv | No drive given: <Structure> = $FF, and the last command's drive. |
| 451 | SA20 | $DD85 (2: $DD7F) | `Commands::FindDrive::Found` | local | D4040 | setdrv | <DriveNumber> = bit 0, and the LED. |
| 452 | TOGDRV | $DD8C (2: $DD86) | `Directory::ToggleDrive` | routine | D4040 | duplct, lookup, trnsfr, tst2 | Changes <DriveNumber> to the other drive, 0 or 1: a search of both drives goes on to the other one. |
| 453 | FS1SET | $DD95 (2: $DD8F) | `Commands::TakeType` | routine | D4040 | open, scrtch | Takes the file type off the names. |
| 454 | FS10 | $DDAD (2: $DDA7) | `Commands::TakeType::Search` | local | D4040 | setdrv | Each type letter but the first (D), from the last. |
| 455 | FS15 | $DDB5 (2: $DDAF) | `Commands::TakeType::Store` | local | D4040 | setdrv | <MatchType> = Y times 2. |
| 456 | TST0V1 | $DDBB (2: $DDB5) | `Commands::DriveDigit` | routine | D4040 | copysetup, open, setdrv | Tells whether a character is '0' or '1', a drive's digit. |
| 457 | T0V1 | $DDC5 (2: $DDBF) | `Commands::DriveDigit::Mask` | local | D4040 | setdrv | Keeps bits 7 and 0. |
| 458 | AUTOIT | $DDC8 (2: $DDC2) | `Commands::AutoInitialize` | routine | D4040 | autoit, lookup | Checks that the disk in <DriveNumber> is the one whose BAM the DOS holds, and reads the BAM again if the disk was changed: the initialization (I) a command would otherwise need, done for every directory search. |
| 459 | CATID5 | $DDD4 (2: $DDCE) | `Commands::AutoInitialize::CheckCode` | local | D4040 |  | Any other code: 0 or 1 is a header found. |
| 460 | CATID2 | $DDD8 (2: $DDD2) | `Commands::AutoInitialize::ToJobError` | local | D4040 | autoit | Any other error ends the command. |
| 461 | CATID3 | $DDDB (2: $DDD5) | `Commands::AutoInitialize::NoDisk` | local | D4040 | autoit | No disk: an error unless the other drive may be searched instead; then the other drive is checked, and the search keeps to it. |
| 462 | CATID4 | $DDEE (2: $DDE5) | `Commands::AutoInitialize::CheckId` | local | D4040 | autoit | A header found: its ID (the job's header, X being the job's buffer) against the drive's <DiskId>. |
| 463 | CATID1 | $DE0D (2: $DE04) | `Commands::AutoInitialize::ToInitializeDrive` | local | D4040 | autoit | Another disk: its BAM is read, by <Bam::InitializeDrive>, which returns to the caller. |
| 464 | OPTSCH | $DE10 (2: $DE07) | `Directory::ChooseDrives` | routine | D4040 | copyall, lookup, open, scrtch | Chooses the drives to search for the stream's names: <DriveNumber>, the drive to search first, and <DriveSearches>, how many more passes the search makes, each on the other drive. |
| 465 | OS10 | $DE1B (2: $DE12) | `Directory::ChooseDrives::NextName` | local | D4040 | lookup | Each name, from the last: adds the last name's drive bit to the mask on the stack, then works out this name's in <Temporary>: 1, shifted twice for a defaulted drive. |
| 466 | OS15 | $DE2E (2: $DE25) | `Directory::ChooseDrives::DriveBit` | local | D4040 | lookup | Drive 1's bit is the one for drive 0 shifted once. |
| 467 | OS30 | $DE35 (2: $DE2C) | `Directory::ChooseDrives::Choose` | local | D4040 | lookup | The mask picks <SearchOrder>'s entry; <DriveSearches> is its bits 0 and 1, and its bit 6 or 7 the drive. |
| 468 | OS35 | $DE46 (2: $DE3D) | `Directory::ChooseDrives::SetDrive` | local | D4040 | lookup | <DriveNumber> = bit 0 of A. |
| 469 | OX0000 | $DE64 (2: $DE5A) | `Directory::ChooseDrives::Done` | local | D4040 | lookup | On to <TurnOnActivityLed>, which returns to the caller. |
| 470 | OS40 | $DE67 (2: $DE5D) | `Directory::ChooseDrives::FixedDrive` | local | D4040 | lookup | Bit 6 clear: the entry's bit 7, now in carry, is the drive to start on. |
| 471 | SCHTBL | $DE6B (2: $DE61) | `Directory::SearchOrder` | table | D4040 | lookup | For each mask of drives the names ask for, 1 to 15 (bits 0 and 1 name drives 0 and 1, bits 2 and 3 the same drives by default): bits 0 and 1 are the passes after the first, each on the other drive; bit 6 set means start on the first name's drive, else bit 7 is the drive. |
| 472 | LOOKUP | $DE7A (2: $DE70) | `Directory::FindAll` | routine | D4040 | copyall, rename | Looks up every name of the stream on the drives <ChooseDrives> picks, filling the tables (<FileNameTrack>, <FileNameSector>, <FileNameDrive>, <FileNameEntry>) for each found, until all are or the passes end. |
| 473 | LK05 | $DE7D (2: $DE73) | `Directory::FindAll::SearchDrive` | local | D4040 | lookup | A search from the drive's first directory block (<FreeEntryIndex> = 0: entries in use only). |
| 474 | LK10 | $DE87 (2: $DE7D) | `Directory::FindAll::NextDrive` | local | D4040 | lookup | The directory is used up: on to the other drive, if <DriveSearches> says so. |
| 475 | LK15 | $DE8D (2: $DE83) | `Directory::FindAll::OtherDrive` | local | D4040 | lookup | <DriveSearchFlag> set, the drive toggled and its LED on, then its search. |
| 476 | LK20 | $DE9C (2: $DE92) | `Directory::FindAll::NextEntry` | local | D4040 | lookup | The next entry in use; zero set at the directory's end. |
| 477 | LK25 | $DEA1 (2: $DE97) | `Directory::FindAll::Compare` | local | D4040 | lookup | The entry against the names not yet found. |
| 478 | LK26 | $DEAA (2: $DEA0) | `Directory::FindAll::NotAllFound` | local | D4040 | lookup | When no name matched (<EntryFound> negative) the next entry follows; otherwise the same entry again, for the other names. |
| 479 | LK30 | $DEB1 (2: $DEA7) | `Directory::FindAll::EndOfDirectory` | local | D4040 | lookup | The end of the directory: if not all are found, the other drive. |
| 480 | FFRE | $DEB7 (2: $DEAD) | `Directory::FindFile` | routine | D4040 | copyall, scrtch | Finds the next entry that matches any name of the stream, after the one last found, whose block (<SearchSector>) is read again; its details go into the name's tables. |
| 481 | FF15 | $DEBE (2: $DEB4) | `Directory::FindFile::OtherDrive` | local | D4040 | lookup | <DriveSearchFlag> set, the drive toggled and its LED on, then a search from its start. |
| 482 | FFST | $DEC9 (2: $DEBF) | `Directory::FindFile::First` | local | D4040 | copyall, open, scrtch | Finds the first matching entry, from the start of the directory (OPEN, LOAD "$", S and C enter here). |
| 483 | FF10 | $DED6 (2: $DECC) | `Directory::FindFile::EndOfDirectory` | local | D4040 | lookup | Done if <Found> says so, else the other drive, if <DriveSearches> has one left. |
| 484 | FNDFIL | $DEE1 (2: $DED7) | `Directory::FindFile::Next` | local | D4040 | lookup, trnsfr | Finds the next matching entry, going on with the search without reading the block again (the directory listing enters here). |
| 485 | FF25 | $DEE6 (2: $DEDC) | `Directory::FindFile::Compare` | local | D4040 | lookup | The entry against the names; no match, and not all found: the next entry. |
| 486 | FF30 | $DEF5 (2: $DEEB) | `Directory::FindFile::CheckType` | local | D4040 | lookup | A match: with <MatchType> set, its type must be that one, or the search goes on. |
| 487 | FF40 | $DF03 (2: $DEF9) | `Directory::FindFile::Done` | local | D4040 | lookup | Returns. |
| 488 | COMPAR | $DF04 (2: $DEFA) | `Directory::MatchEntry` | routine | D4040 | lookup | Compares the entry at <BufferPointer> with each name of the stream not yet found, on its drive, with '?' (any character) and '*' (any rest) as patterns. |
| 489 | CP02 | $DF12 (2: $DF08) | `Directory::MatchEntry::Done` | local | D4040 | lookup | Every name found: returns. |
| 490 | CP05 | $DF13 (2: $DF09) | `Directory::MatchEntry::NextName` | local | D4040 | lookup | The next name not yet found. |
| 491 | CP10 | $DF18 (2: $DF0E) | `Directory::MatchEntry::CheckDrive` | local | D4040 | lookup | The name's drive must be this one, or a default drive (bit 7, shifted to bit 6), unless this is the first of two more passes. |
| 492 | CP20 | $DF2A (2: $DF20) | `Directory::MatchEntry::CompareName` | local | D4040 | lookup | From the name's start (<FileNameStart>, <StringEnd> for its end) and the entry's name, its byte 3. |
| 493 | CP30 | $DF36 (2: $DF2C) | `Directory::MatchEntry::CompareCharacter` | local | D4040 | lookup | A character: equal, or a '?' against anything but the name's padding. |
| 494 | CP32 | $DF47 (2: $DF3D) | `Directory::MatchEntry::NextCharacter` | local | D4040 | lookup | Both on. |
| 495 | CP33 | $DF49 (2: $DF3F) | `Directory::MatchEntry::CheckPattern` | local | D4040 | lookup | The name given ended, or has a '*', which matches the rest. |
| 496 | CP34 | $DF57 (2: $DF4D) | `Directory::MatchEntry::EndOfPattern` | local | D4040 | lookup | The name given has ended: so must the entry's, at its 16th character or its padding. |
| 497 | CP40 | $DF61 (2: $DF57) | `Directory::MatchEntry::Matched` | local | D4040 | lookup | A match: <EntryFound> = the name's index, and its tables. |
| 498 | CP42 | $DF91 (2: $DF87) | `Directory::MatchEntry::StoreType` | local | D4040 | lookup | <FileNameDrive> = the name's defaulted bit, this drive, and the type and state; then the file's first block, and the record size if not set yet. |
| 499 | CP50 | $DFB9 (2: $DFAF) | `Directory::NextUnfound` | routine | D4040 | lookup | Finds a name of the stream still to be found, from the last down: one whose <FileNameTrack> is 0 (not found yet) or has bit 7 set (a pattern, which may match more entries, so is never done). |
| 500 | CMPCHK | $DFB9 (2: $DFAF) | `Directory::NextUnfound` | routine | D4040 | lookup | Finds a name of the stream still to be found, from the last down: one whose <FileNameTrack> is 0 (not found yet) or has bit 7 set (a pattern, which may match more entries, so is never done). |
| 501 | CC10 | $DFC4 (2: $DFBA) | `Directory::NextUnfound::Continue` | local | D4040 | lookup | The name below; none left returns, with zero clear. |
| 502 | CC15 | $DFCA (2: $DFC0) | `Directory::NextUnfound::Check` | local | D4040 | lookup | A found name (track set, no pattern) is skipped. |
| 503 | CC20 | $DFD4 (2: $DFCA) | `Directory::NextUnfound::NotFound` | local | D4040 | lookup | This one: <Found> = 0, and zero set. |
| 504 | SRCHST | $DFDA (2: $DFD0) | `Directory::Search` | routine | D4040 | addfil, lookup, verdir | Searches <DriveNumber>'s directory, track 18 from sector 1, through the internal read channel, for an entry in use or, with <FreeEntryIndex> nonzero, a free one. |
| 505 | SR10 | $DFF1 (2: $DFE7) | `Directory::Search::NextBlock` | local | D4040 | lookup | The next block, unless the last one's link was to track 0, which returns with zero set. |
| 506 | SR15 | $DFF7 (2: $DFED) | `Directory::Search::ReadBlock` | local | D4040 | lookup | A block: eight entries, and its link's track, 0 for the last block, in <LastBlock>. |
| 507 | SR20 | $E004 (2: $DFFA) | `Directory::Search::NextEntry` | local | D4040 | lookup | The entry at the channel's pointer: a type of 0 is a free entry. |
| 508 | SR30 | $E028 (2: $E01E) | `Directory::Search::InUse` | local | D4040 | lookup | An entry in use: found, unless the search is for a free entry. |
| 509 | SRRE | $E031 (2: $E027) | `Directory::Search::Again` | local | D4040 | lookup, verdir | Reads the block of the entry last found again (track 18, sector <SearchSector>), with the pointer at the entry. |
| 510 | SEARCH | $E043 (2: $E039) | `Directory::Search::Next` | local | D4040 | addfil, lookup | The entry after the one at the pointer: 32 bytes on, or the next block after the eighth. |
| 511 | SR40 | $E055 (2: $E04B) | `Directory::Search::EndOfBlock` | local | D4040 | lookup | The block's eighth entry is past: reads the block it links to, if any. |
| 512 | SR50 | $E05B (2: $E051) | `Directory::Search::Found` | local | D4040 | lookup | Found: <EntryOffset> and <SearchSector> keep its place; A = the sector, never 0, so zero is clear. |
| 513 | TRNAME | $E069 (2: $E05F) | `Commands::CopyName` | routine | D4040 | addfil, new, rename | Copies a name from <CommandBuffer> into a buffer at its pointer, and pads it with shifted spaces ($A0) to a field of A bytes: a directory entry's 16-character name (R), or the 27 bytes of a disk's label (N). |
| 514 | TN10 | $E07C (2: $E072) | `Commands::CopyName::Pad` | local | D4040 | trnsfr | Pads the rest of the field. |
| 515 | TN20 | $E082 (2: $E078) | `Commands::CopyName::Return` | local | D4040 | trnsfr | Returns. |
| 516 | TRCMBF | $E083 (2: $E079) | `Commands::CopyToBuffer` | routine | D4040 | trnsfr | Copies the bytes of <CommandBuffer> from X up to <StringEnd> (at least one) into buffer Y, from its pointer (<BufferPositions>) on, stopping after 256 bytes (the buffer's end only from a pointer of 0). |
| 517 | TR10 | $E092 (2: $E088) | `Commands::CopyToBuffer::Loop` | local | D4040 | trnsfr | Each byte. |
| 518 | TR20 | $E0A0 (2: $E096) | `Commands::CopyToBuffer::Return` | local | D4040 | trnsfr | Returns. |
| 519 | FNDLMT | $E0A1 (2: $E097) | `Commands::FindNameEnd` | routine | D4040 | lookup, trnsfr | Finds where the name at X in <CommandBuffer> ends: at a ',' or '=', the command's end, or after 16 characters, the most a file's name has (<Directory::NAME_LENGTH>). |
| 520 | FL05 | $E0A8 (2: $E09E) | `Commands::FindNameEnd::Next` | local | D4040 | trnsfr | Each character, until a ',' or '='; the 16th or the command's last ends the name too. |
| 521 | FL10 | $E0C3 (2: $E0B9) | `Commands::FindNameEnd::Done` | local | D4040 | trnsfr | <StringEnd> = X, and X back. |
| 522 | GETNAM | $E0C9 (2: $E0BF) | `Directory::NextLine` | routine | D4040 | lstdir | Builds the directory listing's next line in <ListingLine> (<BuildLine>), keeping <SecondaryAddress> and <Channel> across it: the listing's own channel is the one being read. |
| 523 | GNSUB | $E0D9 (2: $E0CF) | `Directory::BuildLine` | routine | D4040 | trnsfr | Builds the next line on the internal read channel: the next entry's line or, after the last, the blocks-free line (carry clear). |
| 524 | GN05 | $E0F4 (2: $E0EA) | `Directory::BuildLine::More` | local | D4040 | trnsfr | An entry: <DriveSearchFlag> 0 means its line. |
| 525 | GN050 | $E0F9 (2: $E0EF) | `Directory::BuildLine::Pending` | local | D4040 | trnsfr | <DriveSearchFlag> counts down: from 1, the first drive's blocks-free line (<DriveNumber> toggled back for the count) and carry set; otherwise the next drive's header. |
| 526 | GN051 | $E10B (2: $E101) | `Directory::BuildLine::Header` | local | D4040 | trnsfr | A drive's header line (<HeaderLine>), with <DriveSearchFlag> and the line number's high byte cleared; carry set. |
| 527 | GN10 | $E118 (2: $E10E) | `Directory::BuildLine::Entry` | local | D4040 | trnsfr | A file's line: the blocks (the entry's <ENTRY_BLOCKS>) as its line number in <BlockTotal>, and X where the type ends, one place less for 10 or more blocks and another for 100 or more (two for 256 or more), so the names line up after the number BASIC lists. |
| 528 | GN12 | $E125 (2: $E11B) | `Directory::BuildLine::Low` | local | D4040 | trnsfr | The low byte of the block count. |
| 529 | GN14 | $E139 (2: $E12F) | `Directory::BuildLine::Type` | local | D4040 | trnsfr | <ListingLine> blanked (Y = 0); the entry's type byte: '<' after a locked file's type (bit 6), and bit 7, closed, into carry. |
| 530 | GN15 | $E147 (2: $E13D) | `Directory::BuildLine::TypeLetters` | local | D4040 | trnsfr | The type's three letters, backwards, from <TypeFirstLetters>, <TypeSecondLetters> and <TypeThirdLetters> (DEL, SEQ, PRG, USR, REL; a type above 4 reads past the tables). |
| 531 | GN20 | $E168 (2: $E15E) | `Directory::BuildLine::Name` | local | D4040 | trnsfr | A shifted space, then the 16 characters of the name, backwards. |
| 532 | GN22 | $E170 (2: $E166) | `Directory::BuildLine::NameCharacters` | local | D4040 | trnsfr | Each character, from the 16th; then the '"' before the name. |
| 533 | GN30 | $E180 (2: $E176) | `Directory::BuildLine::Quote` | local | D4040 | trnsfr | A search for the name's end: a shifted space, a '"' or <SCAN_END>. |
| 534 | GN35 | $E190 (2: $E186) | `Directory::BuildLine::CloseQuote` | local | D4040 | trnsfr | The closing '"'. |
| 535 | GN37 | $E195 (2: $E18B) | `Directory::BuildLine::Unshift` | local | D4040 | trnsfr | Bit 7 off for the rest, so the shifted spaces print as spaces. |
| 536 | GN40 | $E1A4 (2: $E19A) | `Directory::BuildLine::NextEntry` | local | D4040 | trnsfr | The next matching entry (<FindFile::Next>), found now for the next line; carry set. |
| 537 | GN45 | $E1A8 (2: $E19E) | `Directory::BuildLine::Return` | local | D4040 | trnsfr | Returns. |
| 538 | BLKNB | $E1A9 (2: $E19F) | `Directory::BlankLine` | routine | D4040 | trnsfr | Fills <ListingLine>'s <LISTING_TEXT_LENGTH> bytes with spaces. |
| 539 | BLKNB1 | $E1AD (2: $E1A3) | `Directory::BlankLine::Loop` | local | D4040 | trnsfr | Each byte, from the last. |
| 540 | NEWDIR | $E1B4 (2: $E1AA) | `Directory::HeaderLine` | routine | D4040 | open, trnsfr | Builds the listing's header line from the drive's BAM in RAM: the drive as the line number, reverse on, then the disk's name in quotes, its ID, the DOS version and the format's letter, shifted spaces shown as spaces. |
| 541 | ND10 | $E1D0 (2: $E1C6) | `Directory::HeaderLine::FormatLetter` | local | D4040 |  | The format's letter, the label's last byte shown: a shifted space shows as '1'. |
| 542 | ND15 | $E1D9 (2: $E1CF) | `Directory::HeaderLine::Next` | local | D4040 | trnsfr | Each byte down to the first: a shifted space becomes a space. |
| 543 | ND20 | $E1E1 (2: $E1D7) | `Directory::HeaderLine::Store` | local | D4040 | trnsfr | Into <ListingLine>+2 on. |
| 544 | MSGFRE | $E1FA (2: $E1F0) | `Directory::FreeLine` | routine | D4040 | trnsfr | Builds the line `BLOCKS FREE.` in <ListingLine>, with the drive's free blocks as its number (<Bam::CopyFreeBlocks>). |
| 545 | MSG1 | $E1FF (2: $E1F5) | `Directory::FreeLine::Loop` | local | D4040 | trnsfr | Each character, from the last. |
| 546 | FREMSG | $E20B (2: $E201) | `Directory::FreeText` | table | D4040 | trnsfr | The text `BLOCKS FREE.`, <BLOCKS_FREE_LENGTH> characters. |
| 547 | NEW | $E217 (2: $E20D) | `Commands::New` | routine | D4040 | romtbl | The N command: formats a disk and gives it a name and an ID (N0:NAME,ID), or clears the directory and BAM of a disk already formatted, keeping its ID (N0:NAME). |
| 548 | N101 | $E223 (2: $E219) | `Commands::New::Drive` | local | D4040 | new | Takes the drive's number, turns on its LED, points <BamPointer> at its BAM, and looks for the ID after the name's comma: with one, the ID goes to <DiskId> for the drive, and the disk is formatted from track 1. |
| 549 | N108 | $E24F (2: $E245) | `Commands::New::Clear` | local | D4040 | new | No ID: only the directory is cleared, after reading the BAM (<Bam::InitializeDrive>), and the disk's format letter (the BAM's byte 2) must be the DOS's, else error 73, which <Jobs::VersionError> reports. |
| 550 | N110 | $E25E (2: $E254) | `Commands::New::Build` | local | D4040 | new | Clears the BAM's page, all 256 bytes. |
| 551 | N111 | $E261 (2: $E257) | `Commands::New::ClearPage` | local | D4040 | new | Each byte. |
| 552 | SCRTCH | $E2C1 (2: $E2B7) | `Commands::Scratch` | routine | D4040 | romtbl | The S command: scratches (deletes) files, S0:NAME1,NAME2..., with patterns, and with =P (or S, U, R) after the names to scratch only files of that type (<TakeType>). |
| 553 | SC15 | $E2D3 (2: $E2C9) | `Commands::Scratch::Match` | local | D4040 | scrtch | An entry that matches: an open or locked file is left. |
| 554 | SC17 | $E2F3 (2: $E2E9) | `Commands::Scratch::Chain` | local | D4040 | scrtch | The file's own chain from <FileNameTrack> (without its pattern bit) and <FileNameSector>, unless the file was never closed. |
| 555 | SC20 | $E30B (2: $E301) | `Commands::Scratch::Count` | local | D4040 | scrtch | <Work0>, the count, up one. |
| 556 | SC25 | $E30D (2: $E303) | `Commands::Scratch::NextMatch` | local | D4040 | scrtch | The next match (<Directory::FindFile>), which reads the directory block again. |
| 557 | SC30 | $E312 (2: $E308) | `Commands::Scratch::Done` | local | D4040 | scrtch | <Track> = the count; to <Finish::Report> with message 1. |
| 558 | DELFIL | $E31D (2: $E313) | `Bam::FreeChain` | routine | D4040 | close, scrtch | Frees a chain of blocks from <Track> and <Sector> along their links: each block is freed in the BAM (<MarkFree>) and read, on the internal read channel, for its link to the next. |
| 559 | DEL2 | $E323 (2: $E319) | `Bam::FreeChain::Next` | local | D4040 | scrtch | Each block: the link at its start goes into <Track> and <Sector>; track 0 is the last. |
| 560 | DEL1 | $E33C (2: $E332) | `Bam::FreeChain::FreeNext` | local | D4040 | scrtch | Frees the next block and reads it. |
| 561 | DELDIR | $E345 (2: $E33B) | `Directory::DeleteEntry` | routine | D4040 | open, scrtch, verdir | Gives the directory entry at <BufferPointer> type 0, deleted, and writes its block back and waits for it. |
| 562 | DUPLCT | $E350 (2: $E346) | `Commands::Duplicate` | routine | D4040 | romtbl | The D command, D1=0: duplicates the disk in one drive (after the '=') onto the disk in the other, track by track. |
| 563 | DUP1 | $E371 (2: $E367) | `Commands::Duplicate::Destination` | local | D4040 | duplct | The destination (<Directory::ToggleDrive>): the source's ID copied to its <DiskId>, the format letter put in its BAM, its channels freed, and its disk formatted. |
| 564 | CPYD1 | $E399 (2: $E38F) | `Commands::Duplicate::NextTrack` | local | D4040 | duplct | Each track from 1 to 35, its sectors from the last down. |
| 565 | CPYTRK | $E3B3 (2: $E3A9) | `Commands::CopyTrack` | routine | D4040 | duplct | Copies <Track> from the other drive to <DriveNumber>'s, from <Sector> down to sector 0: up to 11 blocks at a time are read into buffers (<SetCopyHeaders>, <ReadCopyBlocks>), then written (<WriteCopyBlocks>). |
| 566 | SETRH | $E3C1 (2: $E3B7) | `Commands::SetCopyHeaders` | routine | D4040 | duplct | Sets the headers of the next blocks to copy: buffer <LAST_COPY_BUFFER> gets <Sector>, the buffer below it the sector below, and so on, until sector 0 or buffer 0. |
| 567 | SETR5 | $E3C8 (2: $E3BE) | `Commands::SetCopyHeaders::FirstBuffer` | local | D4040 |  | From the last buffer. |
| 568 | SETR3 | $E3CC (2: $E3C2) | `Commands::SetCopyHeaders::NextSector` | local | D4040 | duplct | The buffer's header, then the sector and the buffer below; past buffer 0, <Temporary2> goes back to 0. |
| 569 | SETR6 | $E3DB (2: $E3D1) | `Commands::SetCopyHeaders::Return` | local | D4040 | duplct | Returns. |
| 570 | READS | $E3DC (2: $E3D2) | `Commands::ReadCopyBlocks` | routine | D4040 | duplct | Reads the blocks whose headers <SetCopyHeaders> set, from the source drive: a read job is started for each buffer from <Temporary2> to <LAST_COPY_BUFFER> (<Jobs::Start>), all queued at once for the controller, then each is waited for (<Jobs::Wait>). |
| 571 | READS1 | $E3E6 (2: $E3DC) | `Commands::ReadCopyBlocks::StartNext` | local | D4040 | duplct | Starts each buffer's read. |
| 572 | READS8 | $E3F3 (2: $E3E9) | `Commands::ReadCopyBlocks::WaitAll` | local | D4040 | duplct | Then waits for each, from the lowest buffer. |
| 573 | READS3 | $E3F5 (2: $E3EB) | `Commands::ReadCopyBlocks::WaitNext` | local | D4040 | duplct | Waits for the buffer's read. |
| 574 | READ10 | $E3F8 (2: $E3EE) | `Commands::ReadCopyBlocks::CheckLast` | local | D4040 |  | The last buffer done returns. |
| 575 | READ15 | $E3FF (2: $E3F5) | `Commands::ReadCopyBlocks::Return` | local | D4040 | duplct | Returns. |
| 576 | WRITES | $E400 (2: $E3F6) | `Commands::WriteCopyBlocks` | routine | D4040 | duplct | Writes the blocks <ReadCopyBlocks> read to the destination drive, <DriveNumber>: a write job is started for each buffer from <Temporary2> to <LAST_COPY_BUFFER>, then each is waited for. |
| 577 | WRIT0 | $E409 (2: $E3FF) | `Commands::WriteCopyBlocks::StartNext` | local | D4040 | duplct | Starts each buffer's write; A is still the command, as <Jobs::Start> leaves it. |
| 578 | WRIT30 | $E40C (2: $E402) | `Commands::WriteCopyBlocks::CheckLastStarted` | local | D4040 |  | Up to the last buffer. |
| 579 | WRIT5 | $E413 (2: $E409) | `Commands::WriteCopyBlocks::WaitAll` | local | D4040 | duplct | Then waits for each, from the lowest buffer. |
| 580 | WRIT10 | $E415 (2: $E40B) | `Commands::WriteCopyBlocks::WaitNext` | local | D4040 | duplct | Waits for the buffer's write. |
| 581 | WRIT15 | $E418 (2: $E40E) | `Commands::WriteCopyBlocks::CheckLast` | local | D4040 |  | The last buffer done returns. |
| 582 | WRIT20 | $E41F (2: $E415) | `Commands::WriteCopyBlocks::Return` | local | D4040 | duplct | Returns. |
| 583 | FORMAT | $E420 (2: $E416) | `Commands::Format` | routine | D4040 | duplct, new | Formats the disk in <DriveNumber>: the controller does it, with code the DOS gives it. |
| 584 | FMT102 | $E422 (2: $E418) | `Commands::Format::CopyCode` | local | D4040 | duplct | Copies the code, a byte of each page at a time. |
| 585 | FMT105 | $E443 (2: $E439) | `Commands::Format::Wait` | local | D4040 | duplct | Waits while the job's bit 7 says it is being done; then 1 is done well. |
| 586 | FMT110 | $E453 (2: $E449) | `Commands::Format::Return` | local | D4040 | duplct | Returns. |
| 587 | DSKCPY | $E454 (2: $E44A) | `Commands::Copy` | routine | D4040 | romtbl | The C command, which copies files on and between the drives. |
| 588 | DX0000 | $E476 (2: $E46C) | `Commands::Copy::Parse` | local | D4040 | copysetup | The names (<ParseNames::AfterColon>, which checks them against C's pattern). |
| 589 | DX0005 | $E479 (2: $E46F) | `Commands::Copy::CheckCopyAll` | local | D4040 |  | Their drives. |
| 590 | DX0010 | $E499 (2: $E48F) | `Commands::Copy::BadSyntax` | local | D4040 | copysetup | 30 SYNTAX ERROR. |
| 591 | DX0020 | $E49E (2: $E494) | `Commands::Copy::NoPatterns` | local | D4040 | copysetup | A copy of named files: no pattern (bits 7 and 3), one destination and second names given; then <CopyFiles>. |
| 592 | PRSEQ | $E4A8 (2: $E49E) | `Commands::ParseEquals` | routine | D4040 | copysetup, duplct | Reads the two drives of a command such as D1=0 or C1=0: the digit after the '=' is the source's, in <FileNameDrive>+1, and the digit before it the destination's, in <FileNameDrive>. |
| 593 | X0015 | $E4AF (2: $E4A5) | `Commands::ParseEquals::BadSyntax` | local | D4040 | copysetup | 30 SYNTAX ERROR. |
| 594 | X0020 | $E4B4 (2: $E4AA) | `Commands::ParseEquals::Drives` | local | D4040 | copysetup | The digit after the '=', then the one before it. |
| 595 | CPYDTD | $E4CF (2: $E4C5) | `Commands::CopyAllFiles` | routine | D4040 | copysetup | Copies every file the source pattern (name 1) matches from its drive to the drive of name 0, each with its own name. |
| 596 | MOVLP1 | $E4DC (2: $E4D2) | `Commands::CopyAllFiles::MoveName` | local | D4040 | copyall | Moves the pattern, from its last character, to end at <COPY_ALL_END>-1. |
| 597 | MOVLP2 | $E4EB (2: $E4E1) | `Commands::CopyAllFiles::FirstFile` | local | D4040 | copysetup | The first match: the drives, then the search from the start (a C without ':' comes here). |
| 598 | EXLP0 | $E4F8 (2: $E4EE) | `Commands::CopyAllFiles::NextFile` | local | D4040 | copyall | After a copy: the search's state pulled, in the reverse of the order <CopyFile> pushed it. |
| 599 | EXLP1 | $E518 (2: $E50E) | `Commands::CopyAllFiles::FindNext` | local | D4040 |  | The next match, the search going on after the last. |
| 600 | ENDIT | $E520 (2: $E516) | `Commands::CopyAllFiles::Done` | local | D4040 | copyall | No more: the command ends. |
| 601 | FIXIT | $E523 (2: $E519) | `Commands::CopyAllFiles::CopyFile` | local | D4040 | copyall | A match: the search's state is pushed, since the copy searches the directories too. |
| 602 | EXLP2 | $E543 (2: $E539) | `Commands::CopyAllFiles::MakeCopy` | local | D4040 |  | The entry's name as name 0, looked up on the destination alone; then the copy, from name 1, the entry found. |
| 603 | TRFNME | $E561 (2: $E557) | `Commands::CopyEntryName` | routine | D4040 | copyall | Copies the 16 characters of the name of the entry at <BufferPointer>, padding included, to <CommandBuffer> at the same places, 3 to 18, and makes it name 0. |
| 604 | TRF0 | $E566 (2: $E55C) | `Commands::CopyEntryName::Loop` | local | D4040 | copyall | Each character. |
| 605 | PUPS1 | $E571 (2: $E567) | `Commands::SetUpCopyAll` | routine | D4040 | copyall | Sets up the copy of all's search for the next file: one pass, on the source's drive (name 1's), for the pattern, which becomes name 0's as well; both names not yet found; and <FreeEntrySector> nonzero, so that the searches that go on from an entry pass free entries without noting them in <FreeEntryIndex>, which is part of the search's state (the first file's search sets it back to 0, harmlessly). |
| 606 | COPY | $E58E (2: $E587) | `Commands::CopyFiles` | routine | D4040 | copysetup | Copies named files: looks the names up (<Directory::FindAll>). |
| 607 | COP01 | $E5B8 (2: $E5B1) | `Commands::CopyFiles::Mismatch` | local | D4040 | rename | 64 FILE TYPE MISMATCH (<Fail> does not return). |
| 608 | COP05 | $E5BD (2: $E5B6) | `Commands::CopyFiles::Append` | local | D4040 | rename | The append: the destination's channel is moved from the internal read address to the write one and positioned at its end (<Files::Append>), then <CreateCopy::CopySources> goes on from the second source. |
| 609 | COP10 | $E5D4 (2: $E5CD) | `Commands::CopyFiles::ToNew` | local | D4040 | rename | An ordinary copy: <CreateCopy>, then <Finish>. |
| 610 | CY | $E5DA (2: $E5D3) | `Commands::CreateCopy` | routine | D4040 | copyall, rename | Makes a new file from the sources: they must exist and the destination not (<CheckFiles>, which also gives the new file the first source's type); the destination is opened on the internal write channel on name 0's drive and added to the directory; then each source's bytes are copied to it, and the channel is closed, which writes its last block, closes its entry and writes the BAM. |
| 611 | CY10 | $E5EC (2: $E5E5) | `Commands::CreateCopy::CopySources` | local | D4040 | rename | Each source from X: it is opened (<OpenSource>), and <MoreBytes> set, for more to come. |
| 612 | CY15 | $E5F9 (2: $E5F2) | `Commands::CreateCopy::Put` | local | D4040 | rename | The byte to the write channel. |
| 613 | CY20 | $E5FC (2: $E5F5) | `Commands::CreateCopy::NextByte` | local | D4040 | rename | The next byte (<GetInternalByte>), until the source's last. |
| 614 | CY30 | $E60E (2: $E607) | `Commands::CreateCopy::NextFile` | local | D4040 | rename | The next source, if any; else the copy's channel and file are closed. |
| 615 | OPIRFL | $E61E (2: $E617) | `Commands::OpenSource` | routine | D4040 | rename | Opens source <SecondStreamStart> for reading on the internal read channel: its drive, its entry's block (track 18, the sector in <FileNameEntry>) and place, <FileType> from <FileNameDrive>, and any record size, then <Files::OpenRead>. |
| 616 | OPIR10 | $E65A (2: $E653) | `Commands::OpenSource::SetPointer` | local | D4040 | rename | The pointer to Y. |
| 617 | GIBYTE | $E65E (2: $E657) | `Commands::GetInternalByte` | routine | D4040 | rename | Reads the next byte of the internal read channel (secondary address 17) into <DataByte>; falls into AnyChannel. |
| 618 | GCBYTE | $E662 (2: $E65B) | `Commands::GetInternalByte::AnyChannel` | local | D4040 | open | The same from the channel <SecondaryAddress> selects (APPEND comes here): <DataByte> = the byte, <MoreBytes> = 0 if it was the last, and then, for a file that is not relative, the channel's last-record flag is set. |
| 619 | GIB20 | $E67B (2: $E674) | `Commands::GetInternalByte::Return` | local | D4040 | rename | Returns. |
| 620 | RENAME | $E67C (2: $E675) | `Commands::Rename` | routine | D4040 | romtbl | The R command, R0:NEW=OLD: renames a file. |
| 621 | RN10 | $E68B (2: $E684) | `Commands::Rename::LookUp` | local | D4040 | rename | Both names looked up, the old one's drive and entry's block read. |
| 622 | CHKIN | $E6C3 (2: $E6BC) | `Commands::CheckSources` | routine | D4040 | rename | Checks that every source (names <FirstStreamEnd> to <SecondStreamEnd>-1) was found: its <FileNameTrack>, less the pattern bit, is not 0. |
| 623 | CK10 | $E6CD (2: $E6C6) | `Commands::CheckSources::Next` | local | D4040 | rename | Each source, from the last. |
| 624 | CK20 | $E6DF (2: $E6D8) | `Commands::CheckSources::Return` | local | D4040 | rename | Returns. |
| 625 | CHKIO | $E6E0 (2: $E6D9) | `Commands::CheckFiles` | routine | D4040 | rename | Checks the sources (<CheckSources>), then that no destination (names 0 to <FirstStreamEnd>-1) exists. |
| 626 | CK25 | $E6E3 (2: $E6DC) | `Commands::CheckFiles::Test` | local | D4040 | rename | Each destination, from the last. |
| 627 | CK30 | $E6EF (2: $E6E8) | `Commands::CheckFiles::Next` | local | D4040 | rename | The next. |
| 628 | VERDIR | $E6F3 (2: $E6EC) | `Directory::Validate` | routine | D4040 | romtbl | The V command, V0: the BAM is rebuilt from the directory. |
| 629 | VALDAT | $E6F3 (2: $E6EC) | `Directory::Validate` | routine | D4040 |  | The V command, V0: the BAM is rebuilt from the directory. |
| 630 | VD10 | $E706 (2: $E6FF) | `Directory::Validate::Finish` | local | D4040 | verdir | The directory's end: its own chain, from 18/0, is marked used, then the BAM is checked and written for the drive. |
| 631 | VD15 | $E719 (2: $E712) | `Directory::Validate::ClosedFile` | local | D4040 | verdir | A closed file: its first block is kept on the stack while a relative file's side sectors are marked. |
| 632 | VD17 | $E731 (2: $E72A) | `Directory::Validate::DataBlocks` | local | D4040 | verdir | The file's own chain. |
| 633 | VD20 | $E73A (2: $E733) | `Directory::Validate::NextFile` | local | D4040 | verdir | The next entry in use, the block read again; the directory's end finishes. |
| 634 | VD25 | $E73F (2: $E738) | `Directory::Validate::CheckEntry` | local | D4040 | verdir | An entry: closed (bit 7 of its type), or deleted. |
| 635 | MRKBAM | $E74B (2: $E744) | `Directory::MarkFileBlocks` | routine | D4040 | verdir | Marks a chain of blocks used in <DriveNumber>'s BAM (<Bam::MarkUsed>), from <Track> and <Sector> along their links, read on the internal read channel, which is freed at the end. |
| 636 | MRK2 | $E754 (2: $E74D) | `Directory::MarkFileBlocks::Next` | local | D4040 | verdir | Each block: its link, track 0 for the last, when the channel is freed. |
| 637 | MRK1 | $E76A (2: $E763) | `Directory::MarkFileBlocks::Mark` | local | D4040 | verdir | The next block used, and read. |
| 638 | NEWMPV | $E773 (2: $E76C) | `Bam::SetPointerAndBuildEmpty` | routine | D4040 | verdir | Points <BamPointer> at <DriveNumber>'s BAM (<SetPointer>), then falls into <BuildEmpty>. |
| 639 | NEWMAP | $E776 (2: $E76F) | `Bam::BuildEmpty` | routine | D4040 | new | Builds an empty BAM at <BamPointer>: the link to the directory's first block, 18/1, then for each track from 1 to 35 its count of sectors (<SectorsOnTrack>) and a bit set for each, every block free, the directory's included. |
| 640 | NM10 | $E783 (2: $E77C) | `Bam::BuildEmpty::NextTrack` | local | D4040 | verdir | A track's entry, at Y: its count of sectors, then as many bits set, from bit 0 of the first byte, shifted into <Temporary> to <Temporary2>. |
| 641 | NM20 | $E795 (2: $E78E) | `Bam::BuildEmpty::SetBits` | local | D4040 | verdir | A bit for each sector. |
| 642 | NM30 | $E79F (2: $E798) | `Bam::BuildEmpty::StoreBits` | local | D4040 | verdir | The three bytes of bits; then the next track, up to the last. |
| 643 | ECHKSM | $E7AE (2: $E7A7) | `MiddleRomChecksum` | table | D4040 | chksum | The $E000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>) comes to the chip's first page, $E0. |
| 644 | MEM | $E7AF (2: $E7A8) | `Commands::Memory` | routine | D4040 | romtbl | M-R, M-W and M-E: reads, writes or executes the DOS processor's memory (M-R then the address and the count). |
| 645 | MEMEX | $E7D1 (2: $E7CA) | `Commands::Memory::Jump` | local | D4040 |  | M-E: jumps to the address; the code's RTS returns to the idle loop. |
| 646 | MEMRD | $E7D4 (2: $E7CD) | `Commands::Memory::Read` | local | D4040 | memrw | M-R: the byte at the address goes into <DataByte>. |
| 647 | M30 | $E7F8 (2: $E7F1) | `Commands::Memory::OneByte` | local | D4040 | memrw | One byte: <Files::NextByte::ErrorEnd> resets the error channel's pointer to its buffer less one, and <Files::NextByte::ErrorReady> makes <DataByte> ready to talk. |
| 648 | MEMERR | $E7FE (2: $E7F7) | `Commands::Memory::BadSyntax` | local | D4040 | memrw | 31 SYNTAX ERROR. |
| 649 | MEMWRT | $E803 (2: $E7FC) | `Commands::Memory::Write` | local | D4040 | memrw | M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of 0 writes one, the loop testing at its end). |
| 650 | M10 | $E803 (2: $E7FC) | `Commands::Memory::Write` | local | D4040 | memrw | M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of 0 writes one, the loop testing at its end). |
| 651 | USER | $E80F (2: $E808) | `Commands::User` | routine | D4040 | romtbl | U: U0 falls into <User::Reset> and returns by its RTS, without <Finish>; any other runs its entry (<UserJump>), then <Finish>. |
| 652 | USRINT | $E816 (2: $E80F) | `Commands::User::Reset` | local | D4040 | dskint | Sets <UserVectorsPointer> to <UserCommandVectors>, the ROM's table. |
| 653 | US10 | $E81F (2: $E818) | `Commands::User::Run` | local | D4040 | block | The entry for the character, then <Finish>. |
| 654 | USREXC | $E825 (2: $E81E) | `Commands::UserJump` | routine | D4040 | block | Jumps through entry ((Y-1) and 15) of the table at <UserVectorsPointer>, by the command's character: U1 or UA the first (<UserRead>), U2 or UB the second (<UserWrite>), U3 to U8 (UC to UH) the six jumps into buffer 2 at $1300, U9 or UI the processor's NMI vector, U: or UJ its reset vector and U; or UK its interrupt vector, the ROM's table ending with the 6502's own vectors. |
| 655 | OPNBLK | $E837 (2: $E830) | `Files::OpenDirect` | routine | D4040 | open | OPEN "#": makes a direct-access channel, a buffer the block commands (B-R, B-W, B-P, U1, U2) read and write through. |
| 656 | OB05 | $E845 (2: $E83E) | `Files::OpenDirect::NoChannel` | local | D4040 | block | 70 NO CHANNEL. |
| 657 | OB10 | $E84A (2: $E843) | `Files::OpenDirect::Requested` | local | D4040 | block | '#n': n from character 1 (parsed by <Commands::BlockParameters::FromY>) into <FileNameSector>; its bit is made in <Temporary> and <Temporary1>. |
| 658 | OB15 | $E85D (2: $E856) | `Files::OpenDirect::Bit` | local | D4040 | block | The buffer's bit, carried up n places. |
| 659 | OB30 | $E88E (2: $E887) | `Files::OpenDirect::SetChannel` | local | D4040 | block | The channel is set up: <SecondaryChannels>' bit 6 (reads and writes), <ChannelLastByte> $FF, ready to talk and listen, the buffer's number as the first byte to read, the pointer at 1, the direct type. |
| 660 | BLOCK | $E8B6 (2: $E8AF) | `Commands::Block` | routine | D4040 | romtbl | B-: the block commands, B-A, B-F, B-R, B-W, B-E and B-P. |
| 661 | BLK10 | $E8C1 (2: $E8BA) | `Commands::Block::BadCommand` | local | D4040 | block | 31 SYNTAX ERROR (no '-' or an unknown letter). |
| 662 | BLK30 | $E8C6 (2: $E8BF) | `Commands::Block::BadSyntax` | local | D4040 | block | 30 SYNTAX ERROR. |
| 663 | BLK40 | $E8CB (2: $E8C4) | `Commands::Block::Dash` | local | D4040 | block | The '-': no ',' before it, then the letter after. |
| 664 | BLK50 | $E8D3 (2: $E8CC) | `Commands::Block::Search` | local | D4040 | block | Each letter, from the last. |
| 665 | BLK60 | $E8DD (2: $E8D6) | `Commands::Block::Dispatch` | local | D4040 | block | <CommandNumber> = the index with bit 7 set; the numbers; then the handler from <SubcommandHandlers> into <Temporary>, and jumps there. |
| 666 | BCTAB | $E8F8 (2: $E8F1) | `Commands::Block::Subcommands` | local | D4040 | block | The block commands' letters: A, F, R, W, E, P. |
| 667 | BCJMP | $E8FE (2: $E8F7) | `Commands::Block::SubcommandHandlers` | local | D4040 | block | Their handlers, in <Subcommands>' order: <BlockAllocate>, <BlockFree>, <BlockRead>, <BlockWrite>, <BlockExecute>, <SetBufferPosition>. |
| 668 | BLKPAR | $E90A (2: $E903) | `Commands::BlockParameters` | routine | D4040 | block | Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights, each into the parameter list (<ParseNumber>): <FileNameSector> the low bytes, <FileNameTrack> the high, and <FirstStreamEnd> counts them. |
| 669 | BP05 | $E917 (2: $E910) | `Commands::BlockParameters::FromY` | local | D4040 | block | From character Y (<Files::OpenDirect> comes here for "#n"): a separator is skipped. |
| 670 | BP10 | $E926 (2: $E91F) | `Commands::BlockParameters::Skip` | local | D4040 | block | Past a separator; at the string's end, returns. |
| 671 | BP20 | $E92D (2: $E926) | `Commands::BlockParameters::Number` | local | D4040 | block | A number, then the next; the fifth is a syntax error. |
| 672 | ASCHEX | $E93C (2: $E935) | `Commands::ParseNumber` | routine | D4040 | block | Reads the decimal number at Y into the parameter list at X = <FirstStreamEnd>: <FileNameSector>,X the low byte and <FileNameTrack>,X the high. |
| 673 | AH10 | $E946 (2: $E93F) | `Commands::ParseNumber::Digit` | local | D4040 | block | Each digit, the earlier ones moved up through <Temporary>, <Temporary1> and <Temporary2>. |
| 674 | AH20 | $E965 (2: $E95E) | `Commands::ParseNumber::Convert` | local | D4040 | block | <SecondStreamStart> = Y; the digits times their place values are summed. |
| 675 | AH30 | $E96B (2: $E964) | `Commands::ParseNumber::Place` | local | D4040 | block | Each place, units first (X from $FF; the first INX gives 0, <PlaceValues> entry 0 is 1; <Temporary> holds the last digit), then tens and hundreds. |
| 676 | AH35 | $E972 (2: $E96B) | `Commands::ParseNumber::Add` | local | D4040 | block | Adds the place value once per unit of the digit, carrying into <Temporary3>. |
| 677 | AH40 | $E97F (2: $E978) | `Commands::ParseNumber::Store` | local | D4040 | block | Into the parameter list at <FirstStreamEnd>. |
| 678 | DECTAB | $E98D (2: $E986) | `Commands::PlaceValues` | table | D4040 | block | 1, 10, 100: the decimal places. |
| 679 | BLKFRE | $E990 (2: $E989) | `Commands::BlockFree` | routine | D4040 | block | B-F drive track sector: checks the block (<CheckBlock>), frees it in the drive's BAM in RAM (<Bam::MarkFree>), then <Finish>. |
| 680 | BLKALC | $E999 (2: $E992) | `Commands::BlockAllocate` | routine | D4040 | block | B-A drive track sector: allocates a block in the drive's BAM in RAM. |
| 681 | BA10 | $E9A3 (2: $E99C) | `Commands::BlockAllocate::NextTrack` | local | D4040 | block | The track's bits (<Bam::LoadTrack>), shifted down to the sector's. |
| 682 | BA20 | $E9A6 (2: $E99F) | `Commands::BlockAllocate::Search` | local | D4040 | block | The sector's bit into carry: set is free. |
| 683 | BA30 | $E9CA (2: $E9C3) | `Commands::BlockAllocate::Taken` | local | D4040 | block | None left: track 0, with sector 0. |
| 684 | BA35 | $E9CC (2: $E9C5) | `Commands::BlockAllocate::NoBlock` | local | D4040 | block | 65 NO BLOCK, with <Track> and <Sector>. |
| 685 | BA40 | $E9D1 (2: $E9CA) | `Commands::BlockAllocate::Free` | local | D4040 | block | A free block: the one asked for is allocated; another is reported. |
| 686 | BLKRD2 | $E9DC (2: $E9D5) | `Commands::FetchBlock` | routine | D4040 | block | Checks the channel and the block (<CheckChannelBlock>), and reads it into the channel's buffer (<Jobs::ReadTrackSector>). |
| 687 | GETSIM | $E9E2 (2: $E9DB) | `Commands::PeekByte` | routine | D4040 | block | Returns the channel's byte at its pointer, without moving it. |
| 688 | BLKRD3 | $E9E8 (2: $E9E1) | `Commands::FetchCountedBlock` | routine | D4040 | block | Fetches the block (<FetchBlock>), then puts the block's first byte into <ChannelLastByte>, the last byte to read, and makes the channel ready to talk and listen, its pointer at 0. |
| 689 | BLKRD | $E9FC (2: $E9F5) | `Commands::BlockRead` | routine | D4040 | block | B-R channel drive track sector: reads the block, whose bytes are then read from byte 1 to the count in byte 0. |
| 690 | UBLKRD | $EA05 (2: $E9FE) | `Commands::UserRead` | routine | D4040 | vector | U1 (the first entry of <UserCommandVectors>), U1:channel drive track sector: the parameters (<User> does not parse them), the block, and all 256 bytes to read from byte 0, <ChannelLastByte> $FF. |
| 691 | BLKWT | $EA19 (2: $EA12) | `Commands::BlockWrite` | routine | D4040 | block | B-W channel drive track sector: byte 0 = the channel's pointer less one (the last byte written, at least 1), the block written, the channel's next byte made ready. |
| 692 | BW10 | $EA27 (2: $EA20) | `Commands::BlockWrite::SetCount` | local | D4040 | block | The count into byte 0; X, the buffer's place in <BufferPositions>, kept on the stack. |
| 693 | BW20 | $EA32 (2: $EA2B) | `Commands::BlockWrite::Write` | local | D4040 |  | The block written; then the channel's byte at its pointer, 1. |
| 694 | UBLKWT | $EA3D (2: $EA38) | `Commands::UserWrite` | routine | D4040 | vector | U2 (the second entry of <UserCommandVectors>), U2:channel drive track sector: the parameters, then the buffer written as it is. |
| 695 | BLKEXC | $EA49 (2: $EA44) | `Commands::BlockExecute` | routine | D4040 | block | B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then <Finish>. |
| 696 | BE05 | $EA4E (2: $EA49) | `Commands::BlockExecute::SetAddress` | local | D4040 |  | <Temporary> = the buffer's address, page and low byte A. |
| 697 | BE10 | $EA5D (2: $EA58) | `Commands::BlockExecute::Call` | local | D4040 | block | JMP (<Temporary>), which the JSR before it makes a call. |
| 698 | BLKPTR | $EA60 (2: $EA5B) | `Commands::SetBufferPosition` | routine | D4040 | block | B-P channel position: sets the channel's buffer pointer to the position and makes its byte ready to read. |
| 699 | BUFTST | $EA75 (2: $EA70) | `Commands::FindBlockChannel` | routine | D4040 | block | Takes the next parameter (<NameIndex>, moved on) as a channel's secondary address: 2 to 13 with an open channel, else 70 NO CHANNEL. |
| 700 | BT15 | $EA83 (2: $EA7E) | `Commands::FindBlockChannel::NoChannel` | local | D4040 | block | 70 NO CHANNEL. |
| 701 | BT20 | $EA88 (2: $EA83) | `Commands::FindBlockChannel::Valid` | local | D4040 | block | <SecondaryAddress> set and the channel found. |
| 702 | BKOTST | $EA95 (2: $EA90) | `Commands::CheckChannelBlock` | routine | D4040 | block | Finds the block command's channel (<FindBlockChannel>); falls into <CheckBlock>. |
| 703 | BLKTST | $EA98 (2: $EA93) | `Commands::CheckBlock` | routine | D4040 | block | Reads the block's place from the parameters at <NameIndex>: <DriveNumber>, <Track> and <Sector>; the track and sector are checked (<Jobs::CheckTrackSector>), then the drive's LED is lit. |
| 704 | BT05 | $EAAB (2: $EAA6) | `Commands::CheckBlock::CheckTrack` | local | D4040 | block | The track and sector checked; <Work0> = the track's sectors; the LED. |
| 705 | FNDREL | $EAB3 (2: $EAAE) | `Relative::FindRecord` | routine | D4040 | addrel, record | Works out where the current channel's record lies in its relative file: its block, and the side sector and entry that list that block. |
| 706 | MULPLY | $EAD1 (2: $EACC) | `Relative::FindOffset` | routine | D4040 | fndrel | Multiplies out where the current channel's record starts: (record - 1) x record size + <RecordOffset>, the byte's offset in the file's data. |
| 707 | MUL25 | $EAE6 (2: $EAE1) | `Relative::FindOffset::CountFromZero` | local | D4040 | fndrel | Takes 1 from the record number, as the records count from 1. |
| 708 | MUL50 | $EAF1 (2: $EAEC) | `Relative::FindOffset::Multiply` | local | D4040 | fndrel | The record size into <Temporary>, the multiplier. |
| 709 | MUL100 | $EAF5 (2: $EAF0) | `Relative::FindOffset::NextBit` | local | D4040 | fndrel | Each bit of the size, low first: a 1 adds the shifted record number to <Product>. |
| 710 | MUL200 | $EAFC (2: $EAF7) | `Relative::FindOffset::Double` | local | D4040 | fndrel | Doubles the record number for the next bit, until no bit of the size is left; then adds the byte in the record. |
| 711 | MUL400 | $EB12 (2: $EB0D) | `Relative::FindOffset::Done` | local | D4040 | fndrel | Returns. |
| 712 | DIV254 | $EB13 (2: $EB0E) | `Relative::DivideBy254` | routine | D4040 | fndrel | Divides <Product> by <BLOCK_DATA_SIZE>, the data bytes in a block: the quotient goes into <Product>, the remainder into <Accumulator>+1. |
| 713 | DIV120 | $EB16 (2: $EB11) | `Relative::DivideBy120` | routine | D4040 | fndrel | Divides <Product> by <POINTERS_PER_SIDE_SECTOR>, the blocks a side sector lists, or by the 254 that <DivideBy254> has already loaded: the quotient goes into <Product>, the remainder into <Accumulator>+1. |
| 714 | DIV100 | $EB1C (2: $EB17) | `Relative::DivideBy120::Swap` | local | D4040 | fndrel | Swaps <Product> with <Accumulator>+1 to +3: the dividend into the accumulator. |
| 715 | DIV150 | $EB2C (2: $EB27) | `Relative::DivideBy120::NextStep` | local | D4040 | fndrel | Each step: the accumulator divided by 256... |
| 716 | DIV200 | $EB2E (2: $EB29) | `Relative::DivideBy120::ShiftDown` | local | D4040 | fndrel | ...a byte at a time, leaving the low byte in <Accumulator>; for 120, by 128, a bit more of it moved back. |
| 717 | DIV300 | $EB48 (2: $EB43) | `Relative::DivideBy120::AddQuotient` | local | D4040 | fndrel | Adds the step's quotient to <Product>, and makes it the leftover: times 2 for 254, times 8 for 120. |
| 718 | DIV400 | $EB55 (2: $EB50) | `Relative::DivideBy120::AddRemainder` | local | D4040 | fndrel | Adds the low byte back in. |
| 719 | DIV500 | $EB64 (2: $EB5F) | `Relative::DivideBy120::TestSize` | local | D4040 | fndrel | Another step while what is left is 256 or more. |
| 720 | DIV600 | $EB7B (2: $EB76) | `Relative::DivideBy120::SetRemainder` | local | D4040 | fndrel | Under 256 but not under the divisor: one more in <Product>, the divisor off the remainder. |
| 721 | DIV700 | $EB7D (2: $EB78) | `Relative::DivideBy120::Done` | local | D4040 | fndrel | Returns. |
| 722 | ZERRES | $EB7E (2: $EB79) | `Relative::ClearProduct` | routine | D4040 | fndrel | Clears <Product>'s three bytes. |
| 723 | ACCX4 | $EB87 (2: $EB82) | `Relative::Quadruple` | routine | D4040 | fndrel | Multiplies <Accumulator>+1 to +3 by 4, by doubling twice. |
| 724 | ACCX2 | $EB8A (2: $EB85) | `Relative::Double` | routine | D4040 | fndrel | Multiplies <Accumulator>+1 to +3 by 2: clears carry, then rotates them left through it. |
| 725 | ACC200 | $EB8B (2: $EB86) | `Relative::RotateLeft` | routine | D4040 | fndrel | Rotates <Accumulator>+1 to +3 left through carry, as a 24-bit shift. |
| 726 | ADDRES | $EB92 (2: $EB8D) | `Relative::AddToProduct` | routine | D4040 | fndrel | Adds <Accumulator>+1 to +3 to <Product>, a byte at a time, as a 24-bit sum. |
| 727 | ADD100 | $EB95 (2: $EB90) | `Relative::AddToProduct::NextByte` | local | D4040 | fndrel | Each byte, low first, X counting up from $FD to 0. |
| 728 | USEDTS | $EB9F (2: $EB9A) | `Bam::MarkUsed` | routine | D4040 | block, new, tstfnd, verdir | Marks a block used in the BAM: its bit is cleared and its track's count of free blocks goes down by one. |
| 729 | USERTS | $EBB3 (2: $EBAE) | `Bam::MarkUsed::Done` | local | D4040 | tst2 | Returns. |
| 730 | FREUSE | $EBB4 (2: $EBAF) | `Bam::FindBit` | routine | D4040 | frets, tst2 | Finds where a sector's bit is in the BAM, and whether the sector is free. |
| 731 | BMASK | $EBCE (2: $EBC9) | `BitMasks` | table | D4040 | frets, tst2 | The eight single-bit masks, 1 to 128, by the bit's number. |
| 732 | DBLBUF | $EBD6 (2: $EBD1) | `Files::SwapBuffers` | routine | D4040 | addrel, close, newss, record, rel1, rel4, tst2 | Makes the current channel's other buffer the active one, and waits for that buffer's job. |
| 733 | DBL1 | $EBDE (2: $EBD9) | `Files::SwapBuffers::FlipSecond` | local | D4040 |  | The second buffer's bit flipped too. |
| 734 | DBL2 | $EBE4 (2: $EBDF) | `Files::SwapBuffers::WaitForActive` | local | D4040 |  | Waits for the buffer that is now active. |
| 735 | PIBYTE | $EBEB (2: $EBE6) | `Files::AcceptInternalByte` | routine | D4040 | rename | Takes a byte for the internal write channel, secondary address 18, which the copy command writes its new file through, and turns the current drive's LED on. |
| 736 | PBYTE | $EBEF (2: $EBEA) | `Files::AcceptInternalByte::ToChannel` | local | D4040 |  | On to <AcceptByte>'s command or file path, by secondary address. |
| 737 | PUT | $EBFD (2: $EBF8) | `Files::AcceptByte` | routine | D4040 | ieee | Takes the byte the bus has received for the current secondary address. |
| 738 | L40 | $EC05 (2: $EC00) | `Files::AcceptByte::ToFile` | local | D4040 | tst2 | A file's byte, by type: sequential, program and user files through <WriteByte>. |
| 739 | L41 | $EC0F (2: $EC0A) | `Files::AcceptByte::NotSequential` | local | D4040 | tst2 | Relative: <Relative::WriteByte>. |
| 740 | L46 | $EC14 (2: $EC0F) | `Files::AcceptByte::Direct` | local | D4040 | tst2 | Direct: stored, and the next byte made ready (<NextByte::RandomAtPointer>). |
| 741 | L42 | $EC1E (2: $EC19) | `Files::AcceptByte::ToCommand` | local | D4040 | tst2 | Into the command buffer, unless it is full. |
| 742 | L50 | $EC2E (2: $EC29) | `Files::AcceptByte::CheckEnd` | local | D4040 | tst2 | <MoreBytes> is not yet 0: more bytes are to come. |
| 743 | L45 | $EC33 (2: $EC2E) | `Files::AcceptByte::CommandReady` | local | D4040 | tst2 | The last byte: <CommandWaiting> up, a command to run. |
| 744 | TSTJOB | $EC37 (2: $EC32) | `Jobs::Poll` | routine | D4040 | tst2 | Tests job X once, retrying it or recovering from its error if it has one. |
| 745 | RECOV | $EC4A (2: $EC45) | `Jobs::Poll::Recover` | local | D4040 |  | The tries have run out: unless <Retries> bit 7 says not to, bumps the head of the job's drive to track 1. |
| 746 | REC1 | $EC5B (2: $EC56) | `Jobs::Poll::WaitForBump` | local | D4040 | tst2 | Waits for the bump, then takes the count of tries again from <Retries>. |
| 747 | REC2 | $EC66 (2: $EC61) | `Jobs::Poll::Retry` | local | D4040 | tst2 | Runs the job again... |
| 748 | REC3 | $EC6C (2: $EC67) | `Jobs::Poll::WaitForRetry` | local | D4040 | tst2 | ...and waits for it: success ends the recovery, an error tries again until the count runs out. |
| 749 | REC4 | $EC78 (2: $EC73) | `Jobs::Poll::GiveUp` | local | D4040 | tst2 | Reports the job's error. |
| 750 | REC5 | $EC7B (2: $EC76) | `Jobs::Poll::Recovered` | local | D4040 | tst2 | The job worked: Y back. |
| 751 | OK | $EC7D (2: $EC78) | `Jobs::Poll::Finished` | local | D4040 | tst2 | Carry clear: done. |
| 752 | AGAIN | $EC7F (2: $EC7A) | `Jobs::Poll::Again` | local | D4040 | tst2 | Queues the job again, as it was. |
| 753 | NOTYET | $EC85 (2: $EC80) | `Jobs::Poll::Busy` | local | D4040 | tst2 | Carry set: still running. |
| 754 | WATJOB | $EC87 (2: $EC82) | `Jobs::Wait` | routine | D4040 | addrel, close, duplct, jobs, newss, opchnl, rel1, rename, scrtch, tst2, tst4, tsutil | Waits for job X to finish, recovering from its errors, and then clears <JobErrorReturn>. |
| 755 | SETHDR | $EC94 (2: $EC8F) | `Jobs::SetHeader` | routine | D4040 | addrel, opchnl, tst2, tsutil | Sets the active buffer's job header: the track and sector, and the disk ID the current drive's disk was read with. |
| 756 | SETH | $EC97 (2: $EC92) | `Jobs::SetHeader::ForBuffer` | local | D4040 | autoit, duplct, opchnl, ssutil, tst2, tst4 | The header of buffer A's job, eight bytes from <JobHeaders>. |
| 757 | PUTBYT | $ECB6 (2: $ECB1) | `Files::PutByte` | routine | D4040 | addfil, block, close, lstdir, tst2, tst4 | Stores a byte in the active buffer at its pointer, and moves the pointer on. |
| 758 | PUTB1 | $ECC2 (2: $ECBD) | `Files::PutByte::IntoBuffer` | local | D4040 | opchnl, tst2 | Stores the byte on the stack into buffer A, through its pointer in <BufferPositions>. |
| 759 | INTDRV | $ECCA (2: $ECC5) | `Commands::Initialize` | routine | D4040 | romtbl | The I command: parses the drive number and initializes that drive, or, with none given, the last drive used and then the other. |
| 760 | ID20 | $ECE1 (2: $ECDC) | `Commands::Initialize::Done` | local | D4040 | tst2 | Ends the command. |
| 761 | INITSU | $ECE4 (2: $ECDF) | `Bam::ReadDiskId` | routine | D4040 | autoit, tst2 | Seeks the current drive's directory track, track 18, with the drive's BAM buffer, which reads the disk's ID into the job's header. |
| 762 | INITDR | $ECFF (2: $ECFA) | `Bam::InitializeDrive` | routine | D4040 | autoit, duplct, erproc, new, open, tst2, verdir | Initializes the current drive: closes its channels, reads its disk's ID (<ReadDiskId>), reads the BAM, track 18, sector 0, into the drive's BAM buffer, and keeps the ID in <DiskId>, so that later jobs' headers carry it. |
| 763 | STRDBL | $ED22 (2: $ED1D) | `Files::StartDoubleRead` | routine | D4040 | opchnl, record | Reads a file's block into the active buffer and, when the file goes on, starts the read of its next block into the channel's other buffer, which <SwapBuffers> later makes active. |
| 764 | STR1 | $ED3A (2: $ED35) | `Files::StartDoubleRead::ReadNext` | local | D4040 | tst2 | The other buffer: its header set to the link, and its read started; the first buffer active again. |
| 765 | RDBUF | $ED46 (2: $ED41) | `Files::ReadFileBlock` | routine | D4040 | tst2 | Starts a read job on the active buffer, without waiting for it. |
| 766 | WRTBUF | $ED4A (2: $ED45) | `Files::WriteFileBlock` | routine | D4040 | close, tst2, tst4 | Starts a write job on the active buffer, without waiting for it. |
| 767 | STRTIT | $ED4C (2: $ED47) | `Files::WriteFileBlock::Start` | local | D4040 | tst2 | Starts job A on the active buffer, and zeroes its pointer. |
| 768 | WRTC1 | $ED6B (2: $ED66) | `Files::WriteFileBlock::Done` | local | D4040 | tst2 | X = the buffer. |
| 769 | FNDRCH | $ED6E (2: $ED69) | `Files::FindReadChannel` | routine | D4040 | block, erproc, ieee, memrw, open, record, trnsfr, tst4, tsutil | Finds the channel a secondary address reads: its number goes into <Channel>. |
| 770 | FNDC20 | $ED76 (2: $ED71) | `Files::FindReadChannel::InRange` | local | D4040 | tst2 | Secondary address 15 reads the error channel. |
| 771 | FNDC25 | $ED7C (2: $ED77) | `Files::FindReadChannel::Lookup` | local | D4040 | tst2 | The secondary address's entry in <SecondaryChannels>: bit 7 is clear for a read channel. |
| 772 | FNDC30 | $ED88 (2: $ED83) | `Files::FindReadChannel::Done` | local | D4040 | tst2 | Returns. |
| 773 | FNDWCH | $ED89 (2: $ED84) | `Files::FindWriteChannel` | routine | D4040 | close, erproc, ieee, tst2 | Finds the channel a secondary address writes: bit 7 of its entry in <SecondaryChannels> marks a write channel, and bit 6 a relative file's, which is written too; both bits set is no channel. |
| 774 | FNDW13 | $ED91 (2: $ED8C) | `Files::FindWriteChannel::Lookup` | local | D4040 | tst2 | The secondary address's entry in <SecondaryChannels>, by its two top bits. |
| 775 | FNDW10 | $ED9A (2: $ED95) | `Files::FindWriteChannel::Found` | local | D4040 | tst2 | The channel is found: <Channel> = it, and carry is clear. |
| 776 | FNDW15 | $EDA2 (2: $ED9D) | `Files::FindWriteChannel::ReadOnly` | local | D4040 | tst2 | Bit 7 clear: a write channel only if bit 6 is set. |
| 777 | FNDW20 | $EDA4 (2: $ED9F) | `Files::FindWriteChannel::None` | local | D4040 | tst2 | Carry set: none. |
| 778 | TYPFIL | $EDA6 (2: $EDA1) | `Files::ChannelType` | routine | D4040 | close, erproc, record, rename, tst2, tst4 | Gets the current channel's file type, and compares it with the relative type. |
| 779 | GETPRE | $EDB0 (2: $EDAB) | `Files::BufferIndexes` | routine | D4040 | block, rel1, rel3, tst2, tst4 | Gets the indexes the byte routines use: the active buffer's place in the pointer table, and the channel. |
| 780 | GETBYT | $EDB8 (2: $EDB3) | `Files::GetByte` | routine | D4040 | lstdir, open, tst2, tst4, tsutil, verdir | Takes the next byte of the active buffer, and moves its pointer on. |
| 781 | GETB2 | $EDCE (2: $EDC9) | `Files::GetByte::Next` | local | D4040 | tst2 | Pointer on. |
| 782 | GETB1 | $EDD2 (2: $EDCD) | `Files::GetByte::NotLastBlock` | local | D4040 | tst2 | Not the last block: zero is set when the pointer wraps. |
| 783 | RDBYT | $EDD7 (2: $EDD2) | `Files::ReadByte` | routine | D4040 | opchnl, scrtch, tst4 | Reads a sequential file's next byte. |
| 784 | RD0 | $EDDE (2: $EDD9) | `Files::ReadByte::CheckLast` | local | D4040 |  | The buffer's end: in the last block, it is the file's. |
| 785 | RD01 | $EDE5 (2: $EDE0) | `Files::ReadByte::SetStatus` | local | D4040 |  | The channel's status, and the byte back. |
| 786 | RD1 | $EDEB (2: $EDE6) | `Files::ReadByte::NextBlock` | local | D4040 | tst2 | The other buffer: its link, and a read of the block after into this one. |
| 787 | RD3 | $EE12 (2: $EE0D) | `Files::ReadByte::Done` | local | D4040 | tst2 | Returns. |
| 788 | RD4 | $EE13 (2: $EE0E) | `Files::ReadByte::LastBlock` | local | D4040 | tst2 | A link track of 0: the link's sector is the last byte's place, <ChannelLastByte>. |
| 789 | WRTBYT | $EE1E (2: $EE19) | `Files::WriteByte` | routine | D4040 | tst2 | Writes a byte into a file. |
| 790 | WRT0 | $EE24 (2: $EE1F) | `Files::WriteByte::NextBlock` | local | D4040 | open, tst2 | Allocates the next block after the active buffer's, links the full buffer to it and starts its write, and swaps to the other buffer, its pointer 2 (<Append> enters here). |
| 791 | INCPTR | $EE47 (2: $EE42) | `Files::AdvancePointer` | routine | D4040 | lookup | Moves the active buffer's pointer on, and <BufferPointer> with it. |
| 792 | INCPNT | $EE47 (2: $EE42) | `Files::AdvancePointer` | routine | D4040 |  | Moves the active buffer's pointer on, and <BufferPointer> with it. |
| 793 | SETDRN | $EE54 (2: $EE4F) | `Files::SetDriveFromBuffer` | routine | D4040 | addrel, rel1, tst2 | Sets the current drive to the one the active buffer's last job was for: bit 0 of its <LastJobs> byte, as of every job code. |
| 794 | GETWCH | $EE60 (2: $EE5B) | `Files::GetWriteChannel` | routine | D4040 | opchnl | Allocates a write channel: <GetReadChannel> with carry set. |
| 795 | GETRCH | $EE63 (2: $EE5E) | `Files::GetReadChannel` | routine | D4040 | block, lstdir, opchnl | Frees the secondary address's old channel and gives it a new one, with the buffers asked for. |
| 796 | GETR2 | $EE64 (2: $EE5F) | `Files::GetReadChannel::Allocate` | local | D4040 | tst3 | Carry set for a write channel (<GetWriteChannel> enters here). |
| 797 | GETR52 | $EE74 (2: $EE6F) | `Files::GetReadChannel::Write` | local | D4040 |  | A write channel: bit 7 set. |
| 798 | GETR55 | $EE76 (2: $EE71) | `Files::GetReadChannel::SetEntry` | local | D4040 | tst3 | The secondary address's entry in <SecondaryChannels> = the channel. |
| 799 | GETBF | $EE78 (2: $EE73) | `Files::GetReadChannel::EmptySlots` | local | D4040 |  | Both buffer slots emptied. |
| 800 | GETR3 | $EE83 (2: $EE7E) | `Files::GetReadChannel::First` | local | D4040 |  | The first buffer, if wanted. |
| 801 | GBERR | $EE8C (2: $EE87) | `Files::GetReadChannel::NoBuffer` | local | D4040 | opchnl, tst3 | Releases the buffers and gives error 70, NO CHANNEL (<OpenReadChannel> and <OpenWriteChannel> come here without a side-sector buffer). |
| 802 | GETR5 | $EE94 (2: $EE8F) | `Files::GetReadChannel::Second` | local | D4040 | tst3 | The first buffer is the channel's <ChannelBuffer>; the second, if wanted, <ChannelSecondBuffer>. |
| 803 | GETR4 | $EEA3 (2: $EE9E) | `Files::GetReadChannel::Done` | local | D4040 | tst3 | Returns. |
| 804 | FRECHN | $EEA4 (2: $EE9F) | `Files::FreeChannel` | routine | D4040 | close, erproc, scrtch, tst3, tst4, verdir | Frees a secondary address's channel, except for 15's, which is never freed: its entry is cleared, its buffers released and its bit set in <FreeChannels>. |
| 805 | FRECO | $EEAB (2: $EEA6) | `Files::FreeChannel::Free` | local | D4040 | tst3 | Releases the channel, whether it was a read or a write channel. |
| 806 | FRERD | $EEAB (2: $EEA6) | `Files::FreeChannel::Free` | local | D4040 |  | Releases the channel, whether it was a read or a write channel. |
| 807 | FREWRT | $EEAB (2: $EEA6) | `Files::FreeChannel::Free` | local | D4040 |  | Releases the channel, whether it was a read or a write channel. |
| 808 | RELINX | $EEBE (2: $EEB9) | `Files::FreeChannel::SetBit` | local | D4040 |  | The channel's bit in <FreeChannels>: 1 shifted left by the channel. |
| 809 | REL15 | $EEC2 (2: $EEBD) | `Files::FreeChannel::Shift` | local | D4040 | tst3 | Each place. |
| 810 | REL10 | $EEC8 (2: $EEC3) | `Files::FreeChannel::SetFree` | local | D4040 | tst3 | Set: free. |
| 811 | FRE25 | $EECE (2: $EEC9) | `Files::FreeChannel::Done` | local | D4040 | tst3 | Returns. |
| 812 | RELBUF | $EECF (2: $EECA) | `Files::ReleaseBuffers` | routine | D4040 | tst3 | Frees the current channel's buffers, its two data buffers and its side sector's, and empties their slots ($FF). |
| 813 | REL1 | $EEE0 (2: $EEDB) | `Files::ReleaseBuffers::Second` | local | D4040 | tst3 | The second buffer. |
| 814 | REL2 | $EEF1 (2: $EEEC) | `Files::ReleaseBuffers::SideSector` | local | D4040 | tst3 | The side sector's buffer, which only a relative file's channel has. |
| 815 | REL3 | $EF02 (2: $EEFD) | `Files::ReleaseBuffers::Done` | local | D4040 | tst3 | Returns. |
| 816 | GETBUF | $EF03 (2: $EEFE) | `Files::GetBuffer` | routine | D4040 | opchnl, tst3 | Takes a free buffer: the highest-numbered whose bit in <BuffersInUse> is clear, which it sets. |
| 817 | GETBU1 | $EF09 (2: $EF04) | `Files::GetBuffer::NextBit` | local | D4040 | tst3 | Each buffer's bit, from buffer 15 down, rotated out into carry. |
| 818 | GETBU2 | $EF16 (2: $EF11) | `Files::GetBuffer::InUse` | local | D4040 | tst3 | In use: the next. |
| 819 | GETBU4 | $EF19 (2: $EF14) | `Files::GetBuffer::Take` | local | D4040 | tst3 | The buffer found, if any: its job cleared, and its last job the current drive. |
| 820 | GETB5 | $EF27 | `Files::GetBuffer::Done` | local | D4040 | tst3 | A = the buffer. |
| 821 | GETBU3 | $EF29 | `Files::GetBuffer::Mark` | local | D4040 | tst3 | Found: the buffer's bit set, from carry, and the ring rotated the rest of the way round. |
| 822 | FREBUF | $EF34 | `Files::FreeBuffer` | routine | D4040 | tst3 | Marks a buffer free in <BuffersInUse>, by rotating its 16 bits and carry once round, 17 places, and clearing the buffer's bit on the way. |
| 823 | FREB1 | $EF3A | `Files::FreeBuffer::Loop` | local | D4040 | tst3 | Rotates the ring a place: after the buffer's number plus 1 places, its bit is in carry, and is cleared. |
| 824 | FREB2 | $EF44 | `Files::FreeBuffer::Next` | local | D4040 | tst3 | The count. |
| 825 | CLRCHN | $EF48 | `Files::FreeAllChannels` | routine | D4040 |  | Frees the channels of secondary addresses 14 down to 1. |
| 826 | CLRC1 | $EF4C | `Files::FreeAllChannels::Loop` | local | D4040 | tst3 | Each one. |
| 827 | CLDCHN | $EF54 | `Files::FreeDriveChannels` | routine | D4040 | duplct, tst2 | Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive: the channels of a drive being initialized. |
| 828 | CLSD | $EF58 | `Files::FreeDriveChannels::Next` | local | D4040 | tst3 | Each secondary address with a channel. |
| 829 | CLD2 | $EF74 | `Files::FreeDriveChannels::Skip` | local | D4040 | tst3 | The next. |
| 830 | FNDLNX | $EF79 | `Files::AllocateChannel` | routine | D4040 | tst3 | Finds the first free channel in <FreeChannels>, where bit n is set while channel n is free, and marks it used. |
| 831 | FND10 | $EF7D | `Files::AllocateChannel::Loop` | local | D4040 | tst3 | Each bit. |
| 832 | FND30 | $EF8B | `Files::AllocateChannel::Found` | local | D4040 | tst3 | Marked used. |
| 833 | GBYTE | $EF95 | `Files::ReadChannelByte` | routine | D4040 | rename | Takes the next byte of a secondary address's read channel, with the current drive's LED on. |
| 834 | GET | $EFA3 | `Files::NextByte` | routine | D4040 | ieee, tst4 | Makes the current channel's next byte ready for the bus to send: <ChannelByte> gets it and <ChannelStatus> says it is ready. |
| 835 | GET00 | $EFAD | `Files::NextByte::NotRelative` | local | D4040 | tst4 | Not relative: secondary address 15 is the error channel. |
| 836 | GET0 | $EFC7 | `Files::NextByte::NotReady` | local | D4040 | tst4 | The last byte went with EOI: the channel is marked not ready. |
| 837 | GET1 | $EFCC | `Files::NextByte::More` | local | D4040 | tst4 | Not after EOI: secondary address 0, a load, is the listing or the file; others by type. |
| 838 | GET2 | $EFD0 | `Files::NextByte::ByType` | local | D4040 |  | By type: below relative, a file read a block at a time; above it, the direct channel. |
| 839 | RNDGET | $EFD7 | `Files::NextByte::RandomByte` | local | D4040 | tst4 | A direct channel's next byte; after the last the pointer wraps to 0, then steps to byte 1 before the read. |
| 840 | RNGET1 | $EFE5 | `Files::NextByte::NextRandom` | local | D4040 | block, tst4 | The pointer on, then the byte (the block commands enter here). |
| 841 | RNGET2 | $EFE7 | `Files::NextByte::RandomAtPointer` | local | D4040 | block, tst2 | The byte at the pointer (<AcceptByte> and the block commands enter here)... |
| 842 | RNGET4 | $EFE9 | `Files::NextByte::StoreRandom` | local | D4040 |  | ...goes into <ChannelByte>, and the channel is marked ready, with EOI at <ChannelLastByte>. |
| 843 | RNGET3 | $EFF8 | `Files::NextByte::RandomDone` | local | D4040 | tst4 | Returns. |
| 844 | SEQGET | $EFF9 | `Files::NextByte::Sequential` | local | D4040 | tst4 | A sequential file's byte, through <ReadByte>. |
| 845 | GET3 | $EFFC | `Files::NextByte::Store` | local | D4040 | tst4 | The byte in A goes into <ChannelByte>. |
| 846 | GET6 | $F001 | `Files::NextByte::Load` | local | D4040 | tst4 | With the directory listing active, the listing's next byte. |
| 847 | GETERC | $F00C | `Files::NextByte::ErrorChannel` | local | D4040 | tst4 | The error channel: after the message's last byte comes a RETURN with EOI, and the message is reset to 00, OK, its pointer at its first byte, which comes after the RETURN. |
| 848 | GE10 | $F02B | `Files::NextByte::ErrorByte` | local | D4040 | tst4 | The message's next byte. |
| 849 | GE15 | $F032 | `Files::NextByte::ErrorEnd` | local | D4040 | memrw | The message's last byte went: the pointer goes back before <ErrorBuffer>, so a RETURN comes next. |
| 850 | GE20 | $F03B | `Files::NextByte::ErrorReady` | local | D4040 | memrw, tst4 | The channel is marked ready to talk (the memory-read command enters here). |
| 851 | GE30 | $F03D | `Files::NextByte::SetError` | local | D4040 | tst4 | The error channel's <ChannelStatus> and <ChannelByte>. |
| 852 | NXTBUF | $F044 | `Files::FollowLink` | routine | D4040 | lookup, scrtch, verdir | Moves to the file's next block when the active buffer links to one: the pointer is set to the buffer's last byte, and <ReadByte> takes it, which swaps to the next block and starts the read of the one after. |
| 853 | NXTB1 | $F056 | `Files::FollowLink::Done` | local | D4040 | tst4 | Returns. |
| 854 | DRTRD | $F057 | `Jobs::ReadTrackSector` | routine | D4040 | addfil, block, close | Reads <Track> and <Sector> of the current drive into the buffer of <JobNumber>, and waits for it. |
| 855 | DRTWRT | $F05B | `Jobs::WriteTrackSector` | routine | D4040 | addfil, block, new, open | Writes the buffer of <JobNumber> to <Track> and <Sector> of the current drive, and waits for it. |
| 856 | DRT | $F05D | `Jobs::WriteTrackSector::Start` | local | D4040 | tst4 | The job for <DriveNumber>, its header set, run and waited for. |
| 857 | OPNIRD | $F06C | `Files::OpenInternalRead` | routine | D4040 | lookup, rename, scrtch, verdir | Opens the internal read channel, secondary address 17, on <Track> and <Sector> as a sequential file, and sets its pointer to 2, past the first block's link. |
| 858 | OPNIWR | $F07C | `Files::OpenInternalWrite` | routine | D4040 | rename | Opens the internal write channel, secondary address 18, which the copy command writes its new file through. |
| 859 | NXDRBK | $F083 | `Directory::NewBlock` | routine | D4040 | addfil | Adds a block to the directory: allocates the next free block on the directory track, three sectors on from the current one, links the current one to it and writes it, then clears the buffer for the new block, whose link is 0 and $FF: a last block, used to its end. |
| 860 | NXDB1 | $F0B4 | `Directory::NewBlock::Clear` | local | D4040 | tst4 | Zeros to the buffer's end, and then the link: 0 and $FF. |
| 861 | SETPNT | $F0C1 | `Files::SetPointer` | routine | D4040 | addfil, block, close, lookup, lstdir, newss, opchnl, open, record, rel1, rename, scrtch, tst2, tst4, tsutil, verdir | Sets the active buffer's pointer, and <BufferPointer> with it. |
| 862 | FREICH | $F0D3 | `Files::FreeInternalChannels` | routine | D4040 | close, erproc, parsex | Frees the internal read and write channels, secondary addresses 17 and 18. |
| 863 | GETPNT | $F0E1 | `Files::GetPointer` | routine | D4040 | block, close, lookup, rel1, rel4, trnsfr, tst2, tst4 | Sets <BufferPointer> to the active buffer's place. |
| 864 | SETDIR | $F0E4 | `Files::GetPointer::OfBuffer` | local | D4040 |  | The pointer of the buffer in A: <BufferPointer> gets its place and its page. |
| 865 | GP1 | $F0E4 | `Files::GetPointer::OfBuffer` | local | D4040 | ssutil | The pointer of the buffer in A: <BufferPointer> gets its place and its page. |
| 866 | DRDBYT | $F0EF | `Files::PeekByte` | routine | D4040 | addrel, lookup, rel1 | Reads a byte of the active buffer, without moving its pointer. |
| 867 | BUFIND | $F0FF | `BufferPages` | table | D4040 | block, close, dskint, ssutil, tst4 | Each buffer's page, by its number: buffers 0 to 11 for files and channels, at $1100 to $1300, $2000 to $2300, $3000 to $3300 and $4000, the RAM the DOS shares with the controller; 12 and 13 the BAMs of drives 0 and 1 (<Drive0Bam>, <Drive1Bam>); and 14 the command buffer (<CommandBuffer>). |
| 868 | SETLJB | $F10E | `Jobs::StartOnLastDrive` | routine | D4040 | tst2, tsutil | Starts job X's command <JobCommand> on the drive of that job's last job: sets the command's drive bit from it, and falls into <Start>. |
| 869 | SETJOB | $F116 | `Jobs::Start` | routine | D4040 | duplct, jobs | Starts a job: checks its header and queues its command, without waiting for it. |
| 870 | SJB2 | $F140 | `Jobs::Start::SecondDriveVersion` | local | D4040 | jobs | A = drive 1's format byte. |
| 871 | SJB3 | $F143 | `Jobs::Start::CheckVersion` | local | D4040 | jobs | A format byte of 0 (no BAM read yet) passes; any other must be <FormatType>. |
| 872 | SJB4 | $F14A | `Jobs::Start::CheckSector` | local | D4040 | jobs | The sector must be below the track's sector count; past it, this falls into <TrackSectorError>. |
| 873 | TSERR | $F155 | `Jobs::TrackSectorError` | routine | D4040 | jobs | Reports error 66, ILLEGAL TRACK OR SECTOR, for the job's header, which goes into <Track> and <Sector> for the message. |
| 874 | TSER1 | $F158 | `Jobs::TrackSectorError::Report` | local | D4040 | jobs | Reports 66 with <Track> and <Sector> as they are; <CheckTrackSector> branches here. |
| 875 | HED2TS | $F15D | `Jobs::LoadTrackSector` | routine | D4040 | jobs | Sets <Track> and <Sector> to the header of <JobNumber>'s job. |
| 876 | TSCHK | $F16E | `Jobs::CheckTrackSector` | routine | D4040 | block | Checks <Track>, 1 to 35, and <Sector>, below the track's sector count, and returns if they are good. |
| 877 | VNERR | $F180 | `Jobs::VersionError` | routine | D4040 | duplct, jobs, new | Reports error 73, DOS VERSION (the disk's format is not this DOS's), for the job's header. |
| 878 | SJB1 | $F188 | `Jobs::Queue` | routine | D4040 | jobs | Queues a job: the tail of <Start>, reached by a branch with the command on the stack. |
| 879 | DOIT | $F19D | `Jobs::Queue::WithDrive` | local | D4040 | close, tst2 | Starts command A, which already has its drive bit, for job X, and waits. |
| 880 | DOIT2 | $F1A0 | `Jobs::Queue::Repeat` | local | D4040 | ssutil, tst4 | Starts <JobCommand> for job X, and waits. |
| 881 | ADDFIL | $F1A9 | `Directory::AddEntry` | routine | D4040 | open, rename | Writes the directory entry of the file being opened for writing, in the first free slot or, when there is none, in a new block: its type, first track and sector and name, and for a relative file its side sector and record size. |
| 882 | AF08 | $F1D9 | `Directory::AddEntry::SameDrive` | local | D4040 | addfil | The search was on this drive: its first free slot, its block read in if need be. |
| 883 | AF10 | $F1EA | `Directory::AddEntry::SearchOn` | local | D4040 | addfil | No free slot noted: the search goes on for one (<FreeEntryIndex> 1 asks for a free slot). |
| 884 | AF15 | $F1F4 | `Directory::AddEntry::AddBlock` | local | D4040 | addfil | None: a new block, its first slot. |
| 885 | AF20 | $F201 | `Directory::AddEntry::WriteEntry` | local | D4040 | addfil | The entry at <FreeEntryIndex>: its type, closed for a relative file. |
| 886 | AF25 | $F210 | `Directory::AddEntry::StoreType` | local | D4040 | addfil | The type, the first block, and the name, padded to 16 characters (<Commands::CopyName>, which leaves <BufferPointer> at the name). |
| 887 | AF30 | $F232 | `Directory::AddEntry::ClearRest` | local | D4040 | addfil | The rest of the entry cleared, from the name's end to the block count, 11 bytes; a relative file's side sector and record size then set. |
| 888 | AF50 | $F252 | `Directory::AddEntry::WriteSector` | local | D4040 | addfil | The block written; the secondary address and channel back; the entry's place and the file's type and drive. |
| 889 | OPEN | $F279 | `Files::Open` | routine | D4040 | parsex | OPEN, for a secondary address other than 15: takes the name sent, looks it up in the directory and opens a channel for it, by the mode and type the name gives, then ends the command (<Commands::Finish>). |
| 890 | OP02 | $F294 | `Files::Open::LastProgram` | local | D4040 |  | "*" loads the last program: <LastProgramTrack> holds its track times 2 and its drive. |
| 891 | ENDRD | $F2AD | `Files::Open::SetType` | local | D4040 | open | The channel's type and drive, A; Y is the channel, as <OpenReadChannel> leaves it (the X loaded here goes unused). |
| 892 | OP021 | $F2B5 | `Files::Open::NotLastProgram` | local | D4040 | open | "$": a load lists the directory, another secondary address reads it as a sequential file. |
| 893 | OP04 | $F2C1 | `Files::Open::DirectoryAsFile` | local | D4040 | open | The directory track's blocks, from the BAM's, as a sequential file. |
| 894 | OP041 | $F2D6 | `Files::Open::NotDirectory` | local | D4040 | open | "#": a direct channel. |
| 895 | OP0415 | $F2DD | `Files::Open::NoLastProgram` | local | D4040 | open | "*" with no last program: the first program on drive 0, which is initialized. |
| 896 | OP042 | $F2EC | `Files::Open::ParseName` | local | D4040 | open | The name: from the drive's digit before a colon, or from the start without one. |
| 897 | OP049 | $F2F5 | `Files::Open::HasColon` | local | D4040 | open | A colon: no comma may come before it. |
| 898 | OP05 | $F2F8 | `Files::Open::SyntaxError` | local | D4040 |  | Error 30, SYNTAX ERROR. |
| 899 | OP10 | $F2FD | `Files::Open::BeforeColon` | local | D4040 | open | The name starts at the place before the colon, its drive's digit, or at the colon itself, the first character. |
| 900 | OP20 | $F301 | `Files::Open::SetName` | local | D4040 | open | Counts the parts the commas divide (name, type, mode), takes the name's drive, and looks it up; then the type and mode, or a relative file's record size, from the parts after the name. |
| 901 | OP40 | $F336 | `Files::Open::SetMode` | local | D4040 | open | Secondary addresses 0 and 1, LOAD and SAVE, read and write, of a program file unless a type was given. |
| 902 | OP45 | $F34A | `Files::Open::DefaultType` | local | D4040 | open | No type given: the type of the file found, or sequential for a new one. |
| 903 | OP50 | $F360 | `Files::Open::ByMode` | local | D4040 | open | Write, or read (append and modify read first). |
| 904 | OP60 | $F36A | `Files::Open::SetRecordSize` | local | D4040 | open | A relative file: the byte after "L," is its record size. |
| 905 | OP75 | $F381 | `Files::Open::ForWrite` | local | D4040 | open | Writing: a pattern in the name (bit 7 of <FileNameTrack>) is refused, unless replacing. |
| 906 | OP77 | $F389 | `Files::Open::NotPattern` | local | D4040 |  | A file of the name that was never closed: its entry is deleted, and the file written anew. |
| 907 | OP80 | $F395 | `Files::Open::CheckExists` | local | D4040 | open | A file not there is written. |
| 908 | OP81 | $F39F | `Files::Open::Exists` | local | D4040 | open | There, or a pattern: "@" replaces it; otherwise error 63, FILE EXISTS, or 33 for a pattern. |
| 909 | OP815 | $F3AE | `Files::Open::PatternName` | local | D4040 | open | Error 33, SYNTAX ERROR (invalid name). |
| 910 | OP82 | $F3B3 | `Files::Open::Replace` | local | D4040 | open | "@": replaces a file of the same type, not relative. |
| 911 | OP90 | $F3F9 | `Files::Open::ForRead` | local | D4040 | open | Reading: the file must be there... |
| 912 | OP95 | $F400 | `Files::Open::NotFound` | local | D4040 |  | ...or it is error 62, FILE NOT FOUND. |
| 913 | OP100 | $F405 | `Files::Open::Found` | local | D4040 | open | ...and closed, except to modify; otherwise error 60, WRITE FILE OPEN. |
| 914 | OP110 | $F417 | `Files::Open::CheckType` | local | D4040 | open | The type must be the one asked for. |
| 915 | OP115 | $F420 | `Files::Open::TypeMismatch` | local | D4040 | open | Error 64, FILE TYPE MISMATCH. |
| 916 | OP120 | $F425 | `Files::Open::TypeMatches` | local | D4040 | open | To append, not to a relative file: the entry is marked not closed (its closed and replace bits cleared) and written back, as the file is being written again. |
| 917 | OP125 | $F44B | `Files::Open::ReadIt` | local | D4040 | open | The file opened to read; to append, read to its end and turned into a write channel. |
| 918 | OPREAD | $F45B | `Files::OpenRead` | routine | D4040 | open, rename | Opens a read channel on the file the search found: the side sector and record size from its directory entry, and the entry's place for the channel. |
| 919 | OP130 | $F47E | `Files::OpenRead::OpenChannel` | local | D4040 | open | The channel on the file's first block, and the entry's place for it. |
| 920 | OPWRIT | $F49B | `Files::OpenWrite` | routine | D4040 | open | Opens a write channel on the drive of the name, and adds its directory entry; it falls into its `Finish`, which <Open> enters too. |
| 921 | OPFIN | $F4A7 | `Files::OpenWrite::Finish` | local | D4040 | open | A LOAD or SAVE keeps the file's first block in <LastProgramTrack> (its track times 2, and its drive) and <LastProgramSector>, for "*"; the command ends (<Open> enters here). |
| 922 | OPF1 | $F4BC | `Files::OpenWrite::Done` | local | D4040 | open | On to the command's end. |
| 923 | CKTM | $F4BF | `Files::ParseTypeAndMode` | routine | D4040 | open | Reads one part of the name, after its first, as a mode letter (R, W, A, M, in <FileModes>) or a file type letter (D, S, P, U, L, in <OpenTypeLetters>), and sets the mode or the type when it is one. |
| 924 | CKM1 | $F4C7 | `Files::ParseTypeAndMode::Mode` | local | D4040 | open | Each mode letter. |
| 925 | CKM2 | $F4D2 | `Files::ParseTypeAndMode::NoMode` | local | D4040 | open | Then the types. |
| 926 | CKT1 | $F4D4 | `Files::ParseTypeAndMode::Type` | local | D4040 | open | Each type letter. |
| 927 | CKT2 | $F4DE | `Files::ParseTypeAndMode::Done` | local | D4040 | open | Returns. |
| 928 | APPEND | $F4DF | `Files::Append` | routine | D4040 | open, rename | Prepares to append to a file opened to read: reads on to its end, then turns the channel into a write channel at the file's end, in a new block if the last is full. |
| 929 | AP30 | $F4F7 | `Files::Append::SetEnd` | local | D4040 | open | The pointer past the last byte; <ChannelStatus> ready to listen, <SecondaryChannels> marked for writing. |
| 930 | LOADIR | $F509 | `Files::LoadDirectory` | routine | D4040 | open | Opens the directory for a LOAD, secondary address 0: parses the pattern ("$", "$0" or "$:name", with "=type") and starts the listing, a BASIC program the PET lists, leaving its first byte ready. |
| 931 | LD01 | $F52B | `Files::LoadDirectory::TwoOrMore` | local | D4040 | open | Two characters: "$" and a drive's digit, or a one-letter name. |
| 932 | LD02 | $F536 | `Files::LoadDirectory::AllFiles` | local | D4040 |  | A drive alone: the pattern "*" on that drive, which is initialized. |
| 933 | LD03 | $F554 | `Files::LoadDirectory::ByName` | local | D4040 | open | A name, after a colon or not. |
| 934 | LD05 | $F55E | `Files::LoadDirectory::SetName` | local | D4040 | open | The name is parsed into the file name tables, from the drive's digit before the colon, or after the "$"; then the type to list, and the drives. |
| 935 | LD10 | $F56C | `Files::LoadDirectory::Search` | local | D4040 | open | The drives to search, the header line, the first match. |
| 936 | LD20 | $F575 | `Files::LoadDirectory::Listing` | local | D4040 |  | The listing started, its first byte ready to talk; the channel a program file's, on the drive; the command buffer emptied. |
| 937 | CLOSE | $F58D | `Files::Close` | routine | D4040 | ieee | CLOSE: closes a secondary address's channel. |
| 938 | CLS05 | $F599 | `Files::Close::FreeInternal` | local | D4040 | close | The internal channels. |
| 939 | CLS10 | $F59C | `Files::Close::NotLoad` | local | D4040 | close | Not secondary address 0: 15 closes every channel; others their own, and 1 the internal ones too. |
| 940 | CLSALL | $F5AC | `Files::Close::CommandChannel` | local | D4040 | close | Secondary address 15: 14 down to 0, each closed. |
| 941 | CLS20 | $F5B0 | `Files::Close::Next` | local | D4040 | close | The next. |
| 942 | CLSCHN | $F5BA | `Files::CloseChannel` | routine | D4040 | close, rename | Closes a secondary address's channel by its type, and frees it. |
| 943 | CLSC28 | $F5C3 | `Files::CloseChannel::Open` | local | D4040 | close | The channel, by type. |
| 944 | CLSC30 | $F5DD | `Files::CloseChannel::WriteBam` | local | D4040 | close | The BAM is written out, through <Bam::WriteForChannel>. |
| 945 | CLSC31 | $F5E0 | `Files::CloseChannel::Free` | local | D4040 | close | The channel is then freed. |
| 946 | CLSREL | $F5E3 | `Files::CloseChannel::RelativeFile` | local | D4040 | close | A relative file: its record written if changed, its last side sector found, and the block count worked out: 120 for each full side sector, the entries of the last, and the side sectors' own blocks. |
| 947 | CLSWRT | $F612 | `Files::CloseWrite` | routine | D4040 | close | Writes a file's last block, and waits for it. |
| 948 | CLSW10 | $F626 | `Files::CloseWrite::NotEmpty` | local | D4040 | close | The buffer's pointer: 2 is an empty buffer. |
| 949 | CLSW15 | $F638 | `Files::CloseWrite::CountDown` | local | D4040 | close | One block fewer. |
| 950 | CLSW20 | $F63C | `Files::CloseWrite::SetLast` | local | D4040 | close | The last byte's place = the pointer - 1 (with an empty buffer, 0 - 1 = $FF: the previous block is full). |
| 951 | MAPOUT | $F655 | `Bam::WriteForChannel` | routine | D4040 | addrel, close, scrtch | Writes the BAM of the drive that the active buffer's last job used, after checking each track's count of free sectors against its bits, and waits for it. |
| 952 | MO10 | $F65C | `Bam::WriteForChannel::ForDrive` | local | D4040 | verdir | The BAM of drive A, from track 1. |
| 953 | MAPCHK | $F671 | `Bam::WriteForChannel::CheckTrack` | local | D4040 | close | Each track's four bytes, its count and bits, checked (<CheckTrackCount>). |
| 954 | CLSDIR | $F6A4 | `Directory::CloseEntry` | routine | D4040 | close | Closes a written file's directory entry: reads its block into the channel's active buffer, sets its closed bit and block count, and writes the block back, waiting for it. |
| 955 | CLSD4 | $F707 | `Directory::CloseEntry::Swap` | local | D4040 | close | The new chain's first block into the entry, the replacement's bytes cleared, and the old chain freed. |
| 956 | CLSD5 | $F722 | `Directory::CloseEntry::NotReplace` | local | D4040 | close | Not a replace: the type, with the closed bit set. |
| 957 | CLSD6 | $F72A | `Directory::CloseEntry::SetBlocks` | local | D4040 | close | The block count, the block written and waited for, the secondary address and its channel back. |
| 958 | OPNRCH | $F747 | `Files::OpenReadChannel` | routine | D4040 | open, tst4 | Opens a read channel with two buffers on <Track> and <Sector>, of file type <FileType>: the first block is read and the read of the second started. |
| 959 | OR10 | $F764 | `Files::OpenReadChannel::NotLast` | local | D4040 | opchnl | (A one-block file: <ChannelLastByte> = the link's sector, the last byte's place.) Then by type. |
| 960 | OR20 | $F780 | `Files::OpenReadChannel::SideSector` | local | D4040 | opchnl | The side-sector buffer, and the first side sector read into it. |
| 961 | OROW | $F797 | `Files::OpenReadChannel::FirstRecord` | local | D4040 | opchnl | The next record is 2, the first record is set up, and <Track> and <Sector> are the active buffer's block (<OpenWriteChannel> enters here for a new relative file). |
| 962 | OR30 | $F7A8 | `Files::OpenReadChannel::Sequential` | local | D4040 | opchnl | The first byte into <ChannelByte>, ready to talk. |
| 963 | INTPNT | $F7B4 | `Files::SetDriveOfBuffers` | routine | D4040 | opchnl | Readies a new channel's two buffers: both get the current drive as their last job's drive, and both pointers 2, past the link; the second is made the inactive one, its job marked done (its <JobQueue> byte is the drive, 0 or 1, a result below 2) so that the first swap to it does not wait. |
| 964 | OPNWCH | $F7E6 | `Files::OpenWriteChannel` | routine | D4040 | open, tst4 | Opens a write channel with two buffers on the first free block (<Bam::AllocateFirst>), ready to listen. |
| 965 | OW10 | $F808 | `Files::OpenWriteChannel::RelativeFile` | local | D4040 | opchnl | Read-write (bit 6 of its <SecondaryChannels> entry, bit 7 cleared), its record size, a side-sector buffer. |
| 966 | OW20 | $F821 | `Files::OpenWriteChannel::SideSector` | local | D4040 | opchnl | The side sector: a block after the first data block, its header (link, last byte, number, record size, its own place), the first data block's place; written. |
| 967 | PUTSS | $F895 (2: $F898) | `Relative::PutSideSectorByte` | routine | D4040 | addrel, opchnl | Puts a byte into the channel's side-sector buffer at its pointer, through <Files::PutByte::IntoBuffer>. |
| 968 | SCFLG | $F89D (2: $F8A0) | `Files::SetOrClearFlag` | routine | D4040 |  | Sets or clears the flag bits in A in the channel's <ChannelFileType>: carry set sets them, carry clear clears them. |
| 969 | SETFLG | $F89F (2: $F8A2) | `Files::SetFlag` | routine | D4040 | addrel, record, rel1, rel2, rel3, rename | Sets bits A in the current channel's <ChannelFileType>, whose top bits are the channel's flags (<RELATIVE_LAST_RECORD>, <RELATIVE_READING>, <RELATIVE_OVERFLOW>) above its type and drive. |
| 970 | CLRFLG | $F8A5 (2: $F8A8) | `Files::ClearFlag` | routine | D4040 | record, rel1, rel2, tstflg | Clears bits A in the current channel's <ChannelFileType>. |
| 971 | CLRF10 | $F8AB (2: $F8AE) | `Files::ClearFlag::Store` | local | D4040 | tstflg | Stores A as the channel's file type (<SetFlag> ends here). |
| 972 | TSTFLG | $F8AE (2: $F8B1) | `Files::TestFlag` | routine | D4040 | open, record, rel1, rel2, rel3, rename | Tests bits A of the current channel's <ChannelFileType>. |
| 973 | TSTWRT | $F8B3 (2: $F8B6) | `Files::TestWriteJob` | routine | D4040 | rel1 | Tests whether the active buffer's last job was a write. |
| 974 | TSTCHN | $F8BF (2: $F8C2) | `Files::TestEntryOpen` | routine | D4040 | scrtch | Looks for a channel, of secondary addresses 0 to 15, that has the directory entry found open: the same drive, and the same place in the directory (<ChannelEntry>). |
| 975 | TSTC20 | $F8C1 (2: $F8C4) | `Files::TestEntryOpen::Next` | local | D4040 | tstflg | Each secondary address with a channel. |
| 976 | TSTC30 | $F8C9 (2: $F8CC) | `Files::TestEntryOpen::Skip` | local | D4040 | tstflg | Not it: the next. |
| 977 | TSTRTS | $F8D0 (2: $F8D3) | `Files::TestEntryOpen::NotOpen` | local | D4040 |  | None: carry set. |
| 978 | TSTC40 | $F8D1 (2: $F8D4) | `Files::TestEntryOpen::Compare` | local | D4040 | tstflg | The channel's drive and its entry's place against the entry's. |
| 979 | SCRUB | $F8F1 (2: $F8F4) | `Files::Flush` | routine | D4040 | close, newss, record | Writes the active buffer back to its block if it is dirty, and waits for the write to finish. |
| 980 | SCR1 | $F8FC (2: $F8FF) | `Files::Flush::Clean` | local | D4040 | tsutil | Clean, or written. |
| 981 | SETLNK | $F8FD (2: $F900) | `Relative::SetLink` | routine | D4040 | addrel | Puts <Track> and <Sector> in the active buffer as its link, its first two bytes, and marks the buffer dirty (<MarkDirty>). |
| 982 | GETLNK | $F90C (2: $F90F) | `Relative::GetLink` | routine | D4040 | addrel, record | Reads the active buffer's link into <Track> and <Sector>, leaving the buffer's pointer alone. |
| 983 | NULLNK | $F919 (2: $F91C) | `Relative::EndLink` | routine | D4040 | addrel, opchnl | Makes the active buffer the file's last block: its link's track 0, and its sector <ChannelNextRecord> less 1, the place of its last byte in use. |
| 984 | SET00 | $F92B (2: $F92E) | `Relative::PointAtBuffer` | routine | D4040 | nulbuf, rel4, tsutil | Points <BufferPointer> at the start of the active buffer. |
| 985 | CURBLK | $F93B (2: $F93E) | `Files::GetChannelBlock` | routine | D4040 | addfil, lookup, open, tst4 | Finds the read channel for <SecondaryAddress> (<FindReadChannel>), without looking at whether it found one, and falls into <GetBufferBlock>. |
| 986 | GETHDR | $F93E (2: $F941) | `Files::GetBufferBlock` | routine | D4040 | addrel, opchnl, open, record, tstfnd | Reads the block the active buffer holds, from its job header, into <Track> and <Sector>. |
| 987 | WRTAB | $F952 (2: $F955) | `Files::WriteBlock` | routine | D4040 | newss | Starts writing the active buffer to the block at <Track> and <Sector> of the current drive, through <StartBlockJob>; the caller waits (<Jobs::Wait>). |
| 988 | RDAB | $F959 (2: $F95C) | `Files::ReadBlock` | routine | D4040 | record, rel1, rename | Starts reading the block at <Track> and <Sector> of the current drive into the active buffer, through <StartBlockJob>; the caller waits (<Jobs::Wait>). |
| 989 | WRTOUT | $F960 (2: $F963) | `Files::WriteBuffer` | routine | D4040 | addrel, newss, opchnl, rel1, rename, scrtch, tsutil | Starts writing the active buffer out to the block its header names, whether or not it is dirty (<Flush> tests that first), and clears its dirty bit (<StartBlockJob::ClearDirty>); the caller waits (<Jobs::Wait>). |
| 990 | RDIN | $F967 (2: $F96A) | `Files::WriteBuffer::ReadAgain` | local | D4040 |  | Not reached: would read the active buffer again from its block. |
| 991 | WRTSS | $F96E (2: $F971) | `Relative::WriteSideSector` | routine | D4040 | addrel, opchnl | Starts writing the channel's side-sector buffer to the block its header names; the caller waits (<Jobs::Wait>). |
| 992 | RDSS | $F975 (2: $F978) | `Relative::ReadSideSector` | routine | D4040 | opchnl | Starts reading the channel's side-sector buffer from the block its header names; the caller waits (<Jobs::Wait>). |
| 993 | RDS5 | $F977 (2: $F97A) | `Relative::ReadSideSector::SetCommand` | local | D4040 | tsutil | Puts the command in A in <JobCommand>, takes the channel's side-sector buffer into X and, if the channel has one, starts the job (<Files::StartBlockJob::Start>). |
| 994 | SJ10 | $F981 (2: $F984) | `Files::StartBlockJob` | routine | D4040 | tsutil | Starts job <JobCommand> on the active buffer at <Track> and <Sector> of the current drive, without waiting: sets the buffer's header, notes the drive in its <LastJobs> entry... |
| 995 | SJ20 | $F98D (2: $F990) | `Files::StartBlockJob::ClearDirty` | local | D4040 | tsutil | ...clears the buffer's dirty bit (<MarkClean>) and takes its number into X... |
| 996 | SJ30 | $F994 (2: $F997) | `Files::StartBlockJob::Start` | local | D4040 | tsutil | ...and starts the job on buffer X, with the drive of its last job. |
| 997 | RDLNK | $F997 (2: $F99A) | `Files::ReadLink` | routine | D4040 | open, rel1 | Reads the active buffer's link into <Track> and <Sector> through its pointer, which is left at 2, past the link. |
| 998 | B0TOB0 | $F9A7 (2: $F9AA) | `Relative::CopyBuffer` | routine | D4040 | newss | Copies A bytes from the start of buffer Y to the start of buffer X, the last first. |
| 999 | B02 | $F9BB (2: $F9BE) | `Relative::CopyBuffer::NextByte` | local | D4040 | ssutil | Each byte, last first. |
| 1000 | CLRBUF | $F9C3 (2: $F9C6) | `Relative::ClearBuffer` | routine | D4040 | newss, opchnl | Fills buffer A with zeros. |
| 1001 | CB10 | $F9CE (2: $F9D1) | `Relative::ClearBuffer::NextByte` | local | D4040 | ssutil | Each of the 256 bytes. |
| 1002 | SSSET | $F9D4 (2: $F9D7) | `Relative::GetSideSectorNumber` | routine | D4040 | ssend, sstest | Points <BufferPointer> at the start of the channel's side-sector buffer and reads the side sector's own number from it (its byte 2). |
| 1003 | SSDIR | $F9DE (2: $F9E1) | `Relative::PointAtSideSector` | routine | D4040 | addrel, newss, ssutil | Points <BufferPointer> at byte A of the channel's side-sector buffer. |
| 1004 | SETSSP | $F9EB (2: $F9EE) | `Relative::SetSideSectorPointer` | routine | D4040 | addrel, opchnl, ssend, ssutil | Points <BufferPointer>, and the side-sector buffer's own pointer (<BufferPositions>), at byte A of the buffer. |
| 1005 | SSPOS | $F9FA (2: $F9FD) | `Relative::PositionSideSector` | routine | D4040 | addrel, record | Puts the side sector <SideSectorNumber> in its buffer, reading it if it exists and is not there, and points at entry <SideSectorIndex>. |
| 1006 | SSP10 | $FA0D (2: $FA10) | `Relative::PositionSideSector::OutOfRange` | local | D4040 | ssutil | Past the end: points at the last entry (<SeekEnd>), overflow set. |
| 1007 | SSP20 | $FA14 (2: $FA17) | `Relative::PositionSideSector::InRange` | local | D4040 | ssutil | In the file: the pointer at <SideSectorIndex>, overflow clear. |
| 1008 | IBRD | $FA1D (2: $FA20) | `Relative::ReadLinkedSideSector` | routine | D4040 | newss, ssend, ssutil | Reads a side sector into buffer A and waits. |
| 1009 | IBWT | $FA23 (2: $FA26) | `Relative::ReadLinkedSideSector::WriteJob` | local | D4040 |  | Not reached: would write buffer A to the side sector's block the same way. |
| 1010 | IBOP | $FA27 (2: $FA2A) | `Relative::ReadLinkedSideSector::StartJob` | local | D4040 | ssutil | The command, with the drive from the channel's file type, into <JobCommand>, and the track and sector into the buffer's header; then <Jobs::Queue::Repeat> starts the job and waits. |
| 1011 | GSSPNT | $FA47 (2: $FA4A) | `Relative::GetSideSectorPointer` | routine | D4040 | addrel | Gets the side-sector buffer's pointer, with <BufferPointer> there (<Files::GetPointer::OfBuffer>). |
| 1012 | SCAL1 | $FA4E (2: $FA51) | `Relative::CountBlocks` | routine | D4040 | ssutil | Counts a relative file's blocks: the body of the loop adds <POINTERS_PER_SIDE_SECTOR> for each full side sector. |
| 1013 | SSCALC | $FA53 (2: $FA56) | `Relative::CountBlocks::Start` | local | D4040 | addrel, close | Where callers enter: counts X down, adding 120 for each, then the entries and the side sectors' blocks. |
| 1014 | ADDT12 | $FA5E (2: $FA61) | `Relative::AddToCount` | routine | D4040 | ssutil | Adds A to the two-byte count in <Temporary1> and <Temporary2>. |
| 1015 | ADDRTS | $FA67 (2: $FA6A) | `Relative::AddToCount::Done` | local | D4040 | ssutil | Returns. |
| 1016 | SSTEST | $FA68 (2: $FA6B) | `Relative::TestSideSector` | routine | D4040 | ssutil | Tests whether entry <SideSectorIndex> of side sector <SideSectorNumber> is in the buffer and used. |
| 1017 | ST10 | $FA79 (2: $FA7C) | `Relative::TestSideSector::PastEnd` | local | D4040 | sstest | In the buffer, but the entry is empty: past the end. |
| 1018 | ST20 | $FA7D (2: $FA80) | `Relative::TestSideSector::NotLoaded` | local | D4040 | sstest | Another side sector: looks for its block in the buffer's table of side sectors, from byte 4. |
| 1019 | ST30 | $FA8D (2: $FA90) | `Relative::TestSideSector::NoSuchSideSector` | local | D4040 | sstest | The number is 6 or more, or the table has no block for it: past the end. |
| 1020 | ST40 | $FA91 (2: $FA94) | `Relative::TestSideSector::Exists` | local | D4040 | sstest | It exists, but is not in the buffer. |
| 1021 | GETACT | $FA95 (2: $FA98) | `Files::GetActiveBuffer` | routine | D4040 | addfil, block, close, idle, lstdir, newss, rel2, rename, tst2, tst3, tst4, tstflg, tsutil | Gets the active buffer of the current channel: <ChannelBuffer>'s byte if its top bit is clear, else <ChannelSecondBuffer>'s, with the dirty bit taken off. |
| 1022 | GA1 | $FA9D (2: $FAA0) | `Files::GetActiveBuffer::StripDirty` | local | D4040 | getact | Takes the dirty bit off. |
| 1023 | GAFLGS | $FAA0 (2: $FAA3) | `Files::GetActiveBufferState` | routine | D4040 | newss, rel1, rel2, tsutil | As <GetActiveBuffer>, and notes where the buffer's byte is, for writing it back, and its dirty bit. |
| 1024 | GA2 | $FAA2 (2: $FAA5) | `Files::GetActiveBufferState::ForChannel` | local | D4040 |  | The channel's first buffer, or its second when the first is inactive. |
| 1025 | GA3 | $FAB2 (2: $FAB5) | `Files::GetActiveBufferState::TestFlags` | local | D4040 | getact | The buffer's number, with negative and overflow from the byte's top bits. |
| 1026 | NXTREC | $FAB9 (2: $FABC) | `Relative::NextRecord` | routine | D4040 | rel3 | Moves the channel to its next record. |
| 1027 | NXTR15 | $FACD (2: $FAD0) | `Relative::NextRecord::CheckNext` | local | D4040 | rel1 | <ChannelNextRecord> 0 means there is no next record. |
| 1028 | NXTR20 | $FADF (2: $FAE2) | `Relative::NextRecord::ReadFirstByte` | local | D4040 | rel1 | Puts the pointer at the record's start, its first byte into <DataByte>, and reckons the place after it (<AddRecordSize>). |
| 1029 | NXOUT | $FAF2 (2: $FAF5) | `Relative::NextRecord::CheckEnd` | local | D4040 | record | With A the next record's place and carry set if it is in the next block: in the last block (track link 0) that place is the file's end; otherwise it is stored in <ChannelNextRecord>. |
| 1030 | NXTR45 | $FB01 (2: $FB04) | `Relative::NextRecord::SetLastRecord` | local | D4040 | rel1 | Sets the last-record flag... |
| 1031 | NXTR40 | $FB06 (2: $FB09) | `Relative::NextRecord::AtEnd` | local | D4040 | rel1 | ...and the channel's last character at its pointer, and <DataByte> a carriage return. |
| 1032 | NXTR50 | $FB13 (2: $FB16) | `Relative::NextRecord::EndsAtBlock` | local | D4040 | rel1 | The last record ends at the last block's end: its end found, and the next record's place 0. |
| 1033 | NXTR30 | $FB1D (2: $FB20) | `Relative::NextRecord::NotLast` | local | D4040 | rel1 | Not the end: A back... |
| 1034 | NXTR35 | $FB1E (2: $FB21) | `Relative::NextRecord::SetNext` | local | D4040 | rel1 | ...into <ChannelNextRecord>, and on to <FindRecordEnd>. |
| 1035 | NRBUF | $FB25 (2: $FB28) | `Relative::NextBuffer` | routine | D4040 | rel1, rel2, rel3 | Goes on to the next block of a relative file. |
| 1036 | NRBU50 | $FB46 (2: $FB49) | `Relative::NextBuffer::Clean` | local | D4040 | rel1 | Clean: swaps without writing. |
| 1037 | NRBU70 | $FB54 (2: $FB57) | `Relative::NextBuffer::ReadAhead` | local | D4040 | rel1 | Starts reading the following block into the inactive buffer, unless this is the last. |
| 1038 | NRBU20 | $FB64 (2: $FB67) | `Relative::NextBuffer::Done` | local | D4040 | rel1 | Done. |
| 1039 | RELPUT | $FB65 (2: $FB68) | `Relative::PutByte` | routine | D4040 | rel2 | Puts <DataByte> in the active buffer at its pointer and marks the buffer dirty. |
| 1040 | RELP06 | $FB7D (2: $FB80) | `Relative::PutByte::SkipLink` | local | D4040 |  | The block is full: the next place is 2, past the next block's link. |
| 1041 | RELP05 | $FB7F (2: $FB82) | `Relative::PutByte::CompareEnd` | local | D4040 | rel2 | The next place: is it the record's end? |
| 1042 | RELP07 | $FB87 (2: $FB8A) | `Relative::PutByte::Overflow` | local | D4040 | rel2 | It is: the overflow flag. |
| 1043 | RELP10 | $FB8C (2: $FB8F) | `Relative::PutByte::Advance` | local | D4040 | rel2 | Moves the pointer on, to <NextBuffer> if it wraps. |
| 1044 | RELP20 | $FB93 (2: $FB96) | `Relative::PutByte::Done` | local | D4040 | rel2 | Done. |
| 1045 | WRTREL | $FB94 (2: $FB97) | `Relative::WriteByte` | routine | D4040 | tst2 | Takes a byte sent to a relative channel. |
| 1046 | WR10 | $FB9B (2: $FB9E) | `Relative::WriteByte::Put` | local | D4040 | rel2 | Puts <DataByte> (<PutByte>); jumped to after <Extend>. |
| 1047 | WR20 | $FBA0 (2: $FBA3) | `Relative::WriteByte::CheckEoi` | local | D4040 |  | At EOI the record is ended. |
| 1048 | WR30 | $FBA5 (2: $FBA8) | `Relative::WriteByte::CheckOverflow` | local | D4040 | rel2 | EOI after an overflow: the overflow error into <PendingError>, the command's held error. |
| 1049 | WR40 | $FBB1 (2: $FBB4) | `Relative::WriteByte::EndRecord` | local | D4040 | rel2 | Fills the record's rest (<FillRecord>), moves to the next (<ReadByte::LoadNextRecord>), and reports the error in <PendingError>, if there is one. |
| 1050 | WR50 | $FBBF (2: $FBC2) | `Relative::WriteByte::FlagSet` | local | D4040 | rel2 | The last-record or overflow flag is set: past the last record, extend the file; otherwise drop the byte. |
| 1051 | WR51 | $FBC7 (2: $FBCA) | `Relative::WriteByte::Done` | local | D4040 | rel2 | Done. |
| 1052 | WR60 | $FBC8 (2: $FBCB) | `Relative::WriteByte::Extend` | local | D4040 | rel2 | Past the last record: <AddBlocks>, keeping <DataByte>, then the flag off and on to <Put>. |
| 1053 | CLREC | $FBD9 (2: $FBDC) | `Relative::FillRecord` | routine | D4040 | rel2 | Puts zeros in the rest of the record, until the record overflows and the record is full. |
| 1054 | CLR10 | $FBEA (2: $FBED) | `Relative::FillRecord::Done` | local | D4040 | rel2 | Done. |
| 1055 | SDIRTY | $FBEB (2: $FBEE) | `Relative::MarkDirty` | routine | D4040 | rel2, tsutil | Sets the active buffer's dirty bit (<BUFFER_DIRTY>), so that it is written before the buffer is reused. |
| 1056 | CDIRTY | $FBF6 (2: $FBF9) | `Files::MarkClean` | routine | D4040 | tsutil | Clears the active buffer's dirty bit (<BUFFER_DIRTY>). |
| 1057 | RDREL | $FC01 (2: $FC04) | `Relative::ReadByte` | routine | D4040 | tst4 | Readies a relative channel's next byte in <ChannelByte>, with EOI on the record's last. |
| 1058 | RD10 | $FC08 (2: $FC0B) | `Relative::ReadByte::Advance` | local | D4040 |  | The pointer: at the record's last byte, on to the next record; else on one byte, to the next block if it wraps. |
| 1059 | RD15 | $FC1E (2: $FC21) | `Relative::ReadByte::ReadAtPointer` | local | D4040 | record | The byte at the active buffer's pointer, readied. |
| 1060 | RD20 | $FC21 (2: $FC24) | `Relative::ReadByte::Load` | local | D4040 | rel3 | Loads the byte... |
| 1061 | RD25 | $FC23 (2: $FC26) | `Relative::ReadByte::Store` | local | D4040 | rel3 | ...into <ChannelByte>, ready, or with EOI if it is the record's last (<ChannelLastByte>). |
| 1062 | RD30 | $FC33 (2: $FC36) | `Relative::ReadByte::LastByte` | local | D4040 | rel3 | The record's last: EOI. |
| 1063 | RD40 | $FC39 (2: $FC3C) | `Relative::ReadByte::LoadNextRecord` | local | D4040 | opchnl, rel2, rel3 | <NextRecord>, then its first byte readied. |
| 1064 | RD05 | $FC44 (2: $FC47) | `Relative::ReadByte::NoRecord` | local | D4040 | record, rel3 | Past the end: a carriage return with EOI, and 50 RECORD NOT PRESENT. |
| 1065 | SETLST | $FC53 (2: $FC56) | `Relative::FindRecordEnd` | routine | D4040 | rel1 | Sets the channel's last character, <ChannelLastByte>, to the place of the record's last nonzero byte, looking in the next buffer first if the record runs into it; an all-zero record ends at its first byte. |
| 1066 | SETL01 | $FC63 (2: $FC66) | `Relative::FindRecordEnd::GetSize` | local | D4040 | rel4 | The bytes to look at, the record size, in <Work2> (<Work1>, the record's last place, <ChannelNextRecord> - 1 or $FF if it ends the block, is set before). |
| 1067 | SETL05 | $FC81 (2: $FC84) | `Relative::FindRecordEnd::NotInNext` | local | D4040 | rel4 | Nothing in the next buffer: back, from the block's end. |
| 1068 | SETL10 | $FC88 (2: $FC8B) | `Relative::FindRecordEnd::SearchThis` | local | D4040 | rel4 | Looks in the active buffer; if all is zero, the record's first byte is its last. |
| 1069 | SETL40 | $FC90 (2: $FC93) | `Relative::FindRecordEnd::Store` | local | D4040 | rel4 | Into <ChannelLastByte>. |
| 1070 | FNDLST | $FC95 (2: $FC98) | `Relative::FindLastNonzero` | routine | D4040 | rel4 | Looks back from byte <Work1> of the active buffer, down to byte 2 and for at most <Work2> bytes, for one that is not zero. |
| 1071 | FNDL10 | $FC9A (2: $FC9D) | `Relative::FindLastNonzero::Loop` | local | D4040 | rel4 | Each byte. |
| 1072 | FNDL30 | $FCA7 (2: $FCAA) | `Relative::FindLastNonzero::NotFound` | local | D4040 | rel4 | Not found: carry clear. |
| 1073 | FNDL20 | $FCAB (2: $FCAE) | `Relative::FindLastNonzero::Found` | local | D4040 | rel4 | Found: carry set, A = its place. |
| 1074 | SSEND | $FCAE (2: $FCB1) | `Relative::SeekEnd` | routine | D4040 | addrel, close, ssutil | Finds the file's last side sector from the table of side sectors, puts it in the side-sector buffer, with <SideSectorNumber> its number, and <SideSectorIndex> and the buffer's pointer at its last entry: the last data block. |
| 1075 | SE10 | $FCBB (2: $FCBE) | `Relative::SeekEnd::PreviousLink` | local | D4040 | ssend | Back a side sector in the table, which starts at byte 4, two bytes to each... |
| 1076 | SE20 | $FCBF (2: $FCC2) | `Relative::SeekEnd::TestLink` | local | D4040 | ssend | ...until one is used: that side sector is the last, and is read if it is not the one in the buffer. |
| 1077 | SE30 | $FCD2 (2: $FCD5) | `Relative::SeekEnd::LastSideSector` | local | D4040 | ssend | Its own link must be 0 (else <SideSectorError>); its byte 1, the last used, less 1, is the last entry. |
| 1078 | BREAK | $FCE5 (2: $FCE8) | `Relative::SideSectorError` | routine | D4040 | record, ssend | Ends a command with error 67, ILLEGAL TRACK OR SECTOR: the side sectors do not make sense. |
| 1079 | RECORD | $FCEA (2: $FCED) | `Relative::PositionCommand` | routine | D4040 | romtbl | The P command: sets the channel on the secondary address in the command to the record and byte given, through the side sectors, and readies that byte. |
| 1080 | R20 | $FCFC (2: $FCFF) | `Relative::PositionCommand::HaveChannel` | local | D4040 | record | The channel found (else 70 NO CHANNEL); its flags cleared. |
| 1081 | R30 | $FD0B (2: $FD0E) | `Relative::PositionCommand::IsRelative` | local | D4040 | record | A relative file: the drive (bit 0 of its type), record number and ready state set; then the byte in the record. |
| 1082 | R35 | $FD36 (2: $FD39) | `Relative::PositionCommand::SetOffset` | local | D4040 | record | Sets the offset in the record: A, the command's byte less 1 (0 if it gave none or 1) when that is inside the record, else 0 after 51 RECORD OVERFLOW is held in <PendingError>. |
| 1083 | R40 | $FD36 (2: $FD39) | `Relative::PositionCommand::SetOffset` | local | D4040 | record | Sets the offset in the record: A, the command's byte less 1 (0 if it gave none or 1) when that is inside the record, else 0 after 51 RECORD OVERFLOW is held in <PendingError>. |
| 1084 | R50 | $FD48 (2: $FD4B) | `Relative::PositionCommand::Found` | local | D4040 | record | In the file: <SeekRecord>. |
| 1085 | R60 | $FD55 (2: $FD58) | `Relative::PositionCommand::Done` | local | D4040 | record | Ends the command (<Commands::Finish>), which reports the error in <PendingError> if there is one. |
| 1086 | POSITN | $FD58 (2: $FD5B) | `Relative::SeekRecord` | routine | D4040 | addrel, record | With the side sector placed, puts the record's block in the active buffer (<LoadBlocks>), the pointer at <BlockOffset>, <ChannelNextRecord> past the record, and the record's first wanted byte readied (<ReadByte::ReadAtPointer>). |
| 1087 | P2 | $FD6C (2: $FD6F) | `Relative::SeekRecord::SetNext` | local | D4040 | record | The record's end: <BlockOffset> + the record size - <RecordOffset>, plus 2 if it runs into the next block. |
| 1088 | P30 | $FD74 (2: $FD77) | `Relative::SeekRecord::CheckEnd` | local | D4040 | record | <NextRecord::CheckEnd>, then <ReadByte::ReadAtPointer>. |
| 1089 | POSBUF | $FD7A (2: $FD7D) | `Relative::LoadBlocks` | routine | D4040 | addrel, record | Makes the active buffer hold the data block the side-sector entry at <BufferPointer> names, and the other buffer the block after it. |
| 1090 | P20 | $FDA9 (1 only) | `Relative::LoadBlocks::Done` | local | D4040 | record | Done. |
| 1091 | P80 | $FDAA (2: $FDAC) | `Relative::LoadBlocks::ReadWanted` | local | D4040 | record | Reads the block wanted, and the one after into the other buffer (<Files::StartDoubleRead>); revision 2 swaps the buffers first. |
| 1092 | BHERE | $FDB8 (2: $FDBD) | `Relative::IsInBuffer` | routine | D4040 | record | Tests whether the active buffer holds the block named at (<Work3>): its header's block (<Files::GetBufferBlock>), against the track and sector there. |
| 1093 | BH10 | $FDC4 (2: $FDC9) | `Relative::IsInBuffer::TestSector` | local | D4040 | record | The track matches: the sector. |
| 1094 | NULBUF | $FDCA (2: $FDCF) | `Relative::FillEmptyRecords` | routine | D4040 | addrel, opchnl | Makes the active buffer a block of empty records: zeros after the link, with $FF at each record's start, from <ChannelNextRecord> (the place of the last record in the block before, to which it adds the record's size). |
| 1095 | NB10 | $FDD1 (2: $FDD6) | `Relative::FillEmptyRecords::ClearByte` | local | D4040 | nulbuf | Each byte from 2 to the block's end. |
| 1096 | NB20 | $FDD9 (2: $FDDE) | `Relative::FillEmptyRecords::MarkRecord` | local | D4040 | nulbuf | Each record in the block: $FF at its start. |
| 1097 | NB30 | $FDEB (2: $FDF0) | `Relative::FillEmptyRecords::Done` | local | D4040 | nulbuf | Done. |
| 1098 | ADDNR | $FDEC (2: $FDF1) | `Relative::AddRecordSize` | routine | D4040 | nulbuf, rel1 | Reckons the next record's place: <ChannelNextRecord> + the record size; 0 gives 2. |
| 1099 | AN05 | $FE00 (2: $FE05) | `Relative::AddRecordSize::NextBlock` | local | D4040 | nulbuf | In the next block: 2 more, for its link (1 and the carry). |
| 1100 | AN10 | $FE03 (2: $FE08) | `Relative::AddRecordSize::Done` | local | D4040 | nulbuf | Done. |
| 1101 | ADDREL | $FE04 (2: $FE09) | `Relative::AddBlocks` | routine | D4040 | rel2 | Extends the file to the record wanted. |
| 1102 | AR10 | $FE3A (2: $FE3F) | `Relative::AddBlocks::SetPointer` | local | D4040 | addrel | The side-sector pointer past the file's last entry. |
| 1103 | AR20 | $FE48 (2: $FE4D) | `Relative::AddBlocks::TooBig` | local | D4040 | addrel | 52 FILE TOO LARGE: more than six side sectors, or not enough free blocks. |
| 1104 | AR25 | $FE4D (2: $FE52) | `Relative::AddBlocks::CountNeeded` | local | D4040 | addrel | The entries needed... |
| 1105 | AR30 | $FE57 (2: $FE5C) | `Relative::AddBlocks::CountSideSectors` | local | D4040 | addrel | ...and the side sectors, into <CountBlocks::Start>; <Work2> set if it is one block. |
| 1106 | AR35 | $FE74 (2: $FE79) | `Relative::AddBlocks::CompareFree` | local | D4040 | addrel | Against the free blocks (<BlockTotal>). |
| 1107 | AR40 | $FE82 (2: $FE87) | `Relative::AddBlocks::LinkNext` | local | D4040 | addrel | Room: <ChannelNextRecord> from the last block's sector link, and a new block linked to it. |
| 1108 | AR45 | $FE9B (2: $FEA0) | `Relative::AddBlocks::NextBlock` | local | D4040 | addrel | Each new block but the last: in the other buffer, linked to one more new block, filled with empty records. |
| 1109 | AR50 | $FEAD (2: $FEB2) | `Relative::AddBlocks::LastBlock` | local | D4040 | addrel | The last new block: empty records, link ended (<EndLink>). |
| 1110 | AR55 | $FEB9 (2: $FEBE) | `Relative::AddBlocks::WriteAndRecord` | local | D4040 | addrel | Writes the block and puts its track and sector in the side sector, starting a new side sector (<NewSideSector>) if that one is full. |
| 1111 | AR60 | $FEDE (2: $FEE3) | `Relative::AddBlocks::PutEntry` | local | D4040 | addrel | The entry put (<PutSideSectorByte>); on while blocks remain. |
| 1112 | AR65 | $FEFD (2: $FF02) | `Relative::AddBlocks::Finish` | local | D4040 | addrel | Ends the side sector (link 0, its last byte), writes it and the BAM, and finds the record again. |
| 1113 | AR70 | $FF29 (2: $FF2E) | `Relative::AddBlocks::NoRecord` | local | D4040 | addrel | Still not in the file: 50 RECORD NOT PRESENT. |
| 1114 | NEWSS | $FF33 (2: $FF38) | `Relative::NewSideSector` | routine | D4040 | addrel | Starts a side sector in a new block. |
| 1115 | NS20 | $FF91 (2: $FF96) | `Relative::NewSideSector::SwapSideSector` | local | D4040 |  | It becomes the channel's side-sector buffer, and the old one's buffer the inactive one; the old side sector there links to the new. |
| 1116 | NS40 | $FFB6 (2: $FFBB) | `Relative::NewSideSector::ReadEarlier` | local | D4040 | newss | The side sector before, read into the active buffer... |
| 1117 | NS50 | $FFC3 (2: $FFC8) | `Relative::NewSideSector::AddToTable` | local | D4040 | newss | ...the new side sector's track and sector put in its table, and written; on while earlier ones remain. |
| 1118 | NMI | $FFE1 (2: $FFE6) | `Startup::Reinitialize` | routine | D4040 | vector | The processor's NMI, which jumps through <NmiVector>: to the set-up without the self-test (<Startup::Reset::Initialize>) unless a program has pointed it elsewhere. |
| 1119 | PATCH | $FFE4 (2: $FFE9) | `PatchArea` | table | D4040 |  | The space left for patches between the code's end and the checksum at $FFE9: none in revision 2, whose code is five bytes longer, and five in revision 1, which hold the text "CBM80". |
| 1120 | FCHKSM | $FFE9 | `HighRomChecksum` | table | D4040 | chksum | The $F000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>) comes to the chip's first page, $F0. |
| 1121 | UBLOCK | $FFEA | `UserCommandVectors` | table | D4040 | block | The U commands' table, which <Commands::UserVectorsPointer> points to (a program can point it at its own): U1 to U9, then U:, U; and on, each the word at the byte offset twice the digit less one (the digit is the character's low four bits, so UA is U1 and UI is U9). |
| 1122 | ROM | $D000 | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1123 | OUTRAN | = $50 | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1124 | CTBAD | = $FF | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1125 | VERERR | = $07 | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1126 | RDMODE | = $00 | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1127 | CMDIND | = $1E | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1128 | TALKER | = $80 | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1129 | LISNER | = $01 | DROP | constant | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1130 | ACTJOB | $10A0 | DROP | location | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1131 | ERBLKS | $434A | DROP | location | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
| 1132 | RLINDX | $4376 | DROP | location | D4040 | - | Nothing assembled uses it; named in prose in `Dos4040.Equates.asm` (E9). |
