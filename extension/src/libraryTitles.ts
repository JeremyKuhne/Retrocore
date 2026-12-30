// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What the Libraries view shows, without VS Code: the language server's titles (retrocore/libraries/*), and the picks that
// Search Titles finds them by.

/** A library, as `retrocore/libraries/list` gives it. */
export interface Library {
    name: string;
    /** Its folder, which every request names it by. */
    root: string;
    readOnly: boolean;
    archive: boolean;
    /** The .zip file that it is, if it is one. */
    zip?: string;
}

/** A title, as `retrocore/libraries/titles` lists it. */
export interface ListedTitle {
    library: string;
    libraryName: string;
    id: string;
    name: string;
    /** Who published it and when; empty when neither is known. */
    by: string;
    kind?: string | null;
    platforms: string[];
    releases: number;
    /** What it is searched by: its names, publisher, platforms, tags and the like, and its images' labels and paths. */
    words: string;
}

/** An image in a library. */
export interface TitleImage {
    /** Its path inside the library. */
    path: string;
    /** Which of the release's disks it is, such as Disk 1, side A. */
    place?: string | null;
    /** Its file; none when the library does not have it, or it is a link. */
    file?: string | null;
    /** What it is an image of, when that is known, as `mediumPicture` takes it. */
    medium?: string | null;
}

/** A cheat sheet, manual or picture that goes with a title or a release. */
export interface TitleExtra {
    id: string;
    name: string;
    kind: string;
    path: string;
}

/** A release of a title. */
export interface TitleRelease {
    id: string;
    name: string;
    /** The machine it starts on, or why it cannot start. */
    machine?: string;
    problem?: string;
    /** The names of its starts, when there are several to choose from. */
    starts: string[];
    images: TitleImage[];
    extras: TitleExtra[];
}

/** A title with its releases, as `retrocore/libraries/title` gives it. */
export interface Title {
    id: string;
    name: string;
    by: string;
    releases: TitleRelease[];
    extras: TitleExtra[];
    /** The machines started from it before, the last used first. */
    machines: { path: string; name: string; release: string }[];
}

/** What a library is, in a word or two. */
export function describeLibrary(library: Library): string {
    return library.zip !== undefined ? "pack" : `${library.archive ? "archive" : "shared"}${library.readOnly ? ", read-only" : ""}`;
}

/** What machines do with a library's images, for its tooltip. */
export function explainLibrary(library: Library): string {
    return library.zip !== undefined || library.archive ? "Machines save to copies of their own."
        : library.readOnly ? "Machines can't save to its images." : "Machines save to its images.";
}

/** The last part of a path inside a library. */
export function fileName(inside: string): string {
    return inside.slice(inside.lastIndexOf("/") + 1);
}

/** The titles that have every word typed, among the words that a library's titles are searched by or in its name. */
export function findTitles(titles: readonly ListedTitle[], typed: string): ListedTitle[] {
    const words = typed.toLowerCase().split(/\s+/).filter(word => word.length !== 0);
    return titles.filter(title => {
        const said = `${title.name}\n${title.libraryName}\n${title.words}`.toLowerCase();
        return words.every(word => said.includes(word));
    });
}

// What a cheat sheet's page can have: text, lists and tables, with only the words of a picture, and nothing that leads anywhere or holds other than HTML.
const sheetTags = new Set(("abbr b blockquote br caption center cite code col colgroup dd del details dfn div dl dt em figcaption figure "
    + "h1 h2 h3 h4 h5 h6 hr i img ins kbd li mark ol p pre q s samp section small span strike strong sub summary sup table tbody td "
    + "tfoot th thead tr tt u ul var").split(" "));

/**
 * A cheat sheet's page: the HTML that VS Code makes of its Markdown, on a page that runs nothing and fetches nothing, with
 * links as only words, as a library can come from anyone.
 */
export function cheatSheetPage(html: string): string {
    // Each < is looked at once, as it stands in the sheet: it starts a tag that the page can have, or a whole one that goes,
    // or it is text, as is one that starts a tag with no end, which the page's own next tag would end.
    const body = html.replace(/<(?:\/?([a-z][a-z0-9]*)(?=[ \t\n\f\r/>])[^<>]*>)?/gi, (tag: string, name?: string) =>
        name === undefined ? `&lt;${tag.slice(1)}` : sheetTags.has(name.toLowerCase()) ? tag : "");
    return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
<style>
body { font-family: var(--vscode-font-family); font-size: var(--vscode-font-size); color: var(--vscode-foreground); line-height: 1.5; padding: 0 1em 1em; }
code { font-family: var(--vscode-editor-font-family); }
table { border-collapse: collapse; }
td, th { border-bottom: 1px solid var(--vscode-widget-border, #8884); padding: 0.3em 1em 0.3em 0; text-align: left; vertical-align: top; }
thead:not(:has(th:not(:empty))) { display: none; }
</style>
</head>
<body>
${body}
</body>
</html>`;
}
