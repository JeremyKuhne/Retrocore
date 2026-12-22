// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Kaypro;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The Kaypro II's CP/M 2.2 from the SDK's sources: the boot record, the command processor, the BDOS and the BIOS
///  assemble to the bytes on Kaypro's disk, and a disk made of them boots and keeps files.
/// </summary>
/// <remarks>
///  <para>
///   The digests are of <c>cpm22-rom149.img</c>'s system records; <see cref="SourcesMatchTheDisk"/> compares with the
///   disk itself and is inconclusive without it. The other tests need nothing external.
///  </para>
/// </remarks>
[TestClass]
public sealed class KayproCpmTests
{
    private const byte Formatted = 0xE5;

    // Where the system's second part goes on, after the first 16 records of track 1, which the directory has.
    private const int DirectoryOffset = 40 * 128;
    private const int DirectoryLength = 16 * 128;

    private static string Folder => Path.Join(AppContext.BaseDirectory, "Inputs", "Kaypro", KayproSdkModules.CpmFolder);

    /// <summary>
    ///  Each part assembles to the bytes on the disk.
    /// </summary>
    /// <param name="part">The part, a <see cref="KayproCpmPart"/>.</param>
    /// <param name="hash">The SHA-256 of its bytes.</param>
    [TestMethod]
    [DataRow((int)KayproCpmPart.BootRecord, "D7B301CFBB14C08EABB4F6B46C21193599C2F59849BA7E89242F2B82121B907D")]
    [DataRow((int)KayproCpmPart.CommandProcessor, "48AFA0549BC9D352D32FDAE41546471C28ABB3F2DA0C85E7207D45256158895E")]
    [DataRow((int)KayproCpmPart.Bdos, "29E95EDE86271A0E72F4BCEDA177B3126D2AD8617CA33392C4AB739B16859B14")]
    [DataRow((int)KayproCpmPart.Bios, "7ED9FE04ED8511BF6E0B0BBA8CD23D924F252E6F5AFB0155DC856A24EDC6947C")]
    public void SourcesAreByteIdentical(int part, string hash) =>
        Convert.ToHexString(SHA256.HashData(Bytes((KayproCpmPart)part))).Should().Be(hash);

    /// <summary>
    ///  With the disk present, its system records are the sources'.
    /// </summary>
    [TestMethod]
    public void SourcesMatchTheDisk()
    {
        string path = Path.Join(KayproTests.External, "cpm22-rom149.img");
        if (!File.Exists(path)) { Assert.Inconclusive("Set RETROCORE_KAYPRO to the Kaypro disks (cpm22-rom149.img)."); }
        byte[] disk = File.ReadAllBytes(path);
        byte[] built = SystemDisk();
        int end = SystemEnd;
        built.AsSpan(0, DirectoryOffset).SequenceEqual(disk.AsSpan(0, DirectoryOffset)).Should().BeTrue("track 0 is the system's");
        int second = DirectoryOffset + DirectoryLength;
        built.AsSpan(second, end - second).SequenceEqual(disk.AsSpan(second, end - second)).Should().BeTrue("track 1's records go on with it");
    }

    /// <summary>
    ///  A disk with nothing but the sources' system boots, saves, lists, renames, types and erases files, and warm boots.
    /// </summary>
    [TestMethod]
    public void SourceBuiltDiskBoots()
    {
        KayproMachine machine = Boot();
        KayproTests.Screen(machine).Should().Contain("KAYPRO II 64k CP/M vers 2.2");
        Command(machine, "DIR", "NO FILE");
        byte[] text = [.. "TYPED"u8, 0x1A];
        for (int index = 0; index < text.Length; index++)
        {
            machine.Bus.PokeRam((ushort)(0x0100 + index), text[index]);
        }

        Command(machine, "SAVE 1 ONE.COM", "");
        Command(machine, "TYPE ONE.COM", "TYPED");
        Command(machine, "save 40 two.txt", "");
        Command(machine, "DIR", "A: ONE      COM : TWO      TXT");
        Command(machine, "REN THREE.TXT=TWO.TXT", "");
        Command(machine, "REN ONE.COM=THREE.TXT", "FILE EXISTS");
        Command(machine, "ERA ONE.COM", "");
        Command(machine, "DIR *.*", "A: THREE    TXT");
        Command(machine, "USER 3", "");
        Command(machine, "DIR", "NO FILE");
        Command(machine, "NONE", "NONE?");
        Command(machine, "\u0003", "Warm Boot", enter: false);
        Command(machine, "USER 0", "");
        Command(machine, "DIR", "A: THREE    TXT");
    }

    /// <summary>
    ///  The call stack inside the BDOS names the function the caller asked for.
    /// </summary>
    [TestMethod]
    public void CallStackNamesTheBdosCall()
    {
        KayproMachine machine = Boot();
        KayproDebugTarget target = new(machine);
        long search = KayproSdkModules.AssembleCpm(KayproCpmPart.Bdos, Folder).Symbols["SearchFirst"];
        KayproTests.Type(machine, "DIR\r");
        for (int cycle = 0; target.ProgramCounter != search; cycle++)
        {
            cycle.Should().BeLessThan(KayproTiming.ClockHertz * 5, "DIR searches the directory");
            target.StepCycle();
        }

        DebugFrame[] frames = target.CallStack.Frames(target.Frame);
        frames.Skip(1).Select(caller => target.SystemCallMade(caller)).Should().Contain("BDOS 17, SEARCH_FOR_FIRST");
        target.SystemCallMade(frames[0]).Should().BeNull();
    }

