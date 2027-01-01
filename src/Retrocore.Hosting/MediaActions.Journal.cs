// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Machines.Sol;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Atari;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.NorthStar;
using Retrocore.Media.Sinclair;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Trs80;
using System.Globalization;
using System.IO.Compression;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The changed disks a machine keeps in its recovery journal, and putting them back when it starts again.
internal static partial class MediaActions
{
    // The disks put back from a journal, which their drives say were kept from the last run.
    private static readonly ConditionalWeakTable<IMedium, object> s_recovered = [];

    /// <summary>
    ///  Gets whether a disk was put back from the machine's recovery journal, as kept from its last run.
    /// </summary>
    /// <param name="medium">The disk.</param>
    /// <returns>True when it was.</returns>
    internal static bool IsKept(IMedium medium) => s_recovered.TryGetValue(medium, out _);

    /// <summary>
    ///  Takes a checkpoint of a machine's changed disks, in its drives and ejected from them, under the machine's
    ///  lock; the journal commits it afterward, off the machine's thread.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="journal">Its journal, which says which disks it holds as they are already.</param>
    /// <param name="whole">
    ///  Whether to take every changed disk's snapshot, as the last checkpoint does, whatever the journal holds already.
    /// </param>
    /// <param name="idle">
    ///  Whether a disk whose drive is writing waits for it to stop: its snapshot is not taken now, and the journal keeps
    ///  the version it holds already. Otherwise such a disk is taken as it is, marked as caught mid-write.
    /// </param>
    /// <returns>
    ///  Each changed disk that came from an image, with its snapshot when the journal lacks this version and the disk
    ///  does not wait for its drive.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   A disk the launch built, with no image, is not kept: the next launch builds it again.
    ///  </para>
    ///  <para>
    ///   A drive is writing while its controller is part way through a write: the Disk II in its write mode, a floppy
    ///   controller in a write command, a recorder recording, a block device just after it wrote a block. A disk the
    ///   machine ejected is never being written.
    ///  </para>
    /// </remarks>
    internal static List<JournalDisk> Journal(
        IReadOnlyList<IDevice> devices,
        RecoveryJournal journal,
        bool whole = false,
        bool idle = false)
    {
        List<JournalDisk> disks = [];
        foreach (IDevice device in devices)
        {
            // A disk only the launch can put in a drive cannot go back in a running machine; the next launch gives
            // the drive its image again.
            if (device is IMediumSlot { Medium: { IsDirty: true } disk }
                && device.Media is { } media
                && device.Info.Operations.HasFlag(MediaOperations.Insert))
            {
                Add(device, disk, media.Label, media.Format, ejected: null, device.Activity == DeviceActivity.Writing);
            }

            foreach (KeptDisk kept in Ejected(device).Where(kept => kept.Medium.IsDirty))
            {
                Add(device, kept.Medium, kept.Label, kept.Format, kept, writing: false);
            }
        }

        return disks;

        void Add(IDevice device, IMedium medium, string label, string format, KeptDisk? ejected, bool writing)
        {
            if (Source(medium) is not { } source) { return; }
            JsonObject entry = new()
            {
                ["drive"] = device.Id,
                ["history"] = $"{HistoryId(medium, device, recoveryId: null):N}",
                ["label"] = label,
                ["format"] = format,
                ["source"] = new JsonObject
                {
                    ["path"] = source.Path,
                    ["baseline"] = source.Baseline.ToJson(),
                    ["codec"] = CodecJson(source.Codec),
                },
            };

            if (ejected is not null)
            {
                entry["ejected"] = new JsonObject
                {
                    ["id"] = ejected.Id,
                    ["why"] = ejected.Why,
                    ["when"] = ejected.When.ToString("O", CultureInfo.InvariantCulture),
                };
            }

            long version = medium.Version;
            if (!whole && journal.Holds(source.Id, version))
            {
                disks.Add(new(source.Id, medium.GetType().Name, version, Snapshot: null, entry) { Disk = medium });
            }
            else if (writing && idle)
            {
                disks.Add(new(source.Id, medium.GetType().Name, version, Snapshot: null, entry, Waiting: true)
                {
                    Disk = medium
                });
            }
            else
            {
                disks.Add(new(source.Id, medium.GetType().Name, version, medium.Snapshot(), entry, MidWrite: writing)
                {
                    Disk = medium
                });
            }
        }
    }

