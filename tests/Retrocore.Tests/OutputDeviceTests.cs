// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Printers and serial ports send what the machine sends to a file the host names, and hold it, none lost, while
///  there is none.
/// </summary>
[TestClass]
public sealed class OutputDeviceTests
{
    /// <summary>
    ///  With a file, a long run of output goes to it as it comes, so what is held stays small.
    /// </summary>
    [TestMethod]
    public void SustainedOutputWithAFileStaysBounded()
    {
        OutputDevice printer = Printer();
        using MemoryStream file = new();
        printer.Attach(file, "out.txt", "TXT");
        byte[] sent = new byte[1024 * 1024];
        for (int index = 0; index < sent.Length; index++)
        {
            sent[index] = (byte)index;
            printer.Send(sent[index]);
            printer.Held.Length.Should().BeLessThan(OutputDevice.FlushThreshold);
        }

        printer.Flush();
        printer.Held.Length.Should().Be(0);
        printer.Written.Should().Be(sent.Length);
        file.ToArray().Should().Equal(sent);
    }

    /// <summary>
    ///  While the host watches a serial port, what the machine sends is kept for it as well as held or written, up to
    ///  the limit; a take empties it, and not watching forgets it. A printer cannot be watched.
    /// </summary>
    [TestMethod]
    public void WatchedSerialPortKeepsWhatItSendsForTheHost()
    {
        OutputDevice serial = OutputDevice.SerialPort("serial", "Serial port", "RS-232 serial port", "the SIO");
        serial.Send((byte)'X');
        serial.TakeWatched().Should().BeEmpty("nothing is kept before the host watches");

        MediaActions.Device(serial, "watch", new JsonObject { ["watching"] = true });
        serial.Watched.Should().BeTrue();
        foreach (byte value in "HI\r"u8) { serial.Send(value); }
        serial.TakeWatched().Should().Equal("HI\r"u8.ToArray());
        serial.TakeWatched().Should().BeEmpty("a take empties it");
        serial.Held.ToArray().Should().Equal("XHI\r"u8.ToArray(), "watching leaves what is held for a file");

        for (int index = 0; index < OutputDevice.WatchLimit + 10; index++) { serial.Send((byte)'.'); }
        serial.TakeWatched().Length.Should().Be(OutputDevice.WatchLimit, "bytes past the limit are left out of what is shown");

        serial.Send((byte)'Y');
        MediaActions.Device(serial, "watch", new JsonObject { ["watching"] = false });
        serial.Watched.Should().BeFalse();
        serial.TakeWatched().Should().BeEmpty();
        FluentActions.Invoking(() => MediaActions.Device(serial, "watch", []))
            .Should().Throw<ArgumentException>().WithMessage("*watching is required*");

        OutputDevice printer = Printer();
        FluentActions.Invoking(() => MediaActions.Device(printer, "watch", new JsonObject { ["watching"] = true }))
            .Should().Throw<ArgumentException>().WithMessage("*does not support watch*");
    }

