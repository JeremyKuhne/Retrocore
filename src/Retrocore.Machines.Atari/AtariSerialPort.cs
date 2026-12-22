// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Atari;

/// <summary>
///  One of the 850 Interface Module's four RS-232 ports, at the level of the serial bus's commands: a device of its own
///  on the bus, <c>$50</c> for <c>R1:</c> to <c>$53</c> for <c>R4:</c>.
/// </summary>
/// <remarks>
///  <para>
///   A block (WRITE) goes out at the port's speed, in its word size, before the command completes. Concurrent I/O
///   (START CONCURRENT) joins the port to the bus until the command line is next asserted: the bytes the computer sends
///   go out as they come, and the line's characters come in at the port's speed. The module copies the line's level, so
///   the speed is POKEY's own; here a character goes across whole, whatever POKEY is set to. Characters of fewer than 8
///   bits come in with their high bits set, and only at 300 baud or less with the port open for input alone (850
///   Technical Manual, sections 4 and 13).
///  </para>
///  <para>
///   What the port sends goes to <see cref="Device"/>, whose file the host names with Record, and the host's characters
///   come through <see cref="Sender"/>, which holds them until the port is joined to the bus for input.
///  </para>
///  <para>
///   The commands and their data are the 850 Field Service Manual's (appendix 1), and the settings' bits are those of
///   the Technical Manual's XIO commands. What neither gives is this model's reading: WRITE's AUX1 is the characters in
///   its block, and START CONCURRENT's AUX1 is the open mode. TEST, whose data isn't given, is refused.
///  </para>
/// </remarks>
public sealed class AtariSerialPort : IAtariSioDevice, ISerialLine
{
    private const byte Boot = 0x21;
    private const byte Download = 0x26;
    private const byte Poll = 0x3F;
    private const byte Control = 0x41;
    private const byte Configure = 0x42;
    private const byte Status = 0x53;
    private const byte Write = 0x57;
    private const byte StartConcurrent = 0x58;

    private const int BlockSize = 64;

    // The status's error bits that the module keeps (Technical Manual, table 10-1).
    private const byte IllegalCombination = 0x08;
    private const byte NotReady = 0x04;
    private const byte CommandError = 0x01;

    // The open mode's directions, in START CONCURRENT's AUX1.
    private const int ReadMode = 0x04;
    private const int WriteMode = 0x08;

    // The fastest speed for input of fewer than 8 bits, and the one the module sends those characters on at, which is
    // this model's choice: they come to the computer in 8 bits, so it has to be faster.
    private const int ShortInputMillibaud = 300_000;
    private const int ShortInputForwardMillibaud = 600_000;

    // AUDCTL: channels 1 and 2 joined, and 3 and 4, both on the 1.79 MHz clock.
    private const byte JoinedChannels = 0x78;

    // AUDC: pure tone at no volume.
    private const byte Silent = 0xA0;

    private const int NtscCommandCycles = 1_000;

    // Table B-1, in thousandths of a baud.
    private static readonly int[] s_millibauds =
    [
        300_000, 45_500, 50_000, 56_875, 75_000, 110_000, 134_500, 150_000,
        300_000, 600_000, 1_200_000, 1_800_000, 2_400_000, 4_800_000, 9_600_000, 9_600_000
    ];

    private readonly AtariBus _bus;
    private readonly int _number;

    // The lines' bits in the status, DSR, CTS then CRX: the high one of each pair is on now.
    private readonly byte _present;
    private byte _errors;
    private byte _settings;
    private byte _monitored;
    private int _mode;
    private bool _changed;

