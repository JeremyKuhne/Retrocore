// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Retrocore.Desktop;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's persistence: phosphors that fade, and flicker made steady.
/// </summary>
[TestClass]
public sealed class DesktopPicturePersistenceTests
{
    private const uint Black = 0xFF00_0000;
    private const uint White = 0xFFFF_FFFF;
    private const uint Green = 0xFF66_FF33;

    // Half of white's light.
    private const uint Half = 0xFFBC_BCBC;

    private static long At(double milliseconds) => (long)(milliseconds * Stopwatch.Frequency / 1000);

    private static uint[] Shown(PictureAfterglow glow, double milliseconds)
    {
        uint[] target = new uint[glow.Width * glow.Height];
        glow.Show(target, At(milliseconds));
        return target;
    }

    // The part of white's light a gray gives, from 0 to 1.
    private static double Light(uint pixel) => PictureScaler.LightOf[(byte)pixel] / (double)ushort.MaxValue;

    /// <summary>
    ///  What goes dark fades as Application Note 115 has it: a P1 is at 10% after 24 ms and 1% after 48, and a P39 at
    ///  40% after 25 ms, 10% after 150 and 5% after 275.
    /// </summary>
    /// <param name="kind">The persistence.</param>
    /// <param name="after">The milliseconds since the dot was lit.</param>
    /// <param name="left">The part of its light left.</param>
    [TestMethod]
    [DataRow(PicturePersistence.Short, 24, 0.10)]
    [DataRow(PicturePersistence.Short, 48, 0.01)]
    [DataRow(PicturePersistence.Long, 25, 0.40)]
    [DataRow(PicturePersistence.Long, 150, 0.10)]
    [DataRow(PicturePersistence.Long, 275, 0.05)]
    [DataRow(PicturePersistence.Long, 1100, 0.0)]
    [DataRow(PicturePersistence.Steady, 1, 0.0)]
    public void DarkDotsFadeAsThePhosphorDoes(object kind, int after, double left)
    {
        PictureAfterglow glow = new();
        glow.Take([White], 1, 1, (PicturePersistence)kind, At(1000), next: true);
        glow.Take([Black], 1, 1, (PicturePersistence)kind, At(1001), next: true);
        Light(Shown(glow, 1000 + after)[0]).Should().BeApproximately(left, 0.005);
    }

    /// <summary>
    ///  Dots that light are as they should be from their first frame, and stay so while the machine draws nothing new.
    /// </summary>
    [TestMethod]
    public void LitDotsAreUnchanged()
    {
        PictureAfterglow glow = new();
        glow.Take([Black, Green, White], 3, 1, PicturePersistence.Long, At(0), next: true);
        glow.Take([Green, Green, White], 3, 1, PicturePersistence.Long, At(17), next: true);
        Shown(glow, 17).Should().Equal(Green, Green, White);
        Shown(glow, 900).Should().Equal(Green, Green, White);
    }

    /// <summary>
    ///  A fading dot keeps its color, and one lit dimly shows through once the light left is less.
    /// </summary>
    [TestMethod]
    public void FadingKeepsTheColor()
    {
        const uint dim = 0xFF00_2000;
        PictureAfterglow glow = new();
        glow.Take([Green, Green], 2, 1, PicturePersistence.Long, At(0), next: true);
        for (int frame = 1; frame <= 61; frame++)
        {
            glow.Take([Black, dim], 2, 1, PicturePersistence.Long, At(frame * 17), next: true);
            uint[] shown = Shown(glow, frame * 17);
            uint green = (byte)(shown[0] >> 8);
            green.Should().BeGreaterThanOrEqualTo((byte)shown[0]).And.BeGreaterThanOrEqualTo((byte)(shown[0] >> 16));
            ((byte)(shown[1] >> 8)).Should().BeGreaterThanOrEqualTo(0x20);
        }

        Shown(glow, 61 * 17)[1].Should().Be(dim);

        // The dim light took over, and fades from when it was last lit.
        glow.Take([Black, Black], 2, 1, PicturePersistence.Long, At(62 * 17), next: true);
        ((byte)(Shown(glow, 62 * 17)[1] >> 8)).Should().BeInRange(1, 0x1F);
    }

