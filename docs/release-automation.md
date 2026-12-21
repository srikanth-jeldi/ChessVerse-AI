# ChessVerseAI release automation

The Android Production Release workflow builds and verifies the signed AAB.
Its default options publish to Play **internal testing** and then build and
upload a ZokoGames private preview from the same commit. Production rollout
remains a separate Play Console action.

Configure these GitHub Actions secrets before running it.

- `PLAY_SERVICE_ACCOUNT_JSON` — Google Play service account JSON with access to
  ChessVerseAI and permission to manage internal testing releases.
- `ZOKO_API_TOKEN` — scoped ZokoGames studio token with `builds:write`.
- Repository variable `ZOKO_GAME_ID` — the ChessVerseAI game UUID.

The existing Android signing and AdMob secrets are also required. Keep
credentials in GitHub Secrets. Do not commit them or paste them into chat.

Run Android Production Release from the intended release commit and enter
English (UK) notes. The checked-in Flutter version is used. The Zoko workflow
checks that version before building. Zoko uploads are validated as private
drafts. The Zoko API does not activate a build or submit it for review, so
review and activation remain in the ZokoGames Console.

Zoko preview can also run independently from a published
`chessverse-v<version>+<code>` GitHub release or by workflow dispatch with the
expected pubspec version. Avoid triggering both for the same release.
The uploader currently supports ZIP files up to 50 MB.
