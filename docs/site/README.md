# The web site

The pages of <https://jeremykuhne.github.io/Retrocore/>, for people who want to use Retrocore. The guides in `docs` have
the depth, and the pages link to them.

```text
node docs/site/build.mjs [output] [--ref v0.1.0]
```

It writes `artifacts/site`, which opens from disk. Node 22.2 or later is all it needs: the first run installs markdown-it, which
turns Markdown into HTML, and is the only package. A generator such as Docusaurus or Jekyll would bring its own theme
and hundreds of packages, or Ruby, for a few dozen pages with a design of their own.

- `pages` has a page for each `.html`. The lines between the `---` are its title and such, and the rest is Markdown. A link to
  another page is to its `.md`, and a link to any other file of the repository goes to GitHub, at `--ref`.
- `pages/machines` has a page for each family of machines. Its `machines` are ids in `MachineCatalog`, whose names come from the app's
  `MachineDirectory.cs`, and its first `listing` is the program to try. `ready`, `enter`, `end` and `change` are the steps around
  it, and `before` is a step between choosing the machine and starting it. The ones with `home` are on the home page.
- A block of `listing` is printed on the site's paper, for a program to type. One of `asm` is a source file. Both get a Copy button,
  but for a machine whose keys type whole words (`copy: no`).
- `facts.json` has the addresses that more than one page needs.
- `templates.mjs`, `site.css` and `site.js` are the design.
- `images/app` has pictures of the app, at twice the size that a page shows. `name-dark.png` is shown in dark mode in place of
  `name.png`. Icons are dark on nothing, and dark mode inverts them.
- `images/machines` has the machines' screens, as small as the machine makes them. Each shows a program of ours or, where
  `shows` says so, somebody else's with work of ours in it. Never a commercial game. The build enlarges each one to the sizes that the pages show (`pictures.mjs`), because a browser would blur it.
  Take a picture when its program has finished: one taken while the screen changes shows half of each.
- Colors in `site.css` have a light and a dark value. The page follows the visitor's system until they use the button in the bar.

The build stops for a broken link, a missing picture or guide, and a machine of the app's without a page, so a new
machine needs its id added to a page.

`.github/workflows/site.yml` publishes the site, started by hand or after a release of the printer fonts. It takes the pages from the latest release's tag, so they
describe the app that people download (from main while that is 0.1.0 or a fix of it, which have no pages), and adds the printer fonts' page, which is made by `retrocore --print fonts`. So the link to
`printer-fonts/index.html` works on the web site, but not in what this builds.
