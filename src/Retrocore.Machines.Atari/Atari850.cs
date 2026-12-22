// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  The serial half of the 850 Interface Module: its four RS-232 ports and the handler for <c>R1:</c> to <c>R4:</c>
///  that it sends the computer. Its parallel port is <see cref="AtariPrinterPort"/>.
/// </summary>
/// <remarks>
///  <para>
///   The module answers the serial bus's commands in Atari's 850 Field Service Manual (appendix 1), with the settings
///   and status bytes of the 850 Technical Manual. No dump of its ROM is at hand, so its processor isn't emulated, and
///   the two programs it holds for the computer are this project's own, written from those manuals:
///   <c>Roms/SerialBootstrap.rom.asm</c> and <c>Roms/SerialHandler.rom.asm</c>.
///  </para>
///  <para>
///   The computer gets the handler in one of two ways. With no disk drive 1, the module poses as one when the computer
///   boots (<see cref="Atari850BootDrive"/>), and the OS runs the bootstrap. With one, a program on the disk, such as
///   DOS 2.0S's <c>AUTORUN.SYS</c>, asks for the bootstrap with POLL and BOOT (<see cref="AtariSerialPort"/>).
///  </para>
/// </remarks>
public sealed class Atari850
{
    /// <summary>
    ///  Where the bootstrap loads.
    /// </summary>
    internal const int BootstrapAddress = SerialBootstrap.Origin;

    private const int PortCount = 4;
    private const int SectorSize = 128;

    // The boot header's count of sectors.
    private const int SectorsOffset = 1;

    private static readonly byte[] s_handler = BuildHandler();
    private static readonly byte[] s_bootstrap = BuildBootstrap(s_handler.Length);

    private readonly Atari850BootDrive? _bootDrive;

    /// <summary>
    ///  Constructs the module and puts it on the serial bus.
    /// </summary>
    /// <param name="bus">The machine's bus.</param>
    /// <param name="bootable">Whether there is no disk drive 1, which the module then poses as.</param>
    internal Atari850(AtariBus bus, bool bootable)
    {
        AtariSerialPort[] ports = new AtariSerialPort[PortCount];
        for (int port = 0; port < PortCount; port++)
        {
            ports[port] = new(bus, port + 1);
            bus.Sio.Attach(ports[port]);
        }

        Ports = ports;
        if (!bootable) { return; }
        _bootDrive = new(bus);
        bus.Sio.Attach(_bootDrive);
    }

    /// <summary>
    ///  Gets the ports, <c>R1:</c> first.
    /// </summary>
    public IReadOnlyList<AtariSerialPort> Ports { get; }

    /// <summary>
    ///  Gets the bootstrap, whole disk sectors that load at <see cref="BootstrapAddress"/>.
    /// </summary>
    internal static ReadOnlySpan<byte> Bootstrap => s_bootstrap;

    /// <summary>
    ///  Gets what the bootstrap has the module send: the handler, its addresses counted from its start, and the table
    ///  of where they are.
    /// </summary>
    internal static ReadOnlySpan<byte> Handler => s_handler;

    /// <summary>
    ///  Resets the module, which the computer's power does.
    /// </summary>
    internal void PowerOn()
    {
        _bootDrive?.PowerOn();
        foreach (AtariSerialPort port in Ports) { port.PowerOn(); }
    }

    // The handler from its first copy. The words that differ from the second by a copy's size are the addresses in it.
    private static byte[] BuildHandler()
    {
        const int Size = SerialHandler.Second - SerialHandler.First;
        ReadOnlySpan<byte> second = SerialHandler.Bytes.Slice(SerialHandler.Second - SerialHandler.Origin, Size);
        byte[] handler = SerialHandler.Bytes.Slice(SerialHandler.First - SerialHandler.Origin, Size).ToArray();
        List<byte> table = [];
        int last = -1;
        for (int at = 0; at < Size; at++)
        {
            if (handler[at] == second[at]) { continue; }
            int address = handler[at] | (handler[at + 1] << 8);
            int distance = at - last;
            if ((second[at] | (second[at + 1] << 8)) != address + Size || distance > byte.MaxValue)
            {
                throw new InvalidOperationException($"The handler's byte ${at:X} can't be relocated.");
            }

            table.Add((byte)distance);
            last = at;
            address -= SerialHandler.First;
            handler[at++] = (byte)address;
            handler[at] = (byte)(address >> 8);
        }

        return [.. handler, .. table, 0];
    }

    // The bootstrap's sectors, with the sizes it asks for.
    private static byte[] BuildBootstrap(int length)
    {
        const int Size = SerialHandler.Second - SerialHandler.First;
        byte[] bootstrap = SerialBootstrap.Bytes[..(SerialBootstrap.Bytes[SectorsOffset] * SectorSize)].ToArray();
        Write(SerialBootstrap.Length, length);
        Write(SerialBootstrap.HandlerSize, Size);
        return bootstrap;

        void Write(int address, int value)
        {
            bootstrap[address - SerialBootstrap.Origin] = (byte)value;
            bootstrap[address - SerialBootstrap.Origin + 1] = (byte)(value >> 8);
        }
    }
}
