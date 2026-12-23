// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto's Trident controller, drives and packs on their own, driven with the control words its microcode sends
///  (Bates's <i>Trident disk for the Alto</i>, November 24, 1979).
/// </summary>
[TestClass]
public class AltoTridentTests
{
    // The status word's bits.
    private const int HeadOverflow = 0x4000;
    private const int DeviceCheck = 0x2000;
    private const int NotReady = 0x0400;
    private const int SectorOverflow = 0x0200;
    private const int WriteLate = 0x0100;
    private const int CompareError = 0x0040;
    private const int ReadOnly = 0x0020;
    private const int Offset = 0x0010;
    private const int Errors = 0xE3C0;

    /// <summary>
    ///  An image is 1,037 words a sector, low byte first, the first of them unused: a sector's words are where the
    ///  format puts them, and the image comes back as it was.
    /// </summary>
    /// <param name="heads">The model's heads.</param>
    /// <param name="bytes">The image's size.</param>
    [TestMethod]
    [DataRow(5, 76_063_950)]
    [DataRow(19, 289_043_010)]
    public void ImagesRoundTrip(int heads, int bytes)
    {
        byte[] image = new byte[bytes];
        int index = (((814 * heads) + 2) * 9) + 7;
        Span<byte> sector = image.AsSpan(index * 1037 * 2, 1037 * 2);
        for (int word = 0; word < 1037; word++)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(sector[(word * 2)..], (ushort)(word * 3));
        }

        TridentPack pack = TridentPack.FromImage(image);
        pack.Model.Heads.Should().Be(heads);
        pack.Index(814, 2, 7).Should().Be(index);
        pack.ReadWords(index).Should().Equal(Enumerable.Range(1, 1036).Select(word => (ushort)(word * 3)));
        pack.ToImage().AsSpan().SequenceEqual(image).Should().BeTrue();

        Action small = () => TridentPack.FromImage(image.AsSpan(1));
        small.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A sector's bits give its words back, a changed bit in any block doesn't, and its remainders are those of its
    ///  distance from the block's end by X^11 + X^2 + 1 (times X^11) and X^21 + 1 (section 6).
    /// </summary>
    [TestMethod]
    public void ErrorCodeFindsAChangedBit()
    {
        ushort[] words = Words(seed: 1, 1036);
        TridentTrack track = TridentTrack.Format(words);
        ushort[] read = new ushort[1036];
        track.TryDecode(read).Should().BeTrue();
        read.Should().Equal(words);

        // The header's, label's and data's blocks start at words 29, 45 and 69 (32 and 14 words lost, section 5).
        foreach (int word in (int[])[29, 54, 69, 1094])
        {
            track.Write(word * 16, (ushort)(track.Read(word * 16) ^ 1));
            track.TryDecode(read).Should().BeFalse();
            track.Write(word * 16, (ushort)(track.Read(word * 16) ^ 1));
        }

        track.TryDecode(read).Should().BeTrue();

        foreach (int distance in (int[])[0, 9, 40, 1000, 16_400])
        {
            TridentErrorCode code = default;
            code.Check(1);
            for (int word = 0; word < 1026; word++)
            {
                int bits = track.Read((69 + word) * 16);
                code.Check(((1025 - word) * 16) <= distance && ((1026 - word) * 16) > distance ? bits ^ (1 << (distance % 16)) : bits);
            }

            (code.Read >> 21).Should().Be(PowerOfX(distance + 11));
            (code.Read & 0x1F_FFFF).Should().Be(1u << (distance % 21));
        }

        static uint PowerOfX(int power)
        {
            uint value = 1;
            for (int i = 0; i < power; i++)
            {
                value <<= 1;
                value ^= (value & 0x800) != 0 ? 0x805u : 0;
            }

            return value;
        }
    }

    /// <summary>
    ///  A sector's three blocks are written after a sector pulse, land in the pack's image, and are read back with their
    ///  error codes and remainders of 0, at once and from an image.
    /// </summary>
    [TestMethod]
    public void WritesAndReadsASector()
    {
        AltoTridentMicrocode microcode = new(TridentModel.T80);
        microcode.Select(cylinder: 3, head: 2);
        ushort[] words = Words(seed: 2, 1036);
        microcode.WriteSector(4, words);
        (microcode.Controller.Status & Errors).Should().Be(0);
        microcode.Pack.IsDirty.Should().BeTrue();
        microcode.Pack.ReadWords(microcode.Pack.Index(3, 2, 4)).Should().Equal(words);

        // The error words are on the disk, so they are only known to be right by the remainders.
        ushort[] read = microcode.ReadSector(4);
        (microcode.Controller.Status & Errors).Should().Be(0);
        Data(read).Should().Equal(words);
        Remainders(read).Should().OnlyContain(word => word == 0);

        AltoTridentMicrocode again = new(TridentModel.T80, TridentPack.FromImage(microcode.Pack.ToImage()));
        again.Select(cylinder: 3, head: 2);
        read = again.ReadSector(4);
        Data(read).Should().Equal(words);
        Remainders(read).Should().OnlyContain(word => word == 0);
        again.Pack.IsDirty.Should().BeFalse();

        // One changed bit in the data's block is seen in its remainders alone.
        int index = again.Pack.Index(3, 2, 4);
        again.Pack.Write(index, 100 * 16, (ushort)(again.Pack.Track(index).Read(100 * 16) ^ 0x10));
        read = again.ReadSector(4);
        Remainders(read)[..4].Should().OnlyContain(word => word == 0);
        Remainders(read)[4..].Should().NotContain((ushort)0);
        again.Pack.ToImage().AsSpan().SequenceEqual(microcode.Pack.ToImage()).Should().BeTrue("a bad block isn't taken");
    }

    /// <summary>
    ///  Data words sent with a read are compared with the block's; one that differs is an error, which stops writing until
    ///  it is cleared.
    /// </summary>
    [TestMethod]
    public void ComparesWhatItReads()
    {
        AltoTridentMicrocode microcode = new(TridentModel.T80);
        ushort[] words = Words(seed: 3, 1036);
        microcode.Select(cylinder: 0, head: 1);
        microcode.WriteSector(5, words);

        microcode.CheckHeader(5, words[0], words[1]);
        (microcode.Controller.Status & Errors).Should().Be(0);
        microcode.CheckHeader(5, words[0], (ushort)(words[1] ^ 1));
        (microcode.Controller.Status & Errors).Should().Be(CompareError);

        microcode.WriteSector(5, Words(seed: 4, 1036));
        microcode.Pack.ReadWords(microcode.Pack.Index(0, 1, 5)).Should().Equal(words);

        microcode.ClearErrors();
        (microcode.Controller.Status & Errors).Should().Be(0);
        microcode.WriteSector(5, Words(seed: 4, 1036));
        microcode.Pack.ReadWords(microcode.Pack.Index(0, 1, 5)).Should().Equal(Words(seed: 4, 1036));
    }

    /// <summary>
    ///  A write whose words don't come in time, and one that is still going at the next sector pulse, are errors.
    /// </summary>
    [TestMethod]
    public void WritesThatDontFitAreErrors()
    {
        AltoTridentMicrocode microcode = new(TridentModel.T80);
        microcode.Select(cylinder: 0, head: 0);
        microcode.WaitForSector(2);
        microcode.Send(AltoTridentMicrocode.AtSector | AltoTridentMicrocode.ReleaseWord);
        microcode.Send(AltoTridentMicrocode.WriteWord);
        microcode.SendData(11, 1, 2, 3);
        microcode.Run(2 * AltoTridentMicrocode.SectorCycles);
        (microcode.Controller.Status & WriteLate).Should().NotBe(0);

        microcode.Stop();
        (microcode.Controller.Status & Errors).Should().Be(0);
        microcode.Start();
        microcode.WaitForSector(2);
        microcode.Send(AltoTridentMicrocode.AtSector | AltoTridentMicrocode.ReleaseWord);
        microcode.Send(AltoTridentMicrocode.WriteWord);
        microcode.SendData(1201, 1);
        microcode.SendData(new ushort[1200]);
        microcode.Send(AltoTridentMicrocode.ReleaseWord);
        microcode.Run(3 * AltoTridentMicrocode.SectorCycles);
        (microcode.Controller.Status & Errors).Should().Be(SectorOverflow);
    }

    /// <summary>
    ///  A seek takes 3 ms to the next cylinder and 50 ms across the pack, the drive isn't ready meanwhile, and one past
    ///  the last cylinder, or while the heads are offset, is a device check, which the check reset clears.
    /// </summary>
    [TestMethod]
    public void Seeks()
    {
        AltoTridentMicrocode microcode = new(TridentModel.T80);
        SeekMilliseconds(1).Should().BeApproximately(3, 0.05);
        SeekMilliseconds(0).Should().BeApproximately(3, 0.05);
        SeekMilliseconds(814).Should().BeApproximately(50, 0.5);
        microcode.Drive.Cylinder.Should().Be(814);

        microcode.Send(AltoTridentMicrocode.CylinderWord | 815);
        microcode.Run(1000);
        (microcode.Controller.Status & Errors).Should().Be(DeviceCheck);
        microcode.Send(AltoTridentMicrocode.ReleaseWord | 8);
        microcode.Run(1000);
        (microcode.Controller.Status & Errors).Should().Be(0);

        microcode.Send(AltoTridentMicrocode.HeadWord | 0x80);
        microcode.Send(AltoTridentMicrocode.CylinderWord | 3);
        microcode.Run(1000);
        (microcode.Controller.Status & (Errors | Offset)).Should().Be(DeviceCheck | Offset);
        microcode.Drive.Cylinder.Should().Be(814);

        double SeekMilliseconds(int cylinder)
        {
            microcode.Send(AltoTridentMicrocode.CylinderWord | cylinder);
            int cycles = 0;
            while (microcode.Drive.Ready)
            {
                microcode.Run(1);
            }

            for (; !microcode.Drive.Ready; cycles++)
            {
                (microcode.Controller.Status & NotReady).Should().NotBe(0);
                microcode.Run(1);
            }

            return cycles * 170e-6;
        }
    }

