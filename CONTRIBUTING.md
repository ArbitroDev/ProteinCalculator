# Contributing to Protein Calculator

Contributions are welcome! Please read this guide before opening a pull
request.

## Before you start

- This project is **source-available, not open source**. Read the
  [LICENSE](LICENSE.md): you may fork, clone and modify the code **only** to
  contribute to this repository. Redistribution and republication are
  prohibited.
- Every contribution requires agreement to the
  [Contributor License Agreement](CLA.md).

## Workflow

1. Open an issue describing the bug or feature, or comment on an existing one.
2. Fork the repository and create a branch from `develop`.
3. Make your changes and make sure that:
   - `flutter analyze` reports no issues;
   - `flutter test` passes;
   - the code is formatted with `dart format .`.

   The repository is a Dart workspace: run `flutter pub get`, `dart format .`
   and `flutter analyze` at the repository root (they cover the apps and the
   packages), and `flutter test` in every member of the workspace that has
   tests (`apps/*` and `packages/*`).
4. Open a pull request **against `develop`** and check the CLA box in the
   template.

Every pull request runs the automated checks (formatting, analysis, tests,
commit messages, the lint, tests and build of the watch app, and the lint of
the Android code of the phone app). A pull request can only be merged once
all checks pass.

### Branches and releases

- `develop` gathers the accepted pull requests. It is the default branch.
- `main` holds released versions only. It accepts pull requests from
  `develop` alone, opened by the maintainer when a version is ready.
- A release is published by hand, once merged into `main`: the
  **Release** workflow, run from `main`, asks where to publish:
  - `alpha`: the closed testing tracks of Google Play (`alpha` and
    `wear:alpha`);
  - `production`: the production tracks (`production` and
    `wear:production`), then the listing of the `store` folder, as the
    **Store listing** workflow sends it.

  It runs the automated checks on the commit of `main`, waits for the
  maintainer's approval, builds the signed app bundles of the phone and of
  the watch, sends them to the tracks chosen and tags the version
  (`v1.2.3`). A version goes to one track only: Google Play refuses a
  bundle whose version code it already has, so a version tested in `alpha`
  goes to production from the Google Play Console. The version in
  `apps/protein_calculator/pubspec.yaml` must therefore be increased in `develop` before each
  release; its build number must stay below `wear.versionCodeOffset`,
  which the version code of the watch app adds to it.
- The publishing job uses the `release` environment of the repository: its
  secrets (signing key, Google Play service account, Sentry address) are
  stored there only, and each release waits for the maintainer's approval.
- A release is prepared on a branch `release/<version>`, from `develop`:
  `apps/protein_calculator/tool/prepare_release.sh <version>` sets the version, renders the
  screenshots of the phone and of the watch, lays out the images of the
  Google Play listing in `apps/protein_calculator/store` and checks its texts. The What's new texts,
  the descriptions of the listing and the features of the README are then
  written by hand; the branch goes to `develop` in a pull request, then
  `develop` to `main`.
- Each release needs its **What's new** texts for Google Play, written for
  users in `apps/protein_calculator/store/whatsnew/whatsnew-fr-FR` and `whatsnew-en-US` (500
  characters at most). The release pull request checks them and previews
  the changelog.
- The full changelog of the GitHub release is generated from the commit
  titles since the previous version: keep them meaningful.
- The Google Play listing comes from the `apps/protein_calculator/store` folder: for each language
  (`fr`, `en`), `title.txt`, `short_description.txt`, `full_description.txt`,
  `feature-graphic.png`, `screenshots/<n>.png` and `wear/<n>.png`, with
  `icon-512.png` for both. `python tool/store_screenshots/compose.py`, run from
  `apps/protein_calculator`, writes the images, in place of the previous ones.
  The **Store listing** workflow, run by hand, sends them to Google Play and
  replaces the listing shown, as a release to production does; its dry run
  checks it without publishing.

### Actions used by the workflows

Every action is pinned to a commit, its version kept in a comment: a tag can
be moved to other code, a commit cannot. Dependabot proposes updates once a
week, a week after their release, in a single pull request against
`develop`. These pull requests are never merged automatically. Before
merging one, the maintainer:

- reads the release notes and the comparison between the two versions, and
  looks for changes that do not match them, such as new network calls;
- checks that each new commit is the one the version tag points to in the
  official repository of the action, not a commit from a fork.

