; retrocore: style=strict
;; Constants and names of the Tool Locator's part in bank $FD.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FD0000

; The machine and its firmware.

;; The event's record of <TLTextMountVolume>, in the zero page that <SaveTextState> keeps.
ScratchKind = $000000

;; The low word of its message: a key's character.
ScratchMessage = $000002

;; The Monitor's cursor column, in page zero.
CursorColumn = $24

;; The Monitor's cursor row, in page zero.
CursorRow = $25

;; The Monitor's mask for text: $FF for normal text, and $3F for inverse.
InverseMask = $0032

;; The Monitor's vector for a key, in the zero page.
KeyInVector = $0038

;; The column of the 80-column firmware's cursor.
CursorColumn80 = $057B

;; The keyboard: bit 7 set for a new key, and its code in the others.
Keyboard = $C000

;; Turns 80STORE off.
Store80Off = $C000

;; Turns 80STORE on.
Store80On = $C001

;; Selects slot 3's built-in firmware.
SlotC3RomOff = $C00A

;; Selects slot 3's card.
SlotC3RomOn = $C00B

;; Shows 40 columns.
Columns80Off = $C00C

;; Shows 80 columns.
Columns80On = $C00D

;; Shows the normal characters.
AlternateCharactersOff = $C00E

;; Shows the alternate characters.
AlternateCharactersOn = $C00F

;; Clears bit 7 of <Keyboard>.
KeyboardStrobe = $C010

;; Bit 7: whether slot 3 has its card's firmware.
Slot3RomState = $C017

;; Bit 7: whether 80STORE is on.
Store80State = $C018

;; Bit 7: whether the display shows text. The mixed mode's state is next.
TextState = $C01A

;; Bit 7: whether page two is on. The state of hi-res is next.
Page2State = $C01C

;; Bit 7: whether the alternate characters are on. The state of 80 columns is next.
AlternateCharactersState = $C01E

;; Inherit: <Apple2gsMonitor:VideoMode>
VideoMode = $C029

;; Shows graphics.
TextOff = $C050

;; Shows text.
TextOn = $C051

;; Turns the mixed mode off.
MixedOff = $C052

;; Turns the mixed mode on.
MixedOn = $C053

;; Selects page one.
Page2Off = $C054

;; Selects page two.
Page2On = $C055

;; Turns hi-res off.
HiResOff = $C056

;; Turns hi-res on.
HiResOn = $C057

;; Inherit: <Apple2gsMonitor:StateRegister>
StateRegister = $C068

;; The Monitor's vector for a character out, in the zero page.
CharacterOutVector = $0036

; The Toolbox and the operating system in RAM.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The same for code that was called with a jsl itself, so that a second return address is on the stack.
ToolDispatcherFromGlue = $E10004

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The cursor's character, and after it a byte of the text firmware's state.
CursorCharacter = $E10135

;; Where a function of a tool set ends that made the system busy: it has the system be not busy again, and goes on as
;; <ToStrip>.
;; In: X = the error or 0, Y = the bytes of the parameters
ToBusyStrip = $E10180

;; Where a function of a tool set ends: it moves the two return addresses over the parameters.
;; In: X = the error or 0, Y = the bytes of the parameters
ToStrip = $E10184

; The numbers of the Toolbox's calls.

;; The number of the Toolbox's call <Apple2gsToolbox:MTStartUp>.
TOOL_MT_START_UP = $0203

;; The number of the Toolbox's call <Apple2gsToolbox:QDStartUp>.
TOOL_QD_START_UP = $0204

;; The number of the Toolbox's call <Apple2gsToolbox:DeskStartUp>.
TOOL_DESK_START_UP = $0205

;; The number of the Toolbox's call <Apple2gsToolbox:EMStartUp>.
TOOL_EM_START_UP = $0206

;; The number of the Toolbox's call SoundStartUp.
TOOL_SOUND_START_UP = $0208

;; The number of the Toolbox's call <Apple2gsToolbox:SANEStartUp>.
TOOL_SANE_START_UP = $020A

;; The number of the Toolbox's call `WindStartUp`.
TOOL_WIND_START_UP = $020E

