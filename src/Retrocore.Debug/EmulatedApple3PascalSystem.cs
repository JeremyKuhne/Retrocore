// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple3;
using Retrocore.Media;

namespace Retrocore.Debug;

/// <summary>
///  Apple III Pascal running on an emulated Apple III, driven from its keyboard: its system disk (/PASCAL1) in the
///  built-in drive, its tools (/PASCAL2, with the Compiler, Assembler and Linker) in .D2, and a work volume in .D3.
/// </summary>
/// <remarks>
///  <para>
///   The boot ROM is the SDK's <c>BootRom.asm</c>, which is byte-identical to Apple's, and the disk sequencer the
///   Disk II's <c>Sequencer16.asm</c>, the same chip.
///  </para>
///  <para>
///   A ProFile, when given, is in slot 4, and /PASCAL1's <c>SOS.DRIVER</c> has the SDK's <c>.PROFILE</c>, Apple's
///   1.30 set for slot 4, in place of <c>.SILENTYPE</c>, whose room it takes; Apple's image is left as it was.
///  </para>
/// </remarks>
internal sealed class EmulatedApple3PascalSystem
{
    /// <summary>
    ///  The command line's prompt, as the system shows it.
    /// </summary>
    internal const string CommandLine = "Command: E(dit, R(un, F(ile";

    // The slot of the ProFile's card: where the SDK's .PROFILE looks, as the System Utilities disk's does.
    private const int ProFileSlot = 4;

    private readonly Apple3Machine _machine;
    private readonly Apple3PascalReadSkip? _readSkip;

    /// <summary>
    ///  Gets the number of tools-disk sectors whose transfer and decoding were skipped.
    /// </summary>
    internal int SkippedToolSectors => _readSkip?.SectorsRead ?? 0;

    /// <summary>
    ///  Boots Pascal, to its command line.
    /// </summary>
    /// <param name="system">/PASCAL1's image, as a 140K <c>.dsk</c>.</param>
    /// <param name="tools">/PASCAL2's image.</param>
    /// <param name="work">The work volume's image, whose files the work reads and writes.</param>
    /// <param name="roms">The SDK's sources, or null for the copy beside the host.</param>
    /// <param name="output">
    ///  A fourth volume's image, in .D4, for output too big to go beside the work; null for none.
    /// </param>
    /// <param name="prefix">
    ///  Whether to make /WORK the prefix with the Filer, for names without a volume; Apple III Pascal 1.0's Filer, on
    ///  its damaged first disk, cannot.
    /// </param>
    /// <param name="skipToolReads">Whether to skip supported .D2 reads from the private tools image.</param>
    /// <param name="proFile">A ProFile's image, its blocks in order, for slot 4; null for none.</param>
    /// <exception cref="TimeoutException">The system never booted.</exception>
    public EmulatedApple3PascalSystem(
        byte[] system,
        byte[] tools,
        byte[] work,
        string? roms,
        byte[]? output = null,
        bool prefix = true,
        bool skipToolReads = false,
        byte[]? proFile = null)
    {
        string sources = Apple3SdkModules.Directory(roms);
        if (proFile is not null)
        {
            system = WithProFileDriver(system, roms);
        }

        var boot = Apple3SdkModules.AssembleBootRom(Path.Join(sources, "BootRom.asm"));
        string sequencerSource = SdkModules.DiskIIPath("Sequencer16.asm", Path.GetDirectoryName(sources));
        if (!File.Exists(sequencerSource)) { sequencerSource = SdkModules.DiskIIPath("Sequencer16.asm"); }
        byte[] sequencer = SdkModules.AssembleDiskII(sequencerSource, origin: 0).Sections[0].Bytes.ToArray();

        _machine = new(new Apple3Roms(boot.Sections[0].Bytes.ToArray(), sequencer), ramKilobytes: 256);
        byte[][] disks = output is null ? [system, tools, work] : [system, tools, work, output];
        for (int drive = 0; drive < disks.Length; drive++)
        {
            WozDisk media = SectorDiskConverter.Convert(disks[drive], proDosOrder: false);
            media.IsWriteProtected = false;
            _machine.Drives[drive].Insert(media, $"DISK{drive + 1}", "DSK");
        }

        if (proFile is not null)
        {
            _machine.Bus.InstallProFile(ProFileSlot).Drive.Insert(new MemoryBlockDevice(proFile, isReadOnly: false), "profile", "PO");
        }

        if (skipToolReads)
        {
            _readSkip = Apple3PascalReadSkip.Prepare(_machine, system, tools, boot, sequencer, sources);
        }

        if (WaitFor(["Based on  U.C.S.D. Pascal II.1"], seconds: 120) is null)
        {
            throw new TimeoutException($"Pascal never booted:\n{Screen}");
        }

        Type("\n");
        if (WaitFor([CommandLine], seconds: 60) is null)
        {
            throw new TimeoutException($"Pascal never reached its command line:\n{Screen}");
        }

        Run(tenths: 10);
        if (!prefix) { return; }

        // Names without a volume, such as a unit's code file a source's (*$U*) names, are /WORK's.
        Type("F");
        Expect("Filer:");
        Type("P");
        Expect("Prefix");
        Type("/WORK\n");
        Expect("Prefix is /WORK");
        Type("Q");
        Expect(CommandLine);
        Run(tenths: 10);
    }

    private void Expect(string text)
    {
        if (WaitFor([text], seconds: 60) is null)
        {
            throw new TimeoutException($"Pascal never showed {text}:\n{Screen}");
        }
    }

    /// <summary>
    ///  Gets the text screen.
    /// </summary>
    public string Screen => string.Join('\n', _machine.ReadTextScreen());

    /// <summary>
    ///  Types keys, a carriage return for <c>\n</c>.
    /// </summary>
    /// <param name="keys">The keys.</param>
    public void Type(string keys)
    {
        foreach (char key in keys) { _machine.Bus.QueueKey(key == '\n' ? (byte)13 : (byte)key); }
    }

    /// <summary>
    ///  Runs until the screen shows one of the texts.
    /// </summary>
    /// <param name="texts">The texts, as the screen shows them.</param>
    /// <param name="seconds">How long to wait, in the machine's time.</param>
    /// <returns>The text it showed, or null when it showed none in time.</returns>
    public string? WaitFor(string[] texts, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10; tenth++)
        {
            string screen = Screen;
            foreach (string text in texts)
            {
                if (screen.Contains(text, StringComparison.Ordinal)) { return text; }
            }

            Run(tenths: 1);
        }

        return null;
    }

    /// <summary>
    ///  Runs the machine.
    /// </summary>
    /// <param name="tenths">How long, in tenths of the machine's seconds.</param>
    public void Run(int tenths)
    {
        TimeSpan duration = TimeSpan.FromSeconds(tenths / 10.0);
        if (_readSkip is { } skip) { skip.Run(duration); }
        else { _machine.RunFor(duration); }
    }

    /// <summary>
    ///  Takes the work volume out of .D3, and reads it.
    /// </summary>
    /// <returns>The volume as the system left it.</returns>
    /// <exception cref="InvalidOperationException">The disk left the drive.</exception>
    public SosVolume EjectWork() => Eject(drive: 2);

    /// <summary>
    ///  Takes the output volume out of .D4, and reads it.
    /// </summary>
    /// <returns>The volume as the system left it.</returns>
    /// <exception cref="InvalidOperationException">The disk left the drive.</exception>
    public SosVolume EjectOutput() => Eject(drive: 3);

    /// <summary>
    ///  Reads the ProFile's volume as the system left it.
    /// </summary>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidOperationException">The system has no ProFile, or its ProFile has no image.</exception>
    public SosVolume ReadProFile()
    {
        IBlockDevice device = _machine.Bus.ProFileIn(ProFileSlot)?.Drive.Image ?? throw new InvalidOperationException("No ProFile.");
        byte[] image = new byte[device.BlockCount * 512];
        for (uint block = 0; block < device.BlockCount; block++)
        {
            device.ReadBlock(block, image.AsSpan((int)block * 512, 512));
        }

        return SosVolume.ReadBlocks(image);
    }

    /// <summary>
    ///  Rebuilds a system disk with the SDK's <c>.PROFILE</c> in its <c>SOS.DRIVER</c>, in place of
    ///  <c>.SILENTYPE</c>: the same boot blocks, and the same files in the same order.
    /// </summary>
    /// <param name="system">/PASCAL1's image, as a 140K <c>.dsk</c>.</param>
    /// <param name="roms">The SDK's sources, or null for the copy beside the host.</param>
    /// <returns>The rebuilt image.</returns>
    /// <exception cref="InvalidDataException">The disk's <c>SOS.DRIVER</c> has no <c>.SILENTYPE</c>.</exception>
    internal static byte[] WithProFileDriver(byte[] system, string? roms)
    {
        SosVolume volume = SosVolume.Read(system, proDosOrder: false);
        SosDriverFile drivers = SosDriverFile.Read(volume.ReadFile("SOS.DRIVER"));
        List<SosDriver> kept = [.. drivers.Drivers.Where(driver => DeviceName(driver) != ".SILENTYPE")];
        if (kept.Count == drivers.Drivers.Count)
        {
            throw new InvalidDataException($"/{volume.Name}'s SOS.DRIVER has no .SILENTYPE to make room for .PROFILE.");
        }

        kept.Add(Apple3SdkModules.BuildSosDriver(roms, "Profile"));
        byte[] driverFile = SosDriverFile.Write(drivers.Header, kept);

        SosVolumeBuilder builder = new(volume.Name);
        builder.BootFrom(volume);
        foreach (SosFileEntry file in volume.Files)
        {
            if (file.Name == "SOS.DRIVER")
            {
                builder.Add(file.Name, file.FileType, file.AuxType, driverFile);
            }
            else
            {
                builder.Add(volume, file.Name);
            }
        }

        return builder.Build(proDosOrder: false);
    }

    // A driver's first device's name, from its first DIB, where its code starts: the link and entry words, then the
    // name's length and letters.
    private static string DeviceName(SosDriver driver) =>
        driver.Code.Length > 5 && driver.Code[4] is > 0 and <= 15 && driver.Code.Length >= 5 + driver.Code[4]
            ? System.Text.Encoding.ASCII.GetString(driver.Code, 5, driver.Code[4])
            : "";

    private SosVolume Eject(int drive)
    {
        WozDisk disk = _machine.Drives[drive].Eject() ?? throw new InvalidOperationException("The disk left the drive.");
        return SosVolume.Read(SectorDiskReader.Read(disk, proDosOrder: false), proDosOrder: false);
    }
}