    /// <summary>
    ///  Says in the <c>media</c> of each changed disk a checkpoint keeps how the recovery journal keeps it: <c>recovery</c>, with
    ///  <c>lastCheckpoint</c>, when the journal last kept it (null when it holds none of it yet), <c>midWrite</c> when
    ///  that snapshot was caught while its drive was writing, and <c>behind</c>, with the <c>problem</c> when there is
    ///  one, when the journal does not hold its changes and checkpoints are failing or late.
    /// </summary>
    /// <param name="body">The <c>retro/devices</c> body, whose devices' media it adds to.</param>
    /// <param name="devices">The machine's devices, as the body describes them.</param>
    /// <param name="journal">The machine's journal.</param>
    /// <param name="interval">How often checkpoints are taken; one twice as late as that is behind.</param>
    internal static void Recovery(JsonObject body, IReadOnlyList<IDevice> devices, RecoveryJournal journal, TimeSpan interval)
    {
        if (body["devices"] is not JsonArray written) { return; }
        foreach (JsonObject row in written.OfType<JsonObject>())
        {
            IDevice? device = devices.FirstOrDefault(candidate => candidate.Id == row.String("id"));
            if (row["media"] is not JsonObject media || device is null || RecoveryOf(device, journal, interval) is not { } kept)
            {
                continue;
            }

            JsonObject recovery = new()
            {
                ["lastCheckpoint"] = kept.LastCheckpoint?.ToString("O", CultureInfo.InvariantCulture),
                ["behind"] = kept.Behind,
            };

            if (kept.MidWrite) { recovery["midWrite"] = true; }
            if (kept.Problem is { } problem) { recovery["problem"] = problem; }
            media["recovery"] = recovery;
        }
    }

    /// <summary>
    ///  Gets how the recovery journal keeps the changed disk in a drive, as <see cref="Recovery"/> says it for the
    ///  debug protocol and Retrocore Desktop's drive rows show it.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <param name="journal">The machine's journal.</param>
    /// <param name="interval">How often checkpoints are taken; one twice as late as that is behind.</param>
    /// <returns>
    ///  How it is kept; or null when the drive holds no changed disk a checkpoint keeps: one no image gave, as a DOS
    ///  launch's, or one in a drive that takes no inserts.
    /// </returns>
    internal static MediumRecovery? RecoveryOf(IDevice device, RecoveryJournal journal, TimeSpan interval)
    {
        if ((device as IMediumSlot)?.Medium is not { IsDirty: true } disk
            || !device.Info.Operations.HasFlag(MediaOperations.Insert)
            || Source(disk) is not { } source)
        {
            return null;
        }

        bool late = DateTime.UtcNow - journal.LastCommitted > interval * 2;
        JournalKept? kept = journal.KeptOf(source.Id);
        bool behind = kept?.Version != disk.Version && (journal.Failure is not null || late);
        return new(kept?.When, behind, kept is { MidWrite: true }, behind ? journal.Failure : null);
    }