    /// <summary>
    ///  Constructs a port.
    /// </summary>
    /// <param name="bus">The machine's bus.</param>
    /// <param name="number">The port, 1-4.</param>
    internal AtariSerialPort(AtariBus bus, int number)
    {
        _bus = bus;
        _number = number;

        // Port 1 has all three lines, 2 and 3 only DSR, and 4 none; those that aren't there are always on.
        _present = number switch
        {
            1 => 0xFC,
            4 => 0x00,
            _ => 0xC0
        };

        Device = OutputDevice.SerialPort(
            $"serial{number}",
            $"R{number}:",
            "RS-232 port on the 850 Interface Module",
            $"Serial bus, device ${DeviceId:X2}");

        Sender = new(this);
        Device.Input = Sender;
    }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file, and through its input the host's characters.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters.
    /// </summary>
    public SerialSender Sender { get; }

    /// <summary>
    ///  Gets or sets whether the far end of the line is a ready device, which asserts DSR, CTS and CRX (carrier) on the
    ///  ports that have them. It is by default.
    /// </summary>
    public bool FarEndReady
    {
        get;
        set
        {
            _changed |= field != value;
            field = value;
        }
    } = true;

    /// <summary>
    ///  Gets whether the port asserts DTR. Port 4 has no such line.
    /// </summary>
    public bool DataTerminalReady { get; private set; }

    /// <summary>
    ///  Gets whether the port asserts RTS. Only port 1 has the line.
    /// </summary>
    public bool RequestToSend { get; private set; }

