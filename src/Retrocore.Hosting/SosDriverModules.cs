// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Apple3;

namespace Retrocore.Hosting;

/// <summary>
///  Maps SOS's drivers to the SDK's sources as SOS loads them: each driver's source assembled for the address and
///  bank SOS moved it to.
/// </summary>
/// <remarks>
///  <para>
///   SOS's loader relocates each driver in SOS.DRIVER into a bank of its choosing and enters its devices in the
///   device manager's system device table: where each device's DIB has its name, and its bank. (SOS 1.0 puts them all
///   in the system bank, and its table has no banks.) A driver's code starts with its first DIB, so that DIB's name
///   says which source it is and its address where the code starts. The source is assembled there and maps in that
///   bank; as everywhere, a line applies only where memory holds its bytes.
///  </para>
/// </remarks>
internal sealed class SosDriverModules
{
    // A DIB: the link, the entry point, the device's name as a length and 15 characters, ..., the release at $1E.
    private const int DibName = 4;
    private const int DibRelease = 0x1E;

    // Each driver's first device, and the folders of the sources that can be it under Sos/Drivers: more than one
    // when drivers share a name, as the serial and parallel printer drivers and Titan's card's RAM disk drivers do, or
    // when a release has a source of its own, as the console and graphics drivers 1.00 do. The ProFile
    // driver is Apple's or MicroMagic and Quark's.
    // The Business BASIC 1.3 disk has both printer drivers, and calls the parallel one .PARALLEL.
    private static readonly Dictionary<string, string[]> s_sources = new(StringComparer.Ordinal)
    {
        [".CONSOLE"] = ["Console", "Console10"],
        [".RS232"] = ["Rs232"],
        [".PRINTER"] = ["Printer", "Parallel"],
        [".PARALLEL"] = ["Parallel"],
        [".GRAFIX"] = ["Grafix", "Grafix10"],
        [".AUDIO"] = ["Audio"],
        [".SILENTYPE"] = ["Silentype"],
        [".PROFILE"] = ["Profile", "ProfileCache"],
        [".FMTD1"] = ["Fmtd1"],
        [".TCLOCK"] = ["Tclock"],
        [".RAM"] = ["Ram", "TitanRam"]
    };

    private readonly Apple3DebugTarget _target;
    private readonly Apple3Bus _bus;
    private readonly string _drivers;

    // Where each release's kernel has its device table.
    private readonly Dictionary<int, SosDeviceTable> _tables = [];
    private readonly HashSet<(string Name, ushort Dib, byte Bank, int Release)> _mapped = [];

    /// <summary>
    ///  Gets the discovered console input profile, if one has been loaded.
    /// </summary>
    internal SosConsoleInput? Console { get; private set; }

    /// <summary>
    ///  Prepares to map drivers for whichever kernel is in memory.
    /// </summary>
    /// <param name="target">The machine running SOS.</param>
    /// <param name="kernels">
    ///  The releases of SOS's kernel (<see cref="Apple3DebugTarget.SosInMemory"/>), assembled, for the device table's
    ///  addresses in each.
    /// </param>
    /// <param name="drivers">The <c>Sos/Drivers</c> folder.</param>
    internal SosDriverModules(
        Apple3DebugTarget target,
        ReadOnlySpan<(int Version, AssemblyResult Kernel)> kernels,
        string drivers)
    {
        _target = target;
        _bus = target.Machine.Bus;
        _drivers = drivers;
        foreach ((int version, AssemblyResult kernel) in kernels)
        {
            var symbols = kernel.SymbolDefinitions.ToDictionary(symbol => symbol.Name, symbol => symbol.Value);
            ushort highest = Symbol(symbols, "DEVMGR::MAX_DNUM");
            if (version == 100)
            {
                // SOS 1.0 keeps the addresses as words, and loads every driver into the system bank.
                ushort words = Symbol(symbols, "DEVMGR::SDT_DIB");
                _tables.Add(version, new(highest, words, (ushort)(words + 1), DibStride: 2, Symbol(symbols, "SYSGLOB::SYSBANK"), BankStride: 0));
                continue;
            }

            ushort low = Symbol(symbols, "DEVMGR::SDT_DIBL");
            ushort high = Symbol(symbols, "DEVMGR::SDT_DIBH");
            _tables.Add(version, new(highest, low, high, DibStride: 1, Symbol(symbols, "DEVMGR::SDT_BANK"), BankStride: 1));
        }
    }

