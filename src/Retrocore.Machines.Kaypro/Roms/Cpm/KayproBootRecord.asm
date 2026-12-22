; retrocore: style=strict
;; CP/M 2.2 for the Kaypro II: the boot record
;;
;; A system disk's first 128 bytes, track 0's record 0. The ROM reads it to the BIOS's place (<Kaypro2:BOOT_RECORD>),
;; takes the system's place, start and size from it, then reads the system from the records after it, over this one at
;; the end. Nothing in it is run.
;;
;; docs/conversions/Cpm.md has the decisions. Maintained by hand; KayproCpmTests check that it assembles to the bytes on
;; Kaypro's CP/M 2.2 disk.

.cpu Z80
.include "CpmEquates.asm"

;; The BIOS's size, with its variables and stack.
BIOS_SIZE = $0200

.org BIOS_BASE

;; The boot record.
.proc BootRecord
    ;; A jump to itself, for anything that would run the record.
    Stop:
    jr Stop

    ;; Where the system loads.
    LoadAddress:
    .word CCP_BASE

    ;; Where it starts: the BIOS's cold boot.
    StartAddress:
    .word BIOS_BASE

    ;; How many records it has.
    RecordCount:
    .word (CCP_SIZE + BDOS_SIZE + BIOS_SIZE) / RECORD_SIZE
    .res RECORD_SIZE - (* - BootRecord)
.endproc
