; retrocore: style=strict
;; Macintosh SE ROM: the resources' map ($41AF1C-$41B119)
;;
;; The ROM has resources, as a file does: drivers, definition procedures, packages, cursors, fonts and the
;; keys' codes.
;; <InitResourcesRoutine> copies this map (<ResourceMap>) to memory, and makes each resource's handle. The resources
;; follow it, each after the 8 bytes that a block of the heap has before its data (<RomBlock>), so that a handle can
;; lead to the ROM itself.

;; The first byte of a <HeapBlock> in the ROM: both <NONRELOCATABLE> and <RELOCATABLE>, which no block in memory has.
ROM_BLOCK = NONRELOCATABLE | RELOCATABLE

;; Where the first resource's master pointer is in the zone of the ROM's map.
FIRST_ROM_MASTER = $54

;; The attributes of the ROM's resources: they are in the system heap, locked, and can't be changed.
ROM_ENTRY = 1 << ENTRY_IN_SYSTEM_BIT | 1 << ENTRY_LOCKED_BIT | 1 << ENTRY_PROTECTED_BIT

;; What <ResourceEntry::NAME> has for no name.
NO_ROM_NAME = $FFFF

;; The <HeapBlock> before a resource's data in the ROM. <TakeFromRom> finds the resource's handle by it.
;; Parameters:
;;   place = the resource's place in the map, from 0
;;   data = its data
;;   next = the next resource's data
.macro RomBlock place, data, next
    .byte ROM_BLOCK, (next - data) >> 16
    .dbyt (next - data) & $FFFF
    Long FIRST_ROM_MASTER + (place) * 4
.endmacro

;; A <ResourceType> in the map.
;; Parameters:
;;   count = how many resources of it there are
;;   entries = the first one's <MapEntry>
.macro MapType count, entries
    .dbyt count - 1, entries - RomMapTypes
.endmacro

;; A <ResourceEntry> in the map, whose handle is made in memory.
;; Parameters:
;;   number = the resource's number
;;   name = where its name is in <RomMapNames>, or <NO_ROM_NAME>
;;   data = its data
.macro MapEntry number, name, data
    .dbyt number, name
    Long ROM_ENTRY << 24 | (data - RomStart)
    Long 0
.endmacro

;; What the ROM's drivers have in <DriverHeader::FLAGS>: they stay locked, and take the calls that these say.
.enum RomDriver
    READS = 1 << (8 + Takes::READ_BIT)
    WRITES = 1 << (8 + Takes::WRITE_BIT)
    CONTROLS = 1 << (8 + Takes::CONTROL_BIT)
    ANSWERS = 1 << (8 + Takes::STATUS_BIT)
    GOODBYE = 1 << (8 + Takes::GOODBYE_BIT)
    LOCKED = 1 << (8 + STAYS_LOCKED_BIT)
.endenum

;; The start of a driver's <DriverHeader>, up to its name. None of them asks for time or has a menu.
;; Parameters:
;;   driver = the header's start
;;   flags = what it takes, of <RomDriver>
;;   open = the routine that opens the driver
;;   prime = the one that reads and writes
;;   control = the one for control calls
;;   status = the one for status calls
;;   close = the one that closes it
.macro DriverStart driver, flags, open, prime, control, status, close
    .dbyt RomDriver::LOCKED | (flags), 0, 0, 0
    .dbyt open - driver, prime - driver, control - driver, status - driver, close - driver
.endmacro

;; The ROM's <RomResources>, and their map.
RomResourceList:
    .dbyt 28, RomMapEnd - RomMap

;; The map, a <ResourceMap>. What it has before <ResourceMap::ATTRIBUTES> is left from the file that it was made in.
RomMap:
    Long $0100
    Long $021B1D
    Long $021A1D
    Long RomMapEnd - RomMap
    Long 0
    .dbyt 2
    .byte 1 << MAP_READ_ONLY_BIT, 0
    .dbyt RomMapTypes - RomMap, RomMapNames - RomMap

;; The types of the ROM's resources.
RomMapTypes:
    .dbyt 13 - 1
    .byte "PACK"
    MapType 3, MapPackages
    .byte "tcsl"
    MapType 1, MapMakersShow
    .byte "bbmc"
    MapType 1, MapMakersPictures
    .byte "SERD"
    MapType 1, MapSerialDrivers
    .byte "DRVR"
    MapType 5, MapDrivers
    .byte "CDEF"
    MapType 2, MapControls
    .byte "KCHR"
    MapType 1, MapKeyCharacters
    .byte "KMAP"
    MapType 1, MapKeyCodes
    .byte "MBDF"
    MapType 1, MapMenuBars
    .byte "MDEF"
    MapType 1, MapMenus
    .byte "WDEF"
    MapType 2, MapWindows
    .byte "CURS"
    MapType 4, MapCursors
    .byte "FONT"
    MapType 5, MapFonts

;; The entries of the packages.
MapPackages:
    MapEntry 5, NO_ROM_NAME, ElementaryPackage
    MapEntry 4, NO_ROM_NAME, FloatingPointPackage
    MapEntry 7, NO_ROM_NAME, DecimalPackage

;; The entry of the program that shows the makers' pictures.
MapMakersShow:
    MapEntry 0, NO_ROM_NAME, MakersShow

;; The entry of the makers' pictures.
MapMakersPictures:
    MapEntry 0, NO_ROM_NAME, MakersPictures

;; The entry of the drivers for the serial ports.
MapSerialDrivers:
    MapEntry 0, NO_ROM_NAME, SerialDrivers

;; The entries of the drivers.
MapDrivers:
    MapEntry 10, AtpName - RomMapNames, AtpDriver
    MapEntry 9, MppName - RomMapNames, MppDriver
    MapEntry 4, SonyName - RomMapNames, SonyDriver
    MapEntry 3, SoundName - RomMapNames, SoundDriver
    MapEntry 40, XppName - RomMapNames, XppDriver

;; The entries of the controls' definition procedures.
MapControls:
    MapEntry 0, NO_ROM_NAME, ButtonDefinition
    MapEntry 1, NO_ROM_NAME, ScrollBarDefinition

;; The entry of the keys' characters.
MapKeyCharacters:
    MapEntry 0, NO_ROM_NAME, KeyCharacterMap

;; The entry of the keys' codes.
MapKeyCodes:
    MapEntry 0, NO_ROM_NAME, KeyCodeMap

;; The entry of the menu bar's definition procedure.
MapMenuBars:
    MapEntry 0, NO_ROM_NAME, MenuBarDefinition

;; The entry of the menus' definition procedure.
MapMenus:
    MapEntry 0, NO_ROM_NAME, MenuDefinition

;; The entries of the windows' definition procedures.
MapWindows:
    MapEntry 1, NO_ROM_NAME, RoundedWindowDefinition
    MapEntry 0, NO_ROM_NAME, WindowDefinition

;; The entries of the cursors.
MapCursors:
    MapEntry 4, NO_ROM_NAME, WatchCursor
    MapEntry 1, NO_ROM_NAME, TextCursor
    MapEntry 3, NO_ROM_NAME, PlusCursor
    MapEntry 2, NO_ROM_NAME, CrossCursor

;; The entries of the fonts. Number 0 has no data, only the family's name.
MapFonts:
    MapEntry 12, NO_ROM_NAME, Chicago12
    MapEntry 0, ChicagoName - RomMapNames, ChicagoFamily
    MapEntry 393, NO_ROM_NAME, Geneva9
    MapEntry 396, NO_ROM_NAME, Geneva12
    MapEntry 521, NO_ROM_NAME, Monaco9

;; The resources' names.
RomMapNames:

;; The name of <AtpDriver>.
AtpName:
    .byte 4, ".ATP"

;; The name of <MppDriver>.
MppName:
    .byte 4, ".MPP"

;; The name of the system's font.
ChicagoName:
    .byte 7, "Chicago"

;; The name of <SonyDriver>.
SonyName:
    .byte 5, ".Sony"

;; The name of <SoundDriver>.
SoundName:
    .byte 6, ".Sound"

;; The name of <XppDriver>.
XppName:
    .byte 4, ".XPP"

;; The map's end.
RomMapEnd:
