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
///   Keys come two ways. <see cref="Press"/> and <see cref="Release"/> hold keys down on the matrix, and the scan
///   finds them as the ROM's does, a row at a time, each row's step timed by the ROM's cycles: it queues a key's code
///   as the key goes down, ignores a key let go while it is still among the last eight pressed (the list ages every
///   third call of the ROM's <c>$019F</c>), and takes the modifiers' state at the end of each scan.
///   <see cref="Type"/> queues codes, as text pasted is typed: each stands for a key pressed and let go once the
///   program has taken the one before, so none is dropped.
///  </para>
///  <para>
///   The keyboard keeps up to seven codes in an eight-place ring (<c>$38</c>-<c>$3F</c>) and sends one at the end of
///   a scan, once the program has taken the one before and unless a key went down in the scan, a bit at a time; the
///   board latches it about 3 ms after the scan ends. The 8021's cycle is 10 µs (30 of its clocks, about 3 MHz from
///   an inductor), and a scan with no key changing takes 377 cycles, 85 more every third time the keyboard ages its
///   list of keys just pressed. Sending adds 294 cycles to the scan. The first scan ends 561 cycles after reset.
///   That scan sends <c>$FF</c>, as the ROM never sets its ring's tail (<c>$1F</c>), which its reset fills with
///   <c>$FF</c> like the rest of its RAM.
///  </para>
///  <para>
///   The keyboard does not repeat a held key on its own. Holding REPEAT with the last key pressed still down sends
///   the last code again each time the 8021's timer, started at <c>$40</c> and counting every 32 cycles, overflows,
///   as an end of scan finds it: the first about 61 ms after the key's own code, then about every 64 ms. It is the
///   last code sent (R5), not the key's; while the latch is full the code goes into the ring instead. While REPEAT is
///   down without the last key, the ROM's end of scan adds the flags to themselves where it means to copy them
///   (<c>ADDC A,R2</c> at <c>$00E1</c>, one bit from <c>MOV A,R2</c>; there is no second dump to rule out a bit
///   flipped in MAME's), so that holding REPEAT with SHIFT turns LOCK on, with CAPS on makes keys pressed come from
///   shift's table, and with CTRL repeats the last code though no key is down, until a key is pressed and let go;
///   this keyboard does the same.
///  </para>
///  <para>
///   The ROM reads a row whose keys changed twice, 53 cycles apart, to let them settle; here both reads see the keys
///   as the first does. Its tests of the latch (T1) are each taken at the cycle the ROM's JT1 runs.
///  </para>
/// </remarks>
public sealed class Trs80Model2Keyboard
{
    /// <summary>
    ///  The REPEAT key's position.
    /// </summary>
    public const int RepeatKey = 0x10;

    /// <summary>
    ///  The right SHIFT key's position.
    /// </summary>
    public const int RightShiftKey = 0x11;

    /// <summary>
    ///  The CAPS key's position, which each press turns on or off.
    /// </summary>
    public const int CapsKey = 0x12;

    /// <summary>
    ///  The left SHIFT key's position.
    /// </summary>
    public const int LeftShiftKey = 0x13;

    /// <summary>
    ///  The LOCK key's position, which stays on until a SHIFT is pressed.
    /// </summary>
    public const int LockKey = 0x14;

    /// <summary>
    ///  The CTRL key's position.
    /// </summary>
    public const int ControlKey = 0x16;

    // The 8021's cycle in T-states: 10 µs.
    private const int KeyboardCycle = Trs80Model2Timing.ClockHertz / 100_000;

    private const int Rows = 12;

    // The steps after the rows: the end of a scan ($00AD), its JT1 before sending ($00BB), and its JT1 before sending
    // the last code again ($0102).
    private const int EndOfScanStep = Rows;
    private const int SendTestStep = Rows + 1;
    private const int RepeatTestStep = Rows + 2;

    // Reset ($0000-$0019) takes 215 cycles, then reads 13 rows from R0 = $1F, the first of which is row 0's keys
    // against the tail ($1F), not read here, as no key is down 2 ms after power-on. Row 0's read (IN A,P0) is 260
    // cycles after reset.
    private const int FirstRead = 260;

