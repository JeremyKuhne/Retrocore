// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

/// <summary>
///  The Model II family's keyboard, as the main board sees it: the keyboard's own processor sends each key's code,
///  which the board latches for port <c>$FC</c>, raising the keyboard interrupt until the program reads it.
/// </summary>
/// <remarks>
///  <para>
///   The keyboard's processor is an 8021 running the ROM <c>65-1991</c> (<c>Z4</c>), which scans twelve rows of
///   eight keys and looks each key's code up in one of four tables (<see cref="Keys"/>): CTRL's if CTRL is down,
///   else shift's if SHIFT is down or LOCK is on, else CAPS's if CAPS is on, else the key's own. Letters are
///   lowercase on their own, uppercase with shift and <c>$01</c>-<c>$1A</c> with CTRL. CAPS gives uppercase letters,
///   and the main keys' codes with bit 7 set, which TRSDOS clears. The keypad, BREAK <c>$03</c>, BACKSPACE
///   <c>$08</c>, TAB <c>$09</c>, ENTER <c>$0D</c>, ESC <c>$1B</c>, the arrows <c>$1C</c>-<c>$1F</c> (left, right,
///   up, down), HOLD <c>$00</c>, and F1 and F2 <c>$01</c> and <c>$02</c> send the same code whatever is held. Every
///   code from <c>$00</c> to <c>$7F</c> but <c>`</c> (<c>$60</c>) has a key.
///  </para>
///  <para>
///   The keyboard keeps up to seven codes and sends one at the end of a scan of its keys, once the program has
///   taken the one before, a bit at a time; the board latches it about 3 ms after the scan ends. The 8021's cycle
///   is 10 µs (30 of its clocks, about 3 MHz from an inductor), and a scan with no key changing takes 377 cycles,
///   85 more every third time the keyboard ages its list of keys just pressed. Sending adds 294 cycles to the
///   scan. The first scan ends 559 cycles after reset. That scan sends <c>$FF</c>, as the ROM never sets its
///   queue's tail (<c>$1F</c>), which its reset fills with <c>$FF</c> like the rest of its RAM; that code is not
///   sent here, as what the main board does with it at power-on is unknown and MAME sends none.
///  </para>
///  <para>
///   The keyboard does not repeat a held key on its own: holding REPEAT with the key sends the last code again at
///   each overflow of the 8021's timer, about every 61 ms. Keys are typed here as codes, not held, so that is not
///   emulated.
///  </para>
/// </remarks>
public sealed class Trs80Model2Keyboard
{
    // The 8021's cycle in T-states: 10 µs.
    private const int KeyboardCycle = Trs80Model2Timing.ClockHertz / 100_000;

    // A scan with no key changing: 12 rows of 26 cycles, and the end of the scan (65-1991's $00AD) with its CALL, 65.
    private const int ScanCycles = 377 * KeyboardCycle;

    // Reset ($0000-$0019): 215 cycles setting up, 13 rows (from $1F) and the last row's test before the CALL.
    private const int FirstScanCycles = 559 * KeyboardCycle;

    // Every third call of $019F shifts the list of keys just pressed ($0186).
    private const int AgingCycles = 85 * KeyboardCycle;

    // Sending a code ($00BD-$00C2): the stop bit that latches it ($0124) ends 302 cycles after the scan's end starts,
    // and the scan takes 294 cycles longer (2 more, both, when the queue's tail wraps, which is not counted).
    private const int LatchCycles = 302 * KeyboardCycle;
    private const int SendCycles = 294 * KeyboardCycle;

    // The 8021 sets its aging count ($1D) to $38 at reset, and to 3 each time it ages the list.
    private const int FirstAging = 0x38;
    private const int Aging = 3;

    private readonly Queue<byte> _typed = new();
    private int _untilScanEnd = FirstScanCycles;
    private int _untilLatched;
    private int _aging = FirstAging;
    private byte _sending;

    /// <summary>
    ///  Gets the keys, from the keyboard ROM's tables at <c>$200</c> (the key alone), <c>$280</c> (CAPS),
    ///  <c>$300</c> (shift) and <c>$380</c> (CTRL), each indexed by the key's position.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A key's position is eight times its row, which the 8021 selects on port 2, plus the bit it reads on port 0.
    ///   The names are MAME's <c>trs80m2kb</c>'s, whose bits are the other way round: its bit 7 is the ROM's bit 0. Row 2 is the modifiers: REPEAT
    ///   (<c>$10</c>), the right SHIFT (<c>$11</c>), CAPS (<c>$12</c>), which each press turns on or off, the left
    ///   SHIFT (<c>$13</c>), LOCK (<c>$14</c>), which stays on until a SHIFT is pressed, and CTRL (<c>$16</c>). The
    ///   brackets' keys send <c>{</c> and <c>}</c> alone and <c>[</c> and <c>]</c> with shift, where MAME's names
    ///   have them the other way round.
    ///  </para>
    /// </remarks>
    internal static ReadOnlySpan<Trs80Model2Key> Keys => s_keys;