    /// <summary>
    ///  The status word says what is wrong with a drive: a head the model doesn't have, a write to a read-only pack, no
    ///  drive of that number, and an empty one.
    /// </summary>
    [TestMethod]
    public void StatusSaysWhatIsWrong()
    {
        AltoTridentMicrocode microcode = new(TridentModel.T80);
        microcode.Send(AltoTridentMicrocode.HeadWord | 5);
        microcode.Run(1000);
        (microcode.Controller.Status & Errors).Should().Be(HeadOverflow);

        // The head reset selects head 0, and each advance the next one.
        microcode.Send(AltoTridentMicrocode.ReleaseWord | 0x10);
        microcode.Run(1000);
        (microcode.Controller.Status & Errors).Should().Be(0);
        for (int head = 1; head <= 5; head++)
        {
            microcode.Send(AltoTridentMicrocode.ReleaseWord | 1);
        }

        microcode.Run(1000);
        (microcode.Controller.Status & Errors).Should().Be(HeadOverflow);
        microcode.Send(AltoTridentMicrocode.HeadWord | 4);
        microcode.Run(1000);
        (microcode.Controller.Status & Errors).Should().Be(0);

        microcode.Drive.SetWriteProtected(writeProtected: true);
        microcode.WriteSector(3, Words(seed: 5, 1036));
        (microcode.Controller.Status & (Errors | ReadOnly)).Should().Be(DeviceCheck | ReadOnly);
        microcode.Pack.ReadWords(microcode.Pack.Index(0, 4, 3)).Should().OnlyContain(word => word == 0);

        microcode.Send(AltoTridentMicrocode.DriveWord | 1);
        microcode.Run(1000);
        microcode.Controller.SelectedDrive.Should().BeNull();
        (microcode.Controller.Status & 0xFFF0).Should().Be(0x1C00);

        // Stopping selects drive 0 again.
        microcode.Stop();
        microcode.Controller.SelectedDrive.Should().BeSameAs(microcode.Drive);
        microcode.Drive.Eject();
        (microcode.Controller.Status & 0xDFF0).Should().Be(0x0C00);
    }

    /// <summary>
    ///  The bus has the status only while the controller runs, and each sector's pulse wakes the output task that waits
    ///  for it.
    /// </summary>
    [TestMethod]
    public void RunsWhenStarted()
    {
        AltoTridentMicrocode microcode = new(TridentModel.T80);
        AltoTaskFunctions status = new(AltoTasks.TridentOutput, AltoBusSource.None, 0, 8);
        microcode.Controller.ReadBus(status).Should().Be(microcode.Controller.Status);
        AltoTaskFunctions pause = new(AltoTasks.TridentOutput, AltoBusSource.None, 0, 0xC);

        microcode.WaitForSector(6);
        microcode.Controller.Execute(pause, 0);
        microcode.Run(3);
        microcode.Controller.Wakeups.Should().Be(0);
        microcode.WaitForSector(7);
        microcode.Run(3);
        microcode.Controller.Wakeups.Should().Be(1 << AltoTasks.TridentOutput);

        microcode.Stop();
        microcode.Run(3 * AltoTridentMicrocode.SectorCycles);
        microcode.Controller.Wakeups.Should().Be(0);
        microcode.Controller.ReadBus(status).Should().Be(0xFFFF);
    }

    private static ushort[] Words(int seed, int count)
    {
        Random random = new(seed);
        return [.. Enumerable.Range(0, count).Select(_ => (ushort)random.Next(0x10000))];
    }

    // A sector as it is read: each block's words, its two error words and their two remainders.
    private static ushort[] Data(ushort[] read) => [.. read[..2], .. read[6..16], .. read[20..1044]];

    private static ushort[] Remainders(ushort[] read) => [.. read[4..6], .. read[18..20], .. read[1046..1048]];
}
