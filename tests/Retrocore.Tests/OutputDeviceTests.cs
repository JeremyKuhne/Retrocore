// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug;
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
    ///  The Model II's printer takes the PIO's port B, and its serial ports what the SIO's channels send, with nothing of
    ///  what sets them up: the Technical Reference Manual's port address allocation has the channels' data at <c>$F4</c>
    ///  and <c>$F5</c> and their commands and status at <c>$F6</c> and <c>$F7</c>.
    /// </summary>
    [TestMethod]
    public void Model2PrinterAndSerialPortsAreDevices()
    {
        Trs80Model2Machine machine = Trs80Model2Tests.Create(new());
        Trs80Model2Bus bus = machine.Bus;
        machine.Devices.Select(device => device.Id).Should().EndWith(["printer", "serialA", "serialB"]);

        bus.Out(0xE3, 0x0F);
        bus.Out(0xE1, (byte)'P');
        foreach (ushort control in (ushort[])[0xF6, 0xF7])
        {
            // A channel reset, then eight data bits received and the receiver on.
            foreach (byte value in (byte[])[0x18, 0x03, 0xC1]) { bus.Out(control, value); }
            (bus.In(control) & 0x05).Should().Be(0x04, "it can send, and nothing is received");
        }

        bus.Sio.ReceiveEnabled(0).Should().BeTrue();
        bus.Sio.ReceiveEnabled(1).Should().BeTrue();
        bus.Out(0xF4, (byte)'A');
        bus.Out(0xF5, (byte)'B');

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

            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path }).Should().NotBeNull(
                "the host acted, so the machine is not asked");

            printer.Send((byte)'!');
            MediaActions.FlushOutput([printer]);
            JsonObject json = DeviceJson.Write(printer);
            json["kind"]?.GetValue<string>().Should().Be("printer");
            json["media"]?["label"]?.GetValue<string>().Should().Be(path);
            json["media"]?["format"]?.GetValue<string>().Should().Be("TXT");
            json["output"]?["held"]?.GetValue<int>().Should().Be(0);
            json["output"]?["written"]?.GetValue<long>().Should().Be(3);
            ReadWhileOpen(path).Should().Be("HI!", "the file can be read while it is written");

            // Recording to another file closes the first.
            string next = Path.Join(folder, "next");
            printer.Send((byte)'A');
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = next });
            File.ReadAllText(path).Should().Be("HI!A", "pending bytes still go to the old file");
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
    ///  Recording to another file when the current one cannot take what is held fails with the reason and keeps the
    ///  bytes; recording again lets the old file go and gives the new one every byte.
    /// </summary>
    [TestMethod]
    public void RecordAfterAFailedFileGivesTheNextFileEveryByte()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            printer.Attach(new FailingStream(), "full.txt", "TXT");
            printer.Send((byte)'O');
            printer.Send((byte)'K');
            string next = Path.Join(folder, "next.txt");
            File.WriteAllText(next, "existing output");
            JsonObject args = new() { ["path"] = next };

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", args))
                .Should().Throw<IOException>().WithMessage("*disk full*");

            printer.Media?.Label.Should().Be("full.txt", "the failed file shows its warning until it is let go");
            printer.Media?.Warning.Should().Contain("disk full");
            printer.Held.ToArray().Should().Equal((byte)'O', (byte)'K');
            File.ReadAllText(next).Should().Be("existing output");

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

    /// <summary>
    ///  If the new file cannot be opened, the old file still receives the device's output.
    /// </summary>
    /// <param name="serial">Use a serial port rather than a printer.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FailedReplacementKeepsTheOldOutputFile(bool serial)
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice device = serial
            ? OutputDevice.SerialPort("serial", "Serial port", "RS-232 serial port", "Test port")
            : Printer();

        try
        {
            string path = Path.Join(folder, "output.txt");
            MediaActions.Device(device, "record", new JsonObject { ["path"] = path });
            device.Send((byte)'A');

            string missing = Path.Join(folder, "missing", "next.txt");
            FluentActions.Invoking(() => MediaActions.Device(device, "record", new JsonObject { ["path"] = missing }))
                .Should().Throw<DirectoryNotFoundException>();

            device.Media?.Label.Should().Be(path);
            device.Send((byte)'B');
            device.Detach();
            File.ReadAllText(path).Should().Be("AB");
        }
        finally
        {
            device.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Naming the current output file again does not restart the recording or erase any bytes.
    /// </summary>
    [TestMethod]
    public void RecordToTheAttachedOutputPathDoesNotTruncateIt()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string path = Path.Join(folder, "output.txt");
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path });
            printer.Send((byte)'A');
            printer.Flush();
            printer.Send((byte)'B');

            string samePath = Path.Join(folder, ".", "output.txt");
            FluentActions.Invoking(() => MediaActions.Device(printer, "record", new JsonObject { ["path"] = samePath }))
                .Should().Throw<InvalidOperationException>().WithMessage("*already sends to*");

            printer.Media?.Label.Should().Be(path);
            printer.Send((byte)'C');
            printer.Detach();
            File.ReadAllText(path).Should().Be("ABC");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A failed attached output still owns its path, so recording to it again is refused before that path is truncated.
    /// </summary>
    /// <param name="serial">Use a serial port rather than a printer.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RecordToTheFailedAttachedOutputPathDoesNotTruncateIt(bool serial)
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice device = Output(serial);
        try
        {
            string path = Path.Join(folder, "output.txt");
            File.WriteAllText(path, "older");
            device.Attach(new FailingStream(), path, "TXT");
            device.Send((byte)'A');
            device.Flush();
            device.Media?.Warning.Should().NotBeNull();

            FluentActions.Invoking(() => MediaActions.Device(device, "record", new JsonObject { ["path"] = path }))
                .Should().Throw<InvalidOperationException>().WithMessage("*already sends to*");

            File.ReadAllText(path).Should().Be("older");
            device.Held.ToArray().Should().Equal((byte)'A');
        }
        finally
        {
            device.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A replacement that fails while staged leaves the selected file and the failed current binding untouched.
    /// </summary>
    /// <param name="serial">Use a serial port rather than a printer.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FailedOutputReplacementKeepsTheDestinationAndCurrentBinding(bool serial)
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice device = Output(serial);
        string current = Path.Join(folder, "current.txt");
        string destination = Path.Join(folder, "destination.txt");
        try
        {
            File.WriteAllText(current, "current");
            File.WriteAllText(destination, "destination");
            device.Attach(new FailingStream(), current, "TXT");
            device.Send((byte)'A');
            device.Flush();
            device.Media?.Warning.Should().NotBeNull();
            MediaActions.OutputReplacementStaged = temporary =>
            {
                ReadWhileOpenBytes(temporary).Should().Equal((byte)'A');
                throw new IOException("staged replacement failed");
            };

            FluentActions.Invoking(() => MediaActions.Device(
                device,
                "record",
                new JsonObject { ["path"] = destination }))
                .Should().Throw<IOException>().WithMessage("staged replacement failed");

            File.ReadAllText(destination).Should().Be("destination");
            device.Media?.Label.Should().Be(current);
            device.Media?.Warning.Should().Contain("disk full");
            device.Held.ToArray().Should().Equal((byte)'A');
            Directory.EnumerateFiles(folder, "*.output").Should().BeEmpty();
        }
        finally
        {
            MediaActions.OutputReplacementStaged = null;
            device.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A destination changed while output is staged is not replaced; a fresh request against that revision succeeds.
    /// </summary>
    [TestMethod]
    public void AChangedOutputDestinationIsNotPublished()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string current = Path.Join(folder, "current.txt");
        string destination = Path.Join(folder, "destination.txt");
        try
        {
            File.WriteAllText(current, "current");
            File.WriteAllText(destination, "original");
            printer.Attach(new FailingStream(), current, "TXT");
            printer.Send((byte)'A');
            printer.Flush();
            MediaActions.OutputReplacementStaged = _ => File.WriteAllText(destination, "external");

            FluentActions.Invoking(() => MediaActions.Device(
                printer,
                "record",
                new JsonObject { ["path"] = destination }))
                .Should().Throw<IOException>().WithMessage("*changed after recording*");

            File.ReadAllText(destination).Should().Be("external");
            printer.Media?.Label.Should().Be(current);
            printer.Media?.Warning.Should().Contain("disk full");
            printer.Held.ToArray().Should().Equal((byte)'A');

            MediaActions.OutputReplacementStaged = null;
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = destination });
            ReadWhileOpen(destination).Should().Be("A");
            printer.Media?.Label.Should().Be(destination);
            printer.Media?.Warning.Should().BeNull();
            printer.Held.ToArray().Should().BeEmpty();
        }
        finally
        {
            MediaActions.OutputReplacementStaged = null;
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Record keeps the same lock as an image save through publication and releases it after attaching.
    /// </summary>
    [TestMethod]
    public void OutputReplacementHoldsTheImageLockThroughPublication()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string destination = Path.Join(folder, "output.txt");
        OutputDevice printer = Printer();
        try
        {
            File.WriteAllText(destination, "original");
            printer.Send((byte)'A');
            bool published = false;
            MediaActions.OutputReplacementPublished = target =>
            {
                string lockFile = LocalData.LockFor(target);
                File.Exists(lockFile).Should().BeTrue();
                FluentActions.Invoking(() =>
                {
                    using FileStream competing = new(lockFile, FileMode.Open, FileAccess.ReadWrite, FileShare.None);
                }).Should().Throw<IOException>();

                published = true;
            };

            MediaActions.Device(printer, "record", new JsonObject { ["path"] = destination });
            published.Should().BeTrue();
            ReadWhileOpen(destination).Should().Be("A");
            string target = ImageWriter.Resolve(destination);
            using FileStream held = ImageWriter.Lock(target);
            using FileStream retried = ImageWriter.Retry(() =>
            {
                try
                {
                    return new FileStream(LocalData.LockFor(target), FileMode.Open, FileAccess.ReadWrite, FileShare.None);
                }
                finally
                {
                    held.Dispose();
                }
            });
        }
        finally
        {
            MediaActions.OutputReplacementPublished = null;
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A recording cannot start while another device is replacing the same file, even when both files are empty.
    /// </summary>
    [TestMethod]
    public void AnOverlappingEmptyRecordingKeepsItsOutput()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string destination = Path.Join(folder, "output.txt");
        OutputDevice first = Printer();
        OutputDevice second = Printer();
        JsonObject record = new() { ["path"] = destination };
        try
        {
            File.WriteAllBytes(destination, []);
            second.Send((byte)'B');
            MediaActions.OutputReplacementStaged = _ =>
            {
                MediaActions.OutputReplacementStaged = null;
                FluentActions.Invoking(() => MediaActions.Device(second, "record", record))
                    .Should().Throw<IOException>().WithMessage("*already being written*");
            };

            MediaActions.Device(first, "record", record);
            second.Media.Should().BeNull();
            second.Held.ToArray().Should().Equal((byte)'B');
            first.Send((byte)'A');
            first.Detach();
            File.ReadAllText(destination).Should().Be("A");
        }
        finally
        {
            MediaActions.OutputReplacementStaged = null;
            second.Detach();
            first.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  On Windows, replacing output through the staged path keeps the selected file's attributes.
    /// </summary>
    [TestMethod]
    public void OutputReplacementKeepsWindowsFileAttributes()
    {
        if (!OperatingSystem.IsWindows())
        {
            Assert.Inconclusive("Windows file-replacement metadata is platform-specific.");
        }

        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string path = Path.Join(folder, "output.txt");
            File.WriteAllText(path, "old");
            File.SetAttributes(path, File.GetAttributes(path) | FileAttributes.Hidden);
            printer.Send((byte)'A');

            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path });
            File.GetAttributes(path).HasFlag(FileAttributes.Hidden).Should().BeTrue();
            ReadWhileOpen(path).Should().Be("A");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A newly-created output is opened with the normal live-file sharing policy, not the staging stream's.
    /// </summary>
    [TestMethod]
    public void ANewOutputCannotBeDeletedWhileRecordingOnWindows()
    {
        if (!OperatingSystem.IsWindows())
        {
            Assert.Inconclusive("File sharing is platform-specific.");
        }

        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string path = Path.Join(folder, "output.txt");
        try
        {
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path });

            FluentActions.Invoking(() => File.Delete(path)).Should().Throw<IOException>();
            printer.Media?.Label.Should().Be(path);
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  If reopening a published replacement fails, the original destination and output state are restored.
    /// </summary>
    [TestMethod]
    public void OutputReopenFailureRestoresTheDestinationAndBinding()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string path = Path.Join(folder, "output.txt");
        try
        {
            File.WriteAllText(path, "old");
            printer.Send((byte)'A');
            MediaActions.OutputReplacementPublished = _ => throw new IOException("reopen unavailable");

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", new JsonObject { ["path"] = path }))
                .Should().Throw<IOException>().WithMessage("reopen unavailable");

            File.ReadAllText(path).Should().Be("old");
            printer.Media.Should().BeNull("the prior no-file state is still held");
            printer.Held.ToArray().Should().Equal((byte)'A');
        }
        finally
        {
            MediaActions.OutputReplacementPublished = null;
            printer.Detach();
            if (File.Exists(path)) { File.SetAttributes(path, FileAttributes.Normal); }
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  On Unix, an existing destination stays at its selected path until atomic publication can replace it.
    /// </summary>
    [TestMethod]
    public void UnixOutputReplacementKeepsTheDestinationUntilPublication()
    {
        if (OperatingSystem.IsWindows())
        {
            Assert.Inconclusive("Unix output publication uses a different primitive.");
        }

        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string path = Path.Join(folder, "output.txt");
        try
        {
            File.WriteAllText(path, "old");
            printer.Send((byte)'A');
            bool publishing = false;
            void Publishing(string destination, string backup)
            {
                destination.Should().Be(path);
                File.ReadAllText(destination).Should().Be("old");
                File.ReadAllText(backup).Should().Be("old");
                publishing = true;
            }

            MediaActions.OutputReplacementPublishing = Publishing;
            MediaActions.OutputReplacementPublished = _ => throw new IOException("publication failed");

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", new JsonObject { ["path"] = path }))
                .Should().Throw<IOException>().WithMessage("publication failed");

            publishing.Should().BeTrue();
            File.ReadAllText(path).Should().Be("old");
            Directory.EnumerateFiles(folder, "*.output-backup").Should().BeEmpty();
            printer.Media.Should().BeNull();
            printer.Held.ToArray().Should().Equal((byte)'A');
        }
        finally
        {
            MediaActions.OutputReplacementPublishing = null;
            MediaActions.OutputReplacementPublished = null;
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Replacing an output on Unix keeps the destination's permissions.
    /// </summary>
    [TestMethod]
    public void UnixOutputReplacementPreservesDestinationMode()
    {
        if (OperatingSystem.IsWindows())
        {
            Assert.Inconclusive("Unix file modes are platform-specific.");
        }

        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string path = Path.Join(folder, "output.txt");
        UnixFileMode mode = UnixFileMode.UserRead | UnixFileMode.UserWrite;
        try
        {
            File.WriteAllText(path, "old");
            File.SetUnixFileMode(path, mode);
            printer.Send((byte)'A');

            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path });

            File.ReadAllText(path).Should().Be("A");
            File.GetUnixFileMode(path).Should().Be(mode);
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  If both reopening and restoring an existing output fail, its backup is retained and named in the error.
    /// </summary>
    [TestMethod]
    public void FailedOutputRollbackRetainsAndReportsTheOriginalBackup()
    {
        if (!OperatingSystem.IsWindows())
        {
            Assert.Inconclusive("Rollback sharing is tested with Windows file locks.");
        }

        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string path = Path.Join(folder, "output.txt");
        FileStream? blocker = null;
        try
        {
            File.WriteAllText(path, "old");
            printer.Send((byte)'A');
            MediaActions.OutputReplacementPublished = published =>
            {
                blocker = new(published, FileMode.Open, FileAccess.Read, FileShare.Read);
                throw new IOException("reopen unavailable");
            };

            IOException failure = FluentActions.Invoking(() =>
                MediaActions.Device(printer, "record", new JsonObject { ["path"] = path }))
                .Should().Throw<IOException>().Which;

            string backup = Directory.EnumerateFiles(folder, "*.output-backup").Should().ContainSingle().Which;
            failure.Message.Should().Contain("reopen unavailable").And.Contain(backup);
            File.ReadAllText(backup).Should().Be("old");
            File.ReadAllText(path).Should().Be("A");
            printer.Media.Should().BeNull();
            printer.Held.ToArray().Should().Equal((byte)'A');
        }
        finally
        {
            MediaActions.OutputReplacementPublishing = null;
            MediaActions.OutputReplacementPublished = null;
            blocker?.Dispose();
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A post-commit backup cleanup failure leaves the new binding attached and reports a media warning.
    /// </summary>
    [TestMethod]
    public void CommittedOutputCleanupFailureDoesNotFailRecord()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        string path = Path.Join(folder, "output.txt");
        try
        {
            File.WriteAllText(path, "old");
            printer.Send((byte)'A');
            MediaActions.OutputBackupDeleting = _ => throw new IOException("backup cleanup denied");

            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path });

            printer.Media?.Label.Should().Be(path);
            printer.Media?.Warning.Should().BeNull("cleanup is not a write failure");
            string backup = Directory.EnumerateFiles(folder, "*.output-backup").Should().ContainSingle().Which;
            File.ReadAllText(backup).Should().Be("old");
            printer.Send((byte)'B');
            string next = Path.Join(folder, "next.txt");
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = next });

            File.ReadAllText(path).Should().Be("AB", "the healthy binding was flushed before switching");
            MediaActions.PrepareCloseOutput([printer]).Should().BeEmpty("cleanup is not a close failure");
            List<string> reported = [];
            DebugSession.ReportOutputNotices([printer], reported.Add);
            string notice = reported.Should().ContainSingle().Which;
            notice.Should().Contain("backup could not be removed").And.Contain(backup);
            printer.Held.ToArray().Should().BeEmpty();
        }
        finally
        {
            MediaActions.OutputBackupDeleting = null;
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Only one output device on a machine owns a destination while it is attached.
    /// </summary>
    [TestMethod]
    public void AnotherOutputDeviceCannotTakeTheAttachedPath()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice first = Printer();
        OutputDevice second = Output(serial: true);
        try
        {
            string path = Path.Join(folder, "output.txt");
            IDevice[] devices = [first, second];
            MediaActions.Device(first, "record", new JsonObject { ["path"] = path }, devices: devices);
            first.Send((byte)'A');

            FluentActions.Invoking(() => MediaActions.Device(
                second,
                "record",
                new JsonObject { ["path"] = path },
                devices: devices))
                .Should().Throw<InvalidOperationException>().WithMessage("*already sends to*");

            second.Media.Should().BeNull();
            first.Media?.Label.Should().Be(path);
            first.Send((byte)'B');
            first.Detach();
            File.ReadAllText(path).Should().Be("AB");
        }
        finally
        {
            first.Detach();
            second.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A symlink to another output device's file is owned by that device too.
    /// </summary>
    [TestMethod]
    public void AnotherOutputDeviceCannotTakeAnAttachedPathAlias()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice first = Printer();
        OutputDevice second = Output(serial: true);
        try
        {
            string path = Path.Join(folder, "output.txt");
            string alias = Path.Join(folder, "alias.txt");
            IDevice[] devices = [first, second];
            MediaActions.Device(first, "record", new JsonObject { ["path"] = path }, devices: devices);
            first.Send((byte)'A');
            try
            {
                File.CreateSymbolicLink(alias, path);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                Assert.Inconclusive($"Symbolic links cannot be made here: {exception.Message}");
            }

            FluentActions.Invoking(() => MediaActions.Device(
                second,
                "record",
                new JsonObject { ["path"] = alias },
                devices: devices))
                .Should().Throw<InvalidOperationException>().WithMessage("*already sends to*");

            second.Media.Should().BeNull();
            first.Send((byte)'B');
            first.Detach();
            File.ReadAllText(path).Should().Be("AB");
        }
        finally
        {
            first.Detach();
            second.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Replacing a hard-link alias of a failed output replaces that directory entry, not the file still named by
    ///  the failed binding.
    /// </summary>
    [TestMethod]
    public void FailedOutputReplacementDoesNotTruncateAHardLinkAlias()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string current = Path.Join(folder, "current.txt");
            string alias = Path.Join(folder, "alias.txt");
            File.WriteAllText(current, "old");
            CreateHardLink(alias, current);
            printer.Attach(new FailingStream(), current, "TXT");
            printer.Send((byte)'A');
            printer.Flush();
            printer.Media?.Warning.Should().NotBeNull();

            MediaActions.Device(printer, "record", new JsonObject { ["path"] = alias });

            File.ReadAllText(current).Should().Be("old", "the old hard link still names the old underlying file");
            ReadWhileOpen(alias).Should().Be("A");
            printer.Media?.Label.Should().Be(alias);
            printer.Media?.Warning.Should().BeNull();
            printer.Held.ToArray().Should().BeEmpty();
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A link naming the attached output is the attached output, even though its text path differs.
    /// </summary>
    [TestMethod]
    public void RecordToAnAttachedOutputLinkDoesNotTruncateIt()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string path = Path.Join(folder, "output.txt");
            string link = Path.Join(folder, "alias.txt");
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = path });
            printer.Send((byte)'A');
            try
            {
                File.CreateSymbolicLink(link, path);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                Assert.Inconclusive($"Symbolic links cannot be made here: {exception.Message}");
            }

            FluentActions.Invoking(() => MediaActions.Device(printer, "record", new JsonObject { ["path"] = link }))
                .Should().Throw<InvalidOperationException>().WithMessage("*already sends to*");

            printer.Send((byte)'B');
            printer.Detach();
            File.ReadAllText(path).Should().Be("AB");
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Replacing output selected through a symlink replaces the link's target without replacing the link itself.
    /// </summary>
    [TestMethod]
    public void OutputReplacementThroughALinkKeepsTheLink()
    {
        string folder = Path.Join(AppContext.BaseDirectory, $"retrocore-output-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        OutputDevice printer = Printer();
        try
        {
            string target = Path.Join(folder, "target.txt");
            string link = Path.Join(folder, "selected.txt");
            File.WriteAllText(target, "old");
            try
            {
                File.CreateSymbolicLink(link, target);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                Assert.Inconclusive($"Symbolic links cannot be made here: {exception.Message}");
            }

            printer.Send((byte)'A');
            MediaActions.Device(printer, "record", new JsonObject { ["path"] = link });
            printer.Media?.Label.Should().Be(link);
            printer.Detach();
            File.ReadAllText(target).Should().Be("A");
            new FileInfo(link).LinkTarget.Should().NotBeNull();
        }
        finally
        {
            printer.Detach();
            Directory.Delete(folder, recursive: true);
        }
    }

    private static string ReadWhileOpen(string path)
    {
        using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        using StreamReader reader = new(stream);
        return reader.ReadToEnd();
    }

    private static byte[] ReadWhileOpenBytes(string path)
    {
        using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
        byte[] bytes = new byte[stream.Length];
        stream.ReadExactly(bytes);
        return bytes;
    }

    private static void CreateHardLink(string link, string target)
    {
        System.Diagnostics.ProcessStartInfo start;
        if (OperatingSystem.IsWindows())
        {
            start = new("cmd.exe", ["/d", "/c", "mklink", "/H", link, target]);
        }
        else
        {
            start = new("ln", [target, link]);
        }

        start.CreateNoWindow = true;
        start.RedirectStandardOutput = true;
        start.RedirectStandardError = true;
        using System.Diagnostics.Process? process = System.Diagnostics.Process.Start(start);
        if (process is null) { throw new AssertFailedException("Could not create a hard link."); }
        process.WaitForExit();
        if (process.ExitCode != 0)
        {
            string output = process.StandardOutput.ReadToEnd();
            string error = process.StandardError.ReadToEnd();
            Assert.Inconclusive($"Hard links cannot be made here: {output} {error}");
        }
    }

    private static OutputDevice Output(bool serial) => serial
        ? OutputDevice.SerialPort("serial", "Serial port", "RS-232 serial port", "Test port")
        : Printer();

    private static OutputDevice Printer() => OutputDevice.Printer("Centronics parallel printer", "Test port");
}
