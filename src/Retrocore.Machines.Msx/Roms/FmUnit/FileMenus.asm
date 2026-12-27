; retrocore: style=strict

;; The menus of the file screen and its messages.

;; The <FileMenu> structures, in the order of <FileMenuKind>.
FileMenus:
    .byte 32, 8, FileMenuKind::DEVICE, 2, $FF, $FF, FileMenuKind::OPERATION, $FF
    .word DeviceTitle, DrawChoice, DeviceBox
    .byte 32, 16, FileMenuKind::OPERATION, 4, $FF, FileMenuKind::DEVICE, FileMenuKind::NAME, $FF
    .word OperationTitle, DrawChoice, OperationBox
    .byte 68, 24, FileMenuKind::NAME, 0, $FF, FileMenuKind::OPERATION, FileMenuKind::DIRECTORY, $FF
    .word NameTitle, DrawEmptyName, NameMenuBox
    .byte 32, 56, FileMenuKind::DIRECTORY, 0, $FF, FileMenuKind::DIRECTORY, FileMenuKind::DIRECTORY, $FF
    .word $FFFF, $FFFF, DirectoryBox

;; Draws the choice of the device or the operation in its line.
.proc DrawChoice
    LD DE,[ChoiceText]
    JP DrawRow
.endproc

;; Clears the name and draws it in its line.
.proc DrawEmptyName
    XOR A
    LD [FileChoices+2],A
    LD HL,TypedName
    LD B,8
    NextCharacter:
    LD [HL],' '
    INC HL
    DJNZ NextCharacter
    LD HL,TypedName
    LD B,12
    LD C,8
    LD D,96
    LD A,$F4
    JP DrawRowText
.endproc

;; The line of the menu of the devices.
DeviceTitle:
    RowText $F0, $18, "DEVICE"
    RowColor 4, $58, 0, $BF, 7
    RowEnd

;; The line of the choice of a cassette.
CassetteText:
    RowText $F0, $60, "Cassette"
    RowEnd

;; The line of the choice of the data cartridge.
CartridgeText:
    RowText $F0, $60, "Cartridge"
    RowEnd

;; The line of the choice of a disk.
DiskText:
    RowText $F0, $60, "Disk"
    RowEnd

;; The line of the menu of the operations.
OperationTitle:
    RowText $F0, $18, "OPERATION"
    RowColor 4, $58, 0, $BF, 7
    RowEnd

;; The line of the choice to load voices.
LoadVoicesText:
    RowText $F0, $60, "Load voice data"
    RowEnd

;; The line of the choice to load tracks.
LoadText:
    RowText $F0, $60, "Load"
    RowLink EventDataText

;; The line of the choice to save them.
SaveText:
    RowText $F0, $60, "Save"

;; The end of the last two.
EventDataText:
    RowText $F0, $78, " event data"
    RowEnd

;; The line of the choice to delete a file.
KillText:
    RowText $F0, $60, "Kill a file"
    RowEnd

;; The line of the choice to show a disk's files.
FilesText:
    RowText $F0, $60, "Files"
    RowEnd

;; The line of the name.
NameTitle:
    RowText $F0, $18, "FILE NAME"
    RowColor 4, $58, 0, $BF, 7
    RowEnd

;; The upper part of the box for the messages.
MessageBoxTop:
    RowColor 4, $10, 4, $C7, 7
    RowEnd

;; Its lower part.
MessageBoxBottom:
    RowColor 4, $10, 0, $C7, 4
    RowEnd

;; A line of the directory without names: the edges of its two columns.
DirectoryLine:
    RowColor 4, 0, 0, $D7, 7
    .byte RowDrawing::TEXT, $50, $0F, 1, 2
    .byte RowDrawing::TEXT, $50, $60, 1, 2
    .byte RowDrawing::TEXT, $50, $77, 1, 2
    .byte RowDrawing::TEXT, $50, $C8, 1, 2
    RowEnd

;; The box of the device's choice.
DeviceBox:
    ScreenColor $F4, $70, 8, $D7, $0F

;; The box of the operation's.
OperationBox:
    ScreenColor $F4, $70, $10, $D7, $17

;; The box of the name.
NameMenuBox:
    ScreenColor $F4, $70, $18, $D7, $1F

;; The box of a name in the directory. <SetDirectoryBox> puts it in its place.
DirectoryBox:
    ScreenColor $F4, $90, $30, $D8, $36

;; The clear box of the name while the pointer is in it or in the directory.
LitNameBox:
    ScreenClear $1B, $70, $18, $D7, $1F

;; The clear box of the name otherwise.
ClearNameBox:
    ScreenClear $F4, $70, $18, $D7, $1F

;; Clears the directory's two columns.
ClearDirectoryBoxes:
    ScreenClear $F4, $28, $30, $77, $7E
    ScreenClear $F4, $90, $30, $DF, $7E
    ScreenEnd

;; Clears the message.
ClearMessageBox:
    ScreenClear 4, $28, $24, $DF, $2C

;; The messages for each <FileMessage>.
FileMessages:
    .word CompleteMessage, WriteProtectMessage, NotReadyMessage, ErrorMessage
    .word DiskFullMessage, NoDeviceMessage, NotFoundMessage, BadNameMessage
    .word TooBigMessage, NoMessage, BadTypeMessage

;; Each message is one operation of <Drawing>.
CompleteMessage:
    ScreenSmallText $F0, $30, $25, "Complete !"

;; The message of <FileMessage::WRITE_PROTECT>.
WriteProtectMessage:
    ScreenSmallText $F0, $30, $25, "Write protect"

;; The message of <FileMessage::NOT_READY>.
NotReadyMessage:
    ScreenSmallText $F0, $30, $25, "FD not ready"

;; The message of <FileMessage::IO_ERROR>.
ErrorMessage:
    ScreenSmallText $F0, $30, $25, "I/O error"

;; The message of <FileMessage::DISK_FULL>.
DiskFullMessage:
    ScreenSmallText $F0, $30, $25, "Disk full"

;; The message of <FileMessage::NO_DEVICE>.
NoDeviceMessage:
    ScreenSmallText $F0, $30, $25, "Device not ready"

;; The message of <FileMessage::NOT_FOUND>.
NotFoundMessage:
    ScreenSmallText $F0, $30, $25, "File not found"

;; The message of <FileMessage::BAD_NAME>.
BadNameMessage:
    ScreenSmallText $F0, $30, $25, "Bad file name"

;; The message of <FileMessage::TOO_BIG>.
TooBigMessage:
    ScreenSmallText $F0, $30, $25, "Size too big"

;; The message of <FileMessage::NOTHING>.
NoMessage:
    ScreenEnd

;; The message of <FileMessage::BAD_TYPE>.
BadTypeMessage:
    ScreenSmallText $F0, $30, $25, "Type mismatch"

;; The message for a file on a cassette that has another name. <ShowSkipped> puts the name in.
SkipMessage:
    ScreenSmallText $F0, $30, $25, "skip [         ]"

;; The extension of a file of voices.
UserVoiceExtension:
    .byte "VOG"

;; The extension of a file of tracks.
TrackExtension:
    .byte "EVG"

;; The name of every file of tracks on a cassette, with an extension of three spaces, for the request.
TapeTrackName:
    .byte "EVENTG     "
