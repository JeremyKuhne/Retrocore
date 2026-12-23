// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Hosting;

/// <summary>
///  The Altair 8800's and the IMSAI 8080's front panels.
/// </summary>
/// <remarks>
///  <para>
///   The Altair's follows the drawing on the cover of MITS's <i>Altair 8800 Assembly Manual</i> (1975), its
///   Display/Control Board (p. 20), which spaces the lights and switches, and the <i>Operator's Manual</i>'s list of them
///   (pp. 28-32). The IMSAI's follows the photograph in IMSAI's May 1976 sales brochure (p. 2), the colors of the one
///   on its 1974 brochure's cover, and the <i>User Manual</i> (pp. 4-23 to 4-28).
///  </para>
/// </remarks>
internal static class S100PanelLayouts
{
    private const string Blue = "blue";
    private const string Red = "red";
    private const string Metal = "metal";

    /// <summary>
    ///  Gets the Altair 8800's panel. Its own light is PROT, and it calls INTA INT.
    /// </summary>
    internal static PanelLayout Altair { get; } = CreateAltair();

    /// <summary>
    ///  Gets the IMSAI 8080's panel. Its own lights are RUN and the PROGRAMMED OUTPUT's bits 0-7.
    /// </summary>
    internal static PanelLayout Imsai { get; } = CreateImsai();

    private static PanelLayout CreateAltair()
    {
        const double Pitch = 68;
        const double StatusPitch = 72;
        const double Left = 162;
        const double DataRow = 138;
        const double AddressRow = 290;
        const double SwitchRow = 466;
        const double ControlRow = 622;

        // The address lights and switches stand in octal digits: A15 alone, and then threes.
        static double Column(int bit) => 1588 - (bit * Pitch) - (bit / 3 * 30);

        string[] statusRow = ["INTE", "PROT", "MEMR", "INP", "M1", "OUT", "HLTA", "STACK", "WO", "INTA"];
        Dictionary<string, (double X, double Y)> places = [];
        for (int index = 0; index < statusRow.Length; index++)
        {
            places[statusRow[index]] = (Left + (index * StatusPitch), DataRow);
        }

        places["WAIT"] = (Left, AddressRow);
        places["HLDA"] = (Left + StatusPitch, AddressRow);
        for (int bit = 0; bit < 16; bit++) { places[$"A{bit}"] = (Column(bit), AddressRow); }
        for (int bit = 0; bit < 8; bit++) { places[$"D{bit}"] = (Column(bit), DataRow); }

        List<PanelText> texts = [];
        foreach ((string name, (double x, double y)) in places)
        {
            texts.Add(new(name == "INTA" ? "INT" : name, x, y - 36, 19));
        }

        List<PanelSwitch> switches = [];
        for (int bit = 15; bit >= 0; bit--)
        {
            switches.Add(new($"a{bit}", Column(bit), SwitchRow, $"A{bit}", "", Metal, bit));
            texts.Add(new(bit.ToString(CultureInfo.InvariantCulture), Column(bit), SwitchRow - 58, 19));
        }

        List<PanelBar> bars =
        [
            new(places["MEMR"].X - 24, DataRow + 26, places["INTA"].X - places["MEMR"].X + 48, 3),
            new(Column(15) - 24, AddressRow + 30, Column(8) - Column(15) + 48, 3)
        ];

        texts.Add(new("STATUS", (places["MEMR"].X + places["INTA"].X) / 2, DataRow + 46, 19));
        texts.Add(new("SENSE SW.", Column(15) - 96, AddressRow + 32, 19));

        // The digits' groups, by their highest and lowest bits.
        foreach ((int high, int low) in new[] { (15, 15), (14, 12), (11, 9), (8, 6), (5, 3), (2, 0) })
        {
            bars.Add(new(Column(high) - 24, SwitchRow + 56, Column(low) - Column(high) + 48, 3));
        }

        bars.Add(new(Column(7) - 24, SwitchRow + 48, Column(0) - Column(7) + 48, 3));
        texts.Add(new("DATA", Column(0) + 40, SwitchRow + 46, 19, Centered: false));
        texts.Add(new("ADDRESS", Column(0) + 40, SwitchRow + 68, 19, Centered: false));

        Control("power", 112, "OFF", "ON", rest: false);
        Control("run", 424, "STOP", "RUN", PanelSwitchAction.Stop, PanelSwitchAction.Run);
        Control("step", 570, "SINGLE STEP", "", PanelSwitchAction.SingleStep);
        Control("examine", 716, "EXAMINE", "EXAMINE NEXT", PanelSwitchAction.Examine, PanelSwitchAction.ExamineNext);
        Control("deposit", 862, "DEPOSIT", "DEPOSIT NEXT", PanelSwitchAction.Deposit, PanelSwitchAction.DepositNext);
        Control("reset", 1008, "RESET", "CLR", PanelSwitchAction.Reset, PanelSwitchAction.ExternalClear);
        Control("protect", 1154, "PROTECT", "UNPROTECT");
        Control("aux1", 1300, "AUX", "");
        Control("aux2", 1446, "AUX", "");

        texts.Add(new("MITS ALTAIR 8800", 420, 790, 74, Bold: true, Dark: true));
        texts.Add(new("COMPUTER", 1010, 796, 52, Bold: true, Dark: true));

        return new(
            "Altair 8800",
            1880,
            850,
            "#141415",
            PanelSwitchStyle.Bat,
            Place(places, [.. S100MachinePanel.CommonLights, "PROT"]),
            switches,
            texts,
            bars,
            [new(0, 730, 1880, 120)]);

        void Control(
            string id,
            double x,
            string up,
            string down,
            PanelSwitchAction upAction = PanelSwitchAction.None,
            PanelSwitchAction downAction = PanelSwitchAction.None,
            bool? rest = null)
        {
            switches.Add(new(id, x, ControlRow, up, down, Metal, Rest: rest, UpAction: upAction, DownAction: downAction));
            Words(texts, up, x, ControlRow - 58, 19, below: false);
            Words(texts, down, x, ControlRow + 58, 19, below: true);
        }
    }

