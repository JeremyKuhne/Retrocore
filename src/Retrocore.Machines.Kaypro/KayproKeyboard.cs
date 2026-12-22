// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Kaypro;

/// <summary>
///  The Kaypro II's detachable keyboard: a serial device on the SIO's channel B that sends each key's code, clicks as
///  it does, and sounds its bell for a <c>$04</c>.
/// </summary>
/// <remarks>
///  <para>
///   Typed codes wait in a queue and go to the SIO one at a time, each a short gap after the program reads the last,
///   so none is lost. The real keyboard sends at 300 baud, about 30 characters a second; the gap here is shorter,
///   as a program cannot tell. A Ctrl+C drops the codes queued ahead of it, and one the SIO holds unread.
///  </para>
///  <para>
///   What the program sends the keyboard is a command, by the lowest bit set of its bits 0-4: bit 1 a short beep,
///   bit 2 the bell, bit 3 no more key clicks, bit 4 a <c>$AA</c> in reply, and with none of the five set, key clicks
///   again. These are from reading the keyboard's 8048 program, as Kaypro's manuals name only the bell. Bit 0 puts the
///   byte on the lines that select the keys' columns, which does nothing here.
///  </para>
/// </remarks>
public sealed class KayproKeyboard
{
    /// <summary>
    ///  The code that sounds the keyboard's bell.
    /// </summary>
    public const byte BellCode = 0x04;

    /// <summary>
    ///  The codes of the cursor keys (up, down, left, right).
    /// </summary>
    public static ReadOnlySpan<byte> CursorKeys => [0xF1, 0xF2, 0xF3, 0xF4];

    /// <summary>
    ///  What the keyboard answers a command with bit 4 set.
    /// </summary>
    public const byte Reply = 0xAA;

    private const byte InterruptCode = 0x03;

    // The lengths of the sounds, in half cycles of 900 a second: 283, 110 and 10 ms. The 8048 counts 255, 100 and 10
    // interrupts and turns its bit over on each, but the bit rests high, so an even count's last turn only puts it back.
    private const int BellHalfCycles = 255;
    private const int BeepHalfCycles = 99;
    private const int ClickHalfCycles = 9;

    // A character's ten bits at 300 baud, the least between two clicks when codes are pasted.
    private const int ClickCycles = KayproTiming.ClockHertz / 30;

    private const int Channel = 1;
    private const int GapCycles = 2 * KayproTiming.CyclesPerMillisecond;

    private readonly Queue<byte> _typed = new();
    private readonly Z80Sio _sio;
    private bool _delivered;
    private int _wait;
    private int _clickWait;
    private bool _silentKeys;

    /// <summary>
    ///  Creates the keyboard on the SIO.
    /// </summary>
    /// <param name="sio">The SIO, whose channel B the keyboard is on.</param>
    internal KayproKeyboard(Z80Sio sio)
    {
        _sio = sio;
    }

    /// <summary>
    ///  Gets whether codes are still on their way to the program.
    /// </summary>
    public bool IsTyping => _typed.Count != 0 || _sio.ReceiveFull(Channel);

    /// <summary>
    ///  Gets the times the bell has sounded.
    /// </summary>
    public int Bells { get; private set; }

    /// <summary>
    ///  Gets the keyboard's speaker.
    /// </summary>
    public KayproSpeaker Speaker { get; } = new();

    /// <summary>
    ///  Types a key's code. A Ctrl+C interrupts: it drops the codes still queued, such as the rest of a paste, and
    ///  takes the place of one the SIO holds unread, so it is the next key the program reads.
    /// </summary>
    /// <param name="code">The code, such as ASCII or one of <see cref="CursorKeys"/>.</param>
    public void Type(byte code)
    {
        if (code != InterruptCode)
        {
            _typed.Enqueue(code);
            return;
        }

        _typed.Clear();
        if (_sio.ReceiveFull(Channel)) { Send(code); }
        else { _typed.Enqueue(code); }
    }

    /// <summary>
    ///  Takes a command the SIO sends the keyboard.
    /// </summary>
    /// <param name="value">The command: <see cref="BellCode"/> sounds the bell.</param>
    internal void Receive(byte value)
    {
        switch (value & -value & 0x1F)
        {
            case 0x02:
                Speaker.Sound(BeepHalfCycles);
                break;
            case BellCode:
                Bells++;
                Speaker.Sound(BellHalfCycles);
                break;
            case 0x08:
                _silentKeys = true;
                break;
            case 0x10:
                _typed.Enqueue(Reply);
                break;
            case 0:
                _silentKeys = false;
                break;
        }
    }

    /// <summary>
    ///  Runs for a T-state: hands the next code to the SIO once the last has been read and the gap has passed.
    /// </summary>
    internal void Tick()
    {
        Speaker.Tick();
        if (_clickWait > 0) { _clickWait--; }
        if (_sio.ReceiveFull(Channel))
        {
            _delivered = true;
            return;
        }

        if (_delivered)
        {
            _delivered = false;
            _wait = GapCycles;
        }

        if (_wait > 0)
        {
            _wait--;
            return;
        }

        if (_typed.TryDequeue(out byte code)) { Send(code); }
    }

    // Sends the program a code and clicks, but not over another sound.
    private void Send(byte code)
    {
        _sio.Receive(Channel, code);
        if (_silentKeys || _clickWait > 0 || Speaker.IsSounding) { return; }
        Speaker.Sound(ClickHalfCycles);
        _clickWait = ClickCycles;
    }
}
