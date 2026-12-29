// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Turns text pasted into the display panel into the keys a machine's keyboard types.
/// </summary>
/// <remarks>
///  <para>
///   Each line ending (CR, LF or CRLF) is RETURN and a tab is TAB, on a machine that has one. Other control
///   characters are left out, so a paste cannot press CONTROL-C or ESC. Printable ASCII is typed as it is, and each machine's keyboard makes of it
///   what it can: the II Plus types capitals, and the Model I drops what it has no key for. The quotes, dashes,
///   ellipsis and non-breaking space that editors and web pages substitute become their ASCII forms; other
///   characters are left out.
///  </para>
/// </remarks>
internal static class TypedText
{
    private const int Return = 13;
    private const int Tab = 9;

    /// <summary>
    ///  Gets the key codes to type for the text on a machine, with the characters its own keys have.
    /// </summary>
    /// <param name="target">The machine.</param>
    /// <param name="text">The text.</param>
    /// <param name="skipped">How many characters were left out.</param>
    /// <returns>The codes.</returns>
    public static List<int> Codes(IDebugTarget? target, string text, out int skipped) => Codes(
        text,
        out skipped,
        target switch
        {
            BbcDebugTarget => BbcDebugTarget.Pound,
            SpectrumDebugTarget => SpectrumDebugTarget.Pound,
            Zx81DebugTarget => Zx81DebugTarget.Pound,
            JupiterAceDebugTarget => JupiterAceDebugTarget.Pound,
            CpcDebugTarget => CpcDebugTarget.Pound,
            _ => null
        },
        (target as CocoDebugTarget)?.SpanishLetters,
        tabs: target is not Ti99DebugTarget);

    /// <summary>
    ///  Gets the key codes to type for the text: 0-127, and those of <paramref name="letters"/>.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="skipped">How many characters have no key and were left out.</param>
    /// <param name="pound">
    ///  The code that types £ on a keyboard with a £ key, such as the BBC Micro's &amp;60; null for none.
    /// </param>
    /// <param name="letters">
    ///  Characters beyond ASCII that type as their own codes, such as the Dragon 200-E's Spanish letters; null for none.
    /// </param>
    /// <param name="tabs">Whether the machine's code 9 is a TAB; without one, tabs are left out.</param>
    /// <returns>The codes, in order.</returns>
    public static List<int> Codes(
        string text,
        out int skipped,
        int? pound = null,
        string? letters = null,
        bool tabs = true)
    {
        List<int> codes = [with(text.Length)];
        skipped = 0;
        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            switch (character)
            {
                case '\r':
                    codes.Add(Return);
                    if (index + 1 < text.Length && text[index + 1] == '\n') { index++; }
                    break;
                case '\n':
                    codes.Add(Return);
                    break;
                case '\t' when tabs:
                    codes.Add(Tab);
                    break;
                case >= ' ' and < '\u007F':
                    codes.Add(character);
                    break;
                case '‘' or '’' or '‚' or '‛' or '′':
                    codes.Add('\'');
                    break;
                case '“' or '”' or '„' or '‟' or '″':
                    codes.Add('"');
                    break;
                case '‐' or '‑' or '‒' or '–' or '—' or '−':
                    codes.Add('-');
                    break;
                case ' ' or ' ' or ' ':
                    codes.Add(' ');
                    break;
                case '…':
                    codes.AddRange(['.', '.', '.']);
                    break;
                case '£' when pound is { } code:
                    codes.Add(code);
                    break;
                case > '\u007F' when letters?.Contains(character) == true:
                    codes.Add(character);
                    break;
                default:
                    skipped++;
                    break;
            }
        }

        return codes;
    }
}
