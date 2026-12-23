; retrocore: style=strict
;; Macintosh Plus ROM: the resources' map ($4176F8-$417843)
;;
;; The ROM has resources, as a file does: drivers, definition procedures, packages, cursors and fonts.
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
    .dbyt 17, RomMapEnd - RomMap

;; The map, a <ResourceMap>. What it has before <ResourceMap::ATTRIBUTES> is left from the file that it was made in.
RomMap:
    Long $0100
    Long $8838
    Long $8738
    Long RomMapEnd - RomMap
    Long $CC1C
    .dbyt 2
    .byte 1 << MAP_READ_ONLY_BIT, 0
    .dbyt RomMapTypes - RomMap, RomMapNames - RomMap

;; The types of the ROM's resources.
RomMapTypes:
    .dbyt 7 - 1
    .byte "DRVR"
    MapType 5, MapDrivers
    .byte "SERD"
    MapType 1, MapSerialDrivers
    .byte "MDEF"
    MapType 1, MapMenus
    .byte "WDEF"
    MapType 1, MapWindows
    .byte "PACK"
    MapType 3, MapPackages
    .byte "CURS"
    MapType 4, MapCursors
    .byte "FONT"
    MapType 2, MapFonts

;; The entries of the drivers.
MapDrivers:
    MapEntry 2, PrinterName - RomMapNames, PrinterDriver
    MapEntry 3, SoundName - RomMapNames, SoundDriver
    MapEntry 4, SonyName - RomMapNames, SonyDriver
    MapEntry 10, AtpName - RomMapNames, AtpDriver
    MapEntry 9, MppName - RomMapNames, MppDriver

;; The entry of the drivers for the serial ports.
MapSerialDrivers:
    MapEntry 0, NO_ROM_NAME, SerialDrivers

;; The entry of the menus' definition procedure.
MapMenus:
    MapEntry 0, NO_ROM_NAME, MenuDefinition

;; The entry of the windows' definition procedure.
MapWindows:
    MapEntry 0, NO_ROM_NAME, WindowDefinition

;; The entries of the packages.
MapPackages:
    MapEntry 7, NO_ROM_NAME, DecimalPackage
    MapEntry 5, NO_ROM_NAME, ElementaryPackage
    MapEntry 4, NO_ROM_NAME, FloatingPointPackage

;; The entries of the cursors.
MapCursors:
    MapEntry 2, NO_ROM_NAME, CrossCursor
    MapEntry 3, NO_ROM_NAME, PlusCursor
    MapEntry 1, NO_ROM_NAME, TextCursor
    MapEntry 4, NO_ROM_NAME, WatchCursor

;; The entries of the fonts. The first has no data, only the family's name.
MapFonts:
    MapEntry 0, ChicagoName - RomMapNames, ChicagoFamily
    MapEntry 12, NO_ROM_NAME, Chicago12

;; The resources' names.
RomMapNames:

;; The name of <MppDriver>.
MppName:
    .byte 4, ".MPP"

;; The name of <AtpDriver>.
AtpName:
    .byte 4, ".ATP"

;; The name of <SonyDriver>.
SonyName:
    .byte 5, ".Sony"

;; The name of <SoundDriver>.
SoundName:
    .byte 6, ".Sound"

;; The name of <PrinterDriver>.
PrinterName:
    .byte 6, ".Print"

;; The name of the system's font.
ChicagoName:
    .byte 7, "Chicago"

;; The map's end.
RomMapEnd:
