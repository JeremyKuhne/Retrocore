// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  Stands in for the keyboard microcontroller until the M50740 runs its own firmware: takes its commands from the
///  <see cref="AdbGlu"/> and answers them as documented, with no device on the Apple Desktop Bus, and gives the 65C816
///  the keys typed with <see cref="Type"/>.
/// </summary>
/// <remarks>
///  <para>
///   The commands and their lengths are from [2 ch. 9], by the numbers of <c>docs/backlog/AppleIIgs.md</c>, but for two
///   the book calls one byte long. ROM 01 follows Sync with the modes byte and the three configuration bytes
///   (<c>$FF850D</c>), as the book's description of what Sync sets suggests; and Transmit Two Bytes,
///   <c>$80</c>-<c>$BF</c>, is taken to be followed by the two bytes it sends.
///  </para>
///  <para>
///   Two things were seen in MAME, which runs the firmware, when ROM 01 started on it: it lists character sets 0 to 7
///   and keyboard layouts 0 to 9, the ten languages of [2 ch. 9, Table 9-2], and Sync keeps its RAM, where the ROM
///   leaves a mark at <c>$51</c>.
///  </para>
///  <para>
///   What this does not know, only the firmware does: the version number and its ROM read 0, and each byte takes
///   <see cref="BytePeriods"/>, a guess at its pace. Receive Bytes and Poll Device get the status byte for no
///   data, and the other commands to devices do nothing. The 10 milliseconds after which an unfinished command is given
///   up are not modeled.
///  </para>
/// </remarks>
internal sealed class AdbStandIn
{
    /// <summary>
    ///  The clock periods taken to take or give a byte: 100 microseconds.
    /// </summary>
    public const int BytePeriods = 1432;

    private readonly AdbGlu _glu;
    private readonly byte[] _ram = new byte[0x60];
    private readonly byte[] _configuration = new byte[3];
    private readonly List<byte> _command = [];
    private readonly Queue<byte> _answer = [];
    private readonly Queue<byte> _keys = [];
    private byte _modes;
    private ulong _ready;

    /// <summary>
    ///  Creates the microcontroller at power-up.
    /// </summary>
    /// <param name="glu">The registers it shares with the 65C816.</param>
    public AdbStandIn(AdbGlu glu)
    {
        _glu = glu;
        PowerUp();
    }

    /// <summary>
    ///  Gets how many typed keys the 65C816 has yet to take.
    /// </summary>
    public int KeysWaiting => _keys.Count + (_glu.KeyWaiting ? 1 : 0);

    /// <summary>
    ///  Gets the modes byte: the bits the Set Modes and Clear Modes commands change [2 ch. 9, Table 9-1].
    /// </summary>
    public byte Modes => _modes;

    /// <summary>
    ///  Gets the three configuration bytes: the devices' addresses, the character set and layout, and the repeat's
    ///  delay and rate [2 ch. 9].
    /// </summary>
    public ReadOnlySpan<byte> Configuration => _configuration;

    /// <summary>
    ///  Gets whether the Reset System command has been given; <see cref="Run"/> sets it once for each.
    /// </summary>
    public bool ResetRequested { get; private set; }

    /// <summary>
    ///  Types a key, which waits for those before it to be taken.
    /// </summary>
    /// <param name="code">The key's ASCII code.</param>
    public void Type(byte code) => _keys.Enqueue(code);

    /// <summary>
    ///  Gives up the command being taken and the answer being given, as a reset of the machine does.
    /// </summary>
    public void Reset()
    {
        _command.Clear();
        _answer.Clear();
    }

    /// <summary>
    ///  Does what is due: takes a command byte, gives an answer byte or gives a key.
    /// </summary>
    /// <param name="now">The time in clock periods.</param>
    public void Run(ulong now)
    {
        ResetRequested = false;
        if (now < _ready) { return; }
        if (_glu.CommandFull)
        {
            _ready = now + BytePeriods;
            _command.Add(_glu.TakeCommand());
            if (_command.Count > ArgumentCount(_command[0]))
            {
                Execute();
                _command.Clear();
            }

            return;
        }

        if (_answer.Count != 0 && !_glu.DataFull)
        {
            _ready = now + BytePeriods;
            _glu.SendData(_answer.Dequeue());
            return;
        }

        if (_keys.Count != 0 && !_glu.KeyWaiting)
        {
            _ready = now + BytePeriods;
            _glu.SendKey(_keys.Dequeue());
        }
    }

    // How many bytes follow a command's first [2 ch. 9].
    private static int ArgumentCount(byte command) => command switch
    {
        0x04 or 0x05 or 0x11 or 0x48 => 1,
        0x06 => 3,
        0x07 => 4,
        0x08 or 0x09 => 2,
        >= 0x49 and <= 0x4F => (command & 7) + 2,
        >= 0x80 and <= 0xBF => 2,
        _ => 0
    };

    private void PowerUp()
    {
        _modes = 0;
        _configuration[0] = 0x32;
        _configuration[1] = 0;
        _configuration[2] = 0;
        _answer.Clear();
        _keys.Clear();
    }

    private void Execute()
    {
        // A command's answer replaces what is left of the last one's.
        _answer.Clear();
        switch (_command[0])
        {
            case 0x02: PowerUp(); break;
            case 0x03: _keys.Clear(); break;
            case 0x04: _modes |= _command[1]; break;
            case 0x05: _modes &= (byte)~_command[1]; break;
            case 0x06: SetConfiguration(1); break;
            case 0x07:
                PowerUp();
                _modes = _command[1];
                SetConfiguration(2);
                break;
            case 0x08 when _command[1] < _ram.Length: _ram[_command[1]] = _command[2]; break;
            case 0x09:
                _answer.Enqueue(_command[2] == 0 && _command[1] < _ram.Length ? _ram[_command[1]] : (byte)0);
                break;
            case 0x0A: _answer.Enqueue(_modes); break;
            case 0x0B:
                foreach (byte value in _configuration) { _answer.Enqueue(value); }
                break;
            case 0x0C or 0x0D: _answer.Enqueue(0); break;
            case 0x0E: AnswerList(8); break;
            case 0x0F: AnswerList(10); break;
            case 0x10: ResetRequested = true; break;

            // Receive Bytes and Poll Device: a response with no bytes [2 ch. 9, Table 9-3].
            case 0x48 or >= 0xC0: _answer.Enqueue(0x80); break;
        }
    }

    // A count, then the numbers from 0.
    private void AnswerList(byte count)
    {
        _answer.Enqueue(count);
        for (byte i = 0; i < count; i++) { _answer.Enqueue(i); }
    }

    private void SetConfiguration(int first)
    {
        for (int i = 0; i < _configuration.Length; i++) { _configuration[i] = _command[first + i]; }
    }
}
