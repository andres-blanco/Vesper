# Sharing Vesper

Use these commands from the project root on a Mac with the Xcode tools installed.

- **`./package.sh --online`** creates `build/Vesper-online.zip` from the working copy. Share this version to exclude all artwork files. The app includes its icon, catalog, source links and credits. Unsaved art requires internet access, including the introductory rounds.
- `./package.sh` builds the current working copy and creates `build/Vesper.zip`. With a clean checkout this also produces a download-only app. If you add preview JPEGs locally, use the explicit `--online` flag to exclude them. It uses the same signing identity as `build.sh`.
- `./package.sh --source` checks the history reachable from HEAD and creates `build/Vesper-source.zip` from that commit. Uncommitted changes stay local. The repository excludes artwork JPEGs.

Share the ZIP from a successful run. Compressing the entire project in Finder can include ignored files, Git metadata and local data. A failed run may leave an older ZIP in place.

The app stores the ChatGPT session in macOS Keychain. The build reads Swift source, Info.plist, the app icon, the eleven catalog JSON files listed in Tools/safety.py, the license and third-party notices. A standard build can also use a complete set of locally supplied previews. It starts with a fresh bundle and rejects linked resources. Keep signing keys, session exports and local libraries outside the checkout.

## Testing and distribution

Run `./test.sh` on a Mac with a graphical session. It builds a temporary app and generates its own test images. It also downloads sample previews to exercise the online build. No ChatGPT credentials are needed.

The default ad hoc signature is for local development. Set `VESPER_SIGN_IDENTITY` to select a signing identity. Public binary distribution requires separate consideration of Developer ID signing, hardened runtime, notarization and third-party rights. These scripts do not notarize the app.

Keep [LICENSE](LICENSE) and [THIRD-PARTY.md](THIRD-PARTY.md) in distributions. Both files are copied into the app’s Resources directory. Avoid adding personal catalogs, artwork files, screenshots or session exports to Git. Use `LocalSources/` for private catalog development.

## Local Git checks

After cloning, run `git config --local core.hooksPath .githooks` once in the checkout. Run `./Tools/test-safety.sh` to test the checks with disposable fixtures.

The pre-commit hook scans staged content, including forced additions. The pre-push hook checks the outgoing commits and their ancestors, so deleting a secret in a later commit still blocks the push. Run `/usr/bin/python3 Tools/safety.py history` to check HEAD manually.

These checks detect common credential patterns and ignored paths. They can miss unfamiliar or encoded values. Review staged changes before committing. If a real credential was exposed, revoke or rotate it and remove it from the affected history before sharing.