    // From a row's read (IN A,P0 at $01B1) to the next row's: the read's RET and JZ, 7; the next row's INC R0 to JNZ,
    // 6; and its CALL $01AD to the read, 13. After the last row, INC R0 to JNZ and the CALL $00AD, 8.
    private const int RowRead = 7;
    private const int ToNextRow = 6 + 13;
    private const int ToEndOfScan = 6 + 2;

    // A row whose keys changed reads it again 15 loops later, and goes on to the bit loop 64 cycles after the first
    // read; each of the eight bits takes 11 cycles, more for a key that changed; then $019F and JMP $001A.
    private const int Debounce = 64;
    private const int BitCycles = 11;

    // A key down ($0042-$0050): MOV A,@R0 to JNC, 4; $0178, 17; $0186 pushing it on the list, 82; $0144, 8; the
    // modifiers' test, 7. A modifier's test then takes 5, CAPS's toggle 4, and the JMP $003C 2. Another key sets $19
    // and the flags ($005E), 10; tests the ring ($0170), 19, and JZ, 2; looks its code up ($01B4) and puts it in the
    // ring ($0159), 25; and JMP $003C, 2. $0167 takes 2 more where a pointer wraps from $3F to $38.
    private const int KeyDown = 118;
    private const int Modifier = 5;
    private const int CapsToggle = 4;
    private const int SetLastKey = 10;
    private const int RingTest = 19 + 2;
    private const int Enqueue = 25;
    private const int Wrap = 2;

    // A key let go ($0072): MOV A,@R0 to JNC, 4; $0178, 17; $019F; MOV R1,#$30, 2; then the search, 10 for each entry
    // passed and 4 for the one found, 80 for none. Not found, the key is read again ($0082-$0092), 22 cycles and 5 for
    // each bit before its own, and 5 more; let go ($009C-$00A5), 18, and 6 more when it is the last key pressed.
    private const int KeyUp = 4 + 17;
    private const int SearchStart = 2;
    private const int SearchEntry = 10;
    private const int SearchFound = 4;
    private const int ReadAgain = 22 + 5;
    private const int ReadAgainBit = 5;
    private const int LetGo = 18;
    private const int LastKeyUp = 6;

    // $019F: 11 cycles, 96 when it ages the list (pushing $FF with $0186). The 8021 sets its count ($1D) to $38 at
    // reset, and to 3 each time it ages the list.
    private const int AgeCall = 11;
    private const int AgingCycles = 85;
    private const int FirstAging = 0x38;
    private const int Aging = 3;

    // The end of a scan ($00AD): $019F; MOV A,R2 to JNZ, 5; the ring's test ($00B4-$00B9), 7, and JT1, 2; taking the
    // code ($0149), 27, and MOV R5,A; the send ($011A), and $019F again. Then the modifiers ($00C4-$00DE), 22, and 6
    // more with a SHIFT down; and REPEAT ($00E0-$0110); and $0111-$0119, 11; then 13 to row 0's read.
    private const int FlagsTest = 5;
    private const int RingEmpty = 7;
    private const int LatchTest = 2;
    private const int TakeCode = 27 + 1;
    private const int Modifiers = 12 + 10;
    private const int ShiftDown = 6;
    private const int EndOfScanTail = 11 + 13;

    // The send ($011A), from its CALL to its RET; its stop bit's OUTL P1,A ($0124) ends 247 cycles after the CALL,
    // which latches the code.
    private const int SendCycles = 253;
    private const int LatchCycles = 247;

    // REPEAT ($00E0-$0110): STOP TCNT and the flags, 7; REPEAT down, MOV A,R2 to JNC, 4; the last key down, MOV A,R2
    // to JC, 5; starting the timer ($00F0-$00F9), 10, its MOV T,A 2 cycles in and STRT T 3; the timer running, NOP and
    // JTF, 3, and JMP, 2; it overflowed, MOV A,#$40 and MOV T,A, 3, and JT1, 2, then the send, $019F and JMP 2, or the
    // ring's test and, with room, MOV A,R5 and $0159.
    private const int StopTimer = 7;
    private const int RepeatDown = 4;
    private const int LastKeyDown = 5;
    private const int StartTimer = 10;
    private const int TestTimer = 3;
    private const int ReloadTimer = 3;

