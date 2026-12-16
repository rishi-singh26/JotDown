---
name: release
description: Publish a new JotDown version, from version bump through Apple notarization, Sparkle signing, appcast, website and git tag. Use when asked to release, publish or ship a new version of JotDown, or to continue a release that is in progress.
argument-hint: "[version] [path to notarized JotDown.app]"
disable-model-invocation: true
---

# Release JotDown

Arguments: `$ARGUMENTS` (both optional: the new version, and the path to the notarized app).

The user archives and notarizes the app in Xcode. You do everything else, and ask for input whenever a step needs them.

## Before anything else

Every time this skill runs, including when it resumes a release, remind the user to read their note titled **"JotDown Sparkle setup"** in Apple Notes, which holds their own details about the Sparkle setup.

**WAIT:** continue only after they confirm they have read it. Do not open or read the note yourself, and do not copy its contents into the repository. If they say something in it differs from these steps, raise that before going on.

## Rules

- **Then tell the user** that they will need to get a notarized app from Apple, that you will prepare the version first (it has to be in the source before they archive), and that you will then give them the steps.
- **Never merge a pull request.** The user merges. The site is published from `main`, so merging is what releases.
- Stop at each **WAIT** and continue only when the user answers. Then confirm their step from the repository or the live site before going on.
- Stop and report if any check fails. Never publish around a failed check.
- Never generate, export or print the Sparkle private key. Installed copies trust only the existing one.
- Stage files by name. Leave unrelated files out, and never use `git add -A`.
- Use `gh` for pull requests if it is installed. Otherwise push and give the link `https://github.com/rishi-singh26/JotDown/compare/main...<branch>?expand=1`.

## Find where the release stands

A release often spans several sessions, so check this first and resume at the right stage. `git fetch --tags`, then look at the branches, `docs/updates/` and the live feed (`curl -s https://jotdown.rishisingh.in/updates/appcast.xml`).

| What you find | Resume at |
|---|---|
| No version bump for the new version | 1 |
| Bump committed on `release/<version>`, no zip | 2, or 3 if the user gave an app path |
| Zip and `appcast-test.xml` on the release branch, not merged | 4 |
| Test feed on `main`, `appcast.xml` has no entry | 5 |
| Publish branch pushed, not merged | wait for the merge |
| Live feed lists the version, no tag | 7 |

## 1. Prepare the version

1. Require a clean tracked tree. Switch to `main` and `git pull --ff-only`.
2. Run the tests; all must pass:
   `xcodebuild test -project JotDown.xcodeproj -scheme JotDown -destination 'platform=macOS'`
3. Ask for the version number if not given, suggesting one based on the changes since the last `v*` tag. The build number is the highest `sparkle:version` in `appcast.xml` plus 1.
4. Create `release/<version>`. Set `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` for the **app target only** in `project.pbxproj` (leave the test targets), and confirm with `-showBuildSettings`.
5. Draft `docs/updates/release-notes/<version>.html` in the format of the latest one. List only changes users can notice, checked against the diff since the last tag.
6. **WAIT:** ask the user to approve or edit the notes.
7. Commit and push the branch, so the archive is built from committed source.

## 2. Notarized app (the user's step)

Give the user these steps:

1. Open `JotDown.xcodeproj` with `release/<version>` checked out.
2. Select the **JotDown** scheme and the destination **Any Mac**.
3. **Product → Archive**.
4. In the Organizer, select the archive, then **Distribute App → Direct Distribution → Distribute**. This needs the Developer ID certificate.
5. Wait until the Organizer shows the archive as ready to distribute (usually a few minutes), then click **Export Notarized App** and choose a folder outside the repository.

**WAIT:** ask for the path to the exported `JotDown.app`.

## 3. Verify, package and sign

Verify the app (`$APP`). All must hold:

- `plutil -p "$APP/Contents/Info.plist"`: the new version and build, identifier `in.rishisingh.JotDown`, and `SUPublicEDKey` equal to the one in `JotDown/Info.plist`
- `codesign --verify --deep --strict "$APP"`, and `codesign -dvv` shows `Developer ID Application`
- `spctl -a -vv "$APP"`: `source=Notarized Developer ID`
- `xcrun stapler validate "$APP"` (if only this fails, run `xcrun stapler staple "$APP"`)
- `lipo -archs` on the main executable: both `arm64` and `x86_64`
- No source changes since the version bump: `git diff <bump commit> -- JotDown JotDown.xcodeproj` is empty

