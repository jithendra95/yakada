# Feature and UX specification

Yakada is an offline workout tracker. This document describes what each screen does.
Write original text and draw original graphics. Name another product only where the app reads its files.

## 1. Navigation map

| Tab | Root content | Reachable screens |
|---|---|---|
| Home | Week summary, recent workouts | Workout detail → Edit workout; Calendar |
| Workout | Start empty workout, routine folders | Live workout; Routine detail; Routine editor; Folder actions; Exercise picker → Exercise detail, Create/edit custom exercise |
| Profile | Activity chart, shortcuts, totals | Statistics; Calendar; Measurements; Monthly report; Settings |

- There is no separate library screen. Exercises open from the picker, routines, workouts, and statistics.
- The live workout opens as a full-screen sheet above the tabs. Minimise it to a card that floats above the tab bar.
- Only one live workout exists at a time.

## 2. Screens
### 2.1 Live workout logger
**Top bar**
- Minimise control on the left. Rest timer shortcut. **Finish** button on the right.
- Summary row: elapsed duration, total volume, completed sets.
- Tap the stopwatch to change the duration or start date and time, or to pause and resume.

**Exercise card**
- Header: thumbnail, name (opens exercise detail), three-dot menu.
- Notes field below the header. A note is either for this session only or pinned to the exercise.
- Rest timer row shows this exercise's rest duration. Tap it to change or turn it off.
- Set table, then an **Add set** button.

**Set row** (columns depend on exercise type, section 3)

| Column | Behaviour |
|---|---|
| Set | Shows the working-set number or a type letter. Tap to change type or delete the set |
| Previous | Shows the matching set from the last session. Tap to copy it into the inputs |
| Inputs | Weight, reps, time, or distance. Values of the last session, or targets, appear as placeholders |
| RPE | Optional column, enabled in settings. Not offered for duration exercises |
| Check | Marks the set complete, tints the row, starts the rest timer |

- **Previous values** has two modes: last performance in any workout (default), or last performance in the same routine.
- Match previous sets by position within the same set type. Show "–" when none exists.
- Checking a set with empty inputs accepts the placeholder values.
- Block completion when a required value is still missing or reps, time, or distance is zero.
- Unchecking a set reopens it and cancels the rest timer it started.
- Swipe a row left to delete it, with undo.
- **History fills the inputs**: if the last session has sets of the same kind, an empty input never takes a value of today. The kinds are working (normal and failure), warm-up, and drop.
  - Per field, the order is: own value, matching set of the last session, target, last set of that kind in the last session.
  - History wins over the routine's target. The rep range shows only while the reps come from the target.
  - The previous-values mode decides what counts as history.
- **Values carry over** only without history: an empty input then shows the value of the nearest earlier set in the same card that has one, typed or checked.
  - Per field, the order is: own value, changed earlier set, target, earlier set, hint of the earlier set.
  - An earlier set counts as changed once its value differs from its target. A planned 100/95/90 stays intact while you lift as planned.
  - Normal and failure sets share values. Warm-up and drop sets share only with their own type, and never feed a working set.
  - Warm-up and drop sets put their own target first, because their weight changes on purpose. A first drop set without any source shows the working set above.
  - A typed value never changes. Clear the source, and the sets below fall back.
- Placeholders are hints. The app saves them only when you check the set.
- A new set follows the same order. Without history it also copies the plan of the working set above.
- Replacing an exercise drops the old targets if the new exercise has history.

**Set types**

| Type | Mark | Rules |
|---|---|---|
| Normal | 1, 2, 3… | Counts in all statistics |
| Warm-up | W | Unnumbered. A setting decides if it counts in volume, sets, and records |
| Drop | D | The rest timer does not start when the next set is a drop set |
| Failure | F | Log the last completed rep, not the failed one |

Drop and failure sets count as working sets.

**Rest timer**
- Checking a set starts the countdown automatically, using the exercise's own duration.
- The running timer shows remaining time, **−15 s**, **+15 s**, and **Skip**.
- A default duration lives in settings. It does not override exercises with a manually set duration.
- Store the end timestamp, not a ticking counter, so the timer survives backgrounding.
- At zero: play the chosen sound once, vibrate, and pop up the notification if the app is in the background.
- Android plays the sound as an alarm. It follows the alarm volume, so a phone on silent or vibrate still rings. Volume **Off** mutes it.
- **Low**, **Normal**, and **High** differ clearly, and all sounds of one level are about equally loud. A change also applies to a running rest.
- Android also shows the workout notification. iOS has only the alert.

