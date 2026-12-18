# Privacy in Vesper

Vesper has no analytics, developer-operated server or built-in cloud sync. You can browse without a ChatGPT account. The app contacts third parties to load art, search online and provide optional AI features.

## What stays on your Mac

Vesper saves your library in `~/Library/Application Support/Vesper`. The `Paintings` folder holds images you collect. `Library.json` stores notes, history, tours, progress, preferences, saved records and completed guide chats as readable text. Someone with access to those files can read them. Vesper keeps browsing previews in memory. A clean build loads artwork directly from providers, including the previews on the welcome screen.

macOS Keychain stores the active ChatGPT credentials. App preferences store settings, a device registration identifier and remembered accounts, including email addresses. Switching ChatGPT accounts separates guide conversations in the app. Other library data is shared within the same macOS user account. Use separate macOS users for separate libraries.

## What leaves your Mac

- Opening the world map loads Apple Maps data for the areas you view. Vesper does not ask for your current location.
- As you browse, museums and Wikimedia receive requests for records and images, including your IP address and the requested item. A page of previews may generate several requests. Online artist, movement, architect, place and tour searches can also send names or subjects to Wikidata, Wikimedia Commons, The Met and Cleveland. These requests are separate from ChatGPT sign-in.
- Signing in uses your browser and OpenAI. When you ask the guide a question, Vesper sends OpenAI the question, artwork record, a reduced image, any relevant crop and lesson context, learning preferences and up to three prior exchanges for that work from the active registration. AI comparisons include both images. Custom AI tours send the prompt, preferences and candidate records. Vesper excludes personal notes. If you enable AI personalization, requests can also include your level, interests and inferred themes. Vesper requests responses with `store` disabled. Third-party services have their own data practices.
- **Imported image sources** are optional. Vesper stores a copy of your catalog in `Sources.json` beside `Library.json`. Importing reads local metadata. Browsing, opening and saving works requests images from the hosts shown at import, which receive your IP address and the requested URLs. Imported works are available to the same guide, tour and AirPlay features as built-in works. Only add catalogs you trust. Removing a source stops new downloads from that catalog. Saved originals and records in your library stay on this Mac.
- AirPlay prepares a temporary video of your selected images and plays it on your chosen display. External source links open in your browser.

## Your controls

Use **My taste and history** to clear browsing history, stop recording it or change AI personalization. The learning preferences you type in Settings still go to the guide when personalization is off.

**Sign out** clears the active session and unsent drafts. Vesper attempts to revoke the token. If revocation fails, check your connected apps in ChatGPT. Your browser can still be signed in.

After signing out, open **Settings → Privacy**. Both removal actions ask for confirmation.

- **Forget account** removes one remembered registration and its local chats. Shared notes and tours stay. Chats from older releases without a verified account stay hidden until you delete the library.
- **Delete local data** removes the library for all accounts, imported catalogs, recorded saved images and old imported copies, remembered accounts, Vesper preferences and the app’s Keychain entry. Vesper then quits.

Local deletion leaves external originals, untracked files, Trash, backups and records held by third parties alone. It does not close your ChatGPT account.