    // The timer counts every 32 cycles; from $40 it overflows after 192 counts.
    private const int TimerCount = 32 * KeyboardCycle;
    private const byte TimerStart = 0x40;

    // The flags in R2.
    private const byte RepeatFlag = 0x01;
    private const byte TimerFlag = 0x02;
    private const byte CapsFlag = 0x04;
    private const byte ShiftFlag = 0x08;
    private const byte LockFlag = 0x10;
    private const byte PressedFlag = 0x20;
    private const byte ControlFlag = 0x40;
    private const byte LastKeyFlag = 0x80;

    private readonly Queue<byte> _typed = new();
    private readonly byte[] _held = new byte[Rows];
    private readonly byte[] _keys = new byte[Rows];

    // The list of the keys just pressed ($30-$37), filled with $FF at reset.
    private readonly byte[] _pressed = [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF];

    // The ring of codes ($38-$3F), filled with $FF at reset, and its head ($1E) and tail ($1F), as RAM addresses.
    private readonly byte[] _ring = [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF];
    private byte _head = 0x38;
    private byte _tail = 0xFF;

    private long _now;
    private long _nextStep = FirstRead * KeyboardCycle;
    private long _latchAt = -1;

    // The next step: a row's read (0-11), the end of the scan, or one of its tests of the latch; and the end of the
    // scan's start and how many cycles into it a test of the latch is.
    private int _step;
    private long _endStart;
    private int _endCycles;
    private int _aging = FirstAging;
    private byte _flags;
    private bool _carry;
    private byte _lastKey = 0xFF;
    private byte _lastSent = 0xFF;
    private byte _sending;

    // The 8021's timer: its count, whether it runs, the next time it counts, and its overflow flag.
    private byte _timer;
    private bool _timerRuns;
    private long _nextCount;
    private bool _overflowed;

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
    private static readonly Trs80Model2Key?[] s_positions = Positions();

    /// <summary>
    ///  Gets the latched code.
    /// </summary>
    public byte Data { get; private set; }

    /// <summary>
    ///  Gets whether a code waits in the latch, which requests the keyboard interrupt.
    /// </summary>
    public bool Ready { get; private set; }

    /// <summary>
    ///  Gets whether codes are still waiting to be sent: typed, or in the keyboard's ring.
    /// </summary>
    public bool IsTyping => Ready || _latchAt >= 0 || _typed.Count != 0 || _head != _tail;

    /// <summary>
    ///  Gets whether a key sends the code, alone or with shift, CTRL or CAPS.
    /// </summary>
    /// <param name="code">The code.</param>
    /// <returns><see langword="true"/> if a key sends it.</returns>
    public static bool Sends(byte code) => s_sends[code];

    /// <summary>
    ///  Finds a key's position by its name: a name from <see cref="Keys"/>, such as <c>A</c>, <c>ENTER</c> or
    ///  <c>Keypad 7</c>, or a modifier's, <c>REPEAT</c>, <c>SHIFT</c> (the left), <c>Right SHIFT</c>, <c>CAPS</c>,
    ///  <c>LOCK</c> or <c>CTRL</c>, in any case.
    /// </summary>
    /// <param name="name">The key's name.</param>
    /// <returns>The key's position, or null if the keyboard has no such key.</returns>
    public static int? Position(string name)
    {
        switch (name.ToUpperInvariant())
        {
            case "REPEAT": return RepeatKey;
            case "SHIFT" or "LEFT SHIFT": return LeftShiftKey;
            case "RIGHT SHIFT": return RightShiftKey;
            case "CAPS": return CapsKey;
            case "LOCK": return LockKey;
            case "CTRL": return ControlKey;
        }

        foreach (Trs80Model2Key key in s_keys)
        {
            if (string.Equals(key.Name, name, StringComparison.OrdinalIgnoreCase)) { return key.Position; }
        }

        return null;
    }

    /// <summary>
    ///  Queues a key's code, if a key sends it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The codes typed stand for keys pressed and let go one after another as the program takes them, as text
    ///   pasted is typed, so none is dropped. Each goes out at the end of a scan once the keyboard's ring is empty, and,
    ///   as letting go of the last key pressed would, it stops REPEAT repeating a key held down.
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
    ///  Holds a key down on the keyboard's matrix, for the scan to find.
    /// </summary>
    /// <param name="position">The key's position: eight times its row plus its bit (<see cref="Position"/>).</param>
    /// <returns>Whether the keyboard has a key there.</returns>
    public bool Press(int position)
    {
        if (!HasKey(position)) { return false; }
        _held[position >> 3] |= (byte)(1 << (position & 7));
        return true;
    }

