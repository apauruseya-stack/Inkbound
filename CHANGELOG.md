# Changelog

Every published build of Inkbound, in order, including the one that was
withdrawn. This file exists because the individual GitHub releases for the 3.0.x
line were removed when 4.0.0 shipped; this is the record of what each one did and
what went wrong.

Versions are listed oldest first. The release date is the day the signed APK was
published.

## 4.2.11 - 2026-11-29

### Stable Release Signing

- **Fixes installs over a previous version.** Earlier releases were signed with a freshly generated keystore on every CI run, so Android refused to upgrade them. Releases now use one persistent signing key stored in repository secrets, and the workflow **fails** instead of inventing a new key when those secrets are missing.
- **Install note:** because the earlier key was discarded after each build, this one update still needs the old version uninstalled first. Back up reading data if you need to keep it. Future releases will install normally over this one.
- Declare the PKCS12 keystore type explicitly so modern `keytool` keystores sign correctly on CI and locally.

## 4.2.10 - 2026-11-29

### Lighter Aura Home, Even Covers & Source Identity

- **A lighter Home**: removed the time-of-day greeting and the Top 10 ranked row from the novel-only Home screen — the page is now just the sources you installed and what they're reading.
- **Each title reads once**: cover-less books now show a quiet monogram instead of printing the title inside the cover, and the decorative cover is hidden from screen readers, so no book is announced twice.
- **Even posters**: a fixed two-line caption slot keeps every cover in a row the same height even when a title wraps; captions are lighter so the artwork carries the page.
- **Easier to tap**: filter pills, "See all" and header icons now have 48dp touch targets.
- **Source identity**: each Home row shows its source logo before the section title, and the filter strip fades at the edges so a clipped pill reads as scrollable instead of cut off.
- **Tests**: regression coverage for equal cover heights and for the source mark being excluded from the semantics tree.

## 4.2.9 - 2026-11-29

### Novel Sources Behind ISP Blocks, Clearer Block States & Reader Typography

- **Novel sources behind ISP/DPI blocks**:
  - LNReader plugin fetches now use the native OkHttp lane with the app's in-app DNS-over-HTTPS resolver (the same persisted choice as CloudStream), so blocked or poisoned DNS no longer takes a source down silently.
  - IPv4 is preferred when a network blackholes IPv6, so a source connects instead of burning a full timeout first.
  - Plugin index and JS source downloads fall back to GitHub mirrors when `raw.githubusercontent.com` is unreachable.
- **Block states you can act on**:
  - A source that returns nothing now distinguishes a solvable **Cloudflare challenge**, a **region/IP ban** (HTTP 451, Cloudflare 1009/1020) and an **ISP/network block**, each with its own icon and hint (solve, change source domain, or use a VPN) instead of a generic "no titles".
  - **Solve Cloudflare** uses the pending novel-source URL and reloads the browse list as soon as the challenge is cleared.
  - Per-source custom domains now also rewrite `Referer`/`Origin` for LNReader sources.
- **Android native requests send the device WebView User-Agent**, while a plugin's own UA (e.g. WebNovel's desktop Chrome UA) still wins when it sets one.
- **JS harness timers**: `setTimeout`/`clearTimeout` are polyfilled and ticked by the runtime, fixing plugins that use retry backoff.
- **Reader typography**:
  - Novels now open **ragged right (left-aligned)** by default; justification remains an opt-in in the reader's Alignment control.
  - Read-aloud highlight bands are square-edged and tight to the glyphs instead of rounded side pills.
- **Bedtime read-aloud check now actually holds the page**: at a chapter boundary in the night window, narration waits for "Are you still reading?" instead of turning the page anyway — confirming carries on into the next chapter, and letting the prompt expire stops there.
- **Home**: Top 10 and the ranked feed follow the selected home section instead of a fixed filter chip row.
- **Tests**: coverage for LNReader header merging, DoH/DPI fallbacks, novel HTTP, geo/network block classification, empty browse states, and the Aura home widgets.

## 4.2.8 - 2026-11-28

### Unified Inkbound Aura UI, Onboarding Auto-Install & Multi-Select Source Priority

- **Unified Inkbound Studio (Aura) Design Across Every Screen**:
  - Unified the entire phone app under the Home & Profile obsidian-and-glass aesthetic (`#07080D` canvas, top ambient indigo/amber radial glow, two-line editorial headers, circular frosted glass action pills, frosted search capsules, and hairline-bordered obsidian cards) across **My List**, **Sources**, **History**, **Downloads**, **Detail**, **Global Novel Search**, **Browse Source**, **LNReader Sources**, **Providers Hub**, **Source Priority**, **Genres**, **Lists**, and **Notifications**.
  - Polished Netflix-style Top 10 ranked cards, Spotlight hero, and translucent floating dock harmony.
- **Novel-Only Onboarding & Clean Feed**:
  - Auto-installs the official LNReader novel repository during first-run onboarding and lets users choose pinned sources immediately.
  - Eliminated AniList fallback data and hidden Lists/Genres clutter on the novel-only Home screen.
- **Multi-Select Source Priority**:
  - Added live search, status filter chips (`All`, `Selected`, `Healthy`), multi-select checkboxes, and one-tap **Move to Top** ordering for preferred novel sources.

## 4.2.7 - 2026-11-28

### Complete Reimagined Home Experience & Navigation Polish

- **Reimagined Home Screen enhancements**:
  - **Top 10 Ranked Row**: Dedicated horizontal showcase with giant 1–10 outlined typographic numbers, golden flame badge, and smooth poster overlap.
  - **Refined Poster Cards**: 14px rounded corners with subtle 1px glass border, frosted category pill badges, and gold star rating tags.
  - **Featured Hero Banner Polish**: Prominent `#1 Most Popular` golden trophy badge with soft gold glow and sleek pill-shaped action button.
  - **Frosted Section Headers**: Bold section header typography paired with frosted "See All ›" pill chips for cleaner navigation.
  - **Translucent Navigation Dock**: Ambient drop shadow and frosted acrylic blur for the bottom floating dock to float cleanly over posters.
- **CI & Analyzer Stability**:
  - Fixed static analysis warnings and resolved deprecated member configuration to ensure reliable CI verification.

## 4.2.6 - 2026-11-28

### Reimagined Home page & Audiobook Player refinements

- **Reimagined Home Screen**:
  - **Ranked poster cards with giant outlined numbers**: Top 10, Trending, and Popular sections now feature stylized, Netflix/Webtoon-style giant outlined rank numbers (`RankedPosterCard`) with dark inner fill and bold stroke layering smoothly behind posters.
  - **Portrait Continue Reading cards**: Upgraded Continue Reading to portrait cards (`128x192px`) featuring full book cover art, floating glass badge with glowing status dot (`● Ch. 472`), glass play circle, novel title, and progress bar with percentage (`38%`).
  - **Atmospheric midnight gradient**: Home background updated to deep midnight tone (`#12212F` -> `#0D0D16` -> `#0B0B12`).
  - **Search & Sync capsule bar**: Quick search pill with mode-aware placeholder and instant catalogue refresh sync button with feedback toast.
- **Audiobook Player & TTS fixes**:
  - **Full-page transcript experience**: Playback controls dock is hidden by default for maximum reading immersion, easily toggled via double-tap.
  - **Ratings & Colon Parsing Fix**: Numbers like "9.7" and "9.8" and ratings sentences are now parsed properly and spoken without premature sentence truncation.

## 4.2.5 - 2026-11-27

### Redesigned audiobook read-along & flexible narration highlights