    /// <summary>
    ///  Puts the disks a machine's journal held back in its drives, or among their ejected disks, changed against
    ///  their images as they were.
    /// </summary>
    /// <param name="devices">The machine's devices, with the media its launch and saved machine gave them.</param>
    /// <param name="journal">Its journal.</param>
    /// <returns>What could not be put back, which the journal keeps as it was.</returns>
    internal static List<string> Recover(IReadOnlyList<IDevice> devices, RecoveryJournal journal)
    {
        List<string> problems = [];

        // The drives a kept disk went back in: a second kept for the same drive, as when one could not go back before
        // and another changed there since, stays in the journal rather than replace the first.
        HashSet<string> filled = [];
        foreach (JsonObject disk in journal.Named)
        {
            string label = "a disk or tape";
            try
            {
                // Everything the entry says is read and checked before the disk goes anywhere, so a bad entry leaves
                // the machine as its launch set it up and stays in the journal.
                label = disk.String("label") ?? label;
                string drive = disk.String("drive") ?? throw new InvalidDataException("It names no drive.");
                IDevice device = devices.FirstOrDefault(device => device.Id == drive)
                    ?? throw new InvalidDataException($"The machine has no {drive} now.");

                JsonObject source = disk.Object("source") ?? throw new InvalidDataException("It names no image.");
                DiskSource from = new(
                    Guid.ParseExact(disk.String("medium") ?? "", "N"),
                    source.String("path") ?? throw new InvalidDataException("It names no image."),
                    CodecOf(source.Object("codec")),
                    FileRevision.FromJson(source.Object("baseline") ?? throw new InvalidDataException("It has no baseline.")));

                // An image gone since is told at once, as the machine while off is built only for the request.
                if (!File.Exists(from.Path)) { from.Check = new ImageCheck(Current: null, ReadOnly: false); }

                string format = disk.String("format") ?? "";
                KeptDisk? outside = null;
                IMediumSlot? slot = null;
                IMedium medium = Load(disk.String("type"), disk.String("kind"), journal.Image(disk), disk.Bool("writeProtected") == true);
                if (disk.Object("ejected") is { } ejected)
                {
                    outside = new KeptDisk(medium, label, format, ejected.String("why") ?? "ejected")
                    {
                        Id = ejected.String("id") ?? $"k-{Guid.NewGuid():N}",
                        When = DateTime.Parse(ejected.String("when") ?? "", CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind),
                    };
                }
                else
                {
                    slot = device as IMediumSlot ?? throw new InvalidDataException($"{device.Info.Name} holds no {Medium(device)}.");
                    if (filled.Contains(drive))
                    {
                        throw new InvalidDataException($"Another {Medium(device)} kept for {device.Info.Name} went back in it.");
                    }
                }

                medium.MarkChanged();
                Keep(medium, from);
                s_recovered.AddOrUpdate(medium, from);
                if (Guid.TryParseExact(disk.String("history") ?? "", "N", out Guid history))
                {
                    s_histories.AddOrUpdate(medium, new StrongBox<Guid>(history));
                }

                if (outside is not null)
                {
                    s_ejected.GetValue(device, _ => []).Add(outside);
                }
                else
                {
                    slot?.Mount(medium, label, format);
                    filled.Add(drive);
                }

                journal.Placed(disk, from.Id, medium.Version);
            }
            catch (Exception exception) when (exception is IOException
                or UnauthorizedAccessException
                or InvalidDataException
                or InvalidOperationException
                or FormatException
                or ArgumentException
                or NotSupportedException)
            {
                journal.Unplaced(disk);
                problems.Add($"{Path.GetFileName(label)}, kept from the last run, could not be put back: {exception.Message}");
            }
        }

        return problems;
    }

    /// <summary>
    ///  Gets whether a kept medium's type, as the journal names it, is a tape: a recording, or a tape a deck changed.
    /// </summary>
    /// <param name="type">The medium's type name.</param>
    /// <returns>Whether it is a tape.</returns>
    internal static bool IsTape(string? type) => type is not null && s_tapes.Contains(type);

    /// <summary>
    ///  Gets whether a kept medium is a tape in what a notice calls it: also one that is written in place as a disk is, a
    ///  Microdrive's or an Adam's.
    /// </summary>
    /// <param name="type">The medium's type name.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsCalledTape(string? type) =>
        IsTape(type) || type is nameof(MicrodriveCartridge) or nameof(AdamDataPack);

