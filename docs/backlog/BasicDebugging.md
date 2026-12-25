# Backlog: BASIC programs on disks and tapes

Status: **debugging is built** for every BASIC here but the Altair's Extended and Disk BASIC. The [extension README](../../extension/README.md#basic-programs)
describes the program documents, the BASIC thread, variables, language support and `basic` launches. What is left is
**Import** and **Export** with more kinds of media, beside text listings, tokenized files, and the tapes and disk images
they take now:

- **Export to other systems' disks**, as it does to DOS 3.3, ProDOS and SOS ones: those the media library writes, such
  as RS-DOS, LDOS and CP/M ones, and Commodore, Acorn and Portable Disk Drive ones once it does.
- **The Model I's Disk BASIC files** on TRSDOS 2.3 and NEWDOS/80 disks, which wait for [the media
  manager](MediaManager.md)'s phase 7.
- **Color BASIC's cassettes**, as the blocks `CSAVE` writes.
