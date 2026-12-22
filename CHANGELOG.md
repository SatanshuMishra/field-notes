# Changelog

Each release has a section `## [X.Y.Z] - YYYY-MM-DD` with an optional intro paragraph and `### New`, `### Improved` and `### Fixed` lists.

Write the entries in plain English for the people who use Field Notes: say clearly what they will notice, and leave out technical detail such as frame rates, graphics memory figures or the names of the app's internal parts.

## [Unreleased]

## [1.17.0] - 2026-12-22

This release makes Reset application work the first time, makes sync easier to set up, lets a video run for as long as you need, and adds a version made for Windows PCs with an ARM processor.

### New

- Video recordings no longer stop at 30 minutes. Voice and video now run for as long as your device has room. A video of more than about an hour can be too long to sync: it stays safe on the device you recorded it on, and Sync & storage tells you.
- If Field Notes hears nothing for a long time, it reminds you that it is still recording and pauses after about 10 minutes, so a forgotten recording doesn't run for hours. Everything so far is kept, and you can carry on from there. A few quiet minutes while you think change nothing.
- Windows PCs with an ARM processor, such as Snapdragon ones, now have their own version of Field Notes. To switch now, close Field Notes and run the ARM installer from the download page. If you update inside the app from 1.16.0 or earlier, your PC moves to the ARM version with the release after this one. Your journal stays either way.
- When you turn on sync, you can save your recovery phrase as a picture or a text file, or copy it. A copied phrase is cleared after a minute.
- Devices now has its own page in Sync & storage. This device comes first, and devices you haven't used for a month are listed together, so you can remove them all at once.

### Improved

- Reset application says in a few words what will be erased, asks you to type "delete" every time, and shows that it is working. If you sync, you choose between this device and everywhere. Everywhere also erases your server and your other devices, so it asks a second time, with the words "delete everywhere".
- Starting to sync is easier to get right. The server address already begins with https://, and the invite code adds its own capitals and dashes, whether you type it or paste it.
- When you add a device, the 8 words are in the same order on both screens: 1 to 4 on the left, 5 to 8 on the right. You can also paste all 8 at once.
- Restoring your journal has 12 numbered boxes for your recovery phrase, and you can paste the whole phrase.
- If your microphone stops working while you record, or your device is almost full, Field Notes warns you first and then pauses, so what you recorded is kept.
- The Voice page and the pop-ups in Settings are redrawn to match the rest of Field Notes, and on phones the sync pages now use the same colours as the rest of the app.

### Fixed

- Reset application takes you straight back to the welcome pages on Android, Windows and Mac. Before, it could leave you in an empty app, and on some computers a file that couldn't be deleted stopped it.
- The Sync & storage icon in Settings is drawn properly again.

## [1.16.0] - 2026-12-18

This release rebuilds Find a day, so you can find your logs by their kind and by how the day felt, not only by a word in them.

### New

- Find a day now opens with filters: choose Notes, Voice or Video, any of the ten mood flowers, and add words if you like. A live count shows how many logs match, and Show logs gives the whole page to them, grouped under their day. On phones the filters sit at the bottom of the screen, within reach of your thumb.
- Your picks stay with the results, in a bar on phones and a small pill on a computer. Tap it to change them over the results; tap outside or press Escape to keep what you had.
- Words you type are highlighted in the results. They can appear in any order, and capitals and accents don't matter.
- A filter that would find nothing fades out, and when your picks find nothing, Find a day offers each one to remove.
- Your picks stay while Field Notes is open, so leaving Find a day and coming back takes you straight to your results.

### Improved

- Typing in Find a day now looks through your notes and the titles of your voice and video logs. It no longer matches dates or mood names: choose a mood flower instead.

## [1.15.0] - 2026-12-17

This release lets you add a voice or video log to an earlier day, and tidies a few details in setup and updates.

### New

- When you look at an earlier day, Add a log now lets you write a note, record your voice or record a video for that day, instead of only writing. A voice or video log you add to yesterday before 4 am keeps your streak going, just as a note does.

### Improved

- The note you write while setting up Field Notes is now saved with the title "My first field note", so it shows with that title on Today.

### Fixed

- During setup, the voice and video flowers on the "Your first log." page now grow out of the soil instead of floating just above it.
- On phones, the "Downloading" label on the update button no longer looks squashed on the part the progress bar hasn't reached yet.