    private static readonly Trs80Model2Key[] s_keys =
    [
        new(0x01, "/", 0x2F, 0xAF, 0x3F, 0xBF),
        new(0x02, "SPACE", 0x20, 0x20, 0x20, 0x20),
        new(0x03, "V", 0x76, 0xD6, 0x56, 0x16),
        new(0x04, "Z", 0x7A, 0xDA, 0x5A, 0x1A),
        new(0x05, "Keypad 0", 0x30, 0x30, 0x30, 0x30),
        new(0x06, "M", 0x6D, 0xCD, 0x4D, 0x0D),
        new(0x09, ".", 0x2E, 0xAE, 0x3E, 0xBE),
        new(0x0A, "N", 0x6E, 0xCE, 0x4E, 0x0E),
        new(0x0B, "B", 0x62, 0xC2, 0x42, 0x02),
        new(0x0C, "X", 0x78, 0xD8, 0x58, 0x18),
        new(0x0D, "Down", 0x1F, 0x1F, 0x1F, 0x1F),
        new(0x0E, ",", 0x2C, 0xAC, 0x3C, 0xBC),
        new(0x18, "BREAK", 0x03, 0x03, 0x03, 0x03),
        new(0x19, "0", 0x30, 0xB0, 0x29, 0x7C),
        new(0x1A, "9", 0x39, 0xB9, 0x28, 0x5C),
        new(0x1B, "4", 0x34, 0xB4, 0x24, 0xA4),
        new(0x1C, "3", 0x33, 0xB3, 0x23, 0xA3),
        new(0x1D, "Keypad .", 0x2E, 0x2E, 0x2E, 0x2E),
        new(0x1E, "Keypad 3", 0x33, 0x33, 0x33, 0x33),
        new(0x1F, "Left", 0x1C, 0x1C, 0x1C, 0x1C),
        new(0x20, "BACKSPACE", 0x08, 0x08, 0x08, 0x08),
        new(0x21, "L", 0x6C, 0xCC, 0x4C, 0x0C),
        new(0x22, "O", 0x6F, 0xCF, 0x4F, 0x0F),
        new(0x23, "D", 0x64, 0xC4, 0x44, 0x04),
        new(0x24, "E", 0x65, 0xC5, 0x45, 0x05),
        new(0x25, "F2", 0x02, 0x02, 0x02, 0x02),
        new(0x26, "Keypad 5", 0x35, 0x35, 0x35, 0x35),
        new(0x27, "Right", 0x1D, 0x1D, 0x1D, 0x1D),
        new(0x28, "HOLD", 0x00, 0x00, 0x00, 0x00),
        new(0x29, "]", 0x7D, 0xFD, 0x5D, 0xDD),
        new(0x2A, "H", 0x68, 0xC8, 0x48, 0x08),
        new(0x2B, "6", 0x36, 0xB6, 0x5E, 0x7E),
        new(0x2C, "S", 0x73, 0xD3, 0x53, 0x13),
        new(0x2D, "F1", 0x01, 0x01, 0x01, 0x01),
        new(0x2E, "Keypad 2", 0x32, 0x32, 0x32, 0x32),
        new(0x2F, "Up", 0x1E, 0x1E, 0x1E, 0x1E),
        new(0x30, "ENTER", 0x0D, 0x0D, 0x0D, 0x0D),
        new(0x31, "=", 0x3D, 0xBD, 0x2B, 0xAB),
        new(0x32, "K", 0x6B, 0xCB, 0x4B, 0x0B),
        new(0x33, "Y", 0x79, 0xD9, 0x59, 0x19),
        new(0x34, "2", 0x32, 0xB2, 0x40, 0xC0),
        new(0x35, "Keypad ENTER", 0x0D, 0x0D, 0x0D, 0x0D),
        new(0x36, "Keypad 9", 0x39, 0x39, 0x39, 0x39),
        new(0x37, "Keypad 7", 0x37, 0x37, 0x37, 0x37),
        new(0x39, "'", 0x27, 0xA7, 0x22, 0xA2),
        new(0x3A, "8", 0x38, 0xB8, 0x2A, 0xAA),
        new(0x3B, "G", 0x67, 0xC7, 0x47, 0x07),
        new(0x3C, "W", 0x77, 0xD7, 0x57, 0x17),
        new(0x3E, "Keypad 6", 0x36, 0x36, 0x36, 0x36),
        new(0x3F, "Keypad 4", 0x34, 0x34, 0x34, 0x34),
        new(0x41, "-", 0x2D, 0xAD, 0x5F, 0x7F),
        new(0x42, "I", 0x69, 0xC9, 0x49, 0x09),
        new(0x43, "5", 0x35, 0xB5, 0x25, 0xA5),
        new(0x44, "C", 0x63, 0xC3, 0x43, 0x03),
        new(0x46, "Keypad 8", 0x38, 0x38, 0x38, 0x38),
        new(0x47, "Keypad 1", 0x31, 0x31, 0x31, 0x31),
        new(0x49, "[", 0x7B, 0xFB, 0x5B, 0xDB),
        new(0x4A, "J", 0x6A, 0xCA, 0x4A, 0x0A),
        new(0x4B, "T", 0x74, 0xD4, 0x54, 0x14),
        new(0x4C, "A", 0x61, 0xC1, 0x41, 0x01),
        new(0x51, ";", 0x3B, 0xBB, 0x3A, 0xBA),
        new(0x52, "7", 0x37, 0xB7, 0x26, 0xA6),
        new(0x53, "F", 0x66, 0xC6, 0x46, 0x06),
        new(0x54, "1", 0x31, 0xB1, 0x21, 0xA1),
        new(0x56, "ESC", 0x1B, 0x1B, 0x1B, 0x1B),
        new(0x59, "P", 0x70, 0xD0, 0x50, 0x10),
        new(0x5A, "U", 0x75, 0xD5, 0x55, 0x15),
        new(0x5B, "R", 0x72, 0xD2, 0x52, 0x12),
        new(0x5C, "Q", 0x71, 0xD1, 0x51, 0x11),
        new(0x5E, "TAB", 0x09, 0x09, 0x09, 0x09)
    ];