;; The number of the Toolbox's call `MenuStartUp`.
TOOL_MENU_START_UP = $020F

;; The number of the Toolbox's call `CtlStartUp`.
TOOL_CTL_START_UP = $0210

;; The number of the Toolbox's call QDAuxStartUp.
TOOL_QD_AUX_START_UP = $0212

;; The number of the Toolbox's call PMStartUp.
TOOL_PM_START_UP = $0213

;; The number of the Toolbox's call `LEStartUp`.
TOOL_LE_START_UP = $0214

;; The number of the Toolbox's call `DialogStartUp`.
TOOL_DIALOG_START_UP = $0215

;; The number of the Toolbox's call `ScrapStartUp`.
TOOL_SCRAP_START_UP = $0216

;; The number of the Toolbox's call SFStartUp.
TOOL_SF_START_UP = $0217

;; The number of the Toolbox's call NSStartUp.
TOOL_NS_START_UP = $0219

;; The number of the Toolbox's call SeqStartUp.
TOOL_SEQ_START_UP = $021A

;; The number of the Toolbox's call `FMStartUp`.
TOOL_FM_START_UP = $021B

;; The number of the Toolbox's call ACEStartUp.
TOOL_ACE_START_UP = $021D

;; The number of the Toolbox's call ResourceStartUp.
TOOL_RESOURCE_START_UP = $021E

;; The number of the Toolbox's call MidiStartUp.
TOOL_MIDI_START_UP = $0220

;; The number of the Toolbox's call VDStartUp.
TOOL_VD_START_UP = $0221

;; The number of the Toolbox's call TEStartUp.
TOOL_TE_START_UP = $0222

;; The number of every tool set's shutdown function, without the tool set.
TOOL_SHUT_DOWN = $0300

;; The number of the Toolbox's call SoundShutDown.
TOOL_SOUND_SHUT_DOWN = $0308

;; The number of the Toolbox's call NSShutDown.
TOOL_NS_SHUT_DOWN = $0319

;; The number of the Toolbox's call ResourceShutDown.
TOOL_RESOURCE_SHUT_DOWN = $031E

;; The number of the Toolbox's call ResourceStatus.
TOOL_RESOURCE_STATUS = $061E

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = $0902

;; The number of the Toolbox's call <Apple2gsToolbox:SetInGlobals>.
TOOL_SET_IN_GLOBALS = $090C

;; The number of the Toolbox's call <Apple2gsToolbox:SetOutGlobals>.
TOOL_SET_OUT_GLOBALS = $0A0C

;; The number of the Toolbox's call WaitCursor.
TOOL_WAIT_CURSOR = $0A12

;; The number of the Toolbox's call OpenResourceFile.
TOOL_OPEN_RESOURCE_FILE = $0A1E

;; The number of the Toolbox's call <Apple2gsToolbox:GetWAP>.
TOOL_GET_WAP = $0C01

;; The number of the Toolbox's call <Apple2gsToolbox:GetMouse>.
TOOL_GET_MOUSE = $0C06

;; The number of the Toolbox's call <Apple2gsToolbox:GetInGlobals>.
TOOL_GET_IN_GLOBALS = $0C0C

;; The number of the Toolbox's call <Apple2gsToolbox:SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call <Apple2gsToolbox:GetOutGlobals>.
TOOL_GET_OUT_GLOBALS = $0D0C

;; The number of the Toolbox's call LoadResource.
TOOL_LOAD_RESOURCE = $0E1E

;; The number of the Toolbox's call LoadOneTool.
TOOL_LOAD_ONE_TOOL = $0F01

;; The number of the Toolbox's call <Apple2gsToolbox:WaitMouseUp>.
TOOL_WAIT_MOUSE_UP = $0F06

;; The number of the Toolbox's call <Apple2gsToolbox:SetInputDevice>.
TOOL_SET_INPUT_DEVICE = $0F0C

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The number of the Toolbox's call <Apple2gsToolbox:SetOutputDevice>.
TOOL_SET_OUTPUT_DEVICE = $100C

;; The number of the Toolbox's call <TLTextMountVolume>.
TOOL_TL_TEXT_MOUNT_VOLUME = $1201

