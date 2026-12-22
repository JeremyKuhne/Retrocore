// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  The 850 Interface Module posing as disk drive 1 while the computer boots, to give it the bootstrap.
/// </summary>
/// <remarks>
///  <para>
///   The OS asks for drive 1's status 28 times before it goes on without a disk. The module stays silent for 26, which a
///   drive would have answered, and answers from the 27th (850 Field Service Manual, "Bootstrap without disk drive").
///  </para>
///  <para>
///   The manual has it a drive "during the boot procedure" and doesn't say what ends that. Here it is five seconds after
///   the bootstrap's last sector is read, by when the bootstrap has the handler. BREAK or SYSTEM RESET while the handler
///   comes has the OS boot again, which works until then. After it, the module is a drive no more until the power goes
///   off and on.
///  </para>
/// </remarks>
internal sealed class Atari850BootDrive : IAtariSioDevice
{
    private const int FirstAnswered = 27;
    private const int SectorSize = 128;

    // In NTSC cycles; the manuals don't give the time, and the module has no disk to wait for.
    private const int NtscCommandCycles = 5_000;

    // Five seconds, for a handler that takes about one to arrive.
    private const int NtscBootCycles = 5 * 1_789_773;

    private readonly AtariBus _bus;
    private int _statuses;
    private long _bootEnds = long.MaxValue;

    /// <summary>
    ///  Constructs the drive the module poses as.
    /// </summary>
    /// <param name="bus">The machine's bus, for the clock.</param>
    internal Atari850BootDrive(AtariBus bus) => _bus = bus;

    /// <inheritdoc/>
    public byte DeviceId => 0x31;

    /// <summary>
    ///  Starts over, as power-on does.
    /// </summary>
    internal void PowerOn()
    {
        _statuses = 0;
        _bootEnds = long.MaxValue;
    }

    /// <inheritdoc/>
    bool IAtariSioDevice.Answers(byte command)
    {
        if (_bus.Cycles >= _bootEnds) { return false; }
        if (command == (byte)'S' && _statuses < FirstAnswered) { _statuses++; }
        return _statuses == FirstAnswered;
    }

    /// <inheritdoc/>
    int? IAtariSioDevice.Accept(byte command, ushort aux) => command switch
    {
        (byte)'S' => 0,
        (byte)'R' when aux != 0 && aux * SectorSize <= Atari850.Bootstrap.Length => 0,
        _ => null
    };

    /// <inheritdoc/>
    (bool Success, byte[] Data, int Cycles) IAtariSioDevice.Execute(byte command, ushort aux, ReadOnlySpan<byte> data, long cycle)
    {
        int cycles = (int)_bus.FromNtscCycles(NtscCommandCycles);

        // A drive's status: nothing wrong, the controller's register, the seconds a format takes, and 0.
        if (command == (byte)'S') { return (true, [0x00, 0xFF, 0x01, 0x00], cycles); }
        _bootEnds = aux * SectorSize == Atari850.Bootstrap.Length
            ? cycle + _bus.FromNtscCycles(NtscBootCycles)
            : long.MaxValue;

        return (true, Atari850.Bootstrap.Slice((aux - 1) * SectorSize, SectorSize).ToArray(), cycles);
    }
}