    /// <summary>
    ///  Lets go of a key <see cref="Press"/> held down.
    /// </summary>
    /// <param name="position">The key's position.</param>
    public void Release(int position)
    {
        if (!HasKey(position)) { return; }
        _held[position >> 3] &= (byte)~(1 << (position & 7));
    }

    /// <summary>
    ///  Lets go of every key held down.
    /// </summary>
    public void ReleaseAll() => Array.Clear(_held);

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
    ///  Advances one T-state: runs the keyboard's scan a row at a time, and latches a code it sent.
    /// </summary>
    internal void Tick()
    {
        _now++;
        if (_now == _latchAt)
        {
            Data = _sending;
            Ready = true;
            _latchAt = -1;
        }

        if (_now != _nextStep) { return; }

        _nextStep = _step switch
        {
            < Rows => _now + ((long)ReadRow(_step++) * KeyboardCycle),
            EndOfScanStep => EndScan(),
            SendTestStep => TestLatchToSend(),
            _ => TestLatchToRepeat()
        };
    }

    private static bool HasKey(int position) =>
        position is RepeatKey or RightShiftKey or CapsKey or LeftShiftKey or LockKey or ControlKey
            || (position is >= 0 and < Rows * 8 && s_positions[position] is not null);

    // A row's read ($01AD): finds the keys that changed and handles each, returning the cycles to the next row's read
    // or, after the last row, to the end of the scan.
    private int ReadRow(int row)
    {
        int next = row == Rows - 1 ? ToEndOfScan : ToNextRow;
        byte changed = (byte)(_held[row] ^ _keys[row]);
        if (changed == 0) { return RowRead + next; }

        int cycles = Debounce;
        for (int bit = 0; bit < 8; bit++)
        {
            cycles += BitCycles;
            if ((changed & (1 << bit)) == 0) { continue; }
            int position = (row * 8) + bit;
            cycles += (_held[row] & (1 << bit)) != 0 ? KeyDownAt(position) : KeyUpAt(position);
        }

        // RLC A ($0039) on the last bit's change leaves the carry clear when it did not change.
        if ((changed & 0x80) == 0) { _carry = false; }
        return cycles + Age() + 2 + next;
    }

    // A key going down ($0042): pushes it on the list of keys just pressed, and for a key other than a modifier
    // queues its code and makes it the last key, setting the flags that it is down and went down in this scan.
    private int KeyDownAt(int position)
    {
        int cycles = KeyDown;
        Push((byte)position);
        _keys[position >> 3] |= (byte)(1 << (position & 7));

        // ADD A,R7 in $0178.
        _carry = false;
        if ((position >> 3) == 2)
        {
            cycles += Modifier + 2;
            if (position == CapsKey)
            {
                _flags ^= CapsFlag;
                cycles += CapsToggle;
            }

            return cycles;
        }

        cycles += SetLastKey;
        _lastKey = (byte)position;
        _flags = (byte)((_flags & ~TimerFlag) | LastKeyFlag | PressedFlag);
        (byte next, bool wrap) = Next(_head);
        _carry = wrap;
        cycles += RingTest + (wrap ? Wrap : 0);
        if (next == _tail) { return cycles; }

        cycles += Lookup(position, out byte code);
        _ring[_head & 7] = code;
        _head = next;
        return cycles + Enqueue + (wrap ? Wrap : 0) + 2;
    }

    // A key let go ($0072): ignored while it is on the list of keys just pressed; else, read again, it is up, and the
    // last key let go clears the flags that it is down and that the timer runs.
    private int KeyUpAt(int position)
    {
        int cycles = KeyUp + Age() + SearchStart;
        _carry = false;
        int found = Array.IndexOf(_pressed, (byte)position);
        if (found >= 0) { return cycles + (found * SearchEntry) + SearchFound; }

        cycles += (_pressed.Length * SearchEntry) + ReadAgain + ((position & 7) * ReadAgainBit) + LetGo;

        // RRC A ($0091) on the key read up.
        _carry = true;
        _keys[position >> 3] &= (byte)~(1 << (position & 7));
        if (position != _lastKey) { return cycles; }

        _flags &= unchecked((byte)~(LastKeyFlag | TimerFlag));
        return cycles + LastKeyUp;
    }