- **Audiobook player redesign**:
  - **Flippable cover badge**: Top-right compact tile that smoothly toggles between the novel cover artwork and the chapter number (`CH #`).
  - **Title progress perimeter box**: Left header box displaying chapter name, book title, and reading statistics framed by an animated perimeter stroke that serves as a clockwise progress bar.
  - **Compact read-along transcript**: Optimized line heights and centered text allow 7–9+ sentences to be viewed at once without frequent scrolling.
  - **Auto-hiding controls dock**: Double-tapping anywhere on the transcript or the title box hides or restores the playback controls, with an unobtrusive `Controls` peek indicator when minimized.
- **Narration highlight target options**:
  - Added preference to select **Both** (Sentence + Word), **Sentence only**, or **Word only** to suit individual reading preferences across both paged and scrolling modes.

## 4.2.4 - 2026-11-27

### Editorial reading themes & dimmed read sentences

- **4 new luxury & editorial themes**:
  - **Apple Premium** (default): deep obsidian background (`#101014`), crisp titanium text (`#F5F5F7`), warm muted accents, and elegant serif typography.
  - **Luxury Cinematic**: pitch-dark noir styling with gentle rose-tinted editorial highlights.
  - **Bold Editorial**: high-contrast publication format with coral accents and refined readability.
  - **Signature Fusion**: subtle slate twilight with soft amber warmth.
- **Dimmed read sentences**: Sentences that have already been read are rendered in a dimmed tone in both the live reader view and the audiobook transcript, keeping your active reading spot immediately clear.
- Default reading typography now selects Serif at 21pt with a 1.75 line height for optimal reading comfort.

### Reorganized settings & visual theme picker

- **Natural layout**: Reader Settings and in-reader settings sheet are now organized into logical cards: Theme & Appearance, Typography, Page & Layout, Read-Aloud & TTS, Content Cleanup, and Comfort & Gestures.
- **Real swatches**: Theme pickers now feature real color preview swatches with direct labels instead of guesswork.
- **Zero duplicates**: Eliminated redundant duplicate toggles and exposed previously orphaned preferences (letter spacing, word spacing, background opacity, follow narration, and highlight style).

### Bedtime autoplay & smart sleep check

- **"Are you still reading?"**: If audiobook background autoplay continues past chapter completion during bedtime hours (12:30 AM – 7:00 AM), playback pauses and presents a prompt or system notification to prevent reading an entire novel while asleep.

### Enhanced text cleanup & scraper notice removal

- **Zero-width evasion filtering**: Automatically strips invisible zero-width spaces (`\u200B`, `\u200C`, `\u200D`, `\uFEFF`) used by aggregator scrapers to evade regex filters.
- **Anti-piracy disclaimer removal**: Removes unauthorized scraper notices and domain disclaimers.
- **Bracketed watermark stripping**: Detects and eliminates injected watermarks (`[Visit site...]`, `(Read on...)`).
- **TTS narration punctuation collapse**: Cleans up repeated punctuation and punctuation spam in TTS narration.

### Performance & chapter progression

- **Fast extension repo indexing & source detection**: Accelerated extension loading and instant dead/disabled source health detection.
- **Automatic chapter progression**: Fixed chapter numbering and state persistence so chapter progression updates seamlessly without getting stuck on transitions.

## 4.2.3 - 2026-10-17

### One player instead of two

The audiobook player and its transcript were separate pages behind a toggle,
which meant the thing you actually want while listening - the words around the
one being read - was behind a navigation. It is on the same page now.

A **segmented ring** replaces the waveform. One arc per sentence, so the ring is
also a map of the chapter: sentences already read are lit, the one being spoken
is thicker and accented, the rest are barely there, and a thumb rides the
boundary. Drag anywhere on it to scrub by angle. The live arc breathes; a
scrubbed one does not, because a pulsing arc points at a position you have not
committed to.

The transcript below it is the old one, deliberately unchanged. An earlier pass
replaced it with five lines either side of the spoken sentence, on the theory
that reading along only needs the neighbourhood. That was worse to read - one
line per sentence, no sense of where in the chapter you are - and it is gone.

