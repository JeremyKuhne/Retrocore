; retrocore: style=strict

;; The interface's system variables, from $5CB6 to $5CEF, in the order of their addresses, after BASIC's own, and before
;; them the two of a `t` channel's lines.
;; <InsertVariables> makes them when they are first needed, and all that is above moves up.

;; The column of a `t` channel's next character. The Spectrum's ROM has <NmiRoutine> here, only for an NMI, which
;; nothing in a Spectrum makes. The first version of this ROM doesn't have the column and the width.
SerialColumn = $5CB0
;; The columns of a `t` channel's line, 80 at the start.
SerialWidth = $5CB1

;; Flags of this ROM, from <HAS_STATEMENT> to <VERIFYING>.
InterfaceFlags = $5CB6
;; Bit 0 of <InterfaceFlags>. A statement that had an error has been looked at here.
HAS_STATEMENT = 0
;; Bit 1 of <InterfaceFlags>. The system variables have just been made, or a program that starts itself is loading:
;; BREAK then starts the computer again.
JUST_CREATED = 1
;; Bit 1 of <InterfaceFlags>, while channels are closed. What they still have isn't sent.
DISCARD = 1
;; Bit 2 of <InterfaceFlags>. The program has its own routine for errors, by <ErrorStack>.
TAKES_ERRORS = 2
;; Bit 3 of <InterfaceFlags>. The statement uses the network.
USES_NETWORK = 3
;; Bit 4 of <InterfaceFlags>. The statement is LOAD, or MOVE, which has the end of the input as no error.
LOADING = 4
;; Bit 5 of <InterfaceFlags>. The statement is SAVE.
SAVING = 5
;; Bit 6 of <InterfaceFlags>. The statement is MERGE.
MERGING = 6
;; Bit 7 of <InterfaceFlags>. The statement is VERIFY.
VERIFYING = 7

;; Where a statement goes that neither ROM knows. A program puts its own routine here to add statements.
;; Also: VECTOR (SPECMD)
UnknownStatement = $5CB7

;; The routine that calls the Spectrum's ROM: `LD HL`, <CallHl>, `CALL`, <CallAddress>, `LD [CallHl],HL` and `RET`.
;; Also: SBRT (SPECMD)
MainRomCall = $5CB9
;; HL for the routine of the Spectrum's ROM, and from it.
CallHl = $5CBA
;; The address of the routine in the Spectrum's ROM.
CallAddress = $5CBD

;; The length of a bit on the serial port, in steps of 26 clocks.
;; Also: BAUD (SPECMD)
Baud = $5CC3

;; This station's number on the network.
;; Also: NTSTAT (SPECMD)
OwnStation = $5CC5

;; The border's color while the serial port or the network works.
;; Also: IOBORD (SPECMD)
TransferBorder = $5CC6

;; 1 while <SerialByte> has a byte that nothing has read.
;; Also: SER_FL (SPECMD)
SerialWaiting = $5CC7
;; The byte that came after the one that was asked for.
SerialByte = $5CC8

;; How many sectors to look at.
;; Also: SECTOR (SPECMD)
SectorCount = $5CC9
;; The high byte of <SectorCount>. In the second version it is often a count of its own, up to that in the low byte.
SectorsSeen = $5CCA
;; The return address, while a drive's map goes to the stack or comes from it.
SavedReturn = $5CC9

;; <TextPointer>, while the statement's syntax is checked again.
;; Also: CHADD (SPECMD)
StatementText = $5CCB

;; The network's answer to a packet, 1.
;; Also: NTRESP (SPECMD)
NetworkResponse = $5CCD

;; The station that the packet that comes is for. From here on are the packet's first 8 bytes.
;; Also: NTDEST (SPECMD)
PacketStation = $5CCE
;; The station that sent the packet.
;; Also: NTSRCE (SPECMD)
PacketSender = $5CCF
;; The packet's number.
;; Also: NTNUMB (SPECMD)
PacketBlock = $5CD0
;; 1 for the last packet.
;; Also: NTTYPE (SPECMD)
PacketKind = $5CD2
;; The bytes of the packet's data.
;; Also: NTLEN (SPECMD)
PacketLength = $5CD3
;; The checksum of the packet's data.
;; Also: NTDCS (SPECMD)
PacketDataChecksum = $5CD4
;; The checksum of the 7 bytes before it.
;; Also: NTHCS (SPECMD)
PacketHeaderChecksum = $5CD5

;; The statement's operands: a drive, a station or a baud rate, or `$FFFF` for none.
;; Also: D_STR1 (SPECMD)
Drive = $5CD6
;; The stream, or `$FF`.
;; Also: S_STR1 (SPECMD)
Stream = $5CD8
;; The channel's letter, as a capital, or `$FF`.
Device = $5CD9
;; The bytes of the name, or `$FFFF`.
;; Also: N_STR1 (SPECMD)
NameLength = $5CDA
;; The address of the name.
NameStart = $5CDC

;; The operands after TO in MOVE.
Drive2 = $5CDE
;; The stream after TO.
Stream2 = $5CE0
;; The channel's letter after TO.
Device2 = $5CE1
;; The bytes of the name after TO.
NameLength2 = $5CE2
;; The address of the name after TO.
NameStart2 = $5CE4

;; The channel of a side of MOVE.
MoveChannel = $5CDA
;; The channel of the other side of MOVE.
MoveChannel2 = $5CE2

;; What the statement wants of the file, for LOAD, VERIFY and MERGE: a <TapeType>.
WantedType = $5CDE
;; The bytes that the statement gives a place for.
WantedLength = $5CDF
;; The address that the statement gives.
WantedStart = $5CE1
;; The address to load to or save from, once a channel has been made, which may have moved it.
MovedStart = $5CE4

;; The first <FILE_HEADER_SIZE> bytes of a saved file: a <TapeType>.
FileType = $5CE6
;; The bytes of the file, without these.
FileLength = $5CE7
;; How many records are still to load, in the place of <FileLength>.
RecordsToLoad = $5CE7
;; The address that the file is from.
FileStart = $5CE9
;; The bytes of a program without its variables. For an array, the first of these is its name.
ProgramLength = $5CEB
;; The line where a program starts.
AutoStartLine = $5CED
;; The routine that <HookCode::CALL_SHADOW_ROM> calls.
HookAddress = $5CED

;; How many copies SAVE makes.
;; Also: COPIES (SPECMD)
Copies = $5CEF