;; The number of the Toolbox's call <Apple2gsToolbox:GetInputDevice>.
TOOL_GET_INPUT_DEVICE = $120C

;; The number of the Toolbox's call <SaveTextState>.
TOOL_SAVE_TEXT_STATE = $1301

;; The number of the Toolbox's call <Apple2gsToolbox:GetOutputDevice>.
TOOL_GET_OUTPUT_DEVICE = $130C

;; The number of the Toolbox's call <RestoreTextState>.
TOOL_RESTORE_TEXT_STATE = $1401

;; The number of the Toolbox's call StopInts.
TOOL_STOP_INTS = $141A

;; The number of the Toolbox's call <MessageCenter>.
TOOL_MESSAGE_CENTER = $1501

;; The number of the Toolbox's call <Apple2gsToolbox:InitTextDev>.
TOOL_INIT_TEXT_DEV = $150C

;; The number of the Toolbox's call <Apple2gsToolbox:GetOSEvent>.
TOOL_GET_OS_EVENT = $1606

;; The number of the Toolbox's call `ReleaseResource`.
TOOL_RELEASE_RESOURCE = $171E

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = $1802

;; The number of the Toolbox's call <Apple2gsToolbox:OpenPort>.
TOOL_OPEN_PORT = $1804

;; The number of the Toolbox's call <Apple2gsToolbox:WriteChar>.
TOOL_WRITE_CHAR = $180C

;; The number of the Toolbox's call DetachResource.
TOOL_DETACH_RESOURCE = $181E

;; The number of the Toolbox's call SetHandleSize.
TOOL_SET_HANDLE_SIZE = $1902

;; The number of the Toolbox's call <Apple2gsToolbox:InitPort>.
TOOL_INIT_PORT = $1904

;; The number of the Toolbox's call <Apple2gsToolbox:ClosePort>.
TOOL_CLOSE_PORT = $1A04

;; The number of the Toolbox's call <Apple2gsToolbox:SystemEvent>.
TOOL_SYSTEM_EVENT = $1A05

;; The number of the Toolbox's call <Apple2gsToolbox:SetPort>.
TOOL_SET_PORT = $1B04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPort>.
TOOL_GET_PORT = $1C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPortRect>.
TOOL_SET_PORT_RECT = $1F04

;; The number of the Toolbox's call <Apple2gsToolbox:SetOrigin>.
TOOL_SET_ORIGIN = $2304

;; The number of the Toolbox's call <Apple2gsToolbox:FWEntry>.
TOOL_FW_ENTRY = $2403

;; The number of the Toolbox's call HandToHand.
TOOL_HAND_TO_HAND = $2A02

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenSize>.
TOOL_SET_PEN_SIZE = $2C04

;; The number of the Toolbox's call `RefreshDesktop`.
TOOL_REFRESH_DESKTOP = $390E

;; The number of the Toolbox's call <Apple2gsToolbox:MoveTo>.
TOOL_MOVE_TO = $3A04

;; The number of the Toolbox's call <Apple2gsToolbox:InsetRect>.
TOOL_INSET_RECT = $4C04

;; The number of the Toolbox's call <Apple2gsToolbox:PtInRect>.
TOOL_PT_IN_RECT = $4F04

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRect>.
TOOL_FRAME_RECT = $5304

;; The number of the Toolbox's call <Apple2gsToolbox:EraseRect>.
TOOL_ERASE_RECT = $5504

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRRect>.
TOOL_FRAME_R_RECT = $5D04

;; The number of the Toolbox's call <Apple2gsToolbox:PaintRRect>.
TOOL_PAINT_R_RECT = $5E04

;; The number of the Toolbox's call <Apple2gsToolbox:EraseRRect>.
TOOL_ERASE_R_RECT = $5F04

;; The number of the Toolbox's call <Apple2gsToolbox:PaintPixels>.
TOOL_PAINT_PIXELS = $7F04

;; The number of the Toolbox's call <Apple2gsToolbox:GlobalToLocal>.
TOOL_GLOBAL_TO_LOCAL = $8504