    // The end of a scan ($00AD): with a code to send, goes on at the JT1 that tests the latch; else takes the
    // modifiers' state and runs REPEAT. Returns the time of the next step.
    private long EndScan()
    {
        _endStart = _now;
        int cycles = Age() + FlagsTest;
        if ((_flags & PressedFlag) == 0)
        {
            cycles += RingEmpty;
            if (_head != _tail || _typed.Count != 0)
            {
                _step = SendTestStep;
                _endCycles = cycles;
                return At(_endStart, cycles);
            }
        }

        return EndWithModifiers(cycles);
    }

    // JT1 at $00BB: sends the next code if the program has taken the last.
    private long TestLatchToSend()
    {
        int cycles = _endCycles + LatchTest;
        if (!Ready) { cycles += SendNext(_endStart, cycles); }
        return EndWithModifiers(cycles);
    }

    // The modifiers' state, from row 2 ($00C4-$00DB), and REPEAT ($00DC-$0101). Returns the time of the next step: the
    // JT1 that tests the latch before sending the last code again, or row 0's read.
    private long EndWithModifiers(int cycles)
    {
        long start = _endStart;
        _step = 0;

        // SHIFT clears LOCK.
        byte modifiers = _keys[2];
        cycles += Modifiers;
        _flags &= 0x96;
        if ((modifiers & 0x0A) != 0)
        {
            _flags = (byte)((_flags | ShiftFlag) & ~LockFlag);
            cycles += ShiftDown;
        }

        _flags |= (byte)(modifiers & (RepeatFlag | LockFlag | ControlFlag));

        if ((_flags & RepeatFlag) == 0)
        {
            // $00E0 with A clear: ADDC A,R2 adds the carry to the flags.
            StopTimerAt(At(start, cycles));
            AddFlags(0, _carry);
            return At(start, cycles + StopTimer + EndOfScanTail);
        }

        cycles += RepeatDown;
        if ((_flags & LastKeyFlag) == 0)
        {
            // From $00E9, with A the flags rotated left through the carry, which is now clear.
            StopTimerAt(At(start, cycles));
            AddFlags((byte)((_flags << 1) | (_carry ? 1 : 0)), carry: false);
            return At(start, cycles + StopTimer + EndOfScanTail);
        }

        cycles += LastKeyDown;
        _carry = (_flags & TimerFlag) != 0;
        if (!_carry)
        {
            SetTimerAt(At(start, cycles + 2));
            StartTimerAt(At(start, cycles + 3));
            _flags |= TimerFlag;
            return At(start, cycles + StartTimer + EndOfScanTail);
        }

        bool overflowed = TakeOverflowAt(At(start, cycles + 1));
        cycles += TestTimer;
        if (!overflowed) { return At(start, cycles + 2 + EndOfScanTail); }

        SetTimerAt(At(start, cycles + 2));
        cycles += ReloadTimer;
        _step = RepeatTestStep;
        _endCycles = cycles;
        return At(start, cycles);
    }

    // JT1 at $0102: sends the last code again if the program has taken the last, else puts it in the ring if there is
    // room. Returns the time of row 0's read.
    private long TestLatchToRepeat()
    {
        _step = 0;
        int cycles = _endCycles + LatchTest;
        if (!Ready)
        {
            Send(_endStart, cycles, _lastSent);
            return At(_endStart, cycles + SendCycles + Age() + 2 + EndOfScanTail);
        }

        (byte next, bool wrap) = Next(_head);
        _carry = wrap;
        cycles += RingTest + (wrap ? Wrap : 0);
        if (next != _tail)
        {
            _ring[_head & 7] = _lastSent;
            _head = next;
            cycles += 1 + Enqueue + (wrap ? Wrap : 0);
        }

        return At(_endStart, cycles + EndOfScanTail);
    }