**Workout notification** (Android)
- One ongoing notification exists while a workout is active. A tap opens the logger.
- The header shows the workout title and its elapsed time. The rest shows the exercise and the next set.
- Resting: a large countdown with **−15 s**, **+15 s**, **Skip**.
- At zero, the same notification pops up as **Rest is over**, without a rest time. The workout time stays in the header. The notification stays until you act on the next set.
- **Complete set** shows between rests if the values of the next set are known.
- Expand it for the last performance and the buttons.
- The next set is the superset partner's, then the one below the last checked set, then the next exercise. Warm-ups that were skipped do not count.
- The buttons work with the app open, in the background, or closed. A double tap acts once on the set it shows.
- A swipe hides it until the next rest starts or ends. The setting **Workout notification** turns it off.
- Without notification permission, the timer in the app and the sound still work.

**Exercise menu**
- **Reorder**: opens a compact list with drag handles.
- **Replace**: opens the picker, then swaps the exercise. Keep the set count and clear values when the type differs.
- **Add to superset** / **Remove from superset**.
- **Add warm-up sets**: runs the warm-up calculator.
- **Remove exercise**: confirm if it has completed sets.

**Supersets**
- Choose **Add to superset**, then pick the partner exercise. Groups can hold more than two exercises.
- Show each group with a coloured side line and label.
- **Smart superset scrolling** setting: after you check a set, scroll to the next exercise in the group.
- Start the rest timer after the last exercise in a round.
- Dissolve a group when only one exercise remains.

**RPE**
- Pick from 6 to 10 in 0.5 steps, with a short effort description for each. RPE 10 means no reps left.
- Use a colour scale from easy to maximal.

**Plate calculator**
- Open it from a bar above the keyboard while a barbell weight field has focus.
- Inputs: target weight, bar weight, available plates. Users can add custom bars and plates.
- Output: plates per side, drawn on a bar and listed as text.
- Pick the heaviest plate that fits first. If the target is unreachable, show the closest lower load and the difference.
- Default bars: 20 kg / 45 lb. Default plates: 25, 20, 15, 10, 5, 2.5, 1.25 kg, or 45, 35, 25, 10, 5, 2.5 lb.

**Warm-up calculator**
- Default scheme: 40% × 5, 60% × 5, 80% × 3 of the working weight. Percentages, reps, and set count are editable.
- Separate rounding steps for barbell and dumbbell exercises. Never go below the bar weight for barbells.
- Take the working weight from the first normal set, or from its placeholder. Preview, then insert above the first normal set. The inserted values count as typed, so older warm-ups do not replace them.

**Duration sets**
- Each set has an inline stopwatch with start and stop. Manual entry also works.

**Live records**
- When a check beats a record, pulse the row in gold twice, pop a gold medal onto the set, and give a haptic. The medal stays.
- Play this only on the check that earns the record. With reduced motion, only show the medal.
- Tell screen readers the kind and value of the record.
- The "Record highlight" setting turns off the pulse, the pop, the announcement, and the stronger haptic. The medal still shows.
- Re-evaluate records when you edit or uncheck the set.
- First-ever performance sets a baseline and shows no medal.

**Footer**: **Add exercise**, **Workout settings**, **Discard workout**. Discard asks for confirmation.

**Minimised bar**
- Shows the workout name, elapsed time or rest countdown, a resume tap target, and a discard button.
- Floats above the tab bar on every tab, and the page scrolls behind it. The end of each page scrolls clear of it.
- Slides in when a workout starts and out when it ends.

**Persistence**: save every change to local storage immediately. After a crash or restart, restore the live workout.

**Finish flow**
1. Require at least one completed set.
2. If unchecked sets exist, offer to drop them or go back.
3. Open the save screen: title, duration, start date and time, description; photo (P2); volume and set totals.
4. If a routine changed structurally, ask whether to update the routine or keep the original.
5. Save, then show a summary: duration, volume, sets, records, muscles worked, workout count.

Default title: routine name, or a time-of-day label for empty workouts.

### 2.2 Workout tab, routines, and folders
- **Start empty workout** sits at the top. Below it: **New routine** and a folder icon.
- Folders expand and collapse. Routines can also live outside folders.
- Long-press a routine and drag it to reorder or move it into a folder.
- Routine card: name, exercise preview, **Start**, and a menu with Edit, Duplicate, Move, Delete.
- Folder menu: Rename, Reorder, Delete. Deleting a folder keeps its routines.