;; The number of the Toolbox's call <Apple2gsToolbox:HideCursor>.
TOOL_HIDE_CURSOR = $9004

;; The number of the Toolbox's call <Apple2gsToolbox:ShowCursor>.
TOOL_SHOW_CURSOR = $9104

;; The number of the Toolbox's call <Apple2gsToolbox:SetForeColor>.
TOOL_SET_FORE_COLOR = $A004

;; The number of the Toolbox's call <Apple2gsToolbox:SetBackColor>.
TOOL_SET_BACK_COLOR = $A204

;; The number of the Toolbox's call <Apple2gsToolbox:DrawString>.
TOOL_DRAW_STRING = $A504

;; The number of the Toolbox's call <Apple2gsToolbox:StringWidth>.
TOOL_STRING_WIDTH = $A904

; Values.

;; The attribute of a block that can't be moved.
ATTRIBUTE_FIXED = %0100000000000000

;; Inherit: <Apple2gsMemory:ATTRIBUTE_LOCKED>
ATTRIBUTE_LOCKED = %1000000000000000

;; Inherit: <Apple2gsMemory:ATTRIBUTE_NO_SPECIAL>
ATTRIBUTE_NO_SPECIAL = %0000000000001000

;; The bank of the auxiliary memory.
AUXILIARY_BANK = $010000

;; The Monitor's routine that has the cursor's row take effect, for <Apple2gsToolbox:FWEntry>.
BASE_ROW_ENTRY = $FC22

;; The routine of a control that is a button.
CONTROL_BUTTON = $80000000

;; The bits of a control's second flags: its routine is one of the Control Manager's, and its text is at an address.
CONTROL_BY_POINTER = $1000

;; The routine of a check box.
CONTROL_CHECK_BOX = $82000000

;; The routine of a line to edit.
CONTROL_LINE = $83000000

;; The routine of a list.
CONTROL_LIST = $89000000

;; The routine of a text.
CONTROL_TEXT = $81000000

;; The error for a start-stop record's type that isn't one.
ERROR_BAD_START_RECORD = $0103

;; The error for a tool that can't be loaded.
ERROR_CANNOT_LOAD_TOOL = $0104

;; The error when no number is left for a message.
ERROR_MESSAGES_FULL = $0112

;; The error for a message's name of more than 64 characters.
ERROR_MESSAGE_NAME_TOO_LONG = $0113

;; The error for a message that isn't there.
ERROR_MESSAGE_NOT_FOUND = $0111

;; The error for a resource that isn't in the ROM either.
ERROR_NO_ROM_RESOURCE = $0310

;; The event for a key that repeats.
EVENT_AUTO_KEY = 5

;; The event for the desk accessories' menu.
EVENT_DESK_ACCESSORY = 10

;; The event for a key.
EVENT_KEY_DOWN = 3

;; The resource ID of <FontWindow320>.
FONT_WINDOW_320 = $0FFF1B01

;; The resource ID of <FontWindow640>.
FONT_WINDOW_640 = $0FFF1B02

;; GS/OS's call GetName, for the running program's file name.
GET_NAME = $2027

;; GS/OS's call GetSysPrefs.
GET_SYS_PREFS = $200F

;; The place in a handle's record of the block's address.
HANDLE_ADDRESS = 0

;; The place of the block's attributes, with <ATTRIBUTE_LOCKED>.
HANDLE_ATTRIBUTES = 4

;; The Escape key.
KEY_ESCAPE = 27

;; Return.
KEY_RETURN = $0D

;; The low word of its ID, with the table's number in the low byte.
KEY_TABLE_ID = $0600

;; The high word of the resource ID of a keystroke translation table.
KEY_TABLE_ID_HIGH = $0FFF

;; The number of the standard table, with the Macintosh's characters.
KEY_TABLE_STANDARD = $FF

;; The resource type of a keystroke translation table.
KEY_TABLE_TYPE = $8021

;; The owner of the Tool Locator's memory.
LOCATOR_OWNER = $9000

;; The action of <MessageCenter> that keeps a message.
MESSAGE_ADD = 1

;; The place of a message's data in its block.
MESSAGE_DATA = 6