**The chapter was being printed twice.** Many sources already number their
chapters (`CH.1: Nightmare Begins`), and the reader passed that composed string
as both the label and the title, so the header read the chapter twice and the
chapter sheet's narrow number column wrapped it over three lines. The label is
now the number; the title is its own text.

**Tapping the cover now swaps it for the chapter number**, and tapping again
brings the artwork back. It was also quietly moving your narration on: the
ring's drag handler fires on pointer-down, before the gesture system has
decided who owns the touch, so a tap on the cover started a scrub at whatever
angle the middle pointed at - and then the drag lost to the cover's own button
and its cancellation committed the seek. Cancels no longer commit.

The gap under the counter is gone too. The transcript had a fifth of the screen
of padding above the first sentence, on every open, left over from when it had
to be able to scroll any sentence to the middle.

### Home shows your sources, not your pinned ones

Home was built from your pinned sources. That sounds like a preference but is
the entire source list - so pinning nothing left Home showing the AniList
catalogue, which reads as *nothing is installed* rather than *you have not
chosen anything*.

Every installed novel source is a candidate now. Pinning stays what it always
was on the source picker: an **order**, not a filter.

**It is capped at five.** The source catalogue is 260-odd extensions deep; a
reader who installed all of them is not asking for 260 rows on the front page,
and each row spins up its own runtime to answer. Five is a shelf rather than a
page. The order is: pinned, then sources that have proved reachable, then - on a
first run, with nothing pinned and nothing tried - Novelfire, Novel Archive,
Chikari, Fansub MTL and Friction Zone.

A freshly-dead source is skipped and the next available one takes its place.

## 4.2.2 - 2026-10-17

### The audiobook player, reachable and honest about where you are

Four things in the read-aloud player and the chapter it floats over, all
reported from one reading session.

**The cover did nothing.** It is the largest thing in the player and it had no
tap handler at all, so the only way into the transcript was the 24-pixel button
in the header. Tapping the cover now opens it. Coming back the other way, there
is no cover to tap on the transcript - so "READING NOW" in the header does it
there, and only there, since in the player the cover already offers that same
move.

**Pull the player down to go back to the text.** Drag it downwards and it
dismisses onto the exact sentence being read, not the top of the chapter. That
measurement already existed for following the voice automatically; it had three
rules attached that are right for automatic following and wrong for an explicit
ask - narration has to be playing, follow-narration has to be on, and there is a
grace period so the view will not fight your finger. All three are bypassed,
because you just asked.

**The transcript stopped following.** Opening it used to land at the top of the
chapter, and it only started tracking the voice once you had scrolled once. The
retry that should have covered the first frame gave up instead and never tried
again, so while narrating - when the next sentence eventually rebuilds the view
and retries for you - it looked fine, and while paused it did not. It follows
now, including paused.

### Coming back to a chapter keeps the listen

Narration deliberately survives leaving a chapter - the service keeps reading,
and dismissing the player is meant to hand you back to where you were. But the
controls are per-screen state, so a chapter you returned to was still being read
aloud with no controls for it at all. That reads as the feature having stopped,
and the only way to get the controls back was to stop - which discards the
position, so the workaround cost you the thing you were trying to keep. The bar
now comes back on its own when the chapter is already being narrated, and the
voice carries on where it was.

A related fix while we were here: Continue Reading could rewind a live listen.
The saved position is only written when the position is flushed, so while a
chapter is being read the saved copy lags behind, and resuming would seek to
where the voice *used* to be.

### Hiding a sentence stops throwing you to the top

Two explicit decisions, both wrong for reading and both removed. Hiding a
sentence stopped the narration outright, and jumped the page to the top of the
chapter. Hiding five sentences at the bottom of a chapter therefore cost five
round trips down there.

The stop was guarding something real - the voice is part-way through an
utterance built from the old text, and hiding a sentence renumbers everything
after it, so simply swapping the text underneath a running voice leaves the two
disagreeing about where it is. It is now answered by finding the sentence again
by its own words, which survive renumbering where a number does not, and
restarting from there. The page comes back to where you were instead of the top.