**Routine detail**: exercise list with targets, estimated duration, last performed date, volume chart, **Start** and **Edit**.

**Routine editor**
- Name, folder, and exercise cards. Reuse the live logger card without the check and previous columns.
- Per set: type, target weight, and either fixed reps, a **rep range**, or a time.
- An exercise with history starts with the sets of its last session in any workout: same types, with the values done as targets. Editing one set leaves the others alone.
- An exercise without history starts with three empty sets. A typed target also fills later sets of the same kind that are empty or still equal to the old value.
- Replacing an exercise follows the same rule. Without history, the sets stay, and their targets stay if the exercise type is the same.
- Opening a saved routine never changes its targets.
- **Add set** copies the targets of the set above.
- Per exercise: rest duration, superset group, and notes that reappear in each session from this routine.
- Warn before leaving with unsaved changes.

**Starting a routine**: copy it into a live workout. The values of the last session become placeholders, then the targets. Show the rep range as a hint while the reps come from the target.
**Save as routine**: available from any past workout.
**Starter routines**: ship a few original templates (full body, upper/lower, push/pull/legs).

### 2.3 Exercise picker
- Search field, equipment filter, muscle filter, **Create** action. Recent exercises first, then A–Z.
- Select several exercises. The confirm button shows the count.
- The same picker serves Add, Replace (single select), and the routine editor.
- Custom exercise fields: name, equipment, primary muscle, secondary muscles, type, optional image.
- Lock the exercise type after creation. Offer Duplicate instead.
- Deleting a custom exercise archives it, so its history stays.

**Equipment**: none, barbell, dumbbell, kettlebell, machine, cable, plate, resistance band, suspension, other.
**Muscles**: chest, upper back, lats, lower back, traps, neck, shoulders, biceps, triceps, forearms, abdominals, quadriceps, hamstrings, glutes, calves, abductors, adductors, cardio, full body, other.

### 2.4 Exercise detail
| Section | Content |
|---|---|
| Summary | Chart with metric chips and a time-range filter; personal records list; set records table |
| History | Past sessions, newest first, with all sets. Tap one to open the workout |
| How to | Written steps plus muscles worked |

- Chart metrics for weight and reps: heaviest weight, estimated 1RM, best set volume, best session volume, total reps.
- Set records table: best weight for each rep count. These do not trigger highlights or medals.
- Time ranges: 3 months, year, all time. Tap a point to see its value and date.
- Write our own instructions. Use simple original muscle graphics, not third-party media.

### 2.5 Home, history, and calendar
- History card: title, date, duration, volume, sets, record count, first exercises with thumbnails.
- Workout detail: totals, every exercise with sets, set types, RPE, notes, and medals; muscle split.
- Detail menu: Edit, Save as routine, Repeat, Delete. Editing covers sets and start date and time.
- Recalculate records after any edit or delete.
- Calendar: month, year, and multi-year views with trained days highlighted, plus a streak counter.
- Tap a day to open its workout. Show a chooser if the day has several.
- Count streaks in weeks with at least one workout.
- Allow logging a past workout by changing its start date.

### 2.6 Statistics
- **Seven-day body chart**: front and back figure with trained muscles highlighted. Scale the shade by set count.
- **Sets per muscle**: choose muscles; filter by 30 days, 3 months, year, or all time; group by week, month, or year.
- **Muscle distribution**: share of training per muscle, compared with the previous period. Use a radar or bar chart.
- **Main exercises**: most frequently logged exercises.
- **Monthly report**: workouts, duration, volume, sets, records, and distribution against the prior month. Any past month works.
- **Profile activity chart**: weekly duration, volume, or reps.
- Counting rule: a set adds 1 to the primary muscle and 0.5 to each secondary muscle.

### 2.7 Measurements
- Track body weight, body fat, and circumferences: neck, shoulders, chest, waist, abdomen, hips, and left and right biceps, forearms, thighs, calves.
- Each entry has a date and any subset of values. One entry per date; a second entry edits the first.
- Each metric has a line chart and a history list with edit and delete.
- Progress photos: private, one per day, with or without measurements. Store them in the app's private folder.
- Body weight feeds the volume rules in section 3.