    /// <summary>
    ///  Gets whether the port holds its data line at SPACE, a break.
    /// </summary>
    public bool Break { get; private set; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <inheritdoc/>
    public byte DeviceId => (byte)(0x4F + _number);

    /// <inheritdoc/>
    public int CyclesPerCharacter =>
        (int)((1 + WordSize + StopBits) * 1000L * AtariTiming.CpuHertz(_bus.Standard) / Millibaud);

    /// <inheritdoc/>
    public bool CanReceive => _bus.Sio.Joined == this && (_mode & ReadMode) != 0;

    private int Millibaud => s_millibauds[_settings & 0x0F];

    private int WordSize => 8 - ((_settings >> 4) & 3);

    private int StopBits => (_settings & 0x80) != 0 ? 2 : 1;

    // The lines now, each a pair of bits in the status: on now, and on or off ever since the last status.
    private byte Lines
    {
        get
        {
            byte steady = FarEndReady ? (byte)0xFC : (byte)0x00;
            byte changed = FarEndReady ? (byte)0xA8 : (byte)0x54;
            return (byte)(((_changed ? changed : steady) & _present) | (0xFC & ~_present) | 0x01);
        }
    }

    /// <inheritdoc/>
    public void Receive(byte value) => _bus.Pokey.ReceiveByte((byte)(value | ~WordMask));

    private int WordMask => (1 << WordSize) - 1;

    /// <summary>
    ///  Takes a byte the computer sends while the port is joined to the bus.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void FromComputer(byte value)
    {
        if ((_mode & WriteMode) != 0) { Send(value); }
    }

    /// <summary>
    ///  Resets the port to the settings it has at power-on: 300 baud, 8 bits, 1 stop bit, no lines checked, DTR and RTS
    ///  off. The far end of the line keeps what waits there.
    /// </summary>
    internal void PowerOn()
    {
        _errors = 0;
        _settings = 0;
        _monitored = 0;
        _mode = 0;
        _changed = false;
        DataTerminalReady = false;
        RequestToSend = false;
        Break = false;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Port 1 alone answers POLL, for the module, as DOS 2.0S's <c>AUTORUN.SYS</c> polls it. The manual doesn't say
    ///   which ports do.
    ///  </para>
    /// </remarks>
    bool IAtariSioDevice.Answers(byte command) => command != Poll || _number == 1;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Blocks of words shorter than 8 bits go out at any speed: the manual says that they are for 300 baud or less, and
    ///   gives an error for more only with concurrent I/O.
    ///  </para>
    /// </remarks>
    int? IAtariSioDevice.Accept(byte command, ushort aux)
    {
        // The errors are the last command's, but a status command returns them first.
        if (command == Status) { return 0; }
        _errors = 0;
        switch (command)
        {
            case Boot or Download or Poll or Control or Configure:
                return 0;
            case Write when (byte)aux <= BlockSize:
                return IsReady() ? BlockSize : null;
            case StartConcurrent when (aux & (ReadMode | WriteMode)) != 0:
                if (WordSize != 8 && ((aux & WriteMode) != 0 || Millibaud > ShortInputMillibaud))
                {
                    _errors = IllegalCombination | CommandError;
                    return null;
                }

                return IsReady() ? 0 : null;
            default:
                _errors = CommandError;
                return null;
        }
    }

    /// <inheritdoc/>
    (bool Success, byte[] Data, int Cycles) IAtariSioDevice.Execute(byte command, ushort aux, ReadOnlySpan<byte> data, long cycle)
    {
        int cycles = (int)_bus.FromNtscCycles(NtscCommandCycles);
        switch (command)
        {
            case Boot:
                return (true, Atari850.Bootstrap.ToArray(), cycles);
            case Download:
                return (true, Atari850.Handler.ToArray(), cycles);
            case Poll:
                return (true, PollAnswer(), cycles);
            case Status:
                byte[] status = [_errors, Lines];
                _errors = 0;
                _changed = false;
                return (true, status, cycles);
            case Control:
                if ((aux & 0x80) != 0) { DataTerminalReady = (aux & 0x40) != 0 && _number != 4; }
                if ((aux & 0x20) != 0) { RequestToSend = (aux & 0x10) != 0 && _number == 1; }
                if ((aux & 0x02) != 0) { Break = (aux & 0x01) == 0; }
                return (true, [], cycles);
            case Configure:
                _settings = (byte)aux;
                _monitored = (byte)((aux >> 8) & 0x07);
                return (true, [], cycles);
            case Write:
                foreach (byte value in data[..(byte)aux]) { Send((byte)(value & WordMask)); }
                return (true, [], cycles + ((byte)aux * CyclesPerCharacter));
            default:
                _mode = aux & (ReadMode | WriteMode);
                _bus.Sio.Join(this);
                return (true, PokeySettings(), cycles);
        }
    }

    // Whether the lines the settings say to check are on, or else the error. Table B-4's bits are DSR, CTS and CRX, high
    // to low, which are the high bits of the pairs in the status.
    private bool IsReady()
    {
        int monitored = ((_monitored & 0x04) << 5) | ((_monitored & 0x02) << 4) | ((_monitored & 0x01) << 3);
        if (FarEndReady || (monitored & _present) == 0) { return true; }
        _errors = NotReady;
        return false;
    }

    // The device control block for BOOT, which the program that polls copies to $0300 and gives SIO.
    private static byte[] PollAnswer()
    {
        const byte Receive = 0x40;
        const byte Timeout = 5;
        const int Address = Atari850.BootstrapAddress;
        int length = Atari850.Bootstrap.Length;
        return
        [
            0x50, 1, Boot, Receive, Address & 0xFF, Address >> 8, Timeout, 0, (byte)length, (byte)(length >> 8), 0, 0
        ];
    }

    // POKEY's AUDF1 to AUDCTL for the port's speed: output by channels 1 and 2 and input by 3 and 4. A joined pair on the
    // 1.79 MHz clock divides it by 2 x (N + 7) (Hardware Manual). The module's part knows only the NTSC clock.
    private byte[] PokeySettings()
    {
        int millibaud = WordSize == 8 ? Millibaud : ShortInputForwardMillibaud;
        long divisor = ((AtariTiming.CpuHertz(AtariVideoStandard.Ntsc) * 1000L) + millibaud) / (2L * millibaud) - 7;
        byte low = (byte)divisor;
        byte high = (byte)(divisor >> 8);
        return [low, Silent, high, Silent, low, Silent, high, Silent, JoinedChannels];
    }

    private void Send(byte value)
    {
        Device.Send(value);
        Transmitted?.Invoke(value);
    }
}