## [1.14.0] - 2026-12-16

This release makes your first note the start of your journal, redraws every flower by hand, and lets you pause while you record without being told something is wrong.

### New

- When you set up Field Notes, the note page opens ready for you to type, with no length limit. A long note scrolls under the date while the meadow steps back. Press Keep this and your note appears as your first log, just as it will look on Today, before the voice and video flowers grow to show the other ways to keep a memory.
- If a voice or video recording heard no sound at all, Field Notes says "No sound came through in this one" when you name it, and lets you choose Let it go or Save anyway.

### Improved

- The note, voice and video drawings are redrawn by hand, with small imperfections, so they match the rest of the journal. The buttons on Today, the New log sheet on Android and the New log page in a narrow window show each drawing with just its name.
- All ten mood flowers are drawn in the same hand-drawn line, in the mood picker, on Today and in your meadow. The rose, peony, poppy and daffodil also have soft shading inside their petals.
- Pausing to think while you record no longer brings up a warning that Field Notes can't hear you. Only if nothing at all has come through 15 seconds into a recording does a quiet line say "Nothing heard yet. Take your time, or check your input".
- If your microphone is unplugged, stops working or is muted while you record, the recorder now says which one happened and keeps everything you recorded so far. Once it hears you again, it says "It's back. Carry on."

### Fixed

- When you pick a meadow, during setup or for next year, the round arrows start turned off and move only between meadows you have already seen. Press Shuffle for a new one. Before, the arrows showed meadows you never asked for.
- At night, the spruce trees in your meadow no longer show a green edge.

## [1.13.1] - 2026-12-14

This release makes setting up Field Notes smoother on older phones and on Windows. Your meadow looks the same as before.

### Improved

- On older phones such as the Galaxy Note10+, setting up Field Notes is smoother: once your year has grown, the meadow moves smoothly instead of stuttering, and replaying the year stutters less.
- On Windows, the year that grows during setup and its replay now play smoothly in a normal-sized window.

### Fixed

- On Windows, replaying your year during setup several times in a row no longer closes Field Notes in a normal-sized window. With the window maximized on a 4K screen, it can still close.

## [1.13.0] - 2026-12-11

This release lets you choose where each year's flowers grow and save your meadow as a picture, and makes setting up, updating and resetting Field Notes clearer.

### New

- When you set up Field Notes, you now pick the land your meadow grows on before your year grows. Look through meadows with the round arrows, press Shuffle for a random one, and press Next to keep the one you like.
- From December 25, a 2027 label at the top of the meadow opens the picker for next year. Choose a land and press Keep for 2027, and Field Notes confirms "Kept for 2027". You can change it any time until 11 pm on December 31. Your meadows lists the meadow you picked, and 2026 and earlier years keep the land they grow on now.
- In the first week of January, if you picked next year's meadow, a replay button over last year's meadow plays back how it grew, until you use it or the week ends. If you didn't pick, a coral dot on the Meadow tab opens the picker, and your new meadow starts with January's flowers already in place.
- In full screen, Save a picture lets you copy your meadow as an image or save it as a large PNG, on Mac, Windows and Android. Full screen now shows only the meadow and the buttons to play the day, save a picture and leave.

### Improved

- The Meadow tab has a new icon: a flower on a hill.
- On phones, the tab bar shows its icons only, a little larger and centred. Press and hold an icon to see its name. Screen readers still read every name.
- Buttons that show only an icon are now round, and they show their name when you point at them or press and hold.
- Setting up on a phone no longer has a bar at the bottom. A round back button sits on the left and a round forward button on the right, and you can tap it or keep swiping. A short line tells you what each page is waiting for, such as "Write a line or two", and the last page ends with a Start journaling button.
- The update window responds as soon as you press Update. It shows "Getting ready", then how much has downloaded and how big the download is, then "Checking the download". If something goes wrong, it says why and offers Try again. You can use it fully with a keyboard or a screen reader.
- Settings results, such as a finished export, now appear as a message at the bottom of the screen instead of a banner at the top, and the Settings buttons no longer end in "…".
- Reclaim space is now Free up space. It deletes the photo, video and voice files left behind by entries you deleted, leaves the entries you keep alone, and tells you what it freed, such as "Freed 14 MB: 9 leftover files deleted".