    private static PanelLayout CreateImsai()
    {
        const double Pitch = 64.4;
        const double ControlPitch = 64.6;
        const double Left = 117;
        const double Middle = 700;
        const double Right = 1292;
        const double StatusRow = 227;
        const double AddressRow = 346;
        const double SwitchRow = 497;
        const double Small = 15;

        Dictionary<string, (double X, double Y)> places = [];
        List<PanelText> texts = [];
        List<PanelSwitch> switches = [];
        List<PanelBar> bars = [];

        string[] status = ["MEMR", "INP", "M1", "OUT", "HLTA", "STACK", "WO", "INTA"];
        for (int index = 0; index < 8; index++)
        {
            int bit = 7 - index;
            double left = Left + (index * Pitch);
            double middle = Middle + (index * Pitch);
            places[$"P{bit}"] = (left, 127);
            places[status[index]] = (left, StatusRow);
            places[$"D{bit}"] = (middle, StatusRow);
            places[$"A{bit + 8}"] = (left, AddressRow);
            places[$"A{bit}"] = (middle, AddressRow);

            string number = Number(bit);
            texts.Add(new(number, left, 162, Small));
            texts.Add(new(status[index], left, 200, Small));
            texts.Add(new(number, middle, 200, Small));
            texts.Add(new(Number(bit + 8), left, 384, Small));
            texts.Add(new(number, left, 408, Small));
            texts.Add(new(number, middle, 384, Small));
            foreach (double x in new[] { left, middle })
            {
                texts.Add(new(Number(1 << (bit % 4)), x, 281, Small));
                texts.Add(new(Number(1 << (bit % 3)), x, 305, Small));
            }

            string color = index < 4 ? Blue : Red;
            switches.Add(new($"a{bit + 8}", left, SwitchRow, $"A{bit + 8}", "", color, bit + 8));
            switches.Add(new($"a{bit}", middle, SwitchRow, $"A{bit}", "", color, bit));
        }

        // The rule between the hexadecimal and the octal digits of a byte, marked where each kind's digits end.
        foreach (double start in new[] { Left, Middle })
        {
            double edge = start - (Pitch / 2);
            bars.Add(new(edge, 292, Pitch * 8, 3));
            bars.Add(new(edge, 279, 3, 29));
            bars.Add(new(edge + (Pitch * 8) - 3, 279, 3, 29));
            bars.Add(new(edge + (Pitch * 4) - 1, 279, 3, 14));
            bars.Add(new(edge + (Pitch * 2) - 1, 294, 3, 14));
            bars.Add(new(edge + (Pitch * 5) - 1, 294, 3, 14));
        }

        bars.Add(new(Left - (Pitch / 2), 395, Pitch * 8, 2));
        double after = Left + (Pitch * 7) + 36;
        double end = Middle + (Pitch * 7) + 36;
        TwoLines("PROGRAMMED", "OUTPUT", after, 117);
        TwoLines("STATUS", "BYTE", after, StatusRow - 9);
        TwoLines("DATA", "BUS", end, StatusRow - 9);
        texts.Add(new("HEXADECIMAL", end, 281, Small, Centered: false));
        texts.Add(new("OCTAL", end, 305, Small, Centered: false));
        TwoLines("ADDRESS", "BUS", after, AddressRow - 9);
        TwoLines("ADDRESS", "BUS", end, AddressRow - 9);
        texts.Add(new("ADDRESS\u2013PROGRAMMED INPUT", Left + (Pitch * 3.5), 428, Small));
        texts.Add(new("ADDRESS\u2013DATA", Middle + (Pitch * 3.5), 428, Small));

        (string Light, string Label)[] states = [("INTE", "INTERRUPTS ENABLED"), ("RUN", "RUN"), ("WAIT", "WAIT"), ("HLDA", "HOLD")];
        for (int index = 0; index < states.Length; index++)
        {
            double x = Right + 122 + (index * ControlPitch);
            places[states[index].Light] = (x, AddressRow);
            Words(texts, states[index].Label, x, 314, 12, below: false);
        }

        Control(0, "examine", "EXAMINE", "EXAMINE NEXT", Blue, PanelSwitchAction.Examine, PanelSwitchAction.ExamineNext);
        Control(1, "deposit", "DEPOSIT", "DEPOSIT NEXT", Red, PanelSwitchAction.Deposit, PanelSwitchAction.DepositNext);
        Control(2, "reset", "RESET", "EXT. CLR.", Blue, PanelSwitchAction.Reset, PanelSwitchAction.ExternalClear);
        Control(3, "run", "RUN", "STOP", Red, PanelSwitchAction.Run, PanelSwitchAction.Stop);
        Control(4, "step", "SINGLE STEP", "SINGLE STEP", Blue, PanelSwitchAction.SingleStep, PanelSwitchAction.SingleStep);
        Control(5, "power", "PWR. ON", "PWR. OFF", Red, rest: true);

        texts.Add(new("IMSAI 8080", 1315, 86, 102, Bold: true));
        bars.Add(new(1030, 142, 360, 3));
        texts.Add(new("MICROCOMPUTER SYSTEM", 1507, 143, Small));

        return new(
            "IMSAI 8080",
            1745,
            590,
            "#241014",
            PanelSwitchStyle.Paddle,
            Place(places, [.. S100MachinePanel.CommonLights, "RUN", .. Enumerable.Range(0, 8).Select(bit => $"P{bit}")]),
            switches,
            texts,
            bars,
            []);

        void Control(
            int column,
            string id,
            string up,
            string down,
            string color,
            PanelSwitchAction upAction = PanelSwitchAction.None,
            PanelSwitchAction downAction = PanelSwitchAction.None,
            bool? rest = null)
        {
            double x = Right + (column * ControlPitch);
            switches.Add(new(id, x, SwitchRow, up, down, color, Rest: rest, UpAction: upAction, DownAction: downAction));
            Words(texts, up, x, 389, 12, below: false);
            bars.Add(new(x - 29, 401, 58, 3));
            Words(texts, down, x, 416, 12, below: true);
        }

        void TwoLines(string first, string second, double x, double y)
        {
            texts.Add(new(first, x, y, Small, Centered: false));
            texts.Add(new(second, x, y + 20, Small, Centered: false));
        }
    }

    private static string Number(int value) => value.ToString(CultureInfo.InvariantCulture);

    // Puts a label's words on lines of their own, down from its first line or up from its last.
    private static void Words(List<PanelText> texts, string label, double x, double y, double size, bool below)
    {
        if (label.Length == 0) { return; }
        string[] words = label.StartsWith("PWR", StringComparison.Ordinal) || label.StartsWith("EXT", StringComparison.Ordinal)
            ? [label]
            : label.Split(' ');

        double first = below ? y : y - ((words.Length - 1) * size);
        for (int index = 0; index < words.Length; index++)
        {
            texts.Add(new(words[index], x, first + (index * size), size));
        }
    }

    // The lights in the panel's order.
    private static PanelLight[] Place(Dictionary<string, (double X, double Y)> places, string[] names) =>
        [.. names.Select(name => new PanelLight(name, places[name].X, places[name].Y))];
}