    /// <summary>
    ///  The ROM's names are the ROM's while CP/M has it banked out, and CP/M's sources are there beside it.
    /// </summary>
    [TestMethod]
    public void TheRomsNamesStayTheRoms()
    {
        string sources = Path.Join(AppContext.BaseDirectory, "Inputs", "Kaypro");
        AssemblyResult rom = KayproSdkModules.AssembleMonitor(Path.Join(sources, KayproSdkModules.MonitorSource));
        KayproMachine machine = Boot();
        machine.Bus.BankRomOut();
        KayproDebugTarget target = new(machine) { MonitorImage = [.. rom.Sections[0].Bytes.Span] };
        DebugInfo debug = new();
        target.AddSdkModules(debug, sources);

        // WRITE isn't here, as it is also GW-BASIC's name for a routine of MBASIC's, whose module comes first.
        foreach (string name in (string[])["READ", "KEYBOARD_STATUS", "DISK_RESET", "SERIAL_STATUS"])
        {
            debug.Resolve(name, target).Should().Be(rom.Symbols[name], name);
        }

        debug.Resolve("SearchFirst", target).Should().Be(
            KayproSdkModules.AssembleCpm(KayproCpmPart.Bdos, Folder).Symbols["SearchFirst"]);
    }

    /// <summary>
    ///  The debugger's names for the BDOS's functions are the sources'.
    /// </summary>
    [TestMethod]
    public void BdosNamesAreTheSources()
    {
        IReadOnlyDictionary<string, long> symbols = KayproSdkModules.AssembleCpm(KayproCpmPart.Bdos, Folder).Symbols;
        const string Scope = "BdosFunction::";
        Dictionary<long, string> functions = symbols
            .Where(symbol => symbol.Key.StartsWith(Scope, StringComparison.Ordinal))
            .ToDictionary(symbol => symbol.Value, symbol => symbol.Key[Scope.Length..]);

        functions.Should().HaveCount(39);
        for (int number = 0; number <= byte.MaxValue; number++)
        {
            CpmBdos.Name((byte)number).Should().Be(functions.GetValueOrDefault(number));
        }
    }

    /// <summary>
    ///  Only a call of address 5 with CP/M's jump there is a BDOS call.
    /// </summary>
    /// <param name="call">The three bytes of the instruction, in hexadecimal.</param>
    /// <param name="jump">The byte at address 5.</param>
    /// <param name="function">C.</param>
    /// <param name="name">The name expected, or null.</param>
    [TestMethod]
    [DataRow("CD0500", 0xC3, 15, "BDOS 15, OPEN_FILE")]
    [DataRow("C40500", 0xC3, 9, "BDOS 9, PRINT_STRING")]
    [DataRow("CD0500", 0xC3, 38, "BDOS 38")]
    [DataRow("CD0500", 0xC3, 200, "BDOS 200")]
    [DataRow("CD0501", 0xC3, 15, null)]
    [DataRow("CD0600", 0xC3, 15, null)]
    [DataRow("C30500", 0xC3, 15, null)]
    [DataRow("CD0500", 0x00, 15, null)]
    public void NamesBdosCalls(string call, int jump, int function, string? name)
    {
        byte[] memory = new byte[0x10000];
        Convert.FromHexString(call).CopyTo(memory, 0x0200);
        memory[CpmBdos.Entry] = (byte)jump;
        CpmBdos.Call(0x0200, (byte)function, address => memory[address]).Should().Be(name);
    }

    private static int SystemEnd => DirectoryLength + 128 + 0x0800 + 0x0E00 + 0x0200;

    private static ReadOnlySpan<byte> Bytes(KayproCpmPart part) => KayproSdkModules.AssembleCpm(part, Folder).Sections[0].Bytes.Span;

    // A formatted disk with the system the sources build and no files.
    private static byte[] SystemDisk()
    {
        byte[] system = [.. Enum.GetValues<KayproCpmPart>().SelectMany(part => Bytes(part).ToArray())];
        byte[] disk = new byte[KayproFormat.SingleSidedLength];
        disk.AsSpan().Fill(Formatted);
        system.AsSpan(0, DirectoryOffset).CopyTo(disk);
        system.AsSpan(DirectoryOffset).CopyTo(disk.AsSpan(DirectoryOffset + DirectoryLength));
        return disk;
    }

    private static KayproMachine Boot()
    {
        KayproMachine machine = KayproTests.Create();
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadKaypro(SystemDisk(), ".img");
        machine.Drives[0].Insert(disk, "sources.img", format);
        machine.Reset();
        KayproTests.RunUntil(machine, "A>", seconds: 10);
        return machine;
    }

    // Clears the screen, types a command, and waits for its output, if any, and the next prompt.
    private static void Command(KayproMachine machine, string text, string output, bool enter = true)
    {
        // With the screen blank, only what comes after can match.
        for (int offset = 0; offset < KayproVideo.Rows * KayproVideo.LineBytes; offset++)
        {
            machine.Bus.Video.Write(offset, (byte)' ');
        }

        KayproTests.Type(machine, enter ? text + "\r" : text);
        if (output.Length != 0) { KayproTests.RunUntil(machine, output, seconds: 20); }
        KayproTests.RunUntil(machine, "\nA>", seconds: 20);
    }
}