### Fixed

- Delete all is now Reset application, and it erases everything on this device: entries, photos, moods, settings, reminders and your meadow choices. Field Notes then opens on its first setup page, as if newly installed. With sync on, you can still choose to reset only this device or to delete everywhere first.

## [1.12.0] - 2026-12-05

This release names your recordings as you keep them, adds real sounds, and redraws the mountains and waterfalls in every meadow.

### New

- Keeping a voice or video recording saves it straight away, and the recorder's status line changes to "Kept as" with a suggested name in grey, such as "Friday evening". Type to give it your own name and press Save or Enter, or leave with Esc or back to keep the suggested name.
- With sound on, you now hear a pencil on paper when you plant a mood, a soft chime when you keep a recording, and a quiet page turn when you move to another day or month.

### Improved

- Every meadow's mountains are redrawn. One snowline runs across all the ranges, snow gathers in the gullies and gives way to rock on the ridges, and the waterfall now starts from the snow or a spring, drops through a rocky gap in the forest and reaches the lake, with rising spray, mist and ripples. Wetter meadows can have a second, thinner waterfall. Your meadow is redrawn once with the new mountains, and its lake, forest, sky and flowers stay as they were. With reduced motion on, the waterfall stands still.
- The voice and video recorders no longer show an "Add a title" field while you record, and the saved message no longer offers to add a title.

### Fixed

- Floating petals are drawn from a sharper image, to keep their edges from looking jagged.
- Turning sound on now makes a difference: the old sounds were too short to hear.

## [1.11.0] - 2026-12-04

This release changes how the opening drawing ends: the wind now carries the peony away.

### Improved

- When Field Notes starts, the wind no longer stops beside the peony. Three gusts blow in from the left; the first wraps around the flower as it turns and drops its petals, and the gusts carry every petal and leaf off the screen while the stem stays planted and springs back. Today is ready about a tenth of a second later than before.

## [1.10.0] - 2026-11-19

This release opens Field Notes with a short ink drawing of a peony, and the app no longer shows white while it starts.

### New

- When Field Notes starts, a pen draws a peony, the wind blows its petals and leaves away, and Today fades in, ready to use. The drawing follows your light or dark theme.
- The drawing plays only when Field Notes starts fresh, not when you come back to it, and not the first time while you set it up. Tap, click or press any key to go straight to Today.
- With reduced motion on, the finished drawing shows still for a moment and then fades into Today.

### Fixed

- Field Notes opens straight onto its paper colour, light or dark, instead of briefly showing white on Android and Windows. The Mac window opens on the paper too.

## [1.9.1] - 2026-11-19

This release smooths out recording and playback: videos sit in a soft glow of their own colours, every voice player looks and works the same, and clicking empty space stays silent.

### Improved

- Videos show their whole picture, and the space around a video that doesn't fill its window glows softly with the video's own colours instead of black. With reduced motion on, that space stays dark.
- Video controls are white over a soft dark shade that fades into the picture, in light and dark. The previous and next arrows are round buttons.
- Video controls hide 3 seconds after you stop moving the pointer, or 4 seconds after a tap on a touch screen. Clicking the picture plays or pauses it and briefly shows a mark in the middle, and skipping with the keyboard shows a short label.
- On Android, a video's times and speed sit just above its play buttons.
- In a wide window on Mac and Windows, Settings keeps a comfortable reading width and sits centred beside its sections.
- Saved voice notes draw their waveform by how loudly you spoke, so quiet and loud moments look different. Voice notes you already have are drawn this way too.
- A voice note in an earlier day's window plays with the same player as on Today and in the full view, and follows your light or dark theme.
- The microphone menu in the voice and video recorders shows your input level as soon as it opens. Its Voice settings entry is gone; those settings are still in Settings.

### Fixed

- Clicking empty space in the voice or video recorder, the note editor or the viewers no longer plays the system's "not allowed" sound.
- The full-screen button in the full view, and the F key, now make Field Notes full screen on Mac and Windows. Press the button again or Esc to go back to the window. On Android the button is no longer shown.

## [1.9.0] - 2026-11-11

This release lets you choose when Field Notes reminds you, keeps your notes syncing on their own, and adds a quiet night sky behind your notes.

### New