    /// <summary>
    ///  Adds a module for each driver SOS has loaded since the last call.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <returns>Whether it added any.</returns>
    internal bool Scan(DebugInfo debug)
    {
        if (RunningTable is not { } table) { return false; }
        int devices = _bus.Peek(table.Highest);
        bool added = false;
        for (int device = 1; device <= devices && device < 25; device++)
        {
            // The table points at each DIB's name, 4 bytes into it.
            ushort dib = (ushort)(NameAddress(table, device) - DibName);
            byte bank = Bank(table, device);
            if (dib is < 0x2000 or > 0x9FE0) { continue; }

            string name = DeviceName(bank, dib);
            int release = _bus.PeekBank(bank, (ushort)(dib + DibRelease)) | (_bus.PeekBank(bank, (ushort)(dib + DibRelease + 1)) << 8);
            if (!s_sources.TryGetValue(name, out string[]? folders)) { continue; }
            if (!_mapped.Add((name, dib, bank, release))) { continue; }

            foreach (string folder in folders)
            {
                string root = Path.Join(_drivers, folder, folder + ".asm");
                if (!SdkFiles.Exists(root) || Assemble(root, folder, dib, release) is not { } driver) { continue; }
                if (!LoadedCode.Matches(driver, _bus, bank)) { continue; }

                debug.Add(new SourceMapModule(driver, _bus.BankArea(bank)));
                if (name == ".CONSOLE" && release is 0x1300 or 0x1310)
                {
                    int slot = device;
                    Console = SosConsoleInput.Create(_target, driver, dib, bank, release, () =>
                        RunningTable is { } running
                            && slot <= _bus.Peek(running.Highest)
                            && Bank(running, slot) == bank
                            && NameAddress(running, slot) == dib + DibName
                            && DeviceName(bank, dib) == ".CONSOLE");
                }

                added = true;
                break;
            }
        }

        return added;
    }

    // The device table of the kernel in memory, which is in place once SYSGLOB's version text is; null for none.
    private SosDeviceTable? RunningTable =>
        _tables.TryGetValue(_target.SosInMemory, out SosDeviceTable table) ? table : null;

    // Where a device's DIB has its name, as the table points at it.
    private int NameAddress(SosDeviceTable table, int device) =>
        _bus.Peek((ushort)(table.DibLow + (device * table.DibStride)))
            | (_bus.Peek((ushort)(table.DibHigh + (device * table.DibStride))) << 8);

    // The bank a device's driver is in.
    private byte Bank(SosDeviceTable table, int device) =>
        _bus.Peek((ushort)(table.Bank + (device * table.BankStride)));

    private string DeviceName(byte bank, ushort dib)
    {
        int length = _bus.PeekBank(bank, (ushort)(dib + DibName)) & 0x0F;
        Span<char> name = stackalloc char[length];
        for (int index = 0; index < length; index++)
        {
            name[index] = (char)(_bus.PeekBank(bank, (ushort)(dib + DibName + 1 + index)) & 0x7F);
        }

        return new string(name);
    }

    // The driver's source assembled with its code at the DIB's address, as the build the DIB's release names when the
    // source has several: $1120 is 1.12, VERSION 112. A release the source doesn't have gets the build before it, or
    // the oldest, which the code in memory then decides on.
    private static AssemblyResult? Assemble(string root, string folder, ushort origin, int release)
    {
        string text = SdkFiles.ReadAllText(root);
        string path = root;
        if (folder is "Console" or "Rs232" or "Printer" or "Grafix" or "Silentype" or "Fmtd1")
        {
            int version = ((release >> 12) * 100) + (((release >> 8) & 0x0F) * 10) + ((release >> 4) & 0x0F);
            path = Path.Join(Path.GetDirectoryName(root), $"_{folder}{version}.asm");
            text = $"VERSION = {version}\n.include \"{Path.GetFileName(root)}\"\n";
        }

        AssemblyOptions options = new("Mos6502", origin, 0x10000 - origin)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(text, path), options, symbols: true);
        return result.Success ? result : null;
    }

    private static ushort Symbol(Dictionary<string, long> symbols, string name) =>
        symbols.TryGetValue(name, out long value)
            ? checked((ushort)value)
            : throw new InvalidDataException($"SOS's kernel source has no {name}.");
}
