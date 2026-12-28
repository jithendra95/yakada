# Changelog

This file lists what users notice. It follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed

- New sets and exercises slide open, and deleted ones close smoothly. The rest timer slides in and out.
- Tabs fade when you switch, routine folders open and close smoothly, and charts and the volume total move to new values. Nothing moves if you reduce motion on your phone.
- A new record pulses the set row in gold and pops a medal onto it. It replaces the banner at the top, and the setting is now called "Record highlight".
- Record medals are gold on every screen.
- The active workout floats as a card above the tab bar. It slides in and out, and pages scroll behind it.
- In a workout, empty sets show the values of your last session, which now come before the routine's targets. A value you type fills the sets below it only if you have never done the exercise.
- Adding or replacing an exercise in a routine fills in the sets of its last session.
- Rest sounds are quieter and play once. Low, Normal, and High now differ clearly.
- The workout notification shows only "Rest is over" when a rest ends. It no longer counts the time since then.
- The app is now called Yakada, the Sinhala word for iron. It was MyWorkout.
- The app has a new ID, so Android installs it next to version 0.4.0 or earlier. To move your data, export a backup in the old app and restore it in the new one. Yakada reads MyWorkout backups. A backup holds no photos.
- Android no longer copies app data to a Google account. Export a backup to keep a copy.
- The project uses the Apache License 2.0.

### Fixed

- Old previous values no longer stay after you change the previous-values mode.
- A new sound, volume, or vibration setting also applies to a rest that is already running.

## [0.4.0] - 2026-12-27

### Added

- Import from Hevy: read a workout CSV export under **Settings > Data**, with a preview before anything changes.

### Changed

- A calmer design: the Inter font, lighter weights, smaller text and controls, and softer dark surfaces.
- One red main action on each screen. Routine cards have a small **Start** button.

### Removed

- The Exercises tab. Exercises open from the picker, routines, workouts, and statistics.

### Fixed

- The picker deselects an exercise that you delete from its details.

## [0.3.0] - 2026-12-27

### Changed

- The workout notification counts the rest down, then shows "Rest is over". Expanded, it shows the next set, the last performance, and the buttons.

### Fixed

- The rest sound plays when the phone is on silent or vibrate.
- The add button stays above the keyboard in the exercise picker.

## [0.2.0] - 2026-12-27

### Added

- Looping demos, drawn in code, for 222 of the 223 built-in exercises.
- An ongoing Android notification with the workout time, the rest countdown, the next set, and buttons.
- Values that carry down to later sets in the live logger and the routine editor.

### Changed

- A new design in red, black, and white, with a new launcher icon and splash screen.
- **Delete** for an exercise is now **Archive**, so its history stays.

### Fixed

- The rest dock works when the phone reduces motion.

## [0.1.0] - 2026-12-27

### Added

- Live workout logger with set types, RPE, supersets, previous values, a rest timer, and warm-up and plate calculators.
- Routines with folders, rep ranges, and starter routines.
- Exercise library with custom exercises, charts, records, and history.
- Workout history with full editing, and a calendar with streaks.
- Statistics: sets per muscle, body map, muscle split, main exercises, and monthly reports.
- Body weight and body size measurements with charts.
- JSON backup and restore, and CSV export.