- Choose when Field Notes reminds you: in the evening, at midday and in the evening, or at a time you pick on a day timeline. Choose in Settings or while you set up the app.
- If today still needs a bloom or a log, a last reminder at 10:30 PM says what is missing. A reminder time you pick at 9:30 PM or later takes its place.
- Your streak counts a day once it has a bloom and at least one log. Until 4 AM you can still finish the day before, and the streak shows a moon while you can.
- Opening a note or a voice note shows a faint night sky, a little different each time, with the odd shooting star. The voice recorder now follows your light or dark theme.
- Field Notes syncs when it opens and when you come back to it after a minute or more, and a box in the sidebar shows whether your notes are synced. Click it to open Sync and storage.

### Improved

- Pages fade into each other instead of switching abruptly. With reduced motion on, they fade quickly without moving.
- Videos in an earlier day's window have the same player controls as the log viewer, and they fit at every window size.
- An earlier day's window reads as one surface: its two sides line up, one line runs along the bottom of both, and its corners stay round. A past day's bloom names only its flower.
- Sync and storage shows while it syncs, when it last synced and when it can't reach your server, and Sync now waits while you are offline.
- Outside Google Play, Field Notes checks for updates every time it opens and once a day after that, so a new version shows up sooner. Nothing installs until you choose.

### Fixed

- Rounded outlines on cards such as On this day and the update notes no longer lose their corners.
- Hover highlights in Settings, the steps of a day's logs and Cancel now leave room around their words.

## [1.8.0] - 2026-11-10

This release gives notes one calm place to be written, read and edited, and makes earlier days quicker to reach.

### New

- On Today, tap an earlier day in this week's garden to open that day straight away, without going through the Calendar.

### Improved

- Notes open full window in the same writing space you write them in. Reading a note shows its day and time at the top with Edit and More, and Edit, or the E key on Mac and Windows, turns the same page into the editor without anything moving. On Android, Close, Edit and More sit along the top, and Rename and Delete are in More.
- A new note starts with the cursor in its title. Press Return or Tab to move on to the note itself.
- The note editor and the voice and video recorders show the day your log goes into, "today" or "adding to" and the date, in place of the privacy line.
- The voice recorder's button is a flat coral circle in a cream ring, matching the video recorder.
- The window for an earlier day is shorter. Its mood sits on one line, as it does on Today, and on Mac and Windows each log is a compact two-line row. Clicking a row shows it beside the list, where a new full-screen button opens it full window.
- The button that opens a log full window shows the same full-screen icon everywhere.

### Fixed

- If Field Notes stayed open past midnight, Today kept showing the previous day's logs until you restarted the app, and a log or mood added after midnight could be saved to the previous day. Today now moves to the new day at midnight and checks again whenever you come back to the app.

## [1.7.0] - 2026-11-09

This release lets you give any log a title and brings voice notes and videos onto one set of player controls.

### New

- You can give any log a title. Type one while you record a voice note or video, in the message that appears once it is saved, or at the top of a note. Rename a log later from its card's More menu or straight from the viewer. Titles sync to your other devices and are included when you export your journal.
- Voice notes and videos share one player, on the cards and in the viewer, with a timeline, skip back and forward, mute, volume and speed. The volume and speed you choose apply to every recording.
- Hover over or drag along a video's timeline to see a small picture of that moment above it.
- On a touch screen, double-tap the left or right side of a video to skip back or forward 10 seconds.
- On Mac and Windows, every player answers the same keys: Space or K to play and pause, J and L to skip 10 seconds, the left and right arrows to move 5 seconds, the up and down arrows to change the volume, and M to mute.
- In the viewer on Mac and Windows, press F, or double-click a video, to hide everything else and fill the window with it. Escape brings the rest back, and pressing it again closes the viewer.

### Improved