    // What a journal from before the class had its name calls a LevelTape.
    private const string OldLevelTape = "Ti99Tape";

    private static readonly HashSet<string> s_tapes =
    [
        nameof(CassetteImage), nameof(AltairTape), nameof(Apple1Tape), nameof(Trs80Model100Tape),
        nameof(AcornTape), nameof(CommodoreTape), nameof(AtariTape), nameof(WaveTape), nameof(LevelTape),
        OldLevelTape, nameof(SpectrumTape)
    ];

    // Reads a kept disk's snapshot as the medium it was.
    private static IMedium Load(string? type, string? kind, byte[] image, bool writeProtected)
    {
        IMedium medium = (type, kind) switch
        {
            (nameof(WozDisk), WozDisk.SnapshotKind) => WozDisk.Load(image, writable: true),
            (nameof(RecordedDisk35), RecordedDisk35.WozSnapshotKind or RecordedDisk35.MoofSnapshotKind) =>
                RecordedDisk35.Load(image, writable: true),
            (nameof(Disk35Disk), TwoImgContainer.SnapshotKind) => Disk35Disk.Load(image, writeProtected),
            (nameof(MemoryBlockDevice), TwoImgContainer.SnapshotKind) => MemoryBlockDevice.Load(image, writeProtected),
            (nameof(FloppyDisk), DmkFormat.SnapshotKind) => DmkFormat.ReadSnapshot(image),
            (nameof(FloppyDisk), StxFormat.SnapshotKind) => StxFormat.ReadSnapshot(image, writeProtected),
            (nameof(AcornTape), AcornTape.SnapshotKind) => UefFormat.Read(image),
            (nameof(CommodoreDisk), CommodoreDisk.SnapshotKind) => G64Format.Read(image),
            (nameof(CommodoreTape), CommodoreTape.SnapshotKind) => CommodoreTape.FromSnapshot(image),
            (nameof(AltairDisk), AltairDisk.SnapshotKind) => AltairDisk.Load(image),
            (nameof(NorthStarDisk), NorthStarDisk.SnapshotKind) => NorthStarDisk.LoadAny(image),
            (nameof(HeliosDisk), HeliosDisk.SnapshotKind) => HeliosDisk.Load(image),
            (nameof(DiabloPack), DiabloPack.SnapshotKind) => DiabloPack.FromSnapshot(image, writeProtected),
            (nameof(TridentPack), TridentPack.SnapshotKind) => TridentPack.FromSnapshot(image, writeProtected),
            (nameof(AtariDisk), AtariDisk.SnapshotKind) => AtariDisk.Load(image),
            (nameof(TpddDisk), TpddDisk.Tpdd1SnapshotKind or TpddDisk.Tpdd2SnapshotKind) => TpddDisk.Load(image),
            (nameof(AtariTape), AtariTape.SnapshotKind) => AtariTape.Load(image),
            (nameof(CassetteImage), CassetteImage.SnapshotKind) => new CassetteImage(image),
            (nameof(SpectrumTape), SpectrumTape.SnapshotKind) => SpectrumTape.FromTzx(image),
            (nameof(AltairTape), AltairTape.SnapshotKind) => new AltairTape(image),
            (nameof(Apple1Tape), Apple1Tape.SnapshotKind) => Apple1Tape.FromSnapshot(image),
            (nameof(LevelTape) or OldLevelTape, LevelTape.SnapshotKind) => LevelTape.FromSnapshot(image),
            (nameof(Trs80Model100Tape), Trs80Model100Tape.SnapshotKind) => Trs80Model100Tape.FromSnapshot(image),
            (nameof(WaveTape), WaveTape.SnapshotKind) => new WaveTape(image),
            (nameof(DiskCopyImage), DiskCopyImage.SnapshotKind) => DiskCopyImage.Load(image),
            (nameof(TaggedBlockDevice), TaggedBlockDevice.SnapshotKind) => TaggedBlockDevice.FromSnapshot(image, writeProtected),
            (nameof(AdamDataPack), AdamDataPack.SnapshotKind) => new AdamDataPack(image),
            (nameof(MicrodriveCartridge), MicrodriveCartridge.SnapshotKind) => MicrodriveCartridge.Read(image),
            _ => throw new InvalidDataException($"A {type} kept as {kind} cannot be read back."),
        };

        medium.IsWriteProtected = writeProtected;
        return medium;
    }