### A highlight you can see, and one you can pick

The read-aloud highlight was a single blue box with a heavy blue border drawn
around the whole sentence. Wrapping over three lines, that box left a wide
empty margin beside the short first line, so the mark stopped lining up with the
words it was describing. Each line now gets its own rounded box, the way
`box-decoration-break: clone` does it in CSS, so the shape hugs the text instead
of fencing it. The heavy border is gone.

Both the colour behind the sentence and the colour of the words are now your
choice, in Reader Settings - in the standalone page and in the reader's own
settings sheet, under Follow narration. Six washes and seven inks; blue is the
default, which is also what the highlight used before, so nothing changes until
you pick something.

Each colour carries its own strength, which is not fussiness: at one shared
strength, coral is clearly readable on a black page and blue is very nearly
not, and the relationship reverses for the pale colours. A single number would
have left half of them useless. There is no black ink - on the dark themes that
is not a style, it is an invisible sentence - and **Default** leaves the
sentence in the page's own colour, as it always has.

### Tapping the progress bar seeks

The compact read-aloud bar's progress track opened the audiobook player when
tapped. It also contradicted this app's own waveform, where tapping the track
seeks - the same control, two answers, in one app. It seeks now, as it does
everywhere else, and the expand button remains the way into the player.

## 4.2.1 - 2026-10-17

### One mark, everywhere it appears

The app had three different identities in it, and the two that actually reach
you belonged to the project this was forked from. The launcher icon, the iOS and
tvOS icons, the TV banner and the in-app mark were each drawn separately, and
the iOS icon and the TV banner were still the upstream crescent and wordmark -
so an iPhone showed a different app from the one the About screen described, and
the TV banner was a stranger's name.

All of them are now one mark: an open book with the bookmark ribbon in its
gutter. It is the launcher icon on both slots, the iOS icon at all twenty sizes,
the tvOS icon and Top Shelf images, the TV banner, the splash, the About screen
and the Home header.

Two launcher icons ship, as before, and the picker still offers both. The
default is the book on its own. The second slot is a cat reading it, for readers
who want the less serious one. The icon ids and their aliases are unchanged -
they live in your phone's preferences and cannot be renamed once shipped - so
"crescent", which used to name a crescent and then a cat, now names the book.

### A second splash

Settings -> Interface -> Icon, splash & banner now offers two splashes:
**Wordmark** and **Bold**. Same lettering, same box, same spacing, the second
set in a heavier cut. The bold is a real Bold from the variable weight axis in
the bundled Inter, not the same cut with a stroke drawn over it.

Picking one now does something. The splash and its preview card both had the
wordmark's filename written into them by hand, so with a single option on offer
the setting looked wired up and could not have worked.

### Fixes

- **The Home header no longer overflows on a narrow phone.** On a 320dp screen
  the header's five controls and the source switcher wanted 324px of a 288px
  row, and the wordmark was squeezed to nothing width while the row still
  overflowed. The wordmark now scales down instead of disappearing, the source
  switcher ellipsizes inside whatever share it is given, and the five buttons
  keep their full tap targets.
- **The splash mark no longer disappears on a narrow phone.** Same cause, in the
  switcher's own capsule: the ecosystem tag and the drop arrow were rigid and
  could not compress past their own children, which overflowed once the capsule
  itself was given less room.

## 4.2.0 - 2026-10-10

### Clear out sources that have stopped working

Two cleanups on Profile -> Sources -> Source health, each scoped and each
carrying its own live count:

- **Remove dead sources** - blocked, timed out, or throwing.
- **Remove no-results** - answered, and the answer was nothing.

Choosing one lists **only** that category, every row ticked, so unticking the
few you want to keep is the only decision on screen. Nothing is removed until
the bottom bar, which states how many, and a confirmation stands in front of
it. A category with nothing in it disables its button rather than opening an
empty picker.