    /// <summary>
    ///  What the machine sent before there was a file goes into the file first, and its store is let go.
    /// </summary>
    [TestMethod]
    public void AttachWritesWhatIsHeldFirst()
    {
        OutputDevice printer = Printer();
        for (int index = 0; index < 3 * OutputDevice.FlushThreshold; index++) { printer.Send((byte)'A'); }
        printer.Media.Should().BeNull();
        printer.Held.Length.Should().Be(3 * OutputDevice.FlushThreshold, "nothing is lost while there is no file");

        using MemoryStream file = new();
        printer.Attach(file, @"C:\out.txt", "TXT");
        printer.Held.Length.Should().Be(0);
        printer.Written.Should().Be(3 * OutputDevice.FlushThreshold);
        printer.Media.Should().Be(new MediaState(@"C:\out.txt", "TXT", WriteProtected: false, Changed: false));

        printer.Send((byte)'B');
        printer.Flush();
        file.ToArray().Should().HaveCount((3 * OutputDevice.FlushThreshold) + 1).And.EndWith((byte)'B');
        FluentActions.Invoking(() => printer.Attach(new MemoryStream(), "other.txt", "TXT"))
            .Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  Ejecting writes what is held and closes the file; what comes after is held for the next one.
    /// </summary>
    [TestMethod]
    public void DetachClosesTheFileAndHoldsWhatComesAfter()
    {
        OutputDevice printer = Printer();
        MemoryStream file = new();
        printer.Attach(file, "out.txt", "TXT");
        printer.Send((byte)'A');
        printer.Detach();

        file.ToArray().Should().Equal((byte)'A');
        file.CanWrite.Should().BeFalse("the device closed the file it owned");
        printer.Media.Should().BeNull();
        printer.Written.Should().Be(0);

        printer.Send((byte)'B');
        printer.Held.ToArray().Should().Equal((byte)'B');
        printer.Detach();
        printer.Held.ToArray().Should().Equal((byte)'B');
    }

    /// <summary>
    ///  A file that cannot be written keeps every byte held, says why, and lets another file take them.
    /// </summary>
    [TestMethod]
    public void AFileThatCannotBeWrittenKeepsTheBytes()
    {
        OutputDevice printer = Printer();
        FailingStream failing = new();
        printer.Attach(failing, "full.txt", "TXT");
        printer.Send((byte)'A');
        printer.Send((byte)'B');
        printer.Flush();

        failing.Disposed.Should().BeTrue();
        printer.Media?.Label.Should().Be("full.txt");
        printer.Media?.Warning.Should().Contain("could not be written").And.Contain("disk full");
        printer.Held.ToArray().Should().Equal((byte)'A', (byte)'B');

        // The failure already shows, so eject lets the file go without another try.
        printer.Send((byte)'C');
        printer.Detach();
        printer.Media.Should().BeNull();

        using MemoryStream file = new();
        printer.Attach(file, "out.txt", "TXT");
        file.ToArray().Should().Equal((byte)'A', (byte)'B', (byte)'C');
    }

    /// <summary>
    ///  An eject whose last write fails says so, keeps the bytes and the failed file shown, and a second eject lets it
    ///  go.
    /// </summary>
    [TestMethod]
    public void DetachThatCannotWriteThrowsAndKeepsTheBytes()
    {
        OutputDevice printer = Printer();
        printer.Attach(new FailingStream(), "full.txt", "TXT");
        printer.Send((byte)'A');

        FluentActions.Invoking(printer.Detach).Should().Throw<IOException>().WithMessage("*disk full*");
        printer.Media?.Warning.Should().NotBeNull();
        printer.Held.ToArray().Should().Equal((byte)'A');

        printer.Detach();
        printer.Media.Should().BeNull();
        printer.Held.ToArray().Should().Equal((byte)'A');
    }

    /// <summary>
    ///  A file that cannot take what is held is not attached, and the bytes stay held.
    /// </summary>
    [TestMethod]
    public void AttachThatCannotWriteLeavesTheDeviceAsItWas()
    {
        OutputDevice printer = Printer();
        printer.Send((byte)'A');
        using FailingStream failing = new();
        FluentActions.Invoking(() => printer.Attach(failing, "full.txt", "TXT")).Should().Throw<IOException>();

        printer.Media.Should().BeNull();
        printer.Held.ToArray().Should().Equal((byte)'A');
        failing.Disposed.Should().BeFalse("the caller still owns a file that was not attached");
    }

    /// <summary>
    ///  The Kaypro's printer takes the general-purpose PIO's port A on the strobe's rising edge and its serial port
    ///  what the SIO's channel A sends; channel B still goes to the keyboard. A reset keeps what was sent.
    /// </summary>
    [TestMethod]
    public void KayproPrinterAndSerialPortAreDevices()
    {
        KayproMachine machine = KayproTests.Create();
        KayproBus bus = machine.Bus;
        machine.Devices.Should().Contain([bus.Printer, bus.Serial]);
        bus.Printer.Kind.Should().Be(DeviceKind.Printer);
        bus.Serial.Kind.Should().Be(DeviceKind.SerialPort);

        // Port A of the general-purpose PIO and the system port in output mode, then a byte strobed out.
        bus.Out(0x09, 0x0F);
        bus.Out(0x1D, 0x0F);
        bus.Out(0x1C, 0x40);
        foreach (byte value in "OK"u8)
        {
            bus.Out(0x08, value);
            bus.Out(0x1C, 0x40);
            bus.Out(0x1C, 0x50);
        }

        bus.Out(0x04, (byte)'S');
        bus.Out(0x05, KayproKeyboard.BellCode);

        bus.Printer.Held.ToArray().Should().Equal("OK"u8.ToArray());
        bus.Serial.Held.ToArray().Should().Equal((byte)'S');
        bus.Keyboard.Bells.Should().Be(1);

        machine.Reset();
        bus.Printer.Held.ToArray().Should().Equal("OK"u8.ToArray(), "a reset does not unprint the paper");
    }

    /// <summary>
    ///  The Model II's printer takes the PIO's port B, and its serial ports what the SIO's channels send.
    /// </summary>
    [TestMethod]
    public void Model2PrinterAndSerialPortsAreDevices()
    {
        Trs80Model2Machine machine = Trs80Model2Tests.Create(new());
        Trs80Model2Bus bus = machine.Bus;
        machine.Devices.Select(device => device.Id).Should().EndWith(["printer", "serialA", "serialB"]);

        bus.Out(0xE3, 0x0F);
        bus.Out(0xE1, (byte)'P');
        bus.Out(0xF4, (byte)'A');
        bus.Out(0xF6, (byte)'B');

        bus.Printer.Held.ToArray().Should().Equal((byte)'P');
        bus.SerialA.Held.ToArray().Should().Equal((byte)'A');
        bus.SerialB.Held.ToArray().Should().Equal((byte)'B');
    }

    /// <summary>
    ///  The Model III's printer takes both its memory-mapped address and its ports; the Model I's is the Expansion
    ///  Interface's.
    /// </summary>
    [TestMethod]
    public void Trs80PrintersAreDevices()
    {
        Trs80Model3Machine model3 = Trs80Model3Tests.Create(new() { DiskController = false });
        model3.Bus.Write(0x37E8, (byte)'M');
        model3.Bus.Out(0xF8, (byte)'P');
        model3.Bus.Printer.Held.ToArray().Should().Equal((byte)'M', (byte)'P');
        model3.Devices.Should().Contain(model3.Bus.Printer);

        Trs80Machine model1 = Trs80MachineTests.Create(new());
        model1.Bus.Write(0x37E8, (byte)'1');
        model1.Bus.Printer.Held.ToArray().Should().Equal((byte)'1');
    }

    /// <summary>
    ///  Record sends what is held to the file named, replacing it, and eject closes it; the device list gives the
    ///  printer's kind, file and counts. As the session ends, bytes that went to no file are said.
    /// </summary>
    [TestMethod]
    public void RecordAndEjectThroughTheHost()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string path = Path.Join(folder, "listing.txt");
            File.WriteAllText(path, "an older listing");
            printer.Send((byte)'H');
            printer.Send((byte)'I');

            JsonObject record = new() { ["path"] = path, ["supportsRetrocoreMedia"] = 1 };
            JsonObject conflict = MediaActions.Device(printer, "record", record) ?? throw new InvalidOperationException("No answer.");
            conflict.String("outcome").Should().Be("conflict");
            conflict.String("action").Should().Be("record");
            conflict.String("path").Should().Be(path);
            conflict["baseline"].Should().BeNull();
            File.ReadAllText(path).Should().Be("an older listing");
            printer.Held.ToArray().Should().Equal("HI"u8.ToArray());

            string chosen = conflict.Object("current")?.String("sha256") ?? "";
            record["overwrite"] = new JsonObject { ["sha256"] = chosen };
            JsonObject recorded = MediaActions.Device(printer, "record", record) ?? throw new InvalidOperationException("No answer.");
            recorded["outcome"].Should().BeNull("the host acted, so the machine is not asked");
            File.ReadAllText(recorded.String("backup") ?? "").Should().Be("an older listing");

            printer.Send((byte)'!');
            MediaActions.FlushOutput([printer]);
            JsonObject json = DeviceJson.Write(printer);
            json["kind"]?.GetValue<string>().Should().Be("printer");
            json["media"]?["label"]?.GetValue<string>().Should().Be(path);
            json["media"]?["format"]?.GetValue<string>().Should().Be("TXT");
            json["output"]?["held"]?.GetValue<int>().Should().Be(0);
            json["output"]?["written"]?.GetValue<long>().Should().Be(3);
            ReadWhileOpen(path).Should().Be("HI!", "the file can be read while it is written");
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path });
            ReadWhileOpen(path).Should().Be("HI!", "recording to the attached path does not truncate it");

            // Recording to another file closes the first.
            string next = Path.Join(folder, "next");
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = next });
            printer.Send((byte)'2');
            MediaActions.Device(printer, "eject", []);
            File.ReadAllText(next).Should().Be("2");
            printer.Media.Should().BeNull();

            FluentActions.Invoking(() => MediaActions.Device(printer, "insert", new JsonObject { ["path"] = path }))
                .Should().Throw<ArgumentException>();

            printer.Send((byte)'X');
            MediaActions.CloseOutput([printer]).Should().ContainSingle().Which.Should().Contain("1 byte the machine sent went to no file");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  An output destination that cannot be opened, or that changed since authorization, leaves the old attachment and
    ///  its bytes in place; only the current revision may replace an existing file.
    /// </summary>
    [TestMethod]
    public void FailedOutputOpenKeepsTheOldAttachment()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string old = Path.Join(folder, "old.txt");
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = old });
            printer.Send((byte)'A');

            string missing = Path.Join(folder, "missing", "new.txt");
            FluentActions.Invoking(() => MediaActions.Device(printer, "record", new JsonObject { ["path"] = missing }))
                .Should().Throw<DirectoryNotFoundException>();

            printer.Media?.Label.Should().Be(old);
            printer.Held.ToArray().Should().Equal((byte)'A');

            string next = Path.Join(folder, "next.txt");
            File.WriteAllText(next, "first");
            JsonObject args = new() { ["path"] = next, ["supportsRetrocoreMedia"] = 1 };
            JsonObject conflict = MediaActions.Device(printer, "record", args) ?? throw new InvalidOperationException("No answer.");
            conflict.String("outcome").Should().Be("conflict");
            string chosen = conflict.Object("current")?.String("sha256") ?? "";
            File.WriteAllText(next, "second");
            args["overwrite"] = new JsonObject { ["sha256"] = chosen };
            conflict = MediaActions.Device(printer, "record", args) ?? throw new InvalidOperationException("No answer.");
            conflict.String("outcome").Should().Be("conflict");
            File.ReadAllText(next).Should().Be("second");
            printer.Media?.Label.Should().Be(old);

            printer.Send((byte)'B');
            printer.Flush();
            ReadWhileOpen(old).Should().Be("AB");
            args["overwrite"] = new JsonObject { ["sha256"] = conflict.Object("current")?.String("sha256") };
            MediaActions.Device(printer, "record", args);
            printer.Send((byte)'C');
            printer.Detach();
            File.ReadAllText(next).Should().Be("C");
            File.ReadAllText(old).Should().Be("AB");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A read-only destination and a failed backup both leave the old attachment and the destination untouched.
    /// </summary>
    [TestMethod]
    public void OutputRefusalAndBackupFailureKeepTheOldAttachment()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string old = Path.Join(folder, "old.txt");
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = old });
            printer.Send((byte)'A');

            string next = Path.Join(folder, "next.txt");
            File.WriteAllText(next, "kept");
            File.SetAttributes(next, FileAttributes.ReadOnly);
            JsonObject args = new()
            {
                ["path"] = next,
                ["supportsRetrocoreMedia"] = 1,
                ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(next)?.Sha256 },
            };

            JsonObject refused = MediaActions.Device(printer, "record", args) ?? throw new InvalidOperationException("No answer.");
            refused.String("outcome").Should().Be("readOnly");
            printer.Media?.Label.Should().Be(old);
            File.SetAttributes(next, FileAttributes.Normal);

            string backup = LocalData.BackupFor(next);
            Directory.CreateDirectory(backup);
            try
            {
                MediaActions.Device(printer, "record", args);
                Assert.Fail("The backup path cannot take a file.");
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                exception.Message.Should().NotBeNullOrEmpty();
            }

            printer.Media?.Label.Should().Be(old);
            printer.Held.ToArray().Should().Equal((byte)'A');
            File.ReadAllText(next).Should().Be("kept");
            Directory.Delete(backup);
            printer.Flush();
            ReadWhileOpen(old).Should().Be("A");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Opening and aborting an output transaction leaves an older backup alone; only a committed switch publishes
    ///  the destination's own revision.
    /// </summary>
    [TestMethod]
    public void AbortingAnOpenedOutputKeepsThePreviousBackup()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string path = Path.Join(folder, "next.txt");
        File.WriteAllText(path, "kept");
        string backup = LocalData.BackupFor(path);
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        File.WriteAllText(backup, "older backup");
        FileRevision current = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        try
        {
            (ImageWrite opened, ImageOutputFile? file) = ImageWriter.OpenOutput(path, new(current.Sha256));
            opened.Outcome.Should().Be("written");
            using ImageOutputFile output = file ?? throw new InvalidOperationException("No output.");
            File.ReadAllText(backup).Should().Be("older backup", "opening has not committed the switch");
            output.Commit();
            output.Abort();
            ReadWhileOpen(path).Should().Be("kept");
            File.ReadAllText(backup).Should().Be("older backup");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Even after a backup is published, an aborted switch restores the older backup, or leaves no backup when none
    ///  was there before.
    /// </summary>
    /// <param name="hadBackup">Whether an older backup was there.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AbortingAPublishedOutputBackupRestoresTheOlderOne(bool hadBackup)
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string path = Path.Join(folder, "next.txt");
        File.WriteAllText(path, "kept");
        string backup = LocalData.BackupFor(path);
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        if (hadBackup) { File.WriteAllText(backup, "older backup"); }
        FileRevision current = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        try
        {
            (_, ImageOutputFile? file) = ImageWriter.OpenOutput(path, new(current.Sha256));
            using ImageOutputFile output = file ?? throw new InvalidOperationException("No output.");
            output.Commit();
            output.PublishBackup();
            File.ReadAllText(backup).Should().Be("kept");
            output.Abort();

            ReadWhileOpen(path).Should().Be("kept");
            if (hadBackup) { File.ReadAllText(backup).Should().Be("older backup"); }
            else { File.Exists(backup).Should().BeFalse(); }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  An old attachment that cannot detach aborts a replacement without losing the backup that was already there.
    /// </summary>
    [TestMethod]
    public void AFailedOutputDetachRestoresThePreviousBackup()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            printer.Attach(new FailingStream(), "old.txt", "TXT");
            printer.Send((byte)'A');
            string path = Path.Join(folder, "next.txt");
            File.WriteAllText(path, "kept");
            string backup = LocalData.BackupFor(path);
            Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
            File.WriteAllText(backup, "older backup");
            JsonObject args = new()
            {
                ["path"] = path,
                ["supportsRetrocoreMedia"] = 1,
                ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
            };

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", args))
                .Should().Throw<IOException>().WithMessage("*disk full*");

            printer.Media?.Label.Should().Be("old.txt");
            printer.Held.ToArray().Should().Equal((byte)'A');
            File.ReadAllText(path).Should().Be("kept");
            File.ReadAllText(backup).Should().Be("older backup");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A failure publishing the backup leaves the old output attached and restores the destination; the switch has
    ///  not detached it yet.
    /// </summary>
    [TestMethod]
    public void OutputBackupPublicationFailureKeepsTheOldAttachment()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string old = Path.Join(folder, "old.txt");
        string path = Path.Join(folder, "next.txt");
        string backup = LocalData.BackupFor(path);
        try
        {
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = old });
            printer.Send((byte)'A');
            printer.Flush();
            File.WriteAllText(path, "kept");
            Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
            File.WriteAllText(backup, "older backup");
            JsonObject args = new()
            {
                ["path"] = path,
                ["supportsRetrocoreMedia"] = 1,
                ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
            };

            ImageWriter.OutputBackupPublishing = at =>
            {
                if (at == backup) { throw new IOException("backup disk full"); }
            };

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", args))
                .Should().Throw<IOException>().WithMessage("backup disk full");

            printer.Media.Should().NotBeNull();
            printer.Media?.Label.Should().Be(old);
            printer.Held.Length.Should().Be(0);
            File.ReadAllText(path).Should().Be("kept");
            File.ReadAllText(backup).Should().Be("older backup");
            printer.Send((byte)'B');
            printer.Flush();
            ReadWhileOpen(old).Should().Be("AB");
        }
        finally
        {
            ImageWriter.OutputBackupPublishing = null;
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A cleanup failure after the new output is attached does not turn a committed switch into a failed request.
    /// </summary>
    /// <param name="access">Whether cleanup fails with access rather than an I/O error.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void OutputBackupCleanupFailureDoesNotFailACommittedSwitch(bool access)
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string old = Path.Join(folder, "old.txt");
        string path = Path.Join(folder, "next.txt");
        string backup = LocalData.BackupFor(path);
        string? staged = null;
        try
        {
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = old });
            printer.Send((byte)'A');
            printer.Flush();
            File.WriteAllText(path, "kept");
            Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
            File.WriteAllText(backup, "older backup");
            JsonObject args = new()
            {
                ["path"] = path,
                ["supportsRetrocoreMedia"] = 1,
                ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
            };

            ImageWriter.OutputBackupCleaning = at =>
            {
                if (!at.StartsWith(backup + ".", StringComparison.Ordinal)) { return; }
                staged = at;
                if (access) { throw new UnauthorizedAccessException("cleanup unavailable"); }
                throw new IOException("cleanup unavailable");
            };

            JsonObject recorded = MediaActions.Device(printer, "record", args) ?? throw new InvalidOperationException("No answer.");
            recorded.String("backup").Should().Be(backup);
            recorded["outcome"].Should().BeNull();
            staged.Should().NotBeNull("the committed output tried to clean its staging file");
            printer.Media?.Label.Should().Be(path);
            File.ReadAllText(backup).Should().Be("kept");
            printer.Send((byte)'B');
            printer.Flush();
            ReadWhileOpen(path).Should().Be("B");
            File.ReadAllText(old).Should().Be("A");
        }
        finally
        {
            ImageWriter.OutputBackupCleaning = null;
            printer.Detach();
            if (staged is not null) { File.Delete(staged); }
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A failed replacement restores both the bytes and the read-only attribute of an authorized output destination.
    /// </summary>
    [TestMethod]
    public void FailedOutputReplacementRestoresReadOnlyAttributes()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            printer.Attach(new FailingStream(), "old.txt", "TXT");
            printer.Send((byte)'A');
            string path = Path.Join(folder, "next.txt");
            File.WriteAllText(path, "kept");
            File.SetAttributes(path, FileAttributes.ReadOnly);
            JsonObject args = new()
            {
                ["path"] = path,
                ["supportsRetrocoreMedia"] = 1,
                ["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 },
                ["makeWritable"] = true,
            };

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", args))
                .Should().Throw<IOException>().WithMessage("*disk full*");

            File.ReadAllText(path).Should().Be("kept");
            File.GetAttributes(path).HasFlag(FileAttributes.ReadOnly).Should().BeTrue();
            printer.Media?.Label.Should().Be("old.txt");
            printer.Held.ToArray().Should().Equal((byte)'A');
            File.SetAttributes(path, FileAttributes.Normal);
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Recording to another file when the current one cannot take what is held fails with the reason and keeps the
    ///  bytes; recording again lets the old file go and gives the new one every byte.
    /// </summary>
    [TestMethod]
    public void RecordAfterAFailedFileGivesTheNextFileEveryByte()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            printer.Attach(new FailingStream(), "full.txt", "TXT");
            printer.Send((byte)'O');
            printer.Send((byte)'K');
            string next = Path.Join(folder, "next.txt");
            JsonObject args = new() { ["path"] = next };

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", args))
                .Should().Throw<IOException>().WithMessage("*disk full*");

            printer.Media?.Label.Should().Be("full.txt", "the failed file shows its warning until it is let go");
            printer.Held.ToArray().Should().Equal((byte)'O', (byte)'K');
            File.Exists(next).Should().BeFalse("the new file is removed when the old attachment cannot let go");

            MediaActions.Device(printer, "record", args);
            printer.Media?.Label.Should().Be(next);
            printer.Detach();
            File.ReadAllText(next).Should().Be("OK");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A failure a frame's flush met is still said as the session closes the file, with the bytes it left held.
    /// </summary>
    [TestMethod]
    public void CloseOutputSaysAFailureAFlushAlreadyMet()
    {
        OutputDevice printer = Printer();
        printer.Attach(new FailingStream(), "full.txt", "TXT");
        printer.Send((byte)'A');
        MediaActions.FlushOutput([printer]);
        printer.Media?.Warning.Should().NotBeNull();

        List<string> said = MediaActions.CloseOutput([printer]);

        said.Should().HaveCount(2);
        said[0].Should().Contain("full.txt").And.Contain("disk full");
        said[1].Should().Contain("1 byte the machine sent went to no file");
        printer.Media.Should().BeNull();
    }

    private static string ReadWhileOpen(string path)
    {
        using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        using StreamReader reader = new(stream);
        return reader.ReadToEnd();
    }

    private static OutputDevice Printer() => OutputDevice.Printer("Centronics parallel printer", "Test port");
}