;; The type of the message with the desktop's pattern.
MESSAGE_DESKTOP = 2

;; The place of the pattern in the desktop's message, 32 bytes.
MESSAGE_DESKTOP_PATTERN = 8

;; The size of the desktop's message with a whole pattern.
MESSAGE_DESKTOP_SIZE = $28

;; The first number for a message with a name.
MESSAGE_FIRST_NAMED = $8000

;; The place of its number: a type for a program's own, and $8000 and up for one with a name.
MESSAGE_ID = 4

;; The place of its name, for a message with one.
MESSAGE_NAME = 8

;; One more than the length that a message's name may have.
MESSAGE_NAME_LIMIT = $41

;; The place in a message of the handle of the next one, or 0.
MESSAGE_NEXT = 0

;; The owner of the messages' memory: the Tool Locator, with 1 for these.
MESSAGE_OWNER = $9001

;; The system's tool set whose work area is the handle of the first message, for <Apple2gsToolbox:SetWAP> and
;; <Apple2gsToolbox:GetWAP>: the Memory Manager.
MESSAGE_TOOL_SET = 2

;; The MIDI Tool Set's number.
MIDI_TOOLS = 32

;; The line of the buttons' texts.
MOUNT_BUTTON_TEXT_LINE = 53

;; The width of a button.
MOUNT_BUTTON_WIDTH = $73

;; The events that the dialog wants: the mouse's button, keys, and the Apple menu's of the desk accessories.
MOUNT_EVENTS = $042E

;; The bytes for the variables of <TLMountVolume>.
MOUNT_FRAME = $50

;; The height of the dialog.
MOUNT_HEIGHT = $41

;; The bytes of the block for the image with 320 pixels a line, which has some to spare.
MOUNT_IMAGE_SIZE_320 = $2490

;; The bytes of the image with 640 pixels a line.
MOUNT_IMAGE_SIZE_640 = $12CA

;; The bytes of the parameters of <TLMountVolume>.
MOUNT_PARAMETERS = 20

;; The bytes for the dialog's own port.
MOUNT_PORT_SIZE = $B4

;; The bytes of a line of the image under the dialog, with 320 pixels a line.
MOUNT_ROW_SIZE_320 = $8E

;; The bytes of a line of the image with 640 pixels a line.
MOUNT_ROW_SIZE_640 = $4A

;; The lines of the text dialog between its top and its bottom, less one.
MOUNT_TEXT_LINES = 9

;; The bytes of the parameters of <TLTextMountVolume>.
MOUNT_TEXT_PARAMETERS = 16

;; The last column of the text screen.
MOUNT_TEXT_RIGHT = 39

;; The width of the dialog.
MOUNT_WIDTH = $0118

;; The Note Sequencer's number.
NOTE_SEQUENCER = 26

;; The Note Synthesizer's number.
NOTE_SYNTHESIZER = 25

;; The bit of a port's screen control byte for 640 pixels a line.
PORT_IMAGE_640 = $80

;; The system's preferences with which it shows a dialog for a disk that it needs.
PREFS_ASK_FOR_DISK = $C000

;; The bytes for the program's name.
PROGRAM_NAME_SIZE = $0400

;; A block that is locked and fixed.
RESOURCE_OWNER_ATTRIBUTES = $C000

;; The bytes of an entry of <RomResources>.
ROM_RESOURCE_SIZE = 10

;; The bank of the super high-resolution screen.
SCREEN_BANK = $E1

;; The first of the bytes of the text page that don't show, which the slots' firmware uses.
SCREEN_HOLES = $0478

;; The lines of the screen.
SCREEN_LINES = 200

;; The bytes of a line of the screen.
SCREEN_ROW_BYTES = 160

;; The bytes of the screen: its image, its control bytes and its color tables.
SCREEN_SIZE = $8000

;; The bit of the Note Sequencer's mode for MIDI.
SEQUENCER_MIDI_MODE = $8000

;; GS/OS's call SetSysPrefs, with its parameters on the stack.
SET_SYS_PREFS = $200C

;; The bank of that memory's auxiliary half.
SLOW_AUXILIARY_BANK = $E10000