### 2.8 Settings
| Group | Options |
|---|---|
| Units | Weight kg/lb, distance km/mi, body measurements cm/in |
| Rest timer | Default duration, sound choice, volume level or off, vibration |
| Workout | Previous-values mode, keep screen awake, RPE, smart superset scrolling, inline stopwatch, live record highlight, workout notification (Android), count warm-ups in statistics |
| Calculators | Bars, plates, warm-up scheme, rounding steps |
| Appearance | System, light, dark; first day of week |
| Data | Export workouts and measurements as CSV; full JSON backup and restore; import from Hevy; delete all data |

Store values in metric units and convert only for display. Unit changes never alter saved data.

### 2.9 Import from Hevy
- Open it from Settings > Data or from the empty home screen. A workout in progress blocks it.
- Choose the CSV export. The preview shows new workouts, sets, dates, known workouts, new exercises, and left-out rows with reasons. Nothing changes until you tap **Import**.
- The import only adds data. A known workout stays as it is, even if you edited it here or in Hevy. A workout you deleted here returns.
- An exercise matches by its earlier import, your own exercise names, the built-in names, then a fixed list of other names. Any other title becomes a custom exercise.
- An exercise matches only if its type can show the values. Values that no type can show together go to the exercise notes.
- Rows with an unreadable date or number are left out and counted. A date such as 03/04/2025 counts only if another date in the file shows the order.

## 3. Exercise types, inputs, and records
| Type | Inputs | Example | Record types |
|---|---|---|---|
| Weight & reps | weight, reps | Bench press | Heaviest weight, best 1RM, best set volume, best session volume |
| Bodyweight reps | reps | Push-up | Most reps in a set, most reps in a session |
| Weighted bodyweight | +weight, reps | Weighted pull-up | Heaviest added weight, best 1RM, best set volume, best session volume |
| Assisted bodyweight | −weight, reps | Assisted dip | Most reps in a set, most reps in a session. No weight records |
| Duration | time | Plank | Best time |
| Duration & weight | weight, time | Weighted plank | Heaviest weight, best time |
| Distance & duration | distance, time | Running | Longest distance, longest time. Best pace is chart-only |
| Weight & distance | weight, distance | Sled push, carry | Heaviest weight, longest distance |

**Calculation rules**
- Weight & reps volume = weight × reps.
- Full-bodyweight movements (pull-up, chin-up, dip, handstand push-up): load = body weight, plus added weight or minus assistance.
- Partial-bodyweight movements (push-up, sit-up): count only added weight. Custom bodyweight exercises do not add body weight.
- Without a logged body weight, assisted volume is empty. Count weighted sets by added weight only. Such a workout sets no 1RM or volume records for weighted sets.
- Use the latest body weight logged on or before the workout date.
- Duration and distance types add no volume.
- Estimated 1RM: Epley, `weight × (1 + reps / 30)`; return `weight` at 1 rep; skip sets above 12 reps.
- A record needs a strictly higher value than all earlier sets. Ties earn nothing.

## 4. Scope
P0 = first usable release. P1 = full-featured release. P2 = later.

| Feature | Scope | Priority |
|---|---|---|
| Live logger, set types, previous values, check-off | Include | P0 |
| Auto rest timer, ±15 s, skip, background notification | Include | P0 |
| Reorder, replace, remove exercises; notes | Include | P0 |
| Minimised bar and crash recovery | Include | P0 |
| Finish, save, discard, update-routine prompt | Include | P0 |
| Routines, rep ranges, folders | Include | P0 |
| Exercise library, search, filters, custom exercises, all eight types | Include | P0 |
| History, workout detail, edit, delete | Include | P0 |
| Units and core settings | Include | P0 |
| Supersets, smart scrolling, RPE, plate and warm-up calculators | Include | P1 |
| Record detection, live highlight, medals, exercise charts, set records table | Include | P1 |
| Calendar, streaks, statistics, body chart, monthly report, measurements | Include | P1 |
| CSV export, JSON backup and restore, import from Hevy | Include | P1 |
| Starter routines, light and dark themes | Include | P1 |
| Progress and workout photos, CSV import from other apps, lock-screen live widget, year in review | Include | P2 |
| Feed, follows, likes, comments, leaderboards, gym profiles | Exclude: social | – |
| Accounts, cloud sync, web app, coach platform | Exclude: cloud | – |
| Subscription, feature limits | Exclude: paywall | – |
| Strava, chatbot, and health-app integrations | Exclude: external services | – |
| Adaptive program generator, exercise videos | Exclude: size and content licensing | – |
| Watch apps | Exclude: separate native apps | – |
