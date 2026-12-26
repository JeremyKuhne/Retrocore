; retrocore: style=strict

;; The descriptors of the segments for the protected mode's tests of an IBM PC AT. The BIOS of 1984 has them before
;; <CopyDescriptors>, and those of 1985 after <IgnoreInterrupt>.

;; One descriptor: the last offset, for which IBM often gives the size, one more; the address in two parts, the access,
;; and a word that the 80286 wants to be 0.
.macro Descriptor limit, address, high, access
    .word limit, address
    .byte high, access
    .word 0
.endmacro

;; What <CopyDescriptors> copies to <TestGdt>: a descriptor for each selector, 8 bytes apart, from selector 0 on.
;; Also: GDT_DATA_START (PCAT86)
TestDescriptors:
    Descriptor 0, 0, 0, 0               ; no segment, as the 80286 takes selector 0 for none
    Descriptor TestDescriptorsEnd-TestDescriptors, TestGdt, 0, DATA_ACCESS ; <GDT_SELECTOR>
    Descriptor IDT_LENGTH, TestIdt, 0, DATA_ACCESS ; $10, the table of the interrupts' gates
    Descriptor $0300, $0400, 0, DATA_ACCESS ; <DATA_SELECTOR>
    Descriptor $1000, $0000, $0B, DATA_ACCESS ; <MONOCHROME_SELECTOR>
    Descriptor $4000, $8000, $0B, DATA_ACCESS ; <COLOR_SELECTOR>
    Descriptor $FFFF, $0000, $0A, DATA_ACCESS ; <ENHANCED_SELECTOR>
.if VERSION = 1
    Descriptor $FFFF, $0000, $0C, DATA_ACCESS ; <ENHANCED_SELECTOR_2>, at the wrong address
.else
    Descriptor $FFFF, $0000, $0B, DATA_ACCESS ; <ENHANCED_SELECTOR_2>
.endif
    Descriptor SEGMENT_64K, ROM_LOW, ROM_HIGH, CODE_ACCESS ; <ROM_SELECTOR>
    Descriptor SEGMENT_64K, $0000, 0, DATA_ACCESS ; <ES_SELECTOR>
    Descriptor SEGMENT_64K, $0000, 0, DATA_ACCESS ; $50, spare
    Descriptor SEGMENT_64K, $0000, 0, DATA_ACCESS ; <SS_SELECTOR>
    Descriptor SEGMENT_64K, $0000, 0, DATA_ACCESS ; <DS_SELECTOR>

;; The descriptor <TASK_SELECTOR>, and one of a segment at this offset of segment 0.
;; Also: TR_LOC (PCAT86)
TaskDescriptor:
    Descriptor $0800, $C000, 0, TASK_ACCESS
    Descriptor $0800, TaskDescriptor-ROM_BASE, 0, DATA_ACCESS

;; The descriptor <LOCAL_TABLE_SELECTOR>, and one of a segment at this offset of segment 0.
;; Also: LDT_LOC (PCAT86)
LocalTableDescriptor:
    Descriptor TestDescriptorsEnd-TestDescriptors, $D000, 0, LOCAL_TABLE_ACCESS
    Descriptor TestDescriptorsEnd-TestDescriptors, LocalTableDescriptor-ROM_BASE, 0, DATA_ACCESS

;; The end of the descriptors.
;; Also: GDT_DATA_END (PCAT86)
TestDescriptorsEnd:
