# KoalaPad

Koala Technologies' KoalaPad Touch Tablet (1983) is a touch pad with a stylus and two buttons above it, which plugs into
a computer's paddle or joystick port. Any machine Koala made one for, and the Color Computer, for which Radio Shack sold
it as the TRS-80 Touch Pad, takes one with the launch option `"controllerType": "koalaPad"`. The Desktop and VS Code's
Start Machine offer it as **KoalaPad** (**TRS-80 Touch Pad** on the Color Computer) among the machine's choices.

The pointer over the machine's picture is the stylus on the pad: the picture's upper left corner is the pad's. Moving off
the picture lifts the stylus. The left and right mouse buttons are the pad's left and right buttons, which are apart
from the stylus, so a program that draws needs a button held as the pointer moves. How much of the pad a program uses is
its own choice: the Koala Micro Illustrator on the Apple II, for one, reaches the bottom of its screen before the pad's
bottom, so its cursor runs ahead of the pointer.

| Machine | Port | Across and down | Left and right buttons | Lifted | Touched |
| --- | --- | --- | --- | --- | --- |
| Apple II family, Apple IIgs | Game port | `PDL(0)`, `PDL(1)` | Push buttons 0 and 1 (`$C061`, `$C062`) | 6 | 10 to 255 |
| Atari 8-bit | Controller port 1 | `PADDLE(0)`, `PADDLE(1)` | `PTRIG(0)`, `PTRIG(1)` (`STICK(0)` 11 and 7) | 3 | 4 to 228 |
| Commodore 64 and 128 | Control port 1 | The SID's `$D419`, `$D41A` | The joystick's left and right (CIA 1, bits 2 and 3) | 6 | 10 to 255 |
| VIC-20 | Control port | The VIC's `$9008`, `$9009` | The joystick's left and right | 6 | 10 to 255 |
| Color Computer 1, 2 and 3 | Right joystick | `JOYSTK(0)`, `JOYSTK(1)` | Both the joystick's button | 1 | 2 to 63 |

The pad has its port to itself. Game controllers and the numeric keypad are the other ports' joysticks: port 2's and on
the 64, 128 and Atari, the left one on the Color Computer. The Apple II, the Apple IIgs and the VIC-20 have no other, and
an Apple II's mouse card doesn't get the pointer while the pad has it. In the Machine view, the port's row says that the
pad is in it. A debug client moves it with `retro/koalaPad`, whose `x` and `y`, each from 0 to 1, are where the stylus
touches, or which has `lifted`, and whose `left` and `right` are the buttons; it answers `koalaPad`, whether there is one.

## Where this comes from

- The *KoalaPad Touch Tablet Owner's Manual*, version two: the ports, the programs that read the pad on each computer,
  the origin at the upper left, and that an axis reads less than about 10 on the Apple, and about 6 on the others, with
  nothing touching the pad.
- The *KoalaWare Instant Programmer's Guide*, Atari Version: 228 as the Atari's greatest value, about 4 as the least where the
  pad is touched, and that lifted it reads less than that but not 0.
- *The KoalaPad Book*, by David Thornburg: the Apple's buttons, and that the pad typically has 256 units each way.
- The *TRS-80 Touch Pad* owner's manual: that it stands for a joystick on the Color Computer.

Two things here are readings of those rather than statements in them. The exact values lifted and at the pad's edges, within
what they allow: a real pad's differed from one to the next. And the Color Computer's buttons: the manual doesn't say how
the two reach the machine, and its joysticks of the time have one button line, so both press that.

Koala's own programs were used to check it: the Koala Micro Illustrator on the Apple IIe, whose code ignores a reading
under 10 on either axis, and Spider Eater on the Atari 800XL and the Commodore 64. `KoalaPadTests` checks the readings
on every machine.