    // Takes the next code, from the ring or else typed, and sends it ($00BD-$00C2), returning the cycles it takes.
    private int SendNext(long start, int cycles)
    {
        byte code;
        bool wrap = false;
        if (_head != _tail)
        {
            code = _ring[_tail & 7];
            (_tail, wrap) = Next(_tail);
        }
        else
        {
            // A key pressed and let go: the last key, and up.
            code = _typed.Dequeue();
            _lastKey = 0xFF;
            _flags &= unchecked((byte)~(LastKeyFlag | TimerFlag));
        }

        // The tail's step in $0149 leaves the carry, which the send's nine RRCs give back.
        _carry = wrap;
        int taken = TakeCode + (wrap ? Wrap : 0);
        Send(start, cycles + taken, code);
        return taken + SendCycles + Age();
    }

    // The send ($011A) called this many cycles into the end of the scan: the code latches as its stop bit ends.
    private void Send(long start, int cycles, byte code)
    {
        _sending = code;
        _lastSent = code;
        _latchAt = At(start, cycles + LatchCycles);
    }

    // ADDC A,R2 at $00E1, then ANL A,#$FD and MOV R2,A.
    private void AddFlags(byte value, bool carry)
    {
        int sum = value + _flags + (carry ? 1 : 0);
        _carry = sum > 0xFF;
        _flags = (byte)(sum & ~TimerFlag);
    }

    private static long At(long start, int cycles) => start + ((long)cycles * KeyboardCycle);

    // Counts the timer up to a time: every count at or before it.
    private void CountTimerTo(long time)
    {
        while (_timerRuns && _nextCount <= time)
        {
            if (++_timer == 0) { _overflowed = true; }
            _nextCount += TimerCount;
        }
    }

    // MOV T,A with $40.
    private void SetTimerAt(long time)
    {
        CountTimerTo(time);
        _timer = TimerStart;
    }

    // STRT T, which clears the prescaler.
    private void StartTimerAt(long time)
    {
        CountTimerTo(time);
        _timerRuns = true;
        _nextCount = time + TimerCount;
    }

    // STOP TCNT.
    private void StopTimerAt(long time)
    {
        CountTimerTo(time);
        _timerRuns = false;
    }

    // JTF, which clears the flag it tests.
    private bool TakeOverflowAt(long time)
    {
        CountTimerTo(time);
        bool overflowed = _overflowed;
        _overflowed = false;
        return overflowed;
    }

    // Counts a call of $019F, returning its cycles, and every third call ages the list of keys just pressed.
    private int Age()
    {
        if (--_aging != 0) { return AgeCall; }
        _aging = Aging;
        Push(0xFF);
        return AgeCall + AgingCycles;
    }

    // $0186: pushes a position, or $FF, on the list of keys just pressed, the oldest falling off.
    private void Push(byte position)
    {
        Array.Copy(_pressed, 1, _pressed, 0, _pressed.Length - 1);
        _pressed[^1] = position;
    }

    // $0167: a ring pointer's next place, $3F wrapping to $38 with the carry set, as the tail's $FF does.
    private static (byte Next, bool Wrap) Next(byte pointer)
    {
        int swapped = ((pointer << 4) | (pointer >> 4)) & 0xFF;
        int sum = swapped + 0x10;
        if (sum > 0xFF) { return (0x38, true); }
        return ((byte)(((sum << 4) | (sum >> 4)) & 0xFF), false);
    }

    // $01B4: the code from CTRL's table, else shift's (SHIFT or LOCK), else CAPS's, else the key's own, and its
    // cycles from the CALL.
    private int Lookup(int position, out byte code)
    {
        Trs80Model2Key key = s_positions[position] ?? default;
        if ((_flags & ControlFlag) != 0)
        {
            code = key.Control;
            return 18;
        }

        if ((_flags & (ShiftFlag | LockFlag)) != 0)
        {
            code = key.Shift;
            return 21;
        }

        if ((_flags & CapsFlag) != 0)
        {
            code = key.Caps;
            return 28;
        }

        code = key.Normal;
        return 26;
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

    private static Trs80Model2Key?[] Positions()
    {
        Trs80Model2Key?[] positions = new Trs80Model2Key?[Rows * 8];
        foreach (Trs80Model2Key key in s_keys) { positions[key.Position] = key; }
        return positions;
    }
}
