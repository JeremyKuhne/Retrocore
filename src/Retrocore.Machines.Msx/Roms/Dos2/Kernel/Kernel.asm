; retrocore: style=strict

;; The kernel of MSX-DOS2, which <SetUpMemory> copies to a segment of memory. It works at address 0.

.logicalorg 0

.include "Start.asm"
.include "Functions.asm"
.include "Devices.asm"
.include "System.asm"
.include "Clock.asm"
.include "Segments.asm"
.include "Paths.asm"
.include "Directories.asm"
.include "Files.asm"
.include "Transfers.asm"
.include "Buffers.asm"
.include "Clusters.asm"
.include "Disks.asm"
.include "FileBlocks.asm"

.logicalorg KERNEL_IMAGE + *
