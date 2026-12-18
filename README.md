# Vesper

Explore 30,000+ works of art and architecture on macOS. Compare paintings with buildings, follow guided tours, and save favorites for offline viewing. No account is required to browse.

## Build and run

Requires an Apple silicon Mac, macOS 14 or later, and Xcode 26.2 or later in `/Applications/Xcode.app`.

```sh
git clone https://github.com/andres-blanco/Vesper.git
cd Vesper
./build.sh
open build/Vesper.app
```

Run `./test.sh` to test the app. Use `./package.sh --online` to create `build/Vesper-online.zip` without artwork, even if you have local previews. Builds are ad hoc signed by default.

## Images and privacy

Vesper loads images directly from museums and Wikimedia as you browse. Providers see your IP address and the requested items. Press **Space** for the source and credits, or **F** to save an image offline.

Vesper stores your library and chat history on your Mac. The optional ChatGPT guide sends OpenAI your question, relevant images, preferences, and conversation context. Personal notes stay local.

## License

The [MIT license](LICENSE) covers Vesper’s code and documentation. Artwork, photographs, and collection records have separate terms. Check **About Vesper → Artwork credits** and the original source before sharing. Some images require attribution or ShareAlike.