    // Initialized after s_keys, which it reads.
    private static readonly bool[] s_sends = Sendable();

    /// <summary>
    ///  Gets the latched code.
    /// </summary>
    public byte Data { get; private set; }

    /// <summary>
    ///  Gets whether a code waits in the latch, which requests the keyboard interrupt.
    /// </summary>
    public bool Ready { get; private set; }

    /// <summary>
    ///  Gets whether typed codes are still waiting to be sent.
    /// </summary>
    public bool IsTyping => Ready || _untilLatched != 0 || _typed.Count != 0;

    /// <summary>
    ///  Gets whether a key sends the code, alone or with shift, CTRL or CAPS.
    /// </summary>
    /// <param name="code">The code.</param>
    /// <returns><see langword="true"/> if a key sends it.</returns>
    public static bool Sends(byte code) => s_sends[code];

    /// <summary>
    ///  Queues a key's code, if a key sends it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The codes typed stand for keys pressed one after another as the program takes them, as text pasted is typed,
    ///   so none is dropped: the keyboard's own queue of seven fills only when keys are pressed faster than that.
    ///  </para>
    /// </remarks>
    /// <param name="code">The code.</param>
    /// <returns>
    ///  <see langword="true"/> if a key sends the code; otherwise <see langword="false"/>, and nothing is queued.
    /// </returns>
    public bool Type(byte code)
    {
        if (!Sends(code)) { return false; }
        _typed.Enqueue(code);
        return true;
    }

    /// <summary>
    ///  Reads the latch, which clears the keyboard interrupt.
    /// </summary>
    /// <returns>The code.</returns>
    internal byte Read()
    {
        Ready = false;
        return Data;
    }

    /// <summary>
    ///  Advances one T-state: ends the keyboard's scan when its time comes, and latches a code it sent.
    /// </summary>
    internal void Tick()
    {
        if (_untilLatched != 0 && --_untilLatched == 0)
        {
            Data = _sending;
            Ready = true;
        }

        if (--_untilScanEnd == 0) { _untilScanEnd = EndScan(); }
    }

    // The end of a scan ($00AD): sends the next code if the program has taken the last one, and returns the T-states
    // to the next scan's end.
    private int EndScan()
    {
        int cycles = ScanCycles + Age();
        if (Ready || !_typed.TryDequeue(out byte code)) { return cycles; }

        _sending = code;
        _untilLatched = LatchCycles + cycles - ScanCycles;
        return cycles + SendCycles + Age();
    }

    // Counts a call of $019F, returning the T-states it adds when it ages the list of keys just pressed.
    private int Age()
    {
        if (--_aging != 0) { return 0; }
        _aging = Aging;
        return AgingCycles;
    }

    private static bool[] Sendable()
    {
        bool[] sends = new bool[256];
        foreach (Trs80Model2Key key in s_keys)
        {
            sends[key.Normal] = true;
            sends[key.Caps] = true;
            sends[key.Shift] = true;
            sends[key.Control] = true;
        }

        return sends;
    }
}
