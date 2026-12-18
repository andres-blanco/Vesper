# Vesper

Vesper is a native macOS app for exploring painting and architecture. Browse more than 30,000 works, compare a painting with a building, follow a guided tour or save favorites for offline viewing. You can use the gallery without an account. An optional ChatGPT guide answers questions about a work or a detail you select.

[Build](#build-on-macos) · [Keyboard shortcuts](#keyboard-shortcuts) · [Privacy](PRIVACY.md) · [Image sources](SOURCE-FORMAT.md) · [Artwork credits](THIRD-PARTY.md) · [MIT license](LICENSE)

## Build on macOS

Use an Apple silicon Mac running macOS 14 or later, with Xcode 26.2 or later installed at `/Applications/Xcode.app`. Vesper uses SwiftUI and AppKit and has no third-party package dependencies. You can build locally without a paid developer account.

```sh
git clone https://github.com/andres-blanco/Vesper.git
cd Vesper
./build.sh
open build/Vesper.app
```

The repository includes the app icon, searchable catalog, credits and links. **Artwork loads on demand** from museums and Wikimedia, including the welcome screen and tours. Unsaved images require internet access.

Local builds use an ad hoc signature by default. Keychain may ask for access again after a rebuild. See [packaging](PACKAGING.md) for signing, testing and creating a ZIP.

## Painting and architecture

Vesper opens in **All disciplines**. Choose **Painting** or **Architecture** next to the Vesper logo to focus the gallery, suggestions, collection and tours. Vesper remembers that choice. You can also choose a gallery focus in the introduction. Leave **All disciplines** selected to let your picks guide the first tour.

* In **For You → In conversation**, choose **Look together**. Study the pair without labels. Press Space to reveal the connection, then select either title to continue exploring. **Another pair** moves through 14 written comparisons. A visual echo is a suggestion for looking, not a claim of influence.
* Try **Explore by idea → Geometry**, or **Explore → Browse → Ideas**. Open Mondrian’s *Composition with Red, Yellow, and Blue*, press Space and compare it with the Rietveld Schröder House. The same link appears on the building. **Follow your eye** can include two buildings in a mixed selection.
* Open a building and use **Tab** or the view count to see its filmstrip. **↑ / ↓** cycle through images. With two buildings side by side, **Shift + ↑ / ↓** controls the right one. **← / →** still moves between works or lessons.
* **Bookmark** keeps a reference under **Collection → Bookmarks**. The heart or **F** saves the selected original offline. Notes and bookmarks belong to the whole building. Saved images, groups, zoom details, recent views, chats and slideshow entries identify the individual view.
* **Tours → From canvas to city** pairs three paintings with three buildings. **Reading a building** includes a floor plan and two views of the same house. Both tours run without an AI account.

The bundled architecture catalog contains 14 buildings with 50 views. Vesper fetches previews as they appear and requests the selected original when you open it. Tour validation can fetch previews, and preparing an AirPlay show loads selected images to render a temporary video. The browsing cache is in memory. No full building is downloaded automatically.

Open a building and press Space for the image creator, Commons source and license. The [architecture catalog](Assets/architecture.json) and [place records](Assets/places.json) include credits for each file, including plans and photographs. The curated sources include public-domain images and files under CC0, CC BY and CC BY-SA. The default online artist search uses public-domain and CC0 images. Check underlying rights in the architecture and artwork and review attribution before distributing or presenting publicly. Choose **About Vesper → Artwork credits** for the curated works or **Credits** in AirPlay for the selected slideshow. Credits appear on the Mac. The AirPlay video itself does not embed credits.

### Painting and architecture in one place

In **All disciplines → Tours**, try *Venice architecture and painters* or *Art and architecture in Paris*. These custom tours use ChatGPT. Vesper looks for local titles and requests open artwork records depicting the place or its landmarks on Wikidata. It checks that the finished tour includes both media. Coverage varies. If there are no usable pictures, try a landmark or the place name alone. Selected artwork metadata stays with the saved tour.

### Architects, neighborhoods and landmarks

In **Explore** with **All disciplines** or **Architecture** selected, type a name such as *Frank Lloyd Wright*, *Venice* or *Fallingwater*. Typing searches locally. Choose **Architects & places** to look up the name on Wikidata, then pick the person or place from the descriptions. **Plan a tour** carries that selection into Tours. Browsing works without signing in to ChatGPT.

In **Tours**, enter a short name directly or try *Architecture in Venice*, *Venice, Italy* or *Obras de Gaudí*. **Create tour** can send the name to Wikidata and request file metadata from Wikimedia Commons. For an unqualified name shared by several places, Tours favors a matching capital. Add a qualifier such as *Venice, California* or choose a specific place in Explore. Painting mode skips these lookups.

Architect searches use Wikidata architect credits. Neighborhood searches use direct location or administrative area links. A landmark can have a single stop. Results depend on Wikidata coverage and available Commons images. Vesper checks up to 40 file records per lookup and keeps up to five views per site. The filter accepts credited files marked public domain, CC0, CC BY or CC BY-SA with a separate preview.

Vesper keeps successful discoveries, site details and photo credits in the local library. Revisit them under **Explore → Browse → Online discoveries**. These records are separate from search history. Repeat tours can reuse them. Discovery and tour planning fetch metadata only for these sites. Previews load as you browse, and originals load when opened, saved or prepared for a slideshow.

## Your guide to painting and architecture

On first launch, choose **Find my starting point**. Pick any number of works in three rounds, choose what interests you and set the level of explanation. With **All disciplines** selected, painting picks lead to **Learning to see**. A mix of paintings and buildings leads to **From canvas to city**. If at least two thirds of your picks are buildings, you start with **Reading a building**. Architecture interests can also suggest a mixed tour or, without picks, a building tour. Choose **Painting** or **Architecture** in the Gallery picker to set the starting discipline yourself. **Skip introduction** starts with general suggestions. Neither choice downloads anything to your collection.

**You can stop at any step.** Vesper saves your choices, their order, the current step and the exact sets of works in your local library as you go. Quit and reopen the app to continue there. Choose **Finish later** to browse using the choices you’ve made so far. You’ll find **Resume introduction** in For You and My taste. Finishing setup removes the draft. When revising an existing profile, **Cancel changes** discards the revision and keeps the previous profile.

On the last screen, the tour preview adapts to your window. Click the preview to view the full composition or both works in a pair, then click again or press Escape to return. Use the green window button for macOS full screen.

The **…** menu at the top right contains **My taste**, **AirPlay slideshow**, **Settings** and **About Vesper**. The AirPlay icon also appears while a queue or show is active. Use the magnifying glass to search the current section or ⌘K to search the catalog.

Choose **Vesper → About Vesper** in the menu bar to see image providers, download domains and links to the collections. For an individual work, open it in Explore and press Space to find its museum record or Wikimedia Commons file page.

**For You** (⌘0) opens after setup. Select **A closer look** to study the daily painting or building. For a painting, zoom to either detail, then reveal an interpretation. Click the image itself for uninterrupted viewing. Below it you can continue the last unfinished tour, see why two works are connected and try something outside your usual choices.

**Explore** (⌘1) opens the full catalog. Choose **Browse → Artists & architects** to look up a painter by name, or use the same menu to browse movements and traditions, places, periods or subjects. The magnifying glass narrows the current selection. Choose **Browse → All works** to reset it.

**Explore → Map** opens one map of buildings and painting origins. Select a group marked **+** to zoom in, or choose a place from the sidebar. Open a work and press Esc to return to the map. The discipline menu and magnifying glass filter mapped works. **Show world** returns to the overview. Press Space in the viewer and choose the map link in About to locate a work.

Building markers identify the site across all its photographs. Painting markers identify a documented place of creation, sometimes only a region or country. Only works with location data appear. The map uses Apple Maps and needs an internet connection for map tiles.

**Browse → Styles & movements** opens a visual index. Search by movement or creator and select a cover to open the gallery. Counts reflect local works in the selected discipline. The back arrow restores the index search. In galleries with at least nine works, **Start here** introduces five selections. The clock puts the whole gallery in chronological order. Creator links open artist galleries. **Plan a tour** fills in the Tours prompt for you to review.

The painting index opens with twelve featured galleries. **More galleries** continues alphabetically, and **Smaller galleries** collects selections with fewer than nine works. Search covers all three sections. Each work can appear in several movements, schools or traditions. Open the work’s About panel and use **Also in** to follow those connections. In small galleries, **Visual connections across styles** suggests other works using shared visual traits and preview similarities. These suggestions and the related gallery links are separate from the count.

Gallery assignments are editorial judgments. They draw on the title, attribution, period, medium and subject of each work, available museum and [Wikidata movement records](https://www.wikidata.org/wiki/Property:P135), and visual review of a sample. For instance, Roger de La Fresnaye’s *The Watering Can* appears in Cubism and Modernism, while his earlier *Village at the Water’s Edge* appears in Modernism alone. Works with insufficient evidence can still be found in All works.

For selected painting movements, **Find more works online** at the end of the gallery looks for works explicitly linked to the movement on Wikidata. Vesper checks Wikimedia Commons for public-domain or CC0 images. Results supplement the current gallery until you leave it. No ChatGPT account is needed.

**Keep exploring** at the bottom of the About panel suggests works by three other creators. Use the circular arrow to see another three. To stay with the current artist, select their name at the top of the panel.

Choose **Explore → Browse → Places → Mexico** for landscapes by José María Velasco, portraits by Hermenegildo Bustos and prints by José Guadalupe Posada. The [museum records](Assets/mexico.json) and [Commons paintings](Assets/places.json) include links to the original images and collection pages.

**Artist galleries** show local works immediately, then look for more open images across collections. Try ⌘K, type “Moreau” and select **Gustave Moreau** above the results. For a name missing from the catalog, choose **Find artists online** and select a match. Use **Find more works** at the end of a gallery to check another batch. The count reflects the works found so far. Dates, attributions and image availability vary by source. **Retry search** checks only sources that failed.

Every artist gallery has a profile. Click the artist’s name beneath a work’s title in Explore, Collection or the viewer to open it. The image and title on a card open the work. You can also reach profiles from **Browse → Artists & architects** or a work’s About panel. Profiles use available biographical details, dates and collections from the works loaded so far, and a Wikidata link when available. Artists without open images still have a profile. If The Met returns a matching record without a reusable image, its title opens the museum page in your browser.

**Settings → Image sources → Add Source…** imports a [JSON catalog](SOURCE-FORMAT.md). Check the image hosts before you add it. The works appear immediately in Explore and artist profiles. Use the heart to save the selected original and **Views** to see additional scans. Removing a source keeps saved images in Collection.

These groupings use the information available in each museum record and the curated labels. A place can reflect an artist’s background or a cultural association. Dates are approximate and use the start of a range. Undated works are still in All works. The Bauhaus selection includes works by artists associated with the school.

**Learning to see** is also in **Tours**. Its chapters cover observation, light, composition, color, symbols, movements, historical context and interpretation. Each starts with a painting and a looking exercise. Close the viewer whenever you want to pause. Click the painting or lesson text in **For You** to return to the current lesson. You can also use **Resume** or choose a chapter. Changing your preferences keeps the current chapter and earlier chapters in place.

**My taste** lets you change the selection and interests, adjust your level or reset the guide. The later rounds and recommendations combine precomputed Apple Vision similarities between public previews with artist, movement, subject, visual themes and your choices. Saved museum paintings and recently viewed works help rank suggestions. No ChatGPT sign-in or plan usage is needed for setup, daily paintings, the built-in journey or these recommendations.

In **Collection**, use **Browse collection** to switch between saved files, bookmarks, groups, recent works, searches, bookmarked details, notes and conversations. The group menu lets you switch groups or delete the selected group. Right-click a saved painting to organize it in one or more groups. To revisit a detail, open About, zoom into the painting and use **Bookmark view**, then go to **Collection → Details**. Each painting has one bookmark. A group contains references to saved files. Removing the group leaves those files in place.

## Your personal selection

Scroll to **Follow your eye** under **For You**, or jump there with ⌘4. In Architecture, ⌘4 takes you to **Architecture for you**. You can always start fresh rounds from **My taste**. **Browse themes → Try three fresh rounds** starts a new visual selection on a Mac that has already completed onboarding. It keeps your interests and experience level. Saving updates your picks. Canceling preserves your old ones. Saved art, notes and learning progress stay in place. If an introduction is already in progress, choose **Resume introduction**. Older drafts keep the works and order already shown, and drafts on the preferences or summary screen continue there.

* The first round pairs six paintings from different traditions with four buildings. Later rounds include two to six buildings depending on what you pick. Revising a profile keeps previous picks available.
* The second uses visual similarities, artist and movement information, and a vocabulary of features such as negative space, flat planes, ornament and rhythm. The third looks for a shared feature in unfamiliar styles and adds more distant choices. You can go back and change picks. Each round has ten distinct works.
* In **Follow your eye**, use **Hide labels** to choose by sight, **Another ten** to replace the group and **Browse themes** to see every theme or return to **For you**. Use **Compare** to inspect a pair side by side. Right-click a related work to open its source or compare it with the work that suggested it.
* When your profile has examples, the ten recommendations aim for five close matches, three across styles and two departures. Without examples, the app makes a varied selection. This mix is a guide, and the available collection limits how unfamiliar a work will be. A separate row searches the larger catalog using artists and subject or regional metadata. **Show other works** refreshes this row.
* **Ask why** is optional. After you confirm, Vesper sends the two reduced public images and their artwork metadata to OpenAI using your ChatGPT plan. Your profile, notes and history stay on your Mac. This comparison is temporary. The guide may make mistakes.

## Start looking

Click a painting and move the pointer away from the controls. The controls fade after a short pause. Use two fingers to pan, pinch to zoom, double-click to magnify and swipe horizontally at fit size to move between works. A regular mouse wheel also zooms. Scale percentages are relative to fit. At **1:1**, one source pixel occupies one display backing pixel. Keep zooming to magnify the existing detail. The gold readout shows magnification relative to native resolution. Zoom gradually slows above 2.5× and stops at 4×. When you pause, Vesper uses Lanczos interpolation on the visible area. No AI processing or extra detail is added. Small images initially open at native size.

### Keyboard shortcuts

| Key | Action |
| --- | --- |
| ⌘K | Search titles, painters, topics or years across the local catalog |
| ⌘1 / ⌘2 | Explore / Collection |
| ⌘3 / ⌘4 | Tours / Follow your eye in For You |
| G | Full screen |
| ← / → | Previous / next |
| + / − / 0 / 1 | Zoom in / out / fit / native size |
| Space | Read context, explore details, listen or write a note |
| F | Save the original for offline viewing, or confirm removal |
| C | Pick a second painting for side-by-side comparison |
| L | Ask the guide |
| Shift-drag | Select a rectangle for a question |
| Esc | Clear selection, close panel, end comparison or return |
| ⌘, | Background, account and learning preferences |

In comparison, each canvas zooms independently. The guide follows the left painting. A bookmark stores one viewpoint per work. The clock sorts by approximate date. Artist and movement links lead back to the gallery.

## TV slideshows

Press **⇧⌘P** or choose **… → AirPlay slideshow** in the gallery. Load a saved show, add your collection, or use **Choose images** to pick works across different galleries. Right-clicking a painting also lets you add it to the queue. Use the arrows to reorder it or shuffle in the Add menu. Naming and saving a show stores the selection and order. It does not add any originals to your personal collection.

Choose the time per painting, loop setting and resolution. **Prepare slideshow** creates a temporary silent video with the full composition centered on black. HD uses H.264 at 1920 × 1080. 4K uses HEVC at 3840 × 2160 and requires a compatible receiver. Output resolution cannot restore detail missing from the source. Vesper reports when only smaller previews were available.

Choose the TV in the native AirPlay picker next to the player, then press Play. Click a queue item to jump, or use previous, pause and next. Closing the panel leaves the slideshow running. **Stop slideshow** removes the temporary file. If the TV is missing, use **Open separate video window** and share just that window through Control Center → Screen Mirroring where supported. See [Apple’s AirPlay guide](https://support.apple.com/en-ie/guide/mac-help/mchld7e543a0/27/mac/27). No ChatGPT connection is needed.

## Art tours

Open **Tours** or press **⌘3**. Your most recent unfinished tour in the selected discipline appears first. *How to see Surrealism* and *Five centuries of looking* are built in. Their images load as you go.

* Start with the looking prompt under the image. Press **Space** or choose **Reveal lesson** to see the title, context, reflection question and your notes. On featured paintings, click a detail preview to zoom in. Press **0** to fit the whole work. **Listen** reads the lesson on your Mac.
* From the second stop, press **C** or choose **Compare** to bring back the previous work on the right. Zoom each image independently. Press **C** again to return to one work.
* Use **←** and **→** or the **Stops** or **Chapters** menu to move through the tour. You can move on without opening the lesson. Your place is saved on this Mac.
* Finish the last stop to see the works together, read the takeaway and revisit your notes. Select any image to open it without resetting tour progress.

For a custom course, type a prompt or choose one from **Try a topic**. Press **Enter** or click **Create tour**. The guide chooses how many stops to include based on your question, your level and the available works. For example, try “I know nothing about painting. Show me how artists used light to create tension, chronologically.”

Vesper sends the prompt, your learning preferences and a shortlist of public records from the catalog or a matching online discovery through the signed-in ChatGPT plan. It does not include your favorites or notes in course generation.

Vesper searches the full built-in catalog and varies the shortlist between requests. It skips works from saved custom tours, stops reached in built-in tours, recent views and completed closer looks. A work can return if you request a specific piece or if there’s no fresh example of an artist or movement you named. For a common or one-word title, include the artist’s name. This filtering happens on your Mac.

The model selects and sequences works and writes a lesson for each. Vesper checks for distinct valid IDs and tests previews for built-in works before saving. For online sites it checks file metadata and loads images on demand. Limited subject coverage or unavailable images may prevent a course from being created. AI lesson text can contain errors. Each work links to its source. Using Ask the guide during a lesson also includes its context in the follow-up.

Saved tour text and progress remain on the Mac. Images require a connection unless you collect them. The Tours and TV controls are independent. Starting or advancing a lesson never modifies the TV queue.

## Data and privacy

See [Privacy in Vesper](PRIVACY.md) for what leaves the Mac and how to remove local data. After signing out, **Settings → Privacy** lets you forget one account and its chats or erase the local library for all accounts and quit.

The offline index includes 30,346 pictorial records from The Met, Cleveland Museum of Art, National Gallery of Art in Washington, Smithsonian National Museum of Asian Art, Smithsonian American Art Museum and Wikimedia Commons. It includes prints, drawings, calligraphy, manuscript leaves and other pictorial arts alongside paintings. Some titles and cultural labels follow the museum records. Search by artist, region, medium or subject. The visual rounds, ten-work mixes and daily feature draw on the curated painting and building previews. Explore, search and custom tours can draw on the broader index. Providers may change or remove images. The National Gallery of Australia exhibition in For You opens in your browser.

Typing searches the local index. **Find artists online** sends the entered name to Wikidata. Opening an artist gallery looks up the artist through [Wikidata](https://www.wikidata.org/), [Wikimedia Commons](https://commons.wikimedia.org/), The Met and Cleveland. Vesper requests metadata first, checks the artist credit and image rights, and skips likely duplicates. It accepts Commons files marked public domain or CC0, public-domain Met images and CC0 Cleveland images. Personal catalogs are separate from online discovery. Vesper uses the metadata and image URLs you supply and does not check their licenses. Artist galleries keep up to 12 previous searches in memory. Vesper retains the metadata needed to reopen works from recent history, annotations, playlists and saved collections.

**Show more** adds up to 40 results. Vesper limits requests to each museum and retries temporary errors twice. If previews are still missing, click **Retry images** on any failed tile to retry the missing previews together. Hover over the button for the error.

Viewing a painting loads a high-resolution image over HTTPS when available. The browsing cache is held in memory. Vesper uses Core Animation for navigation and a tiled layer for very large images. Saving keeps the downloaded bytes. For Smithsonian CC0 images Vesper requests a JPEG up to 3,000 pixels on the longer side. For Cleveland, Vesper uses the print JPEG. For the National Gallery it uses the JPEG served by the public IIIF endpoint. Museums may hold larger archival masters.

**My taste** controls history and optional personalization of AI requests. History is on by default and stores up to 80 recent painting IDs and 30 searches on this Mac. Use **Clear** on either shelf to erase it. Turning off history stops new entries. Resetting taste clears choices, local history, closer-look records and Learning to see progress. Your collections, playlists, other tours, notes, bookmarks and conversations remain.

AI personalization is off by default. If enabled, your level, chosen interests, inferred visual themes and chapter topics also go to OpenAI when you ask a question or request a custom tour. Raw history and the list of onboarding choices stay local. The separate free-form learning preferences in Settings are included with guide requests regardless of this switch.

Vesper saves collected originals in `~/Library/Application Support/Vesper/Paintings`. Use Collection → Show in Finder. Personal images added in earlier versions remain in that folder. Vesper no longer displays them or includes them in slideshows or guide requests. Removing a work moves the stored copy to the Trash. The local Library.json contains site discoveries, your guide profile, unfinished introduction, history, collection records, groups, notes, preferences, view bookmarks, TV playlists, tours, course progress and completed guide exchanges. These are plain text on disk. Back up this folder as a unit. Sign-in credentials are in the macOS Keychain. No sync or analytics.

Vesper opens without reading the saved ChatGPT session. You can browse, take saved tours, open the guide or look through Settings without unlocking Keychain. Vesper retrieves that session when you send an AI request, choose **Show account and model**, **Show conversations** or **Show past questions**, or sign out. Once retrieved, it is reused in memory until sign-out or quit. If macOS asks for permission and you cancel, you can try again later. [Apple’s Keychain access guide](https://support.apple.com/en-gb/guide/mac-help/kychn002/26/mac/26) explains how to remember permission for a trusted app.

Use **Continue with ChatGPT** in the guide or settings to grant Vesper plan access in your browser. Account eligibility and limits apply. To change accounts, choose **Show account and model** if needed, then **Sign out and switch…**. Choose a saved registration or add another account or workspace. Vesper signs out before opening the browser. If you cancel the new sign-in, you remain signed out. When two registrations share an email address, a short code distinguishes them.

**Guide conversations** are separate for each ChatGPT account and workspace registration. Use **Choose account** to return to a saved registration. Signing out hides its conversations and clears unsent questions and tour drafts. **Clear** under Past questions removes only the active registration’s exchanges for that work. Conversations from earlier versions have no verified owner. Vesper keeps them in Library.json but never displays them or sends them to OpenAI. The rest of the library, including notes, saved tours, browsing history and learning preferences, stays shared within the same macOS user account. Use separate macOS users if you need separate local libraries.

An explicit question sends a reduced full composition, visible or selected detail when applicable, artwork record, learning preferences and up to three recent exchanges for that work from the active registration to OpenAI. Personal notes are excluded. No background AI analysis. Responses are streamed with store disabled and retained locally after completion. Check historical details against the linked sources. AI interpretations can be wrong.

## License

Vesper’s original code and documentation are available under the [MIT License](LICENSE). You can use, modify and distribute them, including commercially, provided you keep the copyright and permission notices.

Artwork, photography and collection data have separate terms. See [artwork and collection credits](THIRD-PARTY.md) and the source linked from each work.

## Sources

- [Smithsonian Open Access](https://github.com/Smithsonian/OpenAccess) provides collection metadata via the public AWS archive. The added records use images marked CC0 by the National Museum of Asian Art and Smithsonian American Art Museum.
- The National Gallery of Australia hosts the [Emily Kam Kngwarray exhibition and audio tour](https://nga.gov.au/exhibitions/emily-kam-kngwarray/). The app links to this resource. The exhibition images are not bundled.
- The Met’s [essay on Japanese woodblock prints](https://www.metmuseum.org/essays/woodblock-prints-in-the-ukiyo-e-style) and Cleveland’s [introduction to chaekgeori](https://www.clevelandart.org/articles/chaekgeori) provide more context.
- New modernist reproductions via Wikimedia Commons include Kandinsky, Moholy-Nagy, Malevich and Delaunay. Each work’s About panel links to its Commons file page. `Assets/feature.json` contains both the source page and the direct image address.

- [Cleveland Museum of Art Open Access](https://www.clevelandart.org/open-access-api) provides CC0 records and public image links. The guide includes works by Claude Monet, Mi Youren and Du Jin, and a Pahari court scene.
- [National Gallery of Art open data](https://github.com/NationalGalleryOfArt/opendata) provides the collection records and open primary images, including [Morning Haze](https://www.nga.gov/artworks/45872-morning-haze).

- [The Met Open Access data](https://github.com/metmuseum/openaccess) and [collection API](https://metmuseum.github.io/). Museum titles, dates, medium, measurements and artist records are drawn from this dataset. The open collection excludes some artists. Links to individual records appear in About.
- [The Cyclops](https://commons.wikimedia.org/wiki/File:Odilon_Redon_-_The_Cyclops,_c._1914.jpg) via Wikimedia Commons. Each featured record includes its source and original image URL.
- Additional reproductions via Wikimedia Commons include [Fish Magic](https://commons.wikimedia.org/wiki/File:Paul_Klee,_Swiss_-_Fish_Magic_-_Google_Art_Project.jpg) and [Mama, Papa Is Wounded!](https://commons.wikimedia.org/wiki/File:Mama,_Papa_is_Wounded!.jpg). See [MoMA’s overview of Surrealism](https://www.moma.org/collection/terms/surrealism) and [Tanguy’s painting record](https://www.moma.org/collection/works/78701).
- [ChatGPT plan usage](https://developers.openai.com/siwc/token-sharing-open-source), [preview limitations](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations) and [usage controls](https://chatgpt.com/settings/usage).

## Implementation

- [Map locations](Assets/locations.json) group stable work IDs by site, locality or region. Painting data uses the [Met Open Access catalog](https://github.com/metmuseum/openaccess) (Made in and Country of Origin), [Wikidata creation places](https://www.wikidata.org/wiki/Property:P1071) matched by Met object ID, and individual records including [Monet at Giverny](https://www.clevelandart.org/art/1960.81) and [Sargent in Paris](https://www.metmuseum.org/exhibitions/listings/2015/sargent-portraits-of-artists-and-friends/blog/posts/where-is-madame-x). Site coordinates come from [Wikidata](https://www.wikidata.org/wiki/Property:P625), Wikipedia and [La Casa de la Arquitectura](https://lacasadelaarquitectura.es/recurso/biblioteca-gabriel-garcia-marquez/5b18eb1c-eb22-430a-8afa-e393ed552016). For new Wikidata discoveries the map uses P625 for buildings and P1071 followed by P625 for artworks. A depicted place, collection address or artist biography does not establish origin.
- Architecture.swift loads typed building and image records. A building has a stable ID and ordered views. Each image ID uses its Commons page number. Existing work IDs and the Library.json format for paintings are preserved. New building views serialize as references to the bundled catalog. Connections.swift handles comparisons, credit links, discipline choice and the filmstrip.
- The architecture smoke test checks both sides of the relationships, view-specific annotations, work-level bookmarks, restored state and tour progress. ThumbnailTests checks that a building tile only requests its preview.

- [Assets/movements.json](Assets/movements.json) lists pictorial works by stable catalog ID. Each gallery has a member as its `cover`, a `primary` list for the main label and an `also` list for cross-listings. Each included work needs exactly one primary gallery. MovementCatalog.swift arranges selections and visual comparisons, MovementGallery.swift presents them and MovementDiscovery.swift handles optional Wikidata lookups.
- CatalogBrowser.swift groups catalog records for the Browse menu. ArtistSearch.swift, ArtistGallery.swift and ArtistDiscovery.swift handle artist lookups, result merging and paginated provider requests.
- Discovery.swift handles the three rounds, matching and wider catalog sampling. DiscoverView.swift contains the visual browser and comparison controls. Assets/traits.json holds the visual vocabulary.
- Welcome, Taste, ForYou, Journey and Shelves handle first launch, local recommendations, the guide, chapter selection and library organization.
- Assets/affinity.json stores up to ten visual neighbors per featured preview. Recomputing it with `xcrun swift Tools/Affinity.swift` requires a complete local set of painting previews in Assets. The app uses the existing index without those files.

- TVPanel, TVSession and TVMovie manage the queue, temporary video, playback and native AirPlay route picker.
- Courses, ToursView, LessonView, TourSelection and TourPlanning manage lessons, progress, topic matching and model response validation.

- Sources/Library.swift contains metadata, search, image decoding, caches and storage. Sources/MuseumImages.swift handles request limits, retries and response validation.
- Sources/Canvas.swift contains the AppKit viewport, gesture handling, detail rectangles and tile rendering.
- Sources/Explore.swift, Panel.swift and App.swift provide navigation, galleries and the contextual guide.
- Sources/ChatGPT.swift handles browser authorization with PKCE and a loopback callback, identity verification, plan scope, Keychain, renewal, model discovery and streaming.
- Sources/Smoke.swift contains the debug-only window and offline tests. Run `./test.sh` to build a separate test bundle. It generates temporary preview fixtures, uses a temporary collection folder, checks resuming across two launches and briefly enters full screen. It checks conversation isolation across simulated ChatGPT registrations, simulates a declined OAuth callback and fetches public images without using an AI model.
- Sources/ConnectionCheck.swift implements an optional first-connection acceptance test. Only launch with `--verify-guide` if you intend to authorize a single live Moreau question using plan allowance. Normal launches never send questions automatically.