- Notes open in their own writing space with a title at the top. A note that already starts with a heading shows it as its title, and the heading moves into the title the next time you open and save the note.
- Log cards show a title only when the log has one, and every card has Open and More buttons, with Rename, Delete and, for notes, Edit in More. Clicking a video's picture plays or pauses it, dragging its timeline moves through it, and clicking anywhere else on the card opens it.
- The viewer uses the same player as the cards and shows a log's title only when it has one.
- On Mac and Windows, New log opens a taped page with three paper scraps: Voice, Video and Note. On Android, the New log sheet keeps its familiar rows, now with soft shadows under Voice and Video and handwritten captions.
- The voice recorder uses the same record button as the video recorder and, like it, fades its controls away while you record.
- You can make the Field Notes window narrower on Mac and Windows. When space runs short, the sidebar folds up and Today hides its side column; both come back when you widen the window.
- Confirmation questions put their buttons in the order your system uses, and pressing Escape always picks the safe choice. On Android they open as a sheet from the bottom of the screen.
- Search and Settings headings, and the messages they show while loading, when empty or when something goes wrong, now look the same as the rest of the app.
- On Mac and Windows, buttons that show only an icon name themselves in a tooltip, and buttons everywhere are large enough to hit easily.

### Fixed

- On Mac and Windows, clicking with the mouse no longer leaves an outline around what you clicked. The outline still appears when you move around with Tab or the arrow keys.

## [1.6.0] - 2026-11-09

### Improved

- The video recorder moves smoothly between getting ready, the countdown and recording, and the record button looks different at each step.
- A few seconds into a recording, everything fades away except the microphone control and a small timer, so you can focus on what you are saying. Tap the screen or press a key to bring the controls back.
- On Android, recording starts as soon as the countdown ends, without stopping at "Getting the camera ready".
- On Android, a soft, blurred copy of the picture fills the space around your video instead of black bars, and the whole video stays in view.
- The words on the recorder have a soft shadow, so they are easier to read over the picture.

### Fixed

- On Android, the first time you open the video recorder it asks for the camera and then the microphone, one at a time, instead of sometimes staying blank.
- On Android, if you refuse camera access, the recorder shows a screen where you can try again.

## [1.5.0] - 2026-10-27

### Improved

- While a video is still downloading, its caption now sits on a dark backing so you can read it over any picture, and Play shows the download's progress in its place until the video is ready. Screen readers announce the progress as it goes.
- Grey and coloured text is easier to read in both the light and dark themes, and checkboxes, switches and field outlines stand out more clearly.
- Delete buttons look the same everywhere: red text with no fill. In a delete confirmation, pressing Enter chooses Cancel, so you can't delete something by accident.
- On phones, the note, voice and video viewers keep Delete in the top corner, away from Close and the main button at the bottom.
- To-do checkboxes are easier to tap on Android, and you can tick them from the keyboard on Mac and Windows.
- With large text turned on, words wrap onto the next line instead of being cut short or overlapping, in Settings, the calendar, the mood picker and the welcome tour.
- The text over the Meadow, including its header, "Growing your meadow" and the labels in the phone's bottom bar, sits on a soft backing so you can read it at any time of day.
- While a voice note saves, Keep this shows a spinner and can't be pressed twice. If saving fails, a message next to the recorder says what happened and what to do next.

### Fixed

- Day numbers for days still to come on the calendar are now shown in full colour; only their flowers are faded.
- In the welcome tour's month, flowers no longer cover the day numbers when you use large text.

## [1.4.1] - 2026-10-23

### Improved

- The mist over your heaviest stretch in the Meadow now lies low around the flowers' stems, so you can see the flowers of those days at noon, at dawn and at night. A milder stretch gets lighter mist.

### Fixed

- The Meadow no longer shows mist or a "Mist in the hollow" card for a stretch that wasn't heavy, or a "Butterflies" card for a stretch that wasn't bright.

## [1.4.0] - 2026-10-19

### New

- While you record a video, a soft ring around the microphone button grows as Field Notes hears you, so you can see your sound is being picked up. It stays inside the button and never covers the picture.
- If Field Notes can't hear your microphone when you press record, the recording doesn't start and a message asks you to check your input, so you don't end up with a silent recording.

### Improved

- The camera picker in the video recorder opens the same rounded menu as the microphone picker, wide enough to show each camera's full name.
- Buttons in the recorders, pop-ups and Settings now share the same rounded highlight and pointer when you hover over them, and screen readers name each one.
- Menus in Settings widen to show every choice in full and stay inside the window.

### Fixed

- On macOS, sound and picture in video recordings now stay in step for the whole recording.
- On macOS, a video recording no longer loses its sound when the microphone takes a moment to start, which could leave the first recording after opening Field Notes silent.
- While you record, the Input row keeps showing your microphone instead of going blank.
- If the microphone stops partway through a recording, Field Notes now says so and reopens it.