The two are kept apart on purpose. A dead source refuses to answer and is worth
nothing until the site changes. A no-results source answered and said it had
nothing, which for a niche title is often a perfectly healthy site that simply
does not carry that book - and lumping the two together quietly argues for
deleting working extensions. Sources that answer slowly, and sources still
being probed, are in neither.

The row's tick moves to the right, where it lines up with the delete control it
stands in for.

### Fixes

- **A blocked source no longer reads as "no matches."** This was the reason a
  pinned source full of a book could look like it had lost it. Two places lost
  the failure on the way to the screen: the plugin helper caught the error and
  returned null, which became an empty list, and the repository reads an empty
  list as "this site has nothing for that title". So a Cloudflare refusal was
  indistinguishable from a genuine no-results before it ever left the provider.
  The search cubit also treated only a generic error as a failure, so blocked
  and timed-out rendered as empty too. Both fixed - the screen now says
  "couldn't reach", and a source that genuinely has nothing still says "no
  matches".

### Known

- A source's language is still not shown on the novel search row; the field is
  carried through but not filled in.
- Browse rows (popular, latest) still degrade quietly to empty when a site
  refuses them, rather than reporting the refusal. Search reports it; browse has
  no way to explain itself and its callers do not catch.

## 4.1.0 - 2026-10-10

First release under the app's new name. The package id is
`com.apauruseya7866er.inkbound`; the older releases stay on the page under their
old name.

### Search every novel source at once

- **Search novels.** A new action on Home, beside the existing search, that
  queries every installed novel source for one title and groups the answers by
  where each came from - so the same book on two sites is visibly two books.
  Five sources are queried at a time, rows stream in as they answer, and a
  result that arrives after you have typed the next title is discarded rather
  than repainting the screen with the previous query.
- **Pinned sources by default.** The search asks the sources you pinned, not
  all of them, because that is what you expect to answer. "All sources"
  widens it and really does query the rest.
- **Fix: the screen said you had no novel sources when you had 150-odd.** It
  was reading the catalogue router, which with Z Mode enabled resolves to the
  metadata catalogue - one pseudo-source, which the screen then discarded. The
  sources tab was unaffected, which is why they were plainly listed there and
  invisible here. The empty state also lied in the other direction: a reader
  with sources but none pinned was told none were installed. It now says which,
  and offers to search everything.
- **Per-source arrow** opens that source, and the language a source declares is
  shown under its name.
- **Two different buttons.** The two search actions had looked identical; the
  novel one is now a book.

### Read-aloud and the reader

- **Long press** no longer hits the wrong line: the hit test was reading screen
  coordinates as content coordinates, so on a scrolled or paged chapter it
  missed and logged.
- **A tap shows the controls** instead of jumping to the next sentence, on
  novels.
- **The audiobook player fills the page** rather than floating over it, with
  the transcript and the chapter controls following the chapter you are on.
  Lyrics now name the chapter.
- **A novel's Web action becomes Listen**, reusing the path that already worked
  from the reader.
- **Continue Reading picks narration back up** where it stopped, resolving the
  saved fingerprint and ignoring a stale incognito flag.
- **Playback stops** when a chapter finishes without speaking, instead of
  running on unattended.

### Extensions

- **LNReader diagnostics**, redacted, per request and per stage: enough to see
  whether an extension loaded, which plugin answered, and what it returned.

### Known

- A source's language is not yet shown on the novel search row; the field is
  carried but not filled in.
- Some extension sites refuse the app's requests and report as returning
  nothing rather than as an error.

## 4.0.0 — 2026-10-05

The current release, and the first one published on its own: the 3.0.x releases
were withdrawn once this shipped, so **v4.0.0 is the only release on the
releases page**. The tag history below is kept here instead.

Ships the whole 3.0.x line's worth of fixes plus the reader work:

- **Audiobook sheet.** Tap the empty space of the compact read-aloud progress
  bar, or the new expand button beside the settings and close controls, to open
  it. Two views behind one header: a player with cover, waveform, transport and
  quick actions, and a transcript with the spoken sentence prominent and tappable
  to seek. The transport skips chapters; the quick row steps sentences; the
  waveform and lyric tap both seek. The transcript opens on the sentence
  currently being read.
- **Read-aloud highlight.** The spoken sentence is marked with a soft lavender
  fill per text line and a dark foreground, so a sentence wrapping over several
  lines reads as one continuous highlight.
- **Text filters.** Pleas aimed at the author, creator, writer or translator;
  obfuscated `P@treon` spellings; and the other shapes a Patreon ad arrives in
  ("Enjoy more chapters on Patreon", bare `Patreon:` label lines). Ads are cut
  whole-line or sentence-wise, so a paragraph's own prose survives.
- **Reader unchanged from 3.0.4**, which is deliberate — see the 3.0.5 entry.

## 3.0.7 — 2026-10-05

- Audiobook player and lyrics view, reached from the read-aloud bar.
- The transport's skip buttons moved from sentence to **chapter**; they had been
  duplicating `-1 Sent` / `+1 Sent`. Sentence stepping stays in the quick row.
- The cover is sized from the space the sheet actually gives it, instead of from
  the window, which had capped it and left a gap above the waveform.

## 3.0.6 — 2026-10-04

**Rollback of 3.0.5.** Reverts the PR #2 merge, restoring the 3.0.4 reader
exactly. Shipped as a new version rather than a re-release of 3.0.4 so it could
be installed **over** the withdrawn build without uninstalling — Android only
accepts a higher `versionCode`, and uninstalling would have wiped the reader's
library and progress.

## 3.0.5 — 2026-10-04 → WITHDRAWN

**Shipped, then withdrawn.** Contained the novel-only Home page and a read-aloud
polish pass (PR #2). It opened **every novel chapter as a blank page**.

What is known:

- The chapter text itself loaded correctly — the app's own log recorded 141
  sentences segmented across 87 blocks, 12,414 characters.
- There was no crash and no Dart exception in logcat.
- Widget tests rendered chapter prose correctly, using realistic novel-site
  HTML, both idle and speaking — identical to the known-good build.

What was never established: the root cause. It was **not** empty content, a
plugin or index fault, the novel-only Home routing, or the reader's default font
— a build carrying only that subset still blanked. The lesson taken forward is
that green tests did not cover it: no test rendered a chapter end to end, so the
suite was structurally incapable of catching it.

4.0.0 does not contain PR #2. Its reader is 3.0.4's.

## 3.0.4 — 2026-10-04

- Fixed centred read-aloud follow: the view scrolled using the wrong viewport,
  so the spoken sentence drifted off screen. This is the reader behaviour 4.0.0
  still ships.

## 3.0.3 — 2026-10-04

- Source health shown beside each installed source's Uninstall button, so a dead
  source is visible before it fails.
- Landed the source-management unit (installer, mode policy, source kinds)
  together rather than piecemeal.

## 3.0.2 — 2026-10-04

- Fixed plugin seeding: the app seeded the upstream LNReader index instead of
  this fork's, and existing installs were migrated off the superseded URL so a
  catalogue could not appear twice.

## 3.0.1 — 2026-10-03

- Fixed a blank Profile tab: it eagerly dereferenced settings that were never
  registered with the dependency injector.
- Rebuilt with a corrected `versionCode` (13503); the first 3.0.1 had reused
  3.0.0's and could not be installed over it.

## 3.0.0 — 2026-10-03

- First public Inkbound build, forked from Zangetsu: novel-only, own source
  index, no account.
- Known bad: the Profile tab was blank, fixed in 3.0.1.

## Before 3.0.0

Releases in the `v1.x` and `v2.x` ranges belong to **upstream Zangetsu**, not to
Inkbound. They are kept in the tag history for attribution and are not Inkbound
builds.