;; The bank whose memory is the video's.
SLOW_BANK = $E00000

;; The Sound Tool Set's number.
SOUND = 8

;; The bit for the MIDI Tool Set.
START_HAS_MIDI = 8

;; The bit for the Note Synthesizer.
START_HAS_NOTE_SYNTHESIZER = 2

;; The bit for the Note Sequencer.
START_HAS_SEQUENCER = 4

;; The bit of `ToolsSeen` for the Sound Tool Set.
START_HAS_SOUND = 1

;; The place of the handle of the tools' direct pages, which <StartUpTools> sets.
START_PAGES = 6

;; The attributes of the tools' direct pages: locked, fixed, from the start of a page and in the given bank.
START_PAGES_ATTRIBUTES = $C005

;; The bytes of the parameters of <StartUpTools>.
START_PARAMETERS = 8

;; The resource type of a start-stop record.
START_RECORD_TYPE = $8013

;; The place of the number of the program's resource file, which <StartUpTools> sets.
START_RESOURCE_FILE = 4

;; The bytes for the variables of <StartUpTools> and <ShutDownTools>.
START_TOOLS_FRAME = $20

;; The place of the count of the tools.
START_TOOL_COUNT = $0A

;; One more than the highest number of a tool that <StartUpTools> knows.
START_TOOL_LIMIT = 35

;; The place in a start-stop record of QuickDraw II's video mode.
START_VIDEO_MODE = 2

;; The bytes of the parameters of <ShutDownTools>.
STOP_PARAMETERS = 6

;; Text page one.
TEXT_PAGE = $0400

;; The bytes of a text page.
TEXT_PAGE_SIZE = $0400

;; The place of the text page of bank $01.
TEXT_STATE_AUXILIARY = $0520

;; The place of <AlternateCharactersState>, and of the 80-column state after it.
TEXT_STATE_CHARACTERS = 7

;; The place of the 80-column state.
TEXT_STATE_COLUMNS_80 = 8

;; The place of <CursorCharacter>.
TEXT_STATE_CURSOR = 9

;; The place of the state of the high resolution.
TEXT_STATE_HIRES = 6

;; The place of the text input device: its slot or its driver's address, and then its type.
TEXT_STATE_INPUT = $16

;; The place of the input's two masks.
TEXT_STATE_INPUT_MASKS = $1C

;; The place of the text page of bank $00.
TEXT_STATE_MAIN = $0120

;; The place of the mixed state.
TEXT_STATE_MIXED = 4

;; The place of the text output device: its slot or its driver's address, and then its type.
TEXT_STATE_OUTPUT = $0C

;; The place of the output's two masks.
TEXT_STATE_OUTPUT_MASKS = $12

;; The place of <Page2State>, and of the state of the high resolution after it.
TEXT_STATE_PAGE_2 = 5

;; The place of <StateRegister>.
TEXT_STATE_REGISTER = 0

;; The place of the text page of bank $E0.
TEXT_STATE_SCREEN = $0920

;; The place of the text page of bank $E1.
TEXT_STATE_SCREEN_AUXILIARY = $0D20

;; The bytes of what <SaveTextState> keeps.
TEXT_STATE_SIZE = $1120

;; The place of <Slot3RomState>.
TEXT_STATE_SLOT_3 = $0B

;; The place of <Store80State>.
TEXT_STATE_STORE_80 = 1

;; The place of <TextState>, and of the mixed state after it.
TEXT_STATE_TEXT = 3

;; The place of <VideoMode>.
TEXT_STATE_VIDEO = 2

;; The place of the zero page.
TEXT_STATE_ZERO_PAGE = $20

;; The bits of <VideoMode> that <RestoreTextState> sets again, if they were on: the Super Hi-Res screen, and its
;; memory as one block.
VIDEO_RESTORED = $C0

;; The bit of <VideoMode> for super hi-res.
VIDEO_SUPER_HI_RES = %10000000

;; The bytes of a window's template.
WINDOW_TEMPLATE_SIZE = 80

;; The resource type of a window's template.
WINDOW_TEMPLATE_TYPE = $800E

;; The bytes of the zero page.
ZERO_PAGE_SIZE = $0100
