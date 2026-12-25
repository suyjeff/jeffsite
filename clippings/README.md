# Clippings

Each folder here except `favicons/` is a page on the site: [stuff-i-like](https://sujeff.com/clippings/stuff-i-like),
[basketball](https://sujeff.com/clippings/basketball) and
[ralph-lauren](https://sujeff.com/clippings/ralph-lauren). Any of them can hold pictures, text snippets and links.
Something added to a folder goes to the end of its page within a few minutes of reaching `main`.

## Add a picture

Name the file as a short description of the picture, like `Allen Iverson steps over Tyronn Lue.jpg`. Screen readers
read it out. Then either:

- **On GitHub:** open the folder, choose **Add file > Upload files**, drag the pictures in, and commit to `main`.
- **On your Mac:** put the file in the folder, then commit and push to `main`.

JPG, PNG, WebP, GIF and AVIF work, up to 25 MB each on GitHub's upload page. iPhone HEIC photos have to be exported
as JPG first. A file that isn't a picture, or a `.md` file as described below, stops the update and leaves the live
site as it was.

This repository is public, so the original files are too, including any location saved in a photo. The copies the
site shows have that removed.

## Add a text snippet

Add a file ending in `.md`, like `the-internet-broke-our-taste.md`, with the details between two `---` lines and the
snippet under them. The page adds the quotation marks around it.

```
---
type: article
title: The Internet Broke Our Taste. Will A.I. Destroy It for Good?
author: Jonah Weiner
publication: The New York Times Magazine
published: 2026-11-20
link: https://www.nytimes.com/…
---

In tracing the genealogies of our tastes…
```

- `type` decides how the title is set. An `article`, `chapter`, `episode`, `essay`, `poem`, `post`, `song`, `story`,
  `talk` or `video` goes in quotation marks, with its publication in italics. A `book`, `album`, `film`, `play`,
  `podcast`, `report` or `show` goes in italics, with its publisher in plain text.
- `type`, `title` and the snippet are needed. Leave out any other line that doesn't matter.
- `published` can be a day (`2026-11-20`), a month (`2026-11`) or a year (`2026`).
- A blank line in the snippet starts a new paragraph.

## Add a link

The same kind of file with `type: link`. The line at the bottom is optional, and so is a `title:`, which shows in
place of the site's address.

```
---
type: link
link: https://thefastestdictionary.com
---

Made by Alexander Varga
```

The card shows the site's favicon if there is one in `clippings/favicons/`, saved as a PNG, SVG or WebP under the
site's address without `www.`, like `nytimes.com.png`. Without one it shows a pentagon.

## Add a caption

For a snippet or a link, add a `caption:` line to its details. It can also have an `added:` line for a date other than
the day the file was added.

For a picture, open `captions.md` in the same folder and add the picture's file name with the caption under it:

```
## Allen Iverson steps over Tyronn Lue.jpg

The caption, in as many words as you like.
```

Two optional lines can go right under the file name: `alt:` for a description that differs from the file name, and
`added:` for a date (`2026-12-20`) other than the day the picture was uploaded.

## Remove a clipping

Delete the file, and its entry in `captions.md` if it has one.