## [1.3.1] - 2026-10-18

### Fixed

- On macOS, Field Notes no longer asks to use your keychain every time you open it. After an update it asks once; choose Always Allow and it will not ask again until the next update.
- The first time you open this version on macOS, you may be asked a few times while Field Notes gathers its saved sync keys into one place. Choose Always Allow each time.

## [1.3.0] - 2026-10-18

### New

- Choose which speakers or headphones Field Notes plays through, and set its output volume, in Settings > Voice. On macOS and Windows you can also change the output from the recorder's Input panel.
- In the past-day pop-up on macOS and Windows, voice and video logs now open in the right-hand column. Tap a card to open it paused, or its play button to start playing, then go full screen when you want more room.
- Arrows in the past-day pop-up, and in the day sheet on Android, move to the day before or after without closing it.

### Improved

- Background noise is now removed while you record, so a Voice Isolation recording appears as soon as you keep it, with nothing left to process.
- Voice Isolation now keeps a little of the room under your voice, softens hard "s" sounds, brings quiet and loud recordings to an even level, and keeps loud moments from distorting.
- The input level meter moves with your voice in Settings and in the recorder, including while you record.
- Microphone and input profile choices open as a menu under their row instead of a list that pushes the page down.
- On Android, recordings use a microphone source that skips the phone's own noise reduction and volume adjustment.

### Fixed

- Voice Isolation recordings show their waveform again instead of a flat line, including ones saved before this update.
- The prompt in the past-day pop-up's empty right-hand column is now centred.

## [1.2.0] - 2026-10-15

### New

- On macOS and Windows, you can pause a video recording and carry on where you left off. Keep saves it as one video.
- Choose which microphone Field Notes records from with the new Input button in the voice and video recorders, which also sets the input volume and shows a live level meter. On Android, video recordings use the microphone Android chooses.
- A new Voice page in Settings: Voice Isolation clears background noise like fans, traffic and typing from your voice when you keep a recording of 30 minutes or less, and Studio, the default, keeps your microphone as it is.
- On macOS and Windows, the Input panel shows where sound is playing and opens your computer's sound settings.

### Improved

- On macOS and Windows, the recorder's buttons now sit below the window's title bar, clear of the window's own buttons.

### Fixed

- Turning the camera off before a video recording now turns the camera off and records only your voice. Before, the camera kept recording while hidden.

## [1.1.0] - 2026-10-14

### Improved

- A short countdown before recording starts.
- A new live visualiser while you record.
- Voice waveforms now show the shape of your recording.

### Fixed

- On Windows, Field Notes no longer closes when you switch back to it while reminders are on.
- Settings now use the same background colours as the rest of the app.
- A voice note in a past day keeps playing when you move the pointer away from it.
- The Restarting Field Notes screen no longer shows a yellow underline under its text.

## [1.0.2] - 2026-10-13

### Fixed

- On Windows, Field Notes no longer closes unexpectedly while the Meadow is showing, in onboarding or on the Meadow page.
- On Windows, the Meadow page opens much faster, and changing the time of day or switching to full screen no longer makes it stutter or freeze.
- On Windows, the Meadow animation in onboarding plays smoothly instead of stuttering.

## [1.0.1] - 2026-10-12

### Improved

- Field Notes from Google Play leaves out sync, so it needs no permission to upload in the background. Sync stays in the version from GitHub.

## [1.0.0] - 2026-10-12

### New

- An About page in Settings shows the version of Field Notes you have, who made it and its licence.
- Check for updates from Settings > About, or let Field Notes check once a day by itself. Nothing installs until you choose.
- On macOS and Windows, an update downloads, installs and restarts Field Notes for you, with your journal and any open draft saved first.
- On Android, Field Notes downloads the new APK, checks it and hands it to Android to install. Copies installed from Google Play open Google Play to update.

### Improved

- Settings on macOS and Windows has a new look: a list of sections on the left, with the open section beside it in clear groups and smaller controls.

### Fixed

- The glow around the voice recorder's orb follows your voice as you speak, instead of breathing on a fixed cycle.
- Recording a voice or video note keeps your phone, Mac or Windows PC awake, so the screen timeout or sleep no longer cuts a recording short.