    // The codec a disk's image is written back with, as the journal keeps it: its format and what it read from the
    // image, such as a .dsk's sector order or a JVC's header.
    private static JsonObject? CodecJson(IImageCodec? codec) => codec switch
    {
        SectorImageCodec sectors => new()
        {
            ["kind"] = "sector",
            ["format"] = sectors.Format,
            ["proDosOrder"] = sectors.ProDosOrder,
        },
        WozCodec woz => new() { ["kind"] = "woz", ["version"] = woz.SourceVersion },
        RecordedDisk35Codec recorded => new() { ["kind"] = "recorded35", ["moof"] = recorded.IsMoof },
        BlockImageCodec blocks => new()
        {
            ["kind"] = "block",
            ["format"] = blocks.Format,
            ["twoImg"] = blocks.IsTwoImg,
        },
        FloppyImageCodec floppy => new()
        {
            ["kind"] = "floppy",
            ["format"] = floppy.Format,
            ["jvcHeader"] = floppy.JvcHeader is { } header ? Convert.ToBase64String(header) : null,
            ["layout"] = floppy.Layout is { } layout ? Convert.ToBase64String(Compress(layout)) : null,
        },
        AcornTapeCodec => new() { ["kind"] = "acornTape" },
        AcornDiskCodec acorn => new() { ["kind"] = "acornDisk", ["format"] = acorn.Format },
        CommodoreDiskCodec disk => new() { ["kind"] = "commodoreDisk", ["format"] = disk.Format },
        CommodoreTapeCodec tape => new()
        {
            ["kind"] = "commodoreTape",
            ["format"] = tape.Format,
            ["machine"] = tape.Machine,
            ["video"] = tape.Video,
        },
        AltairDiskCodec => new() { ["kind"] = "altairDisk" },
        NorthStarDiskCodec => new() { ["kind"] = "northStarDisk" },
        HeliosDiskCodec helios => new()
        {
            ["kind"] = "heliosDisk",
            ["reconstructedFromFlux"] = helios.IsReconstructedFromFlux,
        },
        DiabloPackCodec => new() { ["kind"] = "diabloPack" },
        TridentPackCodec => new() { ["kind"] = "tridentPack" },
        AtariDiskCodec atari => new() { ["kind"] = "atariDisk", ["format"] = atari.Format },
        TpddDiskCodec tpdd => new() { ["kind"] = "tpddDisk", ["format"] = tpdd.Format },
        AtariTapeCodec atariTape => new() { ["kind"] = "atariTape", ["format"] = atariTape.Format },
        CassetteCodec => new() { ["kind"] = "cassette" },
        AltairTapeCodec => new() { ["kind"] = "altairTape" },
        SpectrumTapeCodec spectrum => new() { ["kind"] = "spectrumTape", ["format"] = spectrum.Format },
        Apple1TapeCodec => new() { ["kind"] = "apple1Tape" },
        LevelTapeCodec => new() { ["kind"] = "ti99Tape" },
        Trs80Model100TapeCodec => new() { ["kind"] = "model100Tape" },
        Trs80Model100FileTapeCodec file => new() { ["kind"] = "model100TapeFile", ["format"] = file.Format },
        WaveTapeCodec => new() { ["kind"] = "waveTape" },
        CocoTapeCodec coco => new() { ["kind"] = "cocoTape", ["format"] = coco.Format },
        DiskCopyCodec diskCopy => new()
        {
            ["kind"] = "diskCopy",
            ["format"] = diskCopy.Format,
            ["name"] = diskCopy.Name,
        },
        AdamDataPackCodec => new() { ["kind"] = "adamDataPack" },
        MicrodriveCartridgeCodec => new() { ["kind"] = "microdriveCartridge" },
        ProFileImageCodec profile => new()
        {
            ["kind"] = "profile",
            ["format"] = profile.Format,
            ["diskCopy"] = profile.IsDiskCopy,
            ["name"] = profile.Name,
        },
        _ => null,
    };