    /// <summary>
    ///  What is left of a brighter color fades over the dimmer one that follows it, as over black, and the dimmer one is
    ///  lit all the while.
    /// </summary>
    /// <param name="kind">The persistence.</param>
    [TestMethod]
    [DataRow(PicturePersistence.Short)]
    [DataRow(PicturePersistence.Long)]
    public void BrighterLightFadesOverADimmerColor(object kind)
    {
        const uint Red = 0xFF00_00FF;
        PictureAfterglow glow = new();
        glow.Take([White, White], 2, 1, (PicturePersistence)kind, At(0), next: true);
        for (int frame = 1; frame <= 70; frame++)
        {
            glow.Take([Red, Black], 2, 1, (PicturePersistence)kind, At(frame * 17), next: true);
            uint[] shown = Shown(glow, frame * 17);
            (shown[0] & 0xFF).Should().Be(0xFF);
            (shown[0] >> 8).Should().Be(shown[1] >> 8, $"frame {frame} fades as over black");
            if (frame == 1) { (shown[1] >> 8 & 0xFF).Should().BeGreaterThan(0x60); }
        }

        Shown(glow, 70 * 17).Should().Equal(Red, Black);

        // The red was lit until the last frame, so it fades from there.
        glow.Take([Black, Black], 2, 1, (PicturePersistence)kind, At(71 * 17), next: true);
        (Shown(glow, 71 * 17)[0] & 0xFF).Should().BeGreaterThan(0x60);
    }

    /// <summary>
    ///  A dot that changes back and forth every frame shows half of each one's light, steadily.
    /// </summary>
    /// <param name="kind">The persistence.</param>
    [TestMethod]
    [DataRow(PicturePersistence.Steady)]
    [DataRow(PicturePersistence.Short)]
    public void FlickerIsSteady(object kind)
    {
        PictureAfterglow glow = new();
        for (int frame = 0; frame < 40; frame++)
        {
            glow.Take([(frame & 1) == 0 ? White : Black, Green], 2, 1, (PicturePersistence)kind, At(frame * 17), next: true);
            if (frame >= 10) { Shown(glow, frame * 17).Should().Equal(Half, Green); }
        }
    }

    /// <summary>
    ///  Text that scrolls a dot a frame is not mixed, though stripes of it are lit, dark and lit again.
    /// </summary>
    [TestMethod]
    public void ScrollingIsNotMixed()
    {
        uint[] text = [Black, Black, Black, White, Black, White, White, Black, Black, White, Black, White, Black, Black, Black, Black];
        PictureAfterglow glow = new();
        for (int frame = 0; frame < 12; frame++)
        {
            uint[] row = text[frame..(frame + 4)];
            glow.Take(row, 4, 1, PicturePersistence.Steady, At(frame * 17), next: true);
            Shown(glow, frame * 17).Should().Equal(row);
        }
    }

    /// <summary>
    ///  Frames that don't follow each other are not mixed, and a picture of another size starts afresh.
    /// </summary>
    [TestMethod]
    public void OnlyFramesInARowAreMixed()
    {
        PictureAfterglow glow = new();
        glow.HasPicture.Should().BeFalse();
        for (int frame = 0; frame < 8; frame++)
        {
            uint dot = (frame & 1) == 0 ? White : Black;
            glow.Take([dot], 1, 1, PicturePersistence.Steady, At(frame * 17), next: false);
            Shown(glow, frame * 17).Should().Equal(dot);
        }

        glow.Take([White, White], 2, 1, PicturePersistence.Long, At(200), next: true);
        glow.Take([Black, Black], 1, 2, PicturePersistence.Long, At(217), next: true);
        Shown(glow, 217).Should().Equal(Black, Black);
        glow.Clear();
        glow.HasPicture.Should().BeFalse();
    }

    /// <summary>
    ///  Every kind of machine built without ROM files of the user's says how many frames it draws: near enough to 50 or
    ///  60 a second, the fields of an interlaced picture counted singly.
    /// </summary>
    [TestMethod]
    public void MachinesSayTheirFrameRates()
    {
        int found = 0;
        foreach (CatalogMachine machine in MachineCatalog.Machines.DistinctBy(Kind))
        {
            MachineHost host;
            try
            {
                host = new(MachineCatalog.Configuration(machine));
            }
            catch (Exception exception) when (exception.Message.Contains("romDirectory", StringComparison.Ordinal))
            {
                continue;
            }

            using (host)
            {
                found++;
                double rate = host.FramesPerSecond;
                rate.Should().BeInRange(49, 62, machine.Id);
            }
        }

        found.Should().BeGreaterThan(10);
    }

    private static string Kind(CatalogMachine machine) =>
        MachineCatalog.Kind(MachineCatalog.Configuration(machine)["machine"]?.GetValue<string>() ?? "apple2");

