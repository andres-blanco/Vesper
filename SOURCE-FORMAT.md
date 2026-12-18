# Vesper source files

A source is a UTF-8 JSON file containing artwork records and direct HTTPS links. Create one file per collection. Choose **Settings → Image sources → Add Source…**, select the file, then check the providers before confirming. Vesper keeps its own copy on this Mac. You can move the original afterward.

This example uses placeholder URLs. Replace them with links to images you have permission to use.

```json
{
  "version": 1,
  "id": "studio",
  "name": "Studio archive",
  "artist": "Elena Reyes",
  "works": [
    {
      "id": "001",
      "title": "Morning",
      "year": "1925",
      "image": "https://art.example.org/001.tif",
      "preview": "https://art.example.org/001-small.jpg",
      "page": "https://art.example.org/works/001"
    }
  ]
}
```

- Each file requires `version` set to `1`, a stable `id`, a display `name` and a nonempty `works` array. Use a lowercase letter followed by up to 47 lowercase letters, digits or underscores for the source ID. Vesper reserves `cma`, `nga`, `sia`, `wd`, `commons`, `local` and `photo`.
- Each work needs a unique string `id` (1–96 letters, digits, underscores or hyphens, case-insensitive), a `title`, an `image` URL and an `artist`. You can set `artist` and `bio` once at the top and override either on individual works. Use `tags` arrays of strings at either level. Vesper combines the two lists.
- Optional work fields include `year`, `medium`, `dimensions` and `movement` as strings, plus a `page` link to the collection record. If omitted, the source link opens the image.
- To credit an image, add a work field such as `"credit": {"name": "Elena Reyes", "license": "CC BY 4.0", "terms": "https://creativecommons.org/licenses/by/4.0/"}`. Press Space in the viewer to see the credit and license link. Use a credit that applies to all views of the work.
- Supply a smaller `preview` to keep browsing fast. Otherwise the original also serves as the preview. A numeric `ratio` gives the width divided by the height for the grid. It defaults to 1.
- To include more scans, add a `views` array to a work, for example `"views": [{"image": "https://art.example.org/001-back.jpg"}]`. Each additional view can have its own preview and ratio. The heart saves the current view.
- Use direct public HTTPS image URLs without credentials or redirects. The catalog can be up to 32 MB. Each work can have up to 64 images including its main image. Use images up to 100 MB, 30,000 pixels per side and 120 megapixels. Avoid temporary or private links.

Optional `tours` can accompany a source. Give each tour a unique `id` starting with `source-<source id>-`, a `title`, an `introduction`, a nonempty `lessons` array and a `takeaway`. Each lesson has a `heading`, `look`, `context`, `question` and a distinct `workID` in the form `<source id>-<work id>-0`. Only primary images from this source can be stops. The tour appears under **Tours** after import and disappears on removal.

Reimport the same source ID to replace its catalog. Keep work IDs and view order stable so saves, notes and bookmarks stay attached. Saved originals remain unchanged. Removing a source keeps saved files in Collection and leaves your original JSON file alone.

If you work in the Vesper repository, keep personal files in `LocalSources/`. Git ignores this directory and the app build excludes it.