    private static IImageCodec? CodecOf(JsonObject? codec)
    {
        string format = codec?.String("format") ?? "";
        return codec?.String("kind") switch
        {
            "sector" => new SectorImageCodec(format, codec.Bool("proDosOrder") == true),
            "woz" => new WozCodec(codec.Int("version") ?? 2),
            "recorded35" => new RecordedDisk35Codec(codec.Bool("moof") == true),
            "block" => BlockImageCodec.For(codec.Bool("twoImg") == true ? "2MG" : format),
            "floppy" when codec.String("jvcHeader") is { } header => FloppyImageCodec.ForImage("JVC", Convert.FromBase64String(header)),
            "floppy" when codec.String("layout") is { } layout => FloppyImageCodec.ForLayout(format, Decompress(Convert.FromBase64String(layout))),
            "floppy" => FloppyImageCodec.For(format, [format]),
            "acornTape" => new AcornTapeCodec(),
            "acornDisk" => new AcornDiskCodec(format),
            "commodoreDisk" => new CommodoreDiskCodec(format),
            "commodoreTape" => new CommodoreTapeCodec(format, (byte)(codec.Int("machine") ?? TapFormat.PetMachine), (byte)(codec.Int("video") ?? TapFormat.Pal)),
            "altairDisk" => new AltairDiskCodec(),
            "northStarDisk" => new NorthStarDiskCodec(),
            "heliosDisk" => new HeliosDiskCodec(codec.Bool("reconstructedFromFlux") == true),
            "diabloPack" => new DiabloPackCodec(),
            "tridentPack" => new TridentPackCodec(),
            "atariDisk" => AtariDiskCodec.For(format),
            "tpddDisk" => TpddDiskCodec.For(format),
            "atariTape" => new AtariTapeCodec(format.Length == 0 ? "CAS" : format),
            "cassette" => new CassetteCodec(),
            "altairTape" => new AltairTapeCodec(),
            "spectrumTape" => SpectrumTapeCodec.For(format),
            "apple1Tape" => new Apple1TapeCodec(),
            "ti99Tape" => new LevelTapeCodec(),
            "model100Tape" => new Trs80Model100TapeCodec(),
            "model100TapeFile" when Trs80Model100FileTapeCodec.IsFileFormat(format) => new Trs80Model100FileTapeCodec(format),
            "waveTape" => new WaveTapeCodec(),
            "cocoTape" => new CocoTapeCodec(format),
            "diskCopy" => new DiskCopyCodec(format) { Name = codec.String("name") ?? "" },
            "adamDataPack" => new AdamDataPackCodec(),
            "microdriveCartridge" => new MicrodriveCartridgeCodec(),
            "profile" => new ProFileImageCodec(format, codec.Bool("diskCopy") == true, codec.String("name") ?? ProFileImageCodec.DefaultName),
            _ => null,
        };
    }

    // A DMK or IMD layout, which is mostly zeros and gaps, kept compressed in the journal.
    private static byte[] Compress(byte[] bytes)
    {
        using MemoryStream output = new();
        using (GZipStream zip = new(output, CompressionLevel.Optimal, leaveOpen: true)) { zip.Write(bytes); }
        return output.ToArray();
    }

    private static byte[] Decompress(byte[] bytes)
    {
        using MemoryStream output = new();
        using (GZipStream zip = new(new MemoryStream(bytes), CompressionMode.Decompress)) { zip.CopyTo(output); }
        return output.ToArray();
    }
}
