// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Alto;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Atari;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Cpc;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.JupiterAce;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Lisa;
using Retrocore.Machines.Macintosh;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Sol;
using Retrocore.Machines.Spectrum;
using Retrocore.Machines.Tandy1000;
using Retrocore.Machines.Ti99;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Machines.Zx81;

namespace Retrocore.Tests;

/// <summary>
///  Every <see cref="IVideoSource"/> takes exactly one frame, <c>Width × Height × 4</c> bytes, and rejects any other
///  length with the same exception.
/// </summary>
[TestClass]
public class VideoSourceFrameTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    private static readonly Dictionary<Type, Func<IVideoSource>> s_sources = new()
    {
        [typeof(Vic6560)] = () => new Vic6560(new BlankVicMemory(), VicVideoStandard.Ntsc),
        [typeof(BbcVideo)] = () => new BbcVideo(new byte[0x8000], new byte[BbcRoms.CharacterRomSize]),
        [typeof(AltairTerminal)] = () => new AltairTerminal(new AltairSio(0x10, 1)),
        [typeof(AltoDisplay)] = () => new AltoDisplay(),
        [typeof(Tms9918)] = () => new Tms9918(Tms9918Model.Tms9928A),
        [typeof(V9938)] = () => new V9938(),
        [typeof(V9958)] = () => new V9958(),
        [typeof(SerialTerminal)] = () => new SerialTerminal(new Acia6850(), cyclesPerFrame: 60),
        [typeof(Apple1Terminal)] = () => new Apple1Terminal(new byte[0x200], new Pia6821()),
        [typeof(Apple2Video)] = () =>
            new Apple2Bus(SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs)).Video,
        [typeof(Apple2VideotermCard)] = () => new Apple2VideotermCard(new byte[0x400], new byte[0x800]),
        [typeof(Apple3Video)] = () => new Apple3Video(new Apple3Bus(new Apple3Roms(new byte[0x1000], new byte[256]))),
        [typeof(AtariMachine)] = () => new AtariMachine(new AtariRoms(new byte[AtariRoms.Size])),
        [typeof(StShifter)] = () =>
            new StBus(StModel.St, new byte[StModel.RomSize], new byte[StKeyboard.RomSize]).Shifter,
        [typeof(CocoVideo)] = () =>
            new CocoMachine(new(), CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], [])).Bus.RequireVideo(),
        [typeof(Coco3Video)] = () =>
            new CocoMachine(new() { Model = CocoModel.Coco3 }, CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]))
                .Bus.RequireCoco3Video(),
        [typeof(VicII)] = () => new VicII(new VicIITestMemory(), VicIIModel.Mos6567R8),
        [typeof(PetVideo)] = () => new PetVideo(new byte[0x400], new byte[0x800]),
        [typeof(ImsaiVio)] = () => new ImsaiVio(new byte[ImsaiVio.ScreenSize], new byte[ImsaiVio.CharacterGeneratorSize]),
        [typeof(KayproVideo)] = () => new KayproVideo(new byte[0x1000]),
        [typeof(LisaVideo)] = () => new LisaBus(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState).Video,
        [typeof(MacVideo)] = () =>
            new MacBus(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]).Video,
        [typeof(MacSe30Video)] = () => new MacSe30Video(),
        [typeof(Cga)] = () => new Cga(new byte[PcRoms.CharacterSize]),
        [typeof(Ega)] = () => new Ega(new byte[PcRoms.EgaBiosSize]),
        [typeof(Mda)] = () => new Mda(new byte[PcRoms.CharacterSize]),
        [typeof(Vga)] = () => new Vga(new byte[PcRoms.VgaBiosSize]),
        [typeof(Tandy1000Video)] = () => new Tandy1000Video(new byte[0x1000], extended: true),
        [typeof(PcjrVideo)] = () => new PcjrVideo(new byte[0x10000], new byte[PcjrRoms.CharacterSize]),
        [typeof(Trs80Model2Video)] = () => new Trs80Model2Video(new byte[0x1000]),
        [typeof(Trs80Model3Video)] = () => new Trs80Model3Video(new byte[0x1000], model4: false),
        [typeof(Trs80Video)] = () => new Trs80Video(new byte[0x1000], lowercase: false),
        [typeof(Apple2gsVideo)] = () =>
            new Apple2gsMachine(Apple2gsRomVersion.Rom01, new byte[0x2_0000]).Bus.Video,
        [typeof(Trs80Model100Lcd)] = () => new Trs80Model100Lcd(),
        [typeof(CpcVideo)] = () =>
            new CpcMachine(CpcModel.Cpc464, new CpcRoms(new byte[2 * CpcRoms.RomSize])).Bus.Video,
        [typeof(SpectrumUla)] = () =>
            new SpectrumMachine(SpectrumModel.Spectrum16K, new SpectrumRoms(new byte[0x4000])).Bus.Ula,
        [typeof(JupiterAceVideo)] = () =>
            new JupiterAceMachine(new JupiterAceRoms(new byte[JupiterAceRoms.Size])).Bus.Video,
        [typeof(Zx81Display)] = () =>
            new Zx81Machine(Zx81Model.Zx81, new Zx81Roms(new byte[Zx81Roms.Zx81Size])).Bus.Display,
        [typeof(Ti99Video)] = () => new Ti99Video(new Tms9918(Tms9918Model.Tms9918A)),
        [typeof(SolDisplay)] = () => new SolDisplay(new(), SolCharacterPatterns.Mcm6574),
    };

    /// <summary>
    ///  Gets each video source's type name, for the data-driven test.
    /// </summary>
    public static IEnumerable<object[]> Sources => s_sources.Keys.Select(type => new object[] { type.Name });

    /// <summary>
    ///  A frame renders; a byte short, a byte over, a pixel over and an empty span each throw an
    ///  <see cref="ArgumentException"/> naming <c>pixels</c> and the frame's size.
    /// </summary>
    /// <param name="name">The video source's type name.</param>
    [TestMethod]
    [DynamicData(nameof(Sources))]
    public void RenderTakesExactlyOneFrame(string name)
    {
        IVideoSource source = s_sources.Single(pair => pair.Key.Name == name).Value();
        int frame = source.Width * source.Height * 4;
        frame.Should().BePositive();

        source.Render(new byte[frame], scanned: false);
        source.Render(new byte[frame], scanned: true);

        foreach (int length in (int[])[frame - 1, frame + 1, frame + 4, 0])
        {
            foreach (bool scanned in (bool[])[false, true])
            {
                Action render = () => source.Render(new byte[length], scanned);
                render.Should().Throw<ArgumentException>()
                    .Which.Should().Match<ArgumentException>(exception =>
                        exception.GetType() == typeof(ArgumentException)
                            && exception.ParamName == "pixels"
                            && exception.Message.StartsWith(
                                $"The frame is {source.Width}x{source.Height} RGBA, {frame} bytes, not {length}.",
                                StringComparison.Ordinal),
                        $"{name} given {length} bytes");
            }
        }
    }

    /// <summary>
    ///  Every video source in the Retrocore assemblies the test run loads from is in the test above, so a new one
    ///  cannot skip the contract.
    /// </summary>
    [TestMethod]
    public void EveryVideoSourceIsCovered()
    {
        // The runtime's own list, not the output folder, which can hold a removed project's stale dll.
        string trusted = AppContext.GetData("TRUSTED_PLATFORM_ASSEMBLIES") as string ?? "";
        Type[] implementations = trusted.Split(Path.PathSeparator)
            .Where(path => Path.GetFileName(path).StartsWith("Retrocore.", StringComparison.Ordinal)
                && path.EndsWith(".dll", StringComparison.OrdinalIgnoreCase))
            .Select(path => System.Reflection.AssemblyName.GetAssemblyName(path))
            .Select(System.Reflection.Assembly.Load)
            .SelectMany(assembly => assembly.GetTypes())
            .Where(type => !type.IsInterface && !type.IsAbstract && typeof(IVideoSource).IsAssignableFrom(type))
            .ToArray();

        implementations.Should().BeEquivalentTo(s_sources.Keys);
    }
}
