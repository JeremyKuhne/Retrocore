; retrocore: style=strict

;; The channels that this ROM makes, after those of the Spectrum's ROM. IX has the address of the one at work.

;; What all channels have. The first two addresses are those that the Spectrum's ROM calls, <Entry08> in all of them.
.struct Channel
    OUTPUT .word        ;; <Entry08>
    INPUT .word         ;; <Entry08>
    LETTER .byte        ;; `M`, `N`, `T` or in the second version `B`, and <TEMPORARY>
    OWN_OUTPUT .word    ;; the routine of this ROM that takes a character
    OWN_INPUT .word     ;; the routine of this ROM that gives a character
    LENGTH .word        ;; the bytes of the channel
.endstruct

;; The bytes of a channel of the serial port, which is a <Channel> and no more.
SERIAL_CHANNEL_SIZE = 11

;; A channel of a Microdrive, with a file. It has a sector's two blocks as they are on the tape, from
;; <MicrodriveChannel::HEADER_PREAMBLE> on and from <MicrodriveChannel::RECORD_PREAMBLE> on.
.struct MicrodriveChannel
    OUTPUT .word                ;; <Entry08>
    INPUT .word                 ;; <Entry08>
    LETTER .byte                ;; `M`, and <TEMPORARY>
    OWN_OUTPUT .word            ;; <WriteMicrodrive>
    OWN_INPUT .word             ;; <ReadMicrodrive>
    LENGTH .word                ;; the bytes of the channel
    ;; the next byte's place in the data
    ;; Also: CHBYTE (SPECMD)
    POSITION .word
    ;; the number of the record, from 0; the hook codes and CAT keep other numbers here
    ;; Also: CHREC (SPECMD)
    RECORD .byte
    ;; the file's name, with spaces after it
    ;; Also: CHNAME (SPECMD)
    NAME .res FILE_NAME_LENGTH
    ;; <FOR_WRITING>
    ;; Also: CHFLAG (SPECMD)
    FLAGS .byte
    ;; the drive, from 1
    ;; Also: CHDRIV (SPECMD)
    DRIVE .byte
    ;; the address of the drive's map
    ;; Also: CHMAP (SPECMD)
    MAP .word
    HEADER_PREAMBLE .res PREAMBLE_SIZE
    ;; <IS_HEADER>
    ;; Also: HDFLAG (SPECMD)
    HEADER_FLAG .byte
    ;; the sector's number
    ;; Also: HDNUMB (SPECMD)
    SECTOR .byte
    UNUSED .word                ;; nothing uses it
    ;; the cartridge's name
    ;; Also: HDNAME (SPECMD)
    CARTRIDGE .res FILE_NAME_LENGTH
    ;; the checksum of the 14 bytes before it
    ;; Also: HDCHK (SPECMD)
    HEADER_CHECKSUM .byte
    RECORD_PREAMBLE .res PREAMBLE_SIZE
    ;; <LAST_RECORD> and <SAVED_FILE>
    ;; Also: RECFLG (SPECMD)
    RECORD_FLAG .byte
    ;; the number of the record in its file, from 0
    ;; Also: RECNUM (SPECMD)
    RECORD_NUMBER .byte
    ;; the bytes of data in the record. 0 in one that isn't the last is for a free sector
    ;; Also: RECLEN (SPECMD)
    RECORD_LENGTH .word
    ;; the name of the file
    ;; Also: RECNAM (SPECMD)
    RECORD_NAME .res FILE_NAME_LENGTH
    ;; the checksum of the 14 bytes before it
    ;; Also: DESCHK (SPECMD)
    DESCRIPTOR_CHECKSUM .byte
    DATA .res RECORD_SIZE       ;; the data
    ;; the checksum of the data
    ;; Also: DCHK (SPECMD)
    DATA_CHECKSUM .byte
.endstruct

;; The bytes of a <MicrodriveChannel>.
MICRODRIVE_CHANNEL_SIZE = $253

;; Bit 0 of `FLAGS`. The file is open for writing, not for reading.
FOR_WRITING = 0
;; Bit 0 of `HEADER_FLAG`, and of `RECORD_FLAG`, where it is 0. The block is a sector's header, not its record.
IS_HEADER = 0
;; Bit 1 of `RECORD_FLAG`. The record is the last of its file.
LAST_RECORD = 1
;; Bit 2 of `RECORD_FLAG`. SAVE has made the file, not PRINT.
SAVED_FILE = 2

;; A channel of the network, to one station. A packet's first 8 bytes are sent as they are here, from
;; <NetworkChannel::STATION> on.
.struct NetworkChannel
    OUTPUT .word                ;; <Entry08>
    INPUT .word                 ;; <Entry08>
    LETTER .byte                ;; `N`, and <TEMPORARY>
    OWN_OUTPUT .word            ;; <WriteNetwork>
    OWN_INPUT .word             ;; <ReadNetwork>
    LENGTH .word                ;; the bytes of the channel
    ;; the other station, or 0 for all
    ;; Also: NCIRIS (SPECMD)
    STATION .byte
    ;; this station
    ;; Also: NCSELF (SPECMD)
    OWN_STATION .byte
    ;; the number of the packet, from 0
    ;; Also: NCNUMB (SPECMD)
    BLOCK .word
    ;; 1 for the last packet, and 0 for the others
    ;; Also: NCTYPE (SPECMD)
    KIND .byte
    ;; the bytes of data to send, or 0
    ;; Also: NCOBL (SPECMD)
    OUTPUT_LENGTH .byte
    ;; the checksum of the data
    ;; Also: NCDCS (SPECMD)
    DATA_CHECKSUM .byte
    ;; the checksum of the 7 bytes before it
    ;; Also: NCHCS (SPECMD)
    HEADER_CHECKSUM .byte
    ;; the place of the next byte that is read
    ;; Also: NCCUR (SPECMD)
    POSITION .byte
    ;; the bytes of data that have come, or 0
    ;; Also: NCIBL (SPECMD)
    INPUT_LENGTH .byte
    DATA .res 255               ;; the data
.endstruct

;; The bytes of a <NetworkChannel>.
NETWORK_CHANNEL_SIZE = $114
