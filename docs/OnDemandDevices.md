# Running devices on demand

A machine's chips can be exact without doing their work on every clock. A chip counts the clocks it owes and does the work
later, all at once, before anything can tell. This page is how to do that: when it is worth it, the rules that keep it
exact, how to prove it, and what has gone wrong. The IBM PC's display cards and the Atari ST's board work this way, among
others: the PCs became a quarter to twice faster, and the ST about three times as fast.

## When it is worth it

Profile first. It pays when a chip takes a good part of the time on clocks when nothing looks at it: a display that draws,
a keyboard's processor, a disk controller that waits. Work out the ceiling too, what the machine would run at if the chip
cost nothing: `speed / (1 - share)`.

It isn't worth it when:

- The processor is most of the time. That is another kind of work.
- The chip has something that others must see at almost every clock.
- The share is a few percent. Each chip that can be behind is one more thing to get right.

## Four ways to do it

Use the simplest that fits.

| Way | How | Example |
| --- | --- | --- |
| **Inside the device** | A call for the clock only counts. The device's own members catch it up. The machine's loop doesn't change | `Apple2Video`, `Vga`, `Cga`, `Ega`, `Mda`, `PcjrVideo` |
| **On the board** | The board keeps each chip's clock, and one deadline for them all. A step before the deadline only moves the board's clock | `StBus.PassTo` |
| **Asleep** | A device with nothing to do isn't clocked until something wakes it, and is then told how long it slept | `PcCards.CanSleep` and `CatchUpIdle`, `Cbm1571` |
| **Ahead** | A device that acts by itself runs ahead, to the first thing others could see, which waits for its time. If its input changes first, it goes back to a copy of its state | `AdbMicrocontroller` |

Start inside the device. Go to the board when several chips cost about as much, or when asking each one on every clock is
itself the cost.

A device with its own processor is seldom idle by itself: its program goes round a loop, waiting. It can sleep if a turn of
the loop is known to do what the last one did. A 1541 or 1571 proves it: the registers and the RAM are as they were some
cycles before, and nothing was read in between that could change before the chips' next event. The Lisa's floppy disk
controller counts in its loop, so its RAM is never the same twice, but the loop's few instructions are known, and what so many
turns leave behind is worked out. Either way whole turns are skipped, and the last, partial turn is run. The Adam's 6801s
look at their pins in every turn, so a sleeping one compares them with what the loop last saw.

Running ahead is for a device whose program can't be proven to repeat, and whose next act isn't known until it happens,
so that it could have no deadline. Its inputs must change seldom, as each change runs some of it twice. The copy must
miss nothing: `AdbStateCopyTests` fills the fields and compares.

## The rules

First list, for each chip, everything that **observes** it and everything that **changes** it: registers, memory, lines,
other chips, DMA, the debugger, the window, the host's keys and disks. Most mistakes are something missing from that list.

1. **Looking catches up the chip that is shown, and only that one**, unless another deferred chip drives an input of it
   that isn't on a deadline. If each look settles every chip, a program that polls keeps them all running. That is why
   the ST's first two attempts gained nothing. Catching up with no clocks owed, or before the first clock has run, must do
   nothing, so `Peek` changes nothing.
2. **Changing catches up first, then changes.** The clocks before the change belong to the old settings: a palette write
   comes after the pixels before it.
3. **What others see without asking needs a deadline**: an interrupt, a DMA request, READY, the bus, or a line to another
   chip. The chip says when that can next happen, and is caught up by then. Work it out again after every write, reset or
   outside input that could move it. A deadline that is too early costs a little time. One that is too late is a bug. Cap
   how many clocks a device can owe (the PC cards cap at 4,096), so a long quiet run doesn't overflow its clock arithmetic
   or stall the next look.
4. **The clock of an event runs in the machine's usual order.** Catch every chip up to the clock before it, then run that one
   as if nothing were deferred. Chips that affect each other in the same clock then still do. A step of several clocks must
   stop at the deadline rather than jump past it, or too many clocks run together.
5. **Do the owed work in runs, not one clock at a time**, or the work has only moved. A run ends before anything that changes:
   a sync, blanking, the cursor, a wrapped address, a spoiled character.
6. **Memory that a chip will read is part of its state.** Whoever writes a word that the deferred beam should already have
   fetched catches the video up first: the processor, DMA, a blitter and the debugger.
7. **Everything is caught up when the host gets the machine back**, between batches, so the debugger, the window and saved
   state see one moment.