**WAIT:** ask the user to run this app and save a note both with and without the shortcut.

Package and sign. Do not re-zip after signing.

```sh
ditto -c -k --sequesterRsrc --keepParent "$APP" docs/updates/JotDown-<version>.zip
SIGN=$(ls -t ~/Library/Developer/Xcode/DerivedData/JotDown-*/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update | head -1)
"$SIGN" docs/updates/JotDown-<version>.zip
```

Tell the user first that macOS may ask for Keychain access. If no key is found, **WAIT**: ask them to run the command on the Mac that holds it and paste the output.

Copy `docs/updates/appcast.xml` to `docs/updates/appcast-test.xml` and add before `</channel>`:

```xml
        <item>
            <title>Version VERSION</title>
            <sparkle:releaseNotesLink>https://jotdown.rishisingh.in/updates/release-notes/VERSION.html</sparkle:releaseNotesLink>
            <pubDate>OUTPUT OF: LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000"</pubDate>
            <sparkle:minimumSystemVersion>MACOSX_DEPLOYMENT_TARGET</sparkle:minimumSystemVersion>
            <enclosure
                url="https://jotdown.rishisingh.in/updates/JotDown-VERSION.zip"
                sparkle:version="BUILD"
                sparkle:shortVersionString="VERSION"
                sparkle:edSignature="FROM sign_update"
                length="FROM sign_update"
                type="application/octet-stream"/>
        </item>
```

Verify the entry against the zip:

```sh
swift .claude/skills/release/scripts/verify_update.swift <version> docs/updates/appcast-test.xml
```

Commit the zip and test feed, push, and give the pull request link. `appcast.xml` stays unchanged, so merging this offers the update to nobody.

**WAIT:** ask the user to merge it.

## 4. Confirm the test files are live

After the merge, check that `appcast-test.xml`, the release notes page and the zip load from `https://jotdown.rishisingh.in/updates/`, and that the downloaded zip is identical (`cmp`) to the committed one. The site can take a few minutes to redeploy.

## 5. Test the update (the user's step)

Give the user these steps, filling in the previous version:

1. Quit JotDown. Unzip `docs/updates/JotDown-<previous>.zip` and put the app in `/Applications`, replacing the installed one.
2. `defaults write in.rishisingh.JotDown SUFeedURL https://jotdown.rishisingh.in/updates/appcast-test.xml`
3. Open the app, type a draft, then **Preferences → Check now** and install the update.
4. Confirm the new version number, that the draft and settings are kept, and that saving works.

**WAIT:** ask for the result. Whatever it is, run `defaults delete in.rishisingh.JotDown SUFeedURL` and confirm it is gone. If the test failed, stop here.

## 6. Publish

1. From an up to date `main`, create `release/<version>-publish`.
2. `git mv -f docs/updates/appcast-test.xml docs/updates/appcast.xml`, set `pubDate` to now, and run the verify script on `appcast.xml`.
3. Set the version in the header badge (`v…`, next to the JotDown name) in `docs/index.html`, `docs/privacy-policy.html` and `docs/404.html`.
4. Commit, push and give the pull request link, saying clearly that **merging releases the update to users**.

**WAIT:** ask the user to merge it.

## 7. Finish

1. Confirm the live feed lists the new version (add `?$(date +%s)` to avoid a cached copy) and the homepage shows it.
2. Tag the commit on `main` that added the zip, then push the tag:
   `git tag v<version> $(git log -1 --format=%H main -- docs/updates/JotDown-<version>.zip) && git push origin v<version>`
3. Tell the user to do what you cannot:
   - Upload `docs/updates/JotDown-<version>.zip` to Gumroad (`https://rishisstore.gumroad.com/l/jotdown`), where new users download.
   - Check once that an installed previous version is offered the update from the real feed.
4. List the merged release branches and offer to delete them.