Dependabot does the same for the Dart and Flutter packages of
the `pubspec.yaml` files, in a separate weekly pull request: the maintainer reads the
changelog of each package before merging, and the automated checks run on
the updated packages. A third weekly pull request updates the libraries of
the watch app (`apps/protein_calculator/android/gradle/libs.versions.toml`), under the same rules.
Gradle itself (its wrapper) and the Gradle plugins follow the versions set by
Flutter: they are updated by hand, together, as the Android Gradle plugin only
works with some versions of Gradle. They follow the versions of the project
template of Flutter (`flutter_tools/lib/src/android/gradle_utils.dart`).

## Commit messages

Commit titles and pull request titles follow
[Conventional Commits](https://www.conventionalcommits.org):

```
<type>(<optional scope>)!: <description>
```

- Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`,
  `ci`, `chore`, `revert`.
- Add `!` for a breaking change.
- Write the description in English, in the imperative mood, without a capital
  first letter, 100 characters maximum for the whole title.
- Leave a blank line between the title and the body.

Examples: `feat(today): show daily protein total`,
`fix(history): count 1 a.m. entries in the previous day`.

## Development setup

- Flutter 3.47.5 (stable channel), the version used by the automated checks
- Android SDK for Android builds, and JDK 17 for the Gradle build of the
  watch app
- Chrome for web debugging: `flutter run -d chrome`

Generated files are not committed. After cloning or pulling, run:

```bash
flutter pub get
cd apps/protein_calculator
dart run build_runner build
```

The repository is a Dart workspace: `flutter pub get` at the root resolves the
phone app and the local packages together. `flutter pub get` generates the
localizations, `build_runner` (run in the folder of the app) generates the
database code (`*.g.dart`). The other commands of the phone app, such as
`flutter run` or `flutter build`, also run from `apps/protein_calculator`.

## Wear OS watch app

The watch app is a companion of the phone app, written in Kotlin with
Compose for Wear OS: the phone holds the data, the watch shows the day,
adds portions of the saved products or free entries of protein grams, and
deletes entries of the day. It lives in the same repository:

| Path | Content |
|---|---|
| `apps/protein_calculator/android/wear` | The watch app: screens, tile, complication (Gradle module `:wear`) |
| `apps/protein_calculator/android/wear/protocol` | The messages exchanged with the phone, used by both apps: see [PROTOCOL.md](apps/protein_calculator/android/wear/protocol/PROTOCOL.md) |
| `packages/watch_link` | Local Flutter plugin of the phone app: sends the day to the watch and answers it, even when the app is closed |
| `apps/protein_calculator/lib/core/watch` | Dart side of the phone app: the state of the day, the additions and deletions of the watch |

The two apps only talk to each other when the devices are nearby
(Bluetooth or the same Wi-Fi network), through the `MessageClient` of the
Wearable Data Layer. Never use the `DataClient`, which may sync through
Google servers, and never give the watch app the Internet permission.

### Building and checking

The watch app shares the Gradle build of the phone app, in `apps/protein_calculator/android/`. The
Flutter tool leaves it out of its own builds (`flutter run`,
`flutter build`): build it with its own Gradle tasks. After cloning, let
Flutter set up the Gradle files once (no app is built):

```bash
flutter pub get
cd apps/protein_calculator
flutter build apk --config-only
```

Then, from `apps/protein_calculator/android/`:

```bash
./gradlew :wear:compileDebugKotlin :wear:lintDebug
ANDROID_SERIAL=<watch> ./gradlew :wear:installDebug
```

The watch app has the application id of the phone app: without
`ANDROID_SERIAL`, `installDebug` also installs it on a connected phone,
over the phone app, whose next `flutter run` then uninstalls it and loses
its data.

Debug builds of both apps, and profile builds of the phone app, have the
application id `arbitro.android.protein_calculator.dev` and the name
*Protein Calculator Dev*: they install next to the apps from Google Play,
with data of their own, and link with each other. Release builds keep
`arbitro.android.protein_calculator`. A profile build is the light one to
try on a phone, built from `apps/protein_calculator`:

```bash
flutter build apk --profile --split-per-abi --target-platform android-arm64
```

The watch app takes the version of `apps/protein_calculator/pubspec.yaml`; its version code is the
one of the phone app plus `wear.versionCodeOffset`
(`apps/protein_calculator/android/gradle.properties`), as Google Play needs a
different one for each app bundle. Both apps must be
signed with the same key, or Google Play services do not link them: debug
builds of the same computer are.

### Testing on emulators

The phone and the watch must be paired:

1. Create a phone emulator with a **Google Play** system image (the Wear OS
   companion app needs the Play Store) and sign in to a Google account, and a
   Wear OS emulator.
2. In Android Studio, open **Device Manager**, then **Pair Wearable** on the
   watch, and follow the companion app on the phone until the watch shows as
   connected.
3. After the emulators restart, link them again:
   `adb -s <phone> forward tcp:5601 tcp:5601`.

Run the phone app with `flutter run -d <phone>` (from `apps/protein_calculator`) and
install the watch app with `ANDROID_SERIAL=<watch> ./gradlew :wear:installDebug`. To try the watch
out of range, turn on airplane mode on the watch emulator.

### Changing the messages

Any change of the messages between the two apps goes into
`apps/protein_calculator/android/wear/protocol`, with a new version in `WatchProtocol.VERSION` and
in [PROTOCOL.md](apps/protein_calculator/android/wear/protocol/PROTOCOL.md): a phone and a watch of
different versions must never read a message the wrong way. The phone keeps
reading the additions and deletions of every earlier version, so none
waiting on a watch is ever lost.

## Crash reports

Crash reports go to [Sentry](https://sentry.io), and only when the user opts
in. The project address (DSN) is not part of the source code: it is given at
build time. Without it, crash reporting is left out entirely and the option
does not show in the app, which is the case for the automated checks and for
contributions. You do not need a DSN to work on the app.

Release builds read it from a local `sentry.json` file, ignored by git, in
`apps/protein_calculator`:

```bash
flutter build apk --release --dart-define-from-file=sentry.json
```

```json
{ "SENTRY_DSN": "https://...@....ingest.de.sentry.io/..." }
```

Never commit a DSN. Reports must hold no personal data: keep
`sendDefaultPii` off and never attach entries, products or the goal to an
event (`apps/protein_calculator/lib/core/crash_reporting.dart`).

## Database changes

The local database uses [Drift](https://drift.simonbinder.eu). When changing
its schema:

1. Increase `schemaVersion` in
   `apps/protein_calculator/lib/core/database/app_database.dart` and write the
   migration.
2. Run `dart run drift_dev make-migrations` in `apps/protein_calculator`: it saves
   the new schema in `apps/protein_calculator/drift_schemas/` and generates tests checking that existing data survives
   the migration.
3. Make sure these tests pass. A schema change without migration tests will
   not be merged.

The web version, used for development, runs the database with two files
committed in `apps/protein_calculator/web/`: `sqlite3.wasm` and `drift_worker.js`. They must match
the versions of the `sqlite3` and `drift` packages in `pubspec.lock` (at the
root of the repository). When upgrading these packages, replace them with the files of the same
versions:
`sqlite3.wasm` from the
[sqlite3 releases](https://github.com/simolus3/sqlite3.dart/releases) and
`drift_worker.js` from the
[drift releases](https://github.com/simolus3/drift/releases).

## Values and display

- Protein amounts typed by the user (the amount itself, or the protein
  content of a product) take one decimal at most; quantities of food are
  whole grams, or whole milliliters for drinks (`QuantityUnit`), while
  protein is always in grams. The protein computed from a quantity is
  rounded to one decimal when the entry is saved (`computeProtein`).
- Values are stored exactly. Totals, averages, what is left and the goal are
  shown rounded to the unit, a half up (`roundGrams`, `formatGrams`), as not
  every entry gives its decimals; the protein of one entry or one product
  shows with one decimal at most (`formatProtein`).
- A day reaches its goal once its total as shown reaches the goal as shown
  (`isGoalReached`): 139.5 g reaches 140 g. Every screen, the shared tiles,
  the watch and the widget follow this one rule, with what is left
  (`gramsLeft`) and the percent (`goalPercent`), so that "140 g / 140 g"
  always goes with the goal reached.
- Backups follow the same rules: `parseBackup` refuses any value the forms
  would not accept.

## Errors

Run every change made by the user (saving, deleting, importing...) through
`runUserAction` (`apps/protein_calculator/lib/core/widgets/user_action.dart`): a failure is reported
and the user is told, and the screen never stays stuck waiting. Deleting the
rows of a list with undo goes through `SwipeToDelete` and `UndoableDeletion`
(`apps/protein_calculator/lib/core/widgets/swipe_to_delete.dart`).

## Translations

The app is available in French and English. User-facing text lives in
`apps/protein_calculator/lib/l10n/app_fr.arb` (reference file) and
`apps/protein_calculator/lib/l10n/app_en.arb`: every key
must exist in both files. Never hard-code user-facing text in widgets.

The texts of the watch app live in
`apps/protein_calculator/android/wear/src/main/res/values/strings.xml`
(English) and `values-fr/strings.xml` (French), with the same rule.