8. **Other threads set an atomic flag of their own** (`Volatile.Write`, cleared with `Interlocked.Exchange`), never the
   deadline, which the machine may be working out at that time.

Don't hand out a chip's inner object to be kept: get it from its owner each time, which catches it up. Don't give inner
objects callbacks to their owner or to what runs them, or make a base class for deferred devices. Neither was needed, but
for the sound chip in an MSX cartridge: the cartridge writes to it, and the mixer that runs it doesn't see that, so the chip
calls the mixer first.

A device that runs ahead is the exception to rule 7, and another to that of callbacks. It stays ahead between batches, and
goes back when something is about to change it or the user looks at what it has done, so those members call their owner
first.

A simple design has one meaning of "now". The ST's deadline began with two special values, and one was enough.

## Debugging

Say in the machine's guide which path the debugger takes. A display card has one path, which the debugger's looks catch up.
The ST has two: batches defer, and `Step` runs every chip. Two paths need a test that runs them side by side, because a fault
in one would vanish under the debugger.

## Proving it

The old code is the reference, so record it before changing it.

1. **Traces first.** Commit tests that hold hashes from the unchanged code: lines on every clock, and registers, pictures and
   sound at uneven intervals, with changes in the middle of a line.
2. **Side by side.** Keep a cheap test of two copies, one looked at on every clock and one seldom: `PcDisplayCardTests` and
   `StOnDemandTests` take a second or three. A mistake that both copies make doesn't show, so it doesn't replace the traces.
3. **Fuzz against the old code** in lock step, with random programs aimed at the chip's registers, over billions of clocks.
   This isn't kept in the repository.
4. **Plant errors**, such as a late deadline or a missing catch-up, and see them caught. Tests that looked thorough missed
   half of them on the ST.
5. **Real programs**: demos that change the video in the middle of a line find what tests don't.

Three ways that a test can lie: it looks so often that the chip is never behind, it writes the same color everywhere, or the
next frame covers the evidence before it is compared. Count how often the chip really was behind.

## Measuring it

Follow [the performance skill](../.claude/skills/performance-testing/overlay.md). For this work above all:

- **Retrain the profile.** Methods that moved have lost their tuning. Compare each version with a profile trained on itself.
- **Know what the benchmark does.** The ST's was a minute of TOS looking for a missing disk, not its desktop.
- **Time every machine that shares the code**, and what the chip does when it is busy, not only idle.

## What didn't work

| Tried | Why not |
| --- | --- |
| Settling every chip at each register access | Programs poll |
| Batching with one chip due on every clock, such as an empty drive | The batch is one clock long |
| Drawing in runs while the board still moves a slot at a time | Each run is one slot |
| Skipping the CGA's clock call from the bus | No gain on the AT, and 8% slower on the PC |
| A state for "every card asleep" on the AT | A display is always clocked, so it never happens |
| A setting on a device to run it on every clock | A second path inside the device to keep the same as the first |

The numbers are in [the optimization record](CoreOptimization.md).

## Where it is used

- [The IBM PC's display cards](IbmPc.md#display-cards-run-on-demand)
- The video and the speaker of [the Apple II family](Apple2.md#video-and-sound-on-demand), but the IIgs
- The video of [the PCjr](Pcjr.md#the-machine) and [the Tandy 1000](Tandy1000.md#the-machine)
- The video and the sound of [the Amstrad CPC](AmstradCpc.md#the-hardware)
- The video, the sound, the VIAs, the keyboard and the serial clock of [the BBC Micro](BbcMicro.md#the-machine)
- The SID of [the Commodore 64](C64.md#the-machine) and [128](C128.md#the-machine), up to the next reading of the paddles
- POKEY, the sound and the serial bus of [the Atari 800](Atari800.md#the-machine), on one deadline
- The keyboard microcontroller of [the Apple IIgs](AppleIIgs.md#the-keyboard-microcontroller), which runs ahead
- The sound of [the MSX](Msx.md#the-svi-728), and [the CX5M's FM unit](Msx.md#the-cx5m) on the board's deadline
- The drives of [the Commodore 64](C64.md) and [128](C128.md#the-machine), the 1541 and the 1571, asleep in the DOS's idle loop
- The network of [the Adam](ColecoAdam.md), five of whose six 6801s sleep in the loops their firmware waits in
- [The Lisa](Lisa.md#how-the-hardware-was-read)'s floppy disk controller, asleep while it waits for a command
- [The Atari ST](AtariST.md#chips-run-on-demand), with its WD1772 and its keyboard's 6301

[Cycles and bus arbitration](MachineTiming.md) has the order in which every machine steps its chips.