    /// <summary>
    ///  A 64 whose border changes color every frame, by a program that waits for the raster, shows one color with
    ///  persistence, whatever the window's own rate, and two without.
    /// </summary>
    [TestMethod]
    public void AFlickeringBorderIsSteady()
    {
        // The border's two colors, as the VIC-II's palette has them.
        const uint Blue = 0xFFB5_5E6C;
        const uint Gray = 0xFF95_9595;

        // An 8K cartridge that signs itself (CBM80) and starts at $8009: a light blue border; SEI; wait for line 250; EOR
        // #1 the border's color, to light gray and back; wait for the line to pass; again.
        byte[] rom = new byte[0x2000];
        byte[] program =
        [
            0x09, 0x80, 0x09, 0x80, 0xC3, 0xC2, 0xCD, 0x38, 0x30,
            0xA9, 0x0E, 0x8D, 0x20, 0xD0, 0x78,
            0xA9, 0xFA, 0xCD, 0x12, 0xD0, 0xD0, 0xFB, 0xAD, 0x20, 0xD0, 0x49, 0x01, 0x8D, 0x20, 0xD0,
            0xA9, 0xFA, 0xCD, 0x12, 0xD0, 0xF0, 0xFB, 0x4C, 0x0F, 0x80
        ];

        program.CopyTo(rom, 0);
        string cartridge = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.bin");
        try
        {
            File.WriteAllBytes(cartridge, rom);
            using MachineHost host = new(new() { ["machine"] = "c64", ["cartridge"] = cartridge });
            host.Persistence = PicturePersistence.None;
            host.Start();
            Borders(host, borders => borders.Contains(Blue) && borders.Contains(Gray), "the program runs");

            // From no persistence the picture starts afresh, so the mix comes once the program has flickered for six frames.
            host.Persistence = PicturePersistence.Steady;
            Borders(host, borders => borders.Any(color => color is not (Blue or Gray)), "the colors are mixed");
            HashSet<uint> steady = [];
            long seen = 0;
            for (int picture = 0; picture < 30; picture++) { seen = Next(host, seen, steady); }
            steady.Should().ContainSingle();
        }
        finally
        {
            File.Delete(cartridge);
        }
    }

    /// <summary>
    ///  A picture that lingers says whether its monitor shows color, which the mask is drawn by, as one that doesn't.
    /// </summary>
    /// <param name="screen">The monitor.</param>
    /// <param name="color">Whether it shows color.</param>
    [TestMethod]
    [DataRow("color", true)]
    [DataRow("green", false)]
    public void ALingeringPictureKeepsItsMonitor(string screen, bool color)
    {
        using MachineHost host = new(new() { ["machine"] = "apple2", ["model"] = "iiplus", ["screen"] = screen });
        host.Persistence = PicturePersistence.Long;
        host.Start();
        Next(host, 0, []);
        host.ShowsColor.Should().Be(color);

        host.Screen = color ? "green" : "color";
        HashSet<uint> borders = [];
        long seen = 0;
        for (int picture = 0; picture < 100 && host.ShowsColor == color; picture++)
        {
            seen = Next(host, seen, borders);
        }

        host.ShowsColor.Should().Be(!color);
    }

    // Collects the border's colors from pictures until they are as wanted.
    private static void Borders(MachineHost host, Func<HashSet<uint>, bool> until, string because)
    {
        HashSet<uint> borders = [];
        long seen = 0;
        for (int picture = 0; picture < 1000 && !until(borders); picture++) { seen = Next(host, seen, borders); }
        until(borders).Should().BeTrue(because);
    }

    // Waits for a picture not seen before, and adds its border's color.
    private static long Next(MachineHost host, long seen, HashSet<uint> borders)
    {
        long start = Stopwatch.GetTimestamp();
        while (true)
        {
            long taken = host.TakeFrame(seen, (pixels, _, _) => borders.Add(MemoryMarshal.Cast<byte, uint>(pixels)[0]));
            if (taken != seen) { return taken; }
            Stopwatch.GetElapsedTime(start).Should().BeLessThan(TimeSpan.FromSeconds(60), "the machine draws");
            Thread.Sleep(3);
        }
    }

    /// <summary>
    ///  Each machine's persistence is kept, and none or a name not known leaves it out.
    /// </summary>
    [TestMethod]
    public void PersistenceIsKept()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.json");
        try
        {
            DesktopSettings settings = DesktopSettings.Load(path);
            settings.Persistence.Should().BeEmpty();
            settings.Persistence["apple2"] = PicturePersistence.Long;
            settings.Persistence["c64"] = PicturePersistence.Steady;
            settings.Save().Should().BeTrue();
            DesktopSettings.Load(path).Persistence.Should().BeEquivalentTo(settings.Persistence);

            File.WriteAllText(path, """{ "desktop": { "persistence": { "pet": "short", "c64": "none", "bbc": "slow", "lisa": 3 }, "volume": 40 } }""");
            settings = DesktopSettings.Load(path);
            settings.Persistence.Should().ContainSingle().Which.Should().Be(KeyValuePair.Create("pet", PicturePersistence.Short));
            settings.Volume.Should().Be(40);
        }
        finally
        {
            File.Delete(path);
            File.Delete(path + ".lock");
        }
    }
}
