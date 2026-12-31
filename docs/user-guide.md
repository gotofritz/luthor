# Luthor user guide

How to install Luthor and use it as it is today. What is planned is in the
[GitHub issues](https://github.com/gotofritz/luthor/issues).

## Install

You need a Mac. Fetch the latest version with the GitHub command line, `gh` (`brew install gh`, then
`gh auth login` once):

```bash
cd "$(mktemp -d)"
gh release download --repo gotofritz/luthor --pattern 'Luthor-*.zip'
unzip -q Luthor-*.zip
rm -rf /Applications/Luthor.app && mv Luthor.app /Applications/
open /Applications/Luthor.app
```

To update, quit the app and run the same commands. Your tasks are not in the app, so
they stay.

You can also download the zip in a browser, from the
[releases page](https://github.com/gotofritz/luthor/releases). The app is not registered with Apple, so
macOS then blocks its first start: right-click the app → Open, or run this once:

```bash
xattr -dr com.apple.quarantine /Applications/Luthor.app
```

Each release carries a `SHA256SUMS` file and a signed build provenance
attestation, which says that the zip was built on GitHub from this repository. To verify a download:

```bash
cd "$(mktemp -d)"
gh release download --repo gotofritz/luthor --pattern 'Luthor-*.zip' --pattern SHA256SUMS
shasum -a 256 -c SHA256SUMS
gh attestation verify Luthor-*.zip --repo gotofritz/luthor
```

The first time you start the app, it asks where to keep your tasks: see
[Where your data lives](#where-your-data-lives).

## Concepts

- **Context**: a separate space, such as Work or Private. Every task and project
  belongs to exactly one context, and the app shows one context at a time: nothing
  from another context ever shows up in it. A log starts with one context, Default
- **View**: one screen of the window, picked on the navigation rail: Inbox,
  Today, Calendar, Reviews, Projects, Prios, Tags or Settings. A view shows
  the tasks of the current context in its own way
- **Task**: one thing to do. Captured in the Inbox, optionally filed into a
  project, completed when done
- **Inbox**: the tasks of the current context that are in no project. Filing a
  task into a project takes it out of the Inbox; giving it a priority or an
  estimate does not. A task you are editing stays listed after you file it, so its
  card does not vanish under you, until you pick another task or view
- **Priority**: how much a task matters: Critical (A), Important (B),
  Optional (C) or One day (someday). It says nothing about order or deadline.
  A task has none until you give it one
- **Estimate**: how many minutes a task is expected to take. A task has none
  until you give it one
- **Someday**: a task given the One day priority. It is kept out of next
  actions until promoted to another priority. Planning it for a day promotes it
  to no priority
- **Project**: a group of tasks and other projects, its sub-projects, to any
  depth ("Home" contains "Kitchen", which contains "Replace tap"). Its
  children are in the order they were added, until you change it (see
  [Putting a project's items in order](#putting-a-projects-items-in-order)). *Parallel*: every child is
  active. *Sequential*: only the first open child is; the others are dimmed
- **Delete**: removing a task or a project for good. Dropping a task gives
  it up but is a decision you made; deleting is for the ones that are wrong,
  or that you only made to try the app. Nothing of a deleted task or project
  is left to show or to reopen
- **Plan**: the tasks you decided to do on one day in one context, in order. The
  work day and the evening are planned apart. A task keeps its identity when
  moved from day to day: rescheduling never duplicates it
- **Deadline**: the day by which a task has to be done, set on its card (the
  Due date of earlier versions, the same date). It is an outside date, not a plan: the
  closer it is, the closer the task's de facto priority comes to its own, and
  on the deadline they are equal. Months ahead the task ranks near the bottom of
  the list. A deadline plans nothing. There is one kind of deadline: older logs
  that say hard deadline or target date are read as plain deadlines
- **Start date**: gone. Old logs that hold one are read, and the date is ignored:
  such a task is a candidate like any other, and a project's tasks are no longer held back by it
- **Planned for**: the day a task appears in Today's plan. It is not a field of the
  card any more, and it is not stored: a task is on the day of each of its entries that is not ticked
  (and of each open block), so a task with entries on Monday and Wednesday is in both plans. You plan a task by giving an entry a date, by dragging it on
  Today's calendar, or by planning it in Today. An entry dated a day that has no block is drawn on that day's grid as a stretch as long as the
  task's estimate, and gives way to a block when you make one for it. On every other day it is at the bottom of the
  candidates
- **Repeat**: a task that comes back. It is one task: finishing
  an occurrence ticks an entry in its list and makes the next one, dated by its rule
  (every N days, weeks, months or years); its Deadline is a separate date and stays as it is
- **Tag**: a label such as `@calls` or `@deep-work`, put on any number of
  tasks and shown with an `@`. A tag belongs to one context, so `@calls` at work
  and `@calls` at home are different tags
- **Weekly review**: looking over your projects so none goes stale. Each
  project has a next review day, one interval (a week unless you change it)
  after the day it was last reviewed, or created
- **Dropped**: an item you gave up. Like a completed one it leaves the
  lists, with the open items in it, and is not reviewed; the Completed and
  dropped toggle lists it and Reopen brings it back
- **Leftover**: an open task planned for a day before today. Nothing moves it
  on by itself: it waits at the top of Today until you decide on it
- **Review**: looking back on one day of a context: what was done, what was not,
  and how long it took against the estimates
- **Day start**: where a day's tasks start on the calendar of Today when you
  gave them no time of their own (09:00 unless you change it in Settings)
- **Day changes at**: when one day turns into the next (04:00 unless you change it, up to 06:00). A
  block may run past midnight, up to that time, so a day can run on to 01:00.
- **Delegated**: handed to someone else. A delegated task leaves the plan and
  the totals and waits in Waiting for; it stays open, neither completed nor
  dropped
- **Next action**: a task you can do now. A task is one only if every project
  above it lets it be, and it is not someday: an active sub-project hands out
  its own next actions, one held back by a sequential parent hands out none

## Finding your way around

A narrow rail on the left lists the views, an icon with its name underneath.
It does not expand. Click a view to look at it:

- **Inbox**: the tasks in no project, as a list
- **Projects**: the top-level projects, as Miller columns (see Projects)
- **Prios**: the priorities, then the tasks that have one of them (see
  Priorities)
- **Today**: the plan of a day (see Today); the Plan /
  Review toggle at the top flips it to the day looked back on (see Review)
- **Calendar**: the days, and the tasks of the one you pick (see Calendar)
- **Reviews** (the glasses): the projects whose review is due (see Reviews).
  The review of a day is Today's other face (see Review)
- **Tags**: the context's tags, then the tasks that carry the one you pick (see
  Tags)
- **Settings**, pinned to the bottom of the rail (or ⌘,): the planning
  numbers (see Settings)

Every part of the window has a number and a name: see the [UI reference](ui-reference.md).

Above the main area is a bar with a search box, the filter buttons and the context
switcher (see [Searching and filtering](#searching-and-filtering)). Navigating by
keyboard alone is not possible yet.

## Searching and filtering

The search box and the four buttons beside it, Tags, Priority, Dates and Mode, narrow
the list on screen: the Inbox, the Projects columns, Prios, the Tags list, the
tasks of the day picked in the Calendar and Today's candidates. They do nothing
in Reviews and Settings.

- **Search** keeps the tasks and projects whose title or notes contain what you
  type, whatever the case. The box is as wide as the first column below it, and a
  cross inside it clears the text. The list narrows when you pause typing (or press
  Return), not at each letter.
- **Tags**, **Priority** and **Dates** each open a list of choices to tick. Several
  ticked in one button mean *any of them*: tags `calls` and `errands` keep the
  tasks with either. Different buttons all have to match: `calls` and priority
  Critical keeps the critical tasks tagged `calls`. Dates has the due ranges
  (Overdue, Today, Next 7 days, Later, No date) and Planned for, a day.
- **Search by ID.** Text written `id:` and the start of an ID, such as `id:7202e631`,
  keeps the open tasks and projects whose ID starts so, whatever the case. Only text
  marked `id:` is read as an ID, so an ordinary search is not filled with IDs. The
  diagnostics log names items by the first eight characters of their ID (see
  [Developer mode](#developer-mode)).
- In Projects a project stays in its column when it matches itself or when
  something inside it, at any depth, does. A column of **results** also slides in
  at the left of the columns while you search or filter: every matching task and
  project, at any depth, each with the projects it is filed in. Pick one and the
  columns to its right open its path, with a task selected, as if you had clicked
  your way down to it. The filter stays, so the columns show only what matches.
- In the Calendar only the days with a matching task, planned, due or to follow up,
  are listed, and each counts the matches only.
- Today's filter narrows the candidates and the tasks left over from earlier days; the tasks planned for the day stay.
- A row of chips under the bar shows the tags, priorities, dates and modes that are set
  (the search text is already in the box). The cross on a chip drops that part, and
  Clear drops all of it, the search text too, so an empty list is not mistaken for
  no tasks.

A filter is only a way of looking: nothing is written to the log, it is gone when
the app restarts, and it is dropped when you go to another view or context.
Opening a project within Projects, or picking another day in the Calendar, keeps it.

## Contexts

- The context you are in is shown in the bar at the top of the window. Click it
  to switch to another context. It has no keyboard shortcut, so you cannot
  trigger it by mistake
- Create a context with New Context… in the same menu; the window switches to it.
  Rename the current context with Rename Context…. Names are unique, ignoring case
- Delete the current context with Delete Context… in the same menu, or any context
  with the Delete Context… button in Settings → Contexts, after a
  confirmation. All its tasks, projects and tags go with it, and so do its plans, blocks of
  untracked time, reviews and settings. The window then shows the default context. It cannot be
  undone, and Undo forgets everything done before it. The last context cannot be deleted. The
  log keeps the lines it was made of (Compact Log drops them); no other context is touched
- Each context has an accent colour, shown as the rail's fill, as the line under
  the title and in the Today and Calendar views, so you can tell which context
  you are in at a glance. Change it in Settings (see below)
- The app opens on the context you used last on this Mac
- A task can only be filed into a project of its own context. To take a task to
  another context, select it and use Task → Move to Context: it lands in that
  context's Inbox, in no project. To take a whole project with its sub-projects and tasks, use
  Move to Context in the project's context menu. A sub-project moved alone is
  top-level in the other context

## Capturing a task

Type in the capture field of the Inbox and press Return. The field is always
focused, so capture needs no click. The task goes to the Inbox of the current
context. The field is only there in the Inbox; every other view has the room to
itself. In the Projects view add tasks with the plus button at the end of a
column (see [Projects](#projects)).

Add `!a`, `!b`, `!c` or `!someday` for a priority and `<n>m` for an estimate
in minutes, anywhere in what you type: `call bank !a 15m` captures "call
bank" with priority Critical and a 15-minute estimate, already clarified.
Typed in a project's column, a task takes the project's priority and estimate
unless you add your own.

## Resizing the columns

Each column of the browser (the projects and their contents, the inbox, the
priorities and tags, the cards) has a grip at the foot of its right edge, as in
Finder. A column that lists titles is as wide as its longest title (with the
cells of its rows, up to 460 points), and follows it as the list changes. Drag
the grip to make
the column wider or narrower. Double-click it to switch between the fitted
width and the column's usual width; after a drag, a double click fits the
column again. A column with no titles, such as a card, has its usual width,
and a double click goes back to it after a drag. A card cannot be dragged narrower than its usual
300 points, where its fields still fit. A column keeps the width you
dragged it to, and this Mac remembers it.

## Completing a task

Select a task with ↑ and ↓ and press ⌘Return, or click its circle.

A completed or dropped task or project disappears from the lists. The **Completed Tasks**
dropdown in the settings panel of a list header (the sliders button) brings
them back: they show after the open ones, dimmed and struck through,
in the view they belong (the Inbox, their project's column, the Prios
that match, or the tasks of the project the weekly review has picked, where
they show how long each took against its estimate once you click one). Choose All, Past day, Past 3 days or Past week to say how far back
to look, or None to hide them again. Each of these views keeps its own choice, also after a
restart (all the columns of Projects share theirs); it is None until you choose.
The lists of the other views have no such dropdown.

Reopen a completed task by clicking its tick or choosing Reopen in its
context menu. It goes back into its project if that is still open, else it
is loose, in the Inbox or the Prios. Reopen a completed project the same
way: it comes back with the sub-projects and tasks that were completed along
with it, but not tasks you had completed on their own before. What a project
took along cannot be reopened by itself; reopen the project.

## Undo and redo

Edit → Undo (⌘Z) takes back the last thing you did in this session, and Edit →
Redo (⇧⌘Z) does it again. There is no limit to how far back you can go, until you
quit. Undo covers completing, dropping and reopening a task or project, its priority,
estimate, title, project, day, due date, tags, repeat, capturing a task (Undo deletes it), Add Tasks (the item is a task again, picked where it was), and delegating or taking a
task back (Send to Someday and Defer to Tomorrow too), and the times of a planned task and
its steps: Edit Times, a split and Stop Now are one step each. Redo does not bring a split back: Undo deleted its copy. Blocks are covered too, of a task or untracked: adding, changing, ticking and deleting one. So are ordering a day's plan, moving a task or project to another context (it comes back in its project, planned, delegated and tagged as before), a project's review interval, its chosen next review and reviewing it, and duplicating (Undo deletes the copy, and Redo does not bring it back). A new action after an Undo
empties Redo, and a task Undo deleted is not brought back by Redo. While you are typing in a field, ⌘Z undoes the typing instead.

Deleting for good (a context too), and completing a project that repeats, are not covered (finishing or skipping an occurrence of a task with a repeat rule is). Undoing writes new lines at the end of the log; nothing already written is
touched, so other Macs see the undo like any other change.

## Cards

In the Projects view, click a task and its card opens in the column after the
list. Click a project and the column of its contents opens. To edit the
project itself, press the pencil on its row (it shows on the projects the
columns lead through): the project's card takes the place of the list of its
contents, right after the row. Press the pencil again, or click the project,
to bring the list back. Picking a task in the list shows the task's card.

The card of an open task or project shows every field and each one is changed
by clicking it, kept at once with no OK: the title (Return keeps it), the Tags field under it (after a tag icon, so it is not taken for notes; names separated by commas; Return keeps them), the
priority as a row of four icon buttons (a thunderstorm for Critical, drizzle for Important, a cloud for Optional, a moon with stars for One day; the name is the tooltip, and a click on the lit one clears it; the lit one has the context's accent as its background), the
estimate (a slider, logarithmic from 5 minutes at the left to a week at the right, so any value can be picked; it is kept when you let go, and the cross beside it clears the estimate), the deadline, Repeat (see [Repeating tasks](#repeating-tasks)), and for a project
its kind and how often it is reviewed. A task has no estimate field among these: its estimate is under its entries (see below). The Deadline row always shows,
greyed out with today's date until set: click the row, or pick a day, and it ticks and
takes today or that day; unticking the box clears it. The Deadline row has a time picker after the day, part of the row: greyed out with it until it has a day, and showing 09:00 where there is no time yet (every task from before times existed). Picking a time sets it, and gives the row today's day if it had none. It is the time a deadline falls at, say for an appointment. Moving the deadline day keeps its time; clearing the day clears the time. A deadline time is shown ("Deadline 2026-10-21 14:30" on the card, "Deadline at 14:30" on the Calendar) and breaks ties in Today: of two tasks of the same priority with the same deadline day, the one due earlier goes first (a deadline with no time counts as 09:00). There is no Planned for row and no Start row: the day a task is planned for is the date of one of its entries (see below). A task waiting for someone has
a Follow up row (box and day), and a line below it, "Waiting for Sam". Above them is the day the task or project was
created ("Created 2026-10-19", left out for what was created before the app
kept the day). A completed task or project shows its card read-only, with the
same facts as lines of text.

Every task has a list of **entries**, headed **Entries** on its card. An entry is one line of
that list: a part of the task, or one time it was done. It has text and,
optionally, a tick box, a day, a start time and the minutes spent. There are no modes: a task with no entries is
a plain one-off task, a task with entries is done in sittings, and a task with a repeat rule is one that comes back. An entry is either **an entry with a block** (the one
a block of the Hour grid is for) or a **plain entry**. A block and its entry are two ways of showing the same thing: they
share the tick, the day and the start, so ticking one ticks the other, and moving the block (or giving the entry
another day) moves the other too. An entry with a block shows its block's day, start and length in front of its text, even
while it is not ticked, as `2026-03-22 14:30 30m Talk to lawyer`. A plain entry shows what it has: ticking it gives it
the day and the time you ticked it and no duration (`0m`), and unticking it clears them. Rest the pointer on an entry and
its block is highlighted on the Hour grid, and the other way round, so you can tell which is which when a task has
several blocks. Each line has a tick box (ticking one ticks only
that entry and does not complete the task). Beside the heading, an open task with no repeat rule has **Log Done** (it adds a ticked entry "Done" with today and the time now, for a job that is never finished, such as "write a blog post"; the task stays open and, if it was planned for today, is planned for no day), and a task with a repeat rule has **Task finished**, which completes the whole task and makes no next occurrence, dropping the entries not ticked. The right-click menu of the task has Log Done, and the one of a task with a rule, of its blocks and of its
candidate row has Task Finished too.

**Planning from an entry.** An entry that is not ticked and has no block shows its date in front of its text: click the date and the task is planned for that day (its open blocks come along) and a block for *that entry* is put on the day, in the first gap (from now on today) and as long as the task's estimate. This works when the task is planned for that day already, and it is how you choose which entry a block is for: Add Another Block takes the first entry with no block, the date click takes the one you click. A small calendar icon sits beside the date, or in its place when the entry has no date: pick a day from it (Today and Tomorrow are buttons above the calendar, which is how you choose a day it already shows) and the entry gets that date, the task is planned for it and the entry gets its block there. That is also how you change an entry's date. Each is one step to Undo, and nothing is written when the day has no room for the block (an estimate longer than the day does not fit, say) or the task is a someday one: the window says why. Then Today is shown, from whichever view you were on: on the day of the block, with the grid scrolled to put the middle of the block at its middle and the task selected, so its block and its card are the ones shown. A ticked entry with no block shows its date as plain text, as history. The day and times of an entry that has a block, ticked or not, are a link: click it and Today is shown on the day of the block (from whichever view you were on) with the grid scrolled to put the middle of the block at its middle and the task selected, which finds a block that is on another day or off screen. It writes nothing. A click on the *text* turns it into a field that holds the text only; the day and times stay shown in front of it, and saving changes the text and nothing else. The small cross deletes an entry and the blocks for it, ticked or not, as one step to Undo, and the "Add an entry" field below adds one, unticked, ready for a block to
take (a new block of the task is for the first entry not ticked and with no block yet, which takes the block's day and
start, or makes an entry that is just a dash ("-") when there is none; removing a block takes that dash away again, but
an entry you wrote stays). Every change is one step to Undo, and a removed entry comes back in its place. Entries are
written one by one, so two Macs adding lines to the same task at the same time both keep theirs. A completed task shows
its entries read-only, and Duplicate copies them. They are part of the text export and survive Compact Log.

**The estimate** of a task is directly below its entries (below the heading when there are none) and is called **Each block**: it is the length of each block of the task, not of the whole task. A project's estimate is still called Estimate and stays among its fields.

**Planning a task makes an entry.** Every way of planning a task (Today's plan, a drag on the calendar, a new task for a day) keeps an entry that carries the day in step: it gives the first entry that has no date (and no block) the day, or makes a dash dated that day, and moving the plan moves the date; taking the task off its day removes that dash (an entry you wrote keeps its text and loses its date).

The notes (**Additional info**) are a list of bullet points, one for each line. Each bullet has a
small cross that deletes it, and a click on a bullet turns it into a field (Return or a click elsewhere keeps the change; emptying it deletes the note), and below them the "Add a note" field adds a
note on Return, without opening the editor. Web addresses in notes
(`https://…`, `http://…` or `www.…`, which opens as `https://…`) are clickable links, and the pointer turns
into a hand over one. Nothing else becomes a link: `javascript:`, `file:`, `mailto:` and the like stay plain text. A completed task or project
shows its notes with no cross and no field.

At the very top of an open card a pulldown shows the project the task is in
(the project the project is in, for a project's card) as the whole tree of
projects, indented by nesting. Pick another to move the task there, or No
project to take it out of its project. This matters in Prios, Calendar and
Tags, where the lists mix tasks of every project. A project cannot be moved into
itself or into anything inside it.

There is no edit mode: the card looks the same until you click a field, and
that field is then edited and kept at once. The title (Return keeps it, and a
blank title is not kept) heads the card, and a project's card also has its
kind (parallel or sequential, which can also be switched from Kind in the
project's context menu), how often it is reviewed and its next review day. A
sequential project dims every child but its first open one, so the next
actions change at once. A project shows an estimate of its own or, failing
that, the sum of its open tasks' estimates. Clearing the notes' last bullet
removes them. A completed task or project shows its card read-only; Reopen is
on the card.

## Today

Today plans one day of the current context. Its first column is the day as in a
calendar (◀ and ▶, or ⌘[ and ⌘], move to the previous and next day; the Today
button or ⇧⌘T in the Plan menu comes back to today): the hours of the day on a
grid and the plan laid out on it. The second column
lists candidates; a toggle at its top switches it to what you are waiting for.

**Day start.** Tasks with no time of their own follow one another from the
day start, 09:00 unless you change it in Settings. The + and − magnifying glasses at the top zoom the
grid in and out, in seven steps from 24 to 240 points an hour; the time in the middle of the grid stays in the middle. The grid always runs to the end of the day
(Settings → Day changes at), however empty the day is, with some room above and below. On today a red line
marks the time now, and the grid opens scrolled so that the line sits a little above the middle; on any other
day it opens at the day start.

**No overlaps.** Tasks never overlap each other or a block. If a task's time,
or the estimate of the task before it, leaves no room, it and the tasks after it
move down to make room, and they move back if the room comes back. The time you
gave a task is kept, so it returns to it when the room is there again.

**Calendar events.** Events imported from a calendar (see Importing a calendar)
stand on the grid as indigo blocks with a stripe on their left edge. They are
fixed: tasks and blocks go round them, a task dropped on one lands after it, and
a span drawn over one makes no task. Events of whole days sit in a strip above
the grid. An event is changed in its calendar and imported again, not here.
An event that is part of your schedule, not just someone else's commitment, can
be matched to a task: right-click it and choose Match to Task…, then pick the
task (type to narrow the list). A matched event shows a link and the task's name
on its block; Change Matched Task… picks another and Unmatch takes the link
off. Matching never makes a task, it only links to one you have, and it can be
undone. The match is kept when the event is imported again and is gone when the
task is deleted or the source's event is removed; completing the task keeps it.

**Done tasks.** A task you complete stays on the calendar where it stood,
greyed and struck through. Click it to see its card, which says it is completed
and has a Reopen button. Drag it, or choose Edit Times…, to change when it was
done: the block moves, and so does the entry it logged (the start and length in
the task's History or Steps), but not the task's estimate. Nothing dropped on it
stays there, because other blocks go round it, and it never lands on another
done block or an imported event. Click its tick, or choose Reopen, to undo: the
task is planned for the day again, at the same time. An older done task that
has a start but no block cannot be dragged or timed.

**Blocks of a task.** A task can have several blocks on one day and blocks on several days: a block puts its task on
the day it is on, wherever else it is planned. A block's context menu has Add Another Block (as long as the estimate, in
the first gap after the latest block the task has that day, and after now on today), Remove This Block, which leaves the task's other blocks where they are,
and Mark Block Done. Add Another Block is offered for any open task: a task has any number of blocks, open or ticked. It is also offered on the block of a task you have
already completed (one with no repeat rule), and on its row when it has no block: "I did this, and I want to do some more of it". It
makes what you did an entry (ticked, with the day and the block's start and
length, the block staying ticked as that entry's), reopens the task, and adds an unticked entry with a new block; one
Undo takes all of it back. A completed task that has entries is reopened first. Back to Candidates takes the task off the day shown, its blocks there with it. A ticked block
is greyed like a done task, whichever way it was ticked (its tick, the menu, its entry in the
Entries list, the review), and nothing dropped on it stays there. Click it to see the card of its task, drag it or
choose Edit Times… to change its times (its entry takes the new start and length), or choose Add Another Block (for a
task that is still open or one with no repeat rule that is completed); its tick, or Mark Block Not
Done, unticks it. The tick of a block is a **square**, a checkbox that mirrors its entry: it ticks
the block and the entry (a block that is for no entry makes a dash entry for what was done), clicking it again unticks both, and it never completes the task, on whatever
day the block is. For a task that repeats, ticking a block also finishes the occurrence it is for (see Repeating tasks). The round tick is the task's own, on its row and on a planned task that has no block: it completes the task, or for a task that repeats finishes its occurrence ("Complete" or "Done this time" is its tooltip). Completing the task keeps its blocks where they were. An untracked block can be ticked the same way. Resting the pointer on a block highlights its entry on the card.

**Splitting a task into steps.** Tick Split into steps in Edit Times… (a block's context menu, or double-click the block) to cut the task into two entries. The task stays one task: it gets two entries (Step 1 and Step 2, or a new entry that is just a dash after the entry of the block if it already has some) and a block for each on the day. The window gives the part the block keeps (Starts at and Ends at, as before) and the second step (Second step from and Second step to), each with a Now button. A task under way keeps its start, the first part ends now and the second step takes the rest of
the estimate from now (a minute if it is used up). A task not started yet, or on
another day, is split in halves, the second step a minute after the first part. A task already over keeps its
times and the second step starts now with what the first part did not use (a minute if nothing is left, and
then the duration cannot be kept). Keep original duration (on to start with; one choice for the plain edit and the split, and it stays as you last left it on this Mac)
keeps the two parts adding up to the estimate: change the first part's start and its end stays while
the second step's end moves the same way, change its end and its start stays while the second step's start
moves the same way; a change that would leave the second step with no time is refused, except a new start for the first part that the split cannot absorb (Now, for a task later in the day), which moves the whole task, both parts, as it does without a split. The second step never starts before the first part ends, so a time that would break that is refused (unless it is deferred). Its own
times keep its length. With it off a time moves alone, but an end must be
after its start, so a time that would break that is refused: change the start
first. Unticking Split into steps takes the split off again and puts the task's times back; what you had set for the second step is remembered until the window closes, in case the tick was a slip (change the task's own times meanwhile and the next split is proposed afresh). Tick Defer and the second step gets no block: it stays on the task's list to be scheduled later. A task that repeats is not split. Setting the times of one block never changes the other; they push other blocks aside, and are pushed, like tasks. One Undo takes the whole split back. Older logs may hold sessions, stretches carved out of a task's block, from
before steps: they are no longer shown, and tasks cut in two by older versions stay two tasks.

**Blocks and entries.** A block is time for one entry. A new block takes the first entry that is not ticked and has no block yet; with none it is for no entry until it is ticked, and the tick makes a dash entry for it. A block's context menu has Done for Now and Finished instead of Mark Block Done. Done for Now ticks the block and its entry, and the task stays open. Finished does the same and then completes the task (Task finished), dropping the entries not ticked (Undo brings them back). The square tick of the block is Done for Now: even the last entry ticked leaves the task open, until you press Finished or Task finished. Unticking a block unticks its entry too.

**Block names.** A block is named after its task and, after a dash, the text of its entry: a task "john lunch" with the entries "invite" and "research recipes" has blocks "john lunch - invite" and "john lunch - research recipes". A block with no entry, or one that is only a dash, is named by the task alone.

**Hovering a block.** Rest the pointer on any block of the calendar, a task, a done task or untracked time, and a tip shows `09:00 - 09:30 title`: its start and end, then its title. While you drag a block, a label above it says the same for the place it would land, to the minute, so you can see where you are. A tall block shows its times and length on its second line.

**Adding a task.** The plus button above the grid, before the zoom buttons, adds a task planned for the day
shown. The card opens in the next column as it does in a project, planned for that day (it has an entry dated so);
the task is in no project until you pick one, and nothing is written until you press OK. On today the task takes
the time now or the next gap, like Do on Today; on any other day it has no time of its own.

**Drawing a task.** Press on an empty place of the grid and drag up or down: a dashed band shows the span, with
its times, snapped to five minutes. Let go and a new task opens on its card, as with the plus button, planned
for the day shown, starting at the top of the band and as long as the band (its estimate); nothing is written
until you press OK. The band turns red while it runs into a task, a done task or a block of untracked time, and
letting go then makes nothing; a click without a drag makes nothing either. A span stops at the end of the day.

**Untracked time.** The calendar button beside the plus and zoom buttons adds a block
of time that is not tracked, such as lunch or shopping: a title, a start and an end, each with a Now button (and, once it is on the calendar, Previous Task and Next Task)
(the same window as Edit Times… on a task). It is grey with a dashed edge, tasks flow round it. Drag it to another time (it keeps its length), double-click
it or choose Edit Times… to change it, and Delete in its context menu or in that
window takes it off. It is a block that points at no task.

**Placing tasks.** A planned task with no time of its own is a stretch as tall as its estimate (an
unestimated one at the default estimate), following the others from the day start. Giving it a time (drag a candidate onto the grid to
plan it at that time, to the minute, drag the stretch to another time, or Edit Times…) gives it a **block**: a stretch of the day with its own
start and length. The estimate of a task is the length of each block: changing it
resizes all its open blocks from today on, except those whose length you set by hand (dragged, or Edit Times…; a block you size back to the estimate follows it again); a ticked block keeps its length. Planning the task for another day (giving an entry another date, or dragging it) takes the task's open blocks to the new day with their times and lengths, and leaves none on the old day (a ticked block stays where it was, as history). Drag a block to another time to
move it. A task dragged onto others wins its place: they move out of the way as you drag, and stay where they
are put when you let go. A block's context menu has Start Now (on today: the same as Edit Times… with
now filled in; while the task is under way it reads Stop Now, a shortcut for completing the task: its block ends now, the
minutes of the run are added to the time logged for it, and it is done where it stood. Other steps of the same work
stay as they are; for anything else use Edit Times…. Double-clicking a block opens Edit Times… too), Edit Times… (a start and an end, each with a Now button (it is there only when the calendar shows today; on any other day it is hidden), and Previous Task beside the start and Next Task beside the end, which take the end of the task or block before it and the start of the one after, and are off where there is none; on a task with no block yet the span also sets its estimate; on a block it changes only that block. With Keep original duration ticked, which it is to start with and whenever you last left it ticked, a new start moves the end to keep the duration and a new end moves the start (so Now beside Ends at, for a task scheduled later that you have just finished, moves it to end now); unticked, a time moves alone, but an end must be after its start, so one that is not is refused; Split task is described below),
Back to Candidates, Move Earlier and Move Later (swap it with the task or block next to it on the calendar); dragging a
block back onto the candidates does the same. A task added to today's plan,
such as one added with ⌘T, or a new task whose card says it is planned for today, takes the time now, or the first gap after it that is
large enough, and stays there. On another day it follows the others in the plan's order from the
start of the day, and goes round any task with a set time. A task that is planned for another day, or taken
off its day, takes its blocks on the day it leaves with it. Click a block to select it; the other
context-menu items move it in the order or decide on it.

**Estimates.** A task with no estimate is never refused: it counts at the
default estimate from Settings and shows "~5m". Nothing warns about an
overbooked day; the plan simply runs on down the grid.

**Pulling tasks in.** Candidates are the open tasks of the context that are
clarified (they have a priority, an estimate or a project) or whose deadline
has come, so a deadline is not missed in the Inbox; not
held back by a sequential project, and not
delegated until their follow-up day. A One day (someday) task is a candidate
too, after all the others; pulling it in gives it no priority. A task planned for another day is a candidate too, at the bottom of the
list, so you can pull it in. Select one and press ⌘T, or use Add to Plan in its context menu,
or double-click its row: while the pointer is over a candidate (or a leftover) the tick turns
into a `<` to say so, and goes back to the tick when the pointer is on it. Select several
with shift-click or command-click and use Add to Plan (⌘T or the context menu) to pull them all
in, after what the plan already holds, in the order the list shows them.
Remove from Plan (⌥⌘T) returns it to the candidates.

**Done.** The list ends with a Done section: the tasks done on the day shown, that is the ones completed on it or standing on its grid
as done, and the open ones with a ticked block on it, one dimmed row each with the title struck through (a task with ticked blocks
and an entry still to do is in the plan as well, once in each place). A row selects and opens its card like any other, and
the tick of a completed one reopens it. Another day shows what was done on that day. **Show done items** in the sliders panel
of the candidates header (on to begin with, kept for this Mac) hides the section. Clicking a block or a done block on the
grid also scrolls the list so that the task's row, in whichever section, is in view; a click in the list itself does not scroll it.

In the Projects and Priorities views, Do in a task's or project's context menu is a submenu of
days: Today, Tomorrow, then each following day by its weekday and date, up to a week from today (the
last entry). Choosing one plans the task for that day, whichever day the Today view shows; with several
selected, it plans them all. The days count from today. On today the task takes the time now or the next
gap; on any other day it has no time of its own.

In the Priorities and Today views, Show in Projects in a task's context menu goes back to the Projects:
it opens the project the task is filed in, with the task picked, so you see its siblings. A task filed in
no project is picked in the Inbox.

**Order.** The plan is in a suggested order unless you set your own: by
urgency, then the order of the tasks in their projects, then the order they
were captured. Urgency counts days: a priority weighs A 0, B 10, C 20 and none
30, plus the days left to the due date (no due date counts as 30, one more than
90 days off as 90; an overdue one counts below zero). The smallest total
comes first, so a critical task due in six months ranks below important ones with no deadline,
which rank below one due next week, and a task due today comes first. Ties go to the higher priority, then to the earlier due time. Each row shows the done circle, estimate, priority, date and title, the same columns as everywhere else, and a task in the plan says why it sits where it does
("A priority, in project Move house, due 2026-10-19"). Move a task with ⌥⌘↑ and ⌥⌘↓ (Plan menu or its context
menu): from then on the order is yours, tasks you add later follow it, and it
survives a relaunch.

**Deciding.** From the plan, or from the candidates, with the task selected:

- Defer to Tomorrow (⌘D) plans it for the day after the one shown
- Wait for… (⌘L) asks whom, and optionally a follow-up day. It leaves the
  plan and the totals, and shows in Waiting for with who has it and since when.
  It adds a ticked entry to the task, "waiting for Sam", with that day and no
  minutes (no note); waiting for someone else adds another, and Stop Waiting adds "stopped waiting for Sam" the same
  way, as does planning the task, which ends the wait. Being entries ticked that day, they put the task in the Done
  column of that day's review. Undo takes the entry away with the change. The menu of a task offers
  Wait for… while it is not waiting and Stop Waiting while it is, never both (to hand a task to someone else, stop
  waiting first). Wait for… is not only in Today: it
  is in the context menu of a task in the inbox, a project, the priorities, a
  tag and the Calendar too, with Stop Waiting instead of it for a task that is waiting
- Send to Someday (⌘Y) takes it off its day and gives it the One day priority; it stays among
  the candidates, after all the others
- Skip This One, for a task that repeats, passes over this occurrence (see
  [Repeating tasks](#repeating-tasks))
- Drop Task (⇧⌘⌫) gives it up: it leaves every list, without being completed

**Leftovers.** A task planned for a day that has passed, and not completed or
decided on, is not carried over by itself. It waits in a section at the top of
the plan, "Left over from earlier days", saying which day it was planned for,
until you decide on it. Nothing needs a review to have happened first: an
unreviewed day's leftovers are there the next morning, and the morning after.
The same chords decide on it, counting from the day shown: Add to Plan (⌘T)
plans it for that day, Remove from Plan (⌥⌘T) sends it back to the list (it is
a candidate again), and Defer to Tomorrow, Wait for…, Send to Someday and Drop
Task work as above. Another Day, in the context menu, plans it for one of the
next few days.

**Tasks with no schedule.** Tasks that come back with no schedule, such as "write a blog post", are plain tasks with no repeat rule. Log Done (the button of the Entries section, or in the context menu) is their tick: it ticks an entry for the day, "Done", with the time now (or the start and length of the task's open block that day, which it ticks too), and the task stays open. It is an ordinary task in every other way and stays in its project, and it is one of the candidates like any
other once it has a priority and an estimate: pull it into the day as any candidate (double click, the chevron,
the menu, or drag it onto the calendar). Logging it done takes it off the day, so it is a candidate again tomorrow, one
row, never a copy. (One that repeats is planned for its next occurrence instead: see Repeating tasks.) The day's review lists it as done that day.
Dropping it ends it, and so does Task finished on a task with a repeat rule. Tasks that were Multiple with no repeat before this change are such tasks now: the tick of their row completes them, and Log Done is what that tick used to do.

**Waiting for.** A red badge on its tab counts the tasks waiting, so you see there is something there. The toggle above the candidates lists the delegated tasks of the context, the longest wait
first, with who and since when. Click one and its card opens in the next column, as for any task; switching the toggle closes the card. On the follow-up day the task is a candidate
again and the entry says to follow up. The context menu of an entry has Stop
Waiting (the task goes back to the candidates, with no day), Done (ticks it off)
and Continue Now (plans it for today, so it is on today's calendar); each can be
undone, and undo puts the task back waiting for the same person. Planning a
waiting task any other way also takes it back.

A task that is waiting for someone carries a purple hourglass before its title in every other list too: the project columns, Prios, Tags, the day's tasks in the Calendar and the search results. Today's own lists, the candidates and Waiting for, have none, since they already say who has it.

## Calendar

The Calendar shows days, and what is on them, for the current context. Its first
column is a list of days, one row across the column each, from 60 days back
to a year ahead; it opens scrolled to today, which is in bold. Sundays have a
tinted row. A filled circle with a number on a row means that many tasks are
planned for the day; an orange diamond with a number means that many are due
on it; a purple hourglass with a number means that many tasks waiting for someone
have their follow-up on it. A day with none of these has no mark.
Completed and dropped tasks leave their days.

Click a day and the next column lists its tasks: the ones planned for it, in
the order of its plan, then the ones that are only due on it, then those only to follow up on it. Each says why
it is there, "Planned", "Due" or "Follow up with Sam". Click a task and its card
opens in the column after, as everywhere else. The plus button at the end of
that list adds a task planned for the day: its card opens in the next column
planned for that day, as in Today, and nothing is written until OK
(there is no button until a day is picked). Otherwise the calendar only shows:
rescheduling and deciding on tasks are done in Today and Review. ⇧⌘C
(Plan menu) opens it.

## Review

Review looks back on one day of the current context. It is Today's other face:
the Plan / Review toggle at the top of Today flips between the two, and the
day shown stays. It shows the day Today
shows: ◀ and ▶ (or ⌘[ and ⌘]) change it, and the Today button (greyed while the day shown is today) comes back. ⇧⌘N
opens it (Plan menu). The first column has the totals (minutes planned,
minutes logged, minutes unplanned) and **Done**, the tasks planned for the day
that were completed, and the open tasks with an entry ticked that day. The second column has **Not done**, the tasks still
planned for the day, and the box that closes the review.

**Ended blocks.** Above Done, the review lists the blocks of tasks on that day that are over and not ticked: all of them for a day gone by, and for today those that ended by now. Each has a tick box, on to begin with, the task (and the step it is for), the block's times and what ticking it does: **Done for now**, which ticks its entry with the block's day, start and length and keeps the task open (a task is completed with its own tick or Task finished, never by a block ending). For a task that repeats, each block confirmed finishes one occurrence. Nothing is completed when a block ends: closing the review (Review Day) ticks the blocks left ticked, one step to Undo. Untick a block to make it an exception: it is left as it is, its task is still planned for that day, and it carries over to Today's leftovers like any other task not done. The unticked state is kept until you tick the block again.

**Time.** Each task has a field for the minutes it took on that day, typed by
hand; an empty field clears it. Time can be logged for a done task and for
one not done, and for a day that is over. "Unplanned time" is the minutes of
the day spent on work that was not in the plan. Typing again replaces the
minutes of that day; nothing is added up behind your back, except by Stop Now. The minutes of the steps and occurrences ticked on a day (they take their block's length) count as logged for it: what you type is the day's total, so it can not be less than they hold, and the field shows the total.
The field shows the estimate greyed when no time is logged, and closing the
review logs that estimate for each done task that has an estimate and no time. Planned minutes
use the estimate, or the default estimate for a task without one (shown
"~5m").

**Estimate history.** Under a task that has an estimate and logged time, the
review says what it was estimated and what it took over all days ("Estimated
60m, took 90m (+30m)"). The task's card and the card of a project show the
same, for a project added up over its tasks and sub-projects. The minutes of ticked steps and occurrences count in it. It is only
shown: Luthor never changes an estimate for you.

**Deciding.** Each task not done gets a decision, with the task selected or
from its context menu, with the same chords as Today and counting from the
day reviewed: Defer to Tomorrow (⌘D), Another Day (a few days to pick from),
Remove from Plan (⌥⌘T, back to the list), Wait for… (⌘L), Send to Someday
(⌘Y) or Drop Task (⇧⌘⌫). A decided task leaves the day. Or complete it with
its circle, and it moves to Done. There is no carry-over rule per task: the
review decides.

**Closing the review.** Type a one-line note (long reflection belongs in your
notes app) and press Review Day. The day then shows "Reviewed" with its note,
and reviewing it again replaces the note. A day that is not reviewed is not
blocked in any way: its leftovers wait in Today.

A task shows in the review of the day it was planned for. A task completed
without having been planned for any day is in no review; log its time as
unplanned time instead. A task that was decided on has left the day it was
decided from, so the review of that day lists only what was done and what is
still undecided.

## Reviews

The Reviews view (the glasses icon, after Calendar) keeps projects from going
stale. Its first column lists the projects of the current context whose review is
due, the longest overdue first, each with the day the review fell due. A
project is due once its next review day is today or has passed, so a project
reviewed on a Monday is due again the Monday after. Only top-level projects
are listed: a sub-project is reviewed with the project it is in, and shows up
by itself only when you pick a next review day for it (Mark Reviewed drops
that day again). The first project is picked for you.

- The second column is the picked project's card (its next review day, in
  red when overdue; edited in place as anywhere else) with the buttons
  below it: **Mark Reviewed**, how often it is reviewed, and its status
- The third column lists all its tasks, those of its sub-projects too, as one
  flat list, which you can complete, give a priority,
  estimate or tags, open and edit, exactly as in the Projects view
- **Mark Reviewed** (⇧⌘R, Plan → Mark Project Reviewed) records today as the
  day it was reviewed and picks the next project. The project is due again an
  interval later
- Plan → Show Project Reviews opens the view

**How often.** Every project is reviewed weekly until you say otherwise.
Settings → Global → Project review sets the default (Off, Daily, Every 3
days, Weekly, Every 14 days, Every 30 days) for all projects. A project's own
interval overrides it: pick it in the review, or from Review in the project's
context menu in Projects. Choosing Default goes back to following the
default. Off leaves one project out of the review; with the default off, only
projects with an interval of their own are reviewed. Changing an interval
changes the next review day at once.

**Choosing the next review day.** A project card shows its next review day
and how often it is reviewed. To spread projects made together over the weeks,
pick a day under Next review on the card (and, if you
like, a different interval under Review). The project is left out of
the review until that day. Mark Reviewed drops the chosen day, and the next
review is an interval after the day reviewed. A project whose review is off
shows "Review off" and has no day to pick.

**Dropping.** Drop Project (the button, or the project's context menu) gives
up a project: it and its open tasks leave the lists and the review, and
nothing is deleted. Choosing a Completed Tasks window lists it with a cross
symbol, and Reopen brings it back with the tasks it took along.

A project that was never reviewed counts from the day it was created, so a
project older than a week is due the first time you look. A project created
before the app kept the day is due at once.

## Projects

Projects show in Miller columns. The first column lists the top-level projects;
the tasks that are in no project are in the Inbox. Click a project to open it: a column of its tasks and sub-projects
(the tasks first, so they sit near the header) appears to its right, and so on down the tree.

- The plus button at the end of a column adds to it. One press shows a box
  above the button, which cannot be typed in, and replaces the card in the next
  column with the card of the new item, in edit mode with the title focused.
  The box shows the title as you type it. The card has a choice of a task, a
  parallel project or a sequential project (the first column offers only the
  two projects, which are top-level there), and the fields of any card,
  including the Deadline row. A new
  task starts with the priority and the estimate of the project it is in, or
  if that has none, of the nearest project above it, up to the top-level one
  (a task in no project starts with neither); a top-level project starts with
  the ones set under Settings → Global → New projects (none to begin with), a
  sub-project with neither. Switching the kind on the card swaps these
  defaults, unless you have changed that field yourself. Nothing is written until OK (or
  Return in the title); Cancel, Escape, or clicking anywhere else drops the item
- Clicking the empty part of a column closes every column to its right: in the
  first column no project is open any more, in a later one its project is
  shown with no task picked
- Clicking in a column scrolls the columns so that it moves to the left edge,
  as in Finder, as far as the columns to its right leave room
- Nest a project by dragging it onto another, or onto a column to move it
  into that column's project. Drag it onto the + at the end of the
  first column, or use Move to Top Level in its context menu, to make it top-level again. A project cannot
  go inside itself or one of its own sub-projects. Drop a task on the first
  column to take it out of its project
- File a task by dragging it onto a project, or select it and press ⌥⌘1 to
  ⌥⌘9 for the first nine projects (Task → Move to Project)
- Complete a project from the toolbar or its context menu. Its sub-projects
  and their open tasks are completed with it, all the way down. The Completed
  toggle shows them again, and Reopen brings them back (see
  [Completing a task](#completing-a-task))
- Rename a project, switch it between parallel and sequential, or add notes
  in its card (see [Cards](#cards))

## Putting a project's items in order

The items in a project (tasks and sub-projects) are listed in the order you
give them. A sequential project hands out its first open item as the next
action, so its order is its meaning.

- **Move Up** and **Move Down** in the context menu of a task or a project
  move it one place in the project it is in. At either end, or for an item in
  no project, nothing happens. Each is one step for Undo (⌘Z)
- **The sliders button at the right end of a header** opens a small panel that stays open
  until you click anywhere else. A tick beside Done, Duration,
  Priority and When turns each column on or off. Each view (Projects, Prios, Today, Inbox, a tag...) keeps its own
  choice, also after a restart; all the columns of Projects share theirs (the
  reviews have fixed columns). When is off in Projects until you turn it on, and leaves *Due* out of the first cell once on.
  The candidates of Today have **Show done items** there too (see Done under Today). Under the ticks, **Completed Tasks** shows or hides
  completed and dropped items: All, Past day, Past 3 days, Past week or None. Only a
  completion made since this feature has a day to count from, so older ones and dropped
  items show under All only until you run **Settings → This Mac → Date Old Completions**
  once: it gives each such completion the day it was due, else planned for, else three days
  ago (run it again after Compact Log, which forgets the days). The dropdown is in the settings of the Inbox, Projects, Prios and the weekly review's task list only. Each of these views keeps its own choice, also after a restart.
  Below it, **Future Tasks** narrows a list to the tasks dated within All, 1 day, 1 week, 1 month or
  None from today. A task counts by the sooner of its due and planned dates; an overdue one
  stays, and a task with neither date is never hidden. Each view keeps its own choice, also
  after a restart.
- The **header** above a list (the Inbox, a tag, the top-level projects, the
  contents of a project, the one list of Prios, the candidates of Today
  and the tasks left over from earlier days with them, Done and Not done in the
  daily review, the projects due and the tasks of the one picked in the weekly
  review) has a cell above each column of the rows, set apart by dotted
  lines, and every column has a label. Click the triangle above the done
  circles to put the open items before the done ones (the triangle points
  down), and again for the other way round (up). Click the stopwatch (duration), *When*
  or *Prio* cell to sort the list by it, ascending (the arrow points down);
  click it again for descending (the arrow points up); the sorted column is in
  the accent colour, its arrow after the word, or for the stopwatch and *Prio*
  below it (down) or above it (up); a third click goes back
  to the list's own order. The first cell, over the titles, is a label that
  cycles: *Title*, then descending, then *Created* ascending and descending,
  then *Due* the same way, then back to the list's own order. Where the rows
  have a date column of their own, in Prios and Today, that column is *When*
  (the day the task is planned for, else its due date) and the first cell
  leaves *Due* out; a priority's list has no *Created* either. The candidates
  of Today rest on *Suggested*, the order the plan proposes (priority first,
  then how close the deadline is), which the first cell goes back to after
  its last stop. Items with no value come last, and items that compare equal
  keep their order. Prio runs A, B, C, no priority, someday. Each list keeps
  its own sort. Where a row shows minutes, the sort by duration uses those, so
  an unestimated task counts at the default estimate. A sort only changes how
  the list is shown: it is kept while the window is open, not saved, and does
  not change the order Move Up and Move Down work on

## Duplicating, deleting and growing an item

A task and a project are the same kind of item. A project is an item that
holds others, so it has everything a task has: priority, estimate, due date,
repeat and tags. Its priority and tags are its own and do not pass down to its
tasks. Only the tasks in it are planned: a project's due date ranks them as
if it were theirs (a hard deadline on "File taxes" ranks its tasks), and the
calendar marks the project itself. Its estimate is shown, not planned.

- **Duplicate** an item from its context menu, or select it and press ⇧⌘D
  (Task → Duplicate). The copy is a new open item in the same project with
  the same title, notes, priority, estimate, due date, tags and repeat, and
  for a project a copy of every task and sub-project in it that was not given
  up. The day it was planned for, a delegation and the time logged are not
  copied. The copy is selected when the list shows it. An item that repeats
  is copied with its rule, so the copy starts a series of its own
- **Add Tasks** (in the context menu of a task, in any view) makes the
  item a project, shows it and starts a new task in it, so the card of that
  task is ready to type in: no second press of the plus button. It
  keeps its title, notes, context, creation day and everything set on it, and if
  it was in a project, it is a sub-project there, in the same place. While you
  type the new task's title, its column keeps the width of the column before
  it; once saved, it is fitted to the title. Undo (⌘Z) makes it a task again
- **Turn into Task** (context menu of a project with nothing in it) makes
  the project a task again, in the same place, with everything set on it.
  If the columns were showing it, they show its parent and the task is
  selected. A project with an open task or sub-project in it has no such
  entry: complete, move or delete what is in it first
- **Delete Permanently…** (context menu of a task or a project, after a
  confirmation) removes it for good, whether it is open, dropped or
  completed. Deleting a project deletes its sub-projects and every task in
  them, completed ones too. Undo cannot bring it back; the choice to complete
  or drop is there for what you may want back. If the columns showed the deleted
  project, or went through it, they show its parent afterwards

## Repeating tasks

Routines (pay the rent, water the plants, the weekly report) are captured
once. In a task's card, switch Repeat on and pick how often:
every N days, weeks, months or years. A weekly repeat can also pick the days
of the week (Mon and Thu), and a repeat can count from the date of the occurrence before (the
default) or from the day the task is done. The task's context menu has a
Repeat submenu for the common cases, and Stop Repeating.

Repeat and the Deadline are independent: switching Repeat on never gives a
task a Deadline, finishing or skipping an occurrence never moves it, and clearing it never stops
the repeat. The next entries get the day their rule gives, counted from the date of the entry before.

A task with a repeat rule is one task that stays, however often it is done. It always holds its
**next occurrence** as an entry on its card: not ticked, with a date and no block. Setting the repeat makes that entry. Finishing an occurrence (the tick on a
candidate row, the tick of a block, or the tick of an entry) ticks the entry, with the time it was done or its block's
start and length, makes the next entry by the rule counted from the occurrence finished (from today when it was finished late),
and so puts the task on the date of the new next entry, whatever day it was planned for. The Deadline is left alone. Done from a candidate row it also ticks the task's first block on the day not ticked, which stays on
the calendar as done; its other blocks stay as they are. Occurrences belong to a time, not only to a
day, so several in one day are fine, each with its own entry. To do one more today, add a block: it takes the next
entry and moves its date to today; ticking it leaves one entry ticked today and the next one where the rule puts it.
Moving a block moves its entry's date. It stays open, in the same project, so every view
shows one row.

A task that repeats is always planned: the day it is planned for is the date of its next entry. Switching
Repeat on dates that entry by the day the task is planned for, or else by the rule after today, and finishing or skipping an occurrence
moves it to the next one. The Deadline is a separate date, for the day the task has to be done by: a repeat never gives a task one,
finishing or skipping an occurrence never moves it, and clearing it leaves the repeat as it was. Taking the planned date off, with Remove from Plan, takes the recurring date
off too: the next entry keeps no date and the repeat stays, so the task is a candidate by its rule again
until you date it. A task with no repeat is not planned by itself. Switching Repeat off makes the task ordinary again, with its entries and its Deadline as they were. A project
can repeat too, and is still copied: completing it makes the next project, holding fresh copies of its tasks,
which have no due dates. The completed one leaves the lists like any completed project, and shows again
(dimmed, beside the next one) under any Completed Tasks choice but None. The completed copies that tasks
left behind before they repeated in place stay in Completed.

- *Counted from the previous occurrence*: the next entry is dated the first one of the
  rule after the date of the occurrence before and after today, so a week of missed days
  does not pile up. Monthly keeps the day number, and the 31st falls on the
  last day of a shorter month
- *Counted from the day it is done*: the next entry is dated that day plus the
  interval. The weekdays do not apply
- Skip This One (Task menu, context menu, or in Today's decisions) is for
  "not this week": it moves the next entry on by the rule, plans the task for it and takes its blocks off the day, ticking nothing
- Stop Repeating clears the repeat; the task stays, with its entries and its Deadline
- Drop Task and Send to Someday end the repeat: giving a task up is
  explicit, and Skip is the way to pass over one occurrence
- Completing a project completes its open tasks without making new ones

## Priorities and estimates

Give a task a priority from its context menu (Priority) or, with the task
selected, from Task → Priority; an estimate the same way, from Estimate (5,
15, 30 or 60 minutes). None clears either. A task keeps its priority and estimate when filed into a project or
taken to another context.

Prios lists Critical, Important, Optional, One day and No priority. It
behaves like any Mac list. Click one to list its tasks. Shift-click to pick
the range up to it, or ⌘-click to add a priority to the picked ones or drop it.
The tasks of all the picked priorities are one list under one header, the
most urgent first and No priority last until you sort it; the header sorts
across all of them. Every list but the reviews shows, in this order, the done circle, estimate, priority, the day
it is planned for or else its due date (in a smaller font), and its title. At the bottom, a plus button for each
picked priority adds a task with that priority: the card opens in the next column
as it does in a project, and the task has no project, so no estimate, until
you set one. With none picked, there is nothing to list. You can complete a
task from the list like anywhere else.

A task given One day (someday) is kept out of next actions, wherever it is
filed, until you give it another priority. Planning it for a day (Add to Plan, Do,
a day picked on its card or the date of one of its entries) gives it no priority
and plans it, in one step to Undo; Today lists it last among the candidates.

## Tags

A tag is a label for where or how you do a task: `@home`, `@calls`, `@deep-work`. Tags belong
to a context, so the tags of Work and of Private are separate, even when they
have the same name, and taking a task to another context leaves its tags behind.

Put tags on a task in the Tags field of its card, just under the title and
after a tag icon: type names
separated by commas, with or without the `@`, in any case. A name the context
does not have yet creates the tag; a name you take out of the field takes
the tag off the task. The tag icon in front of the field adds a tag the context
already has (when the card is in edit mode). Tags show next to the task in lists and on its card. Tags in
the task's context menu (Tags) puts one on or takes it off in one click.

Tags is a view on the rail. Its first column lists the context's tags, each
with how many open tasks carry it; click one and the next column lists
those tasks, and a task opens its card. A completed task leaves the list and
the count, and brings its tags back when reopened. **Remove Tag** in a tag's
context menu deletes it and takes it off every task that carries it, completed
ones too. A tag nothing carries goes at once; for one that tasks carry it asks
first, saying how many. Undo (⌘Z) brings it back, unless a completed task
carried it. There is no way yet to rename a tag.

To narrow Today's candidates by tag, priority, project or deadline, see
Today.

## Editing several tasks at once

In the Inbox, a tag's list, the weekly review, the priorities lists and a
project's column, select more than one task the usual Mac way: Shift-click
for a range, Command-click to add or remove one. In a project's column the
tasks must be in the same column, that is, at the same level of nesting. The
card then edits all of them together and has every field a task's card has
except the title: project, tags, priority, estimate, deadline, repeat and notes.

A field shows its value only where every selected task has the same; where
they differ it is greyed. Setting any field, even a greyed one, sets it on
every selected task. Tags all of them carry have a button that takes the tag
off every task; tags only some carry are greyed and a click puts them on
all; the Add a tag field puts a new one on all. Notes the tasks share are
listed, and Add a note to every task adds a bullet to each; notes are never
replaced. **Drop** drops all of them
and **Delete…** deletes all of them for good, after asking.

Each change is one step for Undo (⌘Z), however many tasks it touched. A
delete cannot be undone, as for one task.

## Settings

Settings shows five families in its first column: Global, Contexts, Tips, Calendar and This Mac.

- **Global** sets the numbers every context falls back to: the default estimate
  for a task given no estimate (5 minutes), the priority and estimate a new
  top-level project starts with (New projects; none to begin with, and the
  tasks added to it start with the same), the Day section (the day
  start, 09:00 to begin with, where tasks without a time of their own start,
  and when the day changes), and how often
  projects are reviewed (weekly; see Reviews), and picks the default
  context. Under Appearance it picks the accent colour contexts have unless they
  choose their own (navy to start with)
- **Contexts** lists every context, each with a small square in its accent
  colour. Under Appearance a toggle gives the context its own accent colour, picked from eight squares: use
  one for Work and another for Private. A plus button right under the last context adds a context, asking for its name, and picks it for editing. A Delete Context… button below deletes the context picked (see above). Edit Context… in the context switcher
  opens Settings → Contexts on the context you are in

- **Tips** is the list of tips the header shows (see Tips below)
- **Calendar** has the **Import Calendar…** button, the same as File → Import
  Calendar…, **Furthest calendar import**: how many months ahead of today an
  import reaches, 6 to begin with, and the **Subscribed calendars**, each with a
  Refresh button (see Importing a calendar)

Today plans the day with these numbers.

## Tips

The header shows a tip, a line of text such as a motivational quote, to the
right of the view's title. One tip shows each day. The first time Luthor is
started or comes to the front on a day, it picks one at random from the tips
never shown; when all have been shown, it forgets the day of every tip but the
last one shown (so that one does not come back at once) and picks again. Click
the tip to hide it until tomorrow; it is hidden on every Mac that shares the
log. A new library has one tip, which says that tips exist and where to change
them. A Mac left open and unused all night picks the next tip when it is next
brought to the front.

Settings → Tips has a switch at the top that turns the tip in the header on
and off. Under it, **Import Tips…** reads a plain text file with one tip on each
line (blank lines are skipped) and adds them to the list, skipping any a tip
already has; with *Replace the tips there* ticked it removes the current tips
first (a file with no line changes nothing). Both sit above the list, so a long
list needs no scrolling to reach them. The field that adds a tip is the first
row of the list. Each tip is a field showing its whole text, wrapped: change it
in place (Return or leaving the field keeps it). The eye button beside it shows
the tip in the header for a look: nothing is recorded and the schedule does not
change, and a click on the tip puts the day's tip back. The trash button
removes it. Tips are kept in the log, so they are the same on every Mac. All
a tip keeps is its text and the day it was last shown.

## Where your data lives

Everything is one append-only event log. The first time you start the app it
asks where to keep it: **Dropbox** (the default, `~/Dropbox/backups/Luthor`,
created if missing) or the **Home Folder** (`~/.luthor/events.jsonl`, this
Mac only). Settings → This Mac changes the choice later; moving to Dropbox
copies the Home Folder's tasks in the first time. Back up by copying the
file or folder.

Luthor checks that the Dropbox folder lies inside a folder the Dropbox app
syncs. When it does not (a mistyped path, say), the setup and Settings show an
orange warning that the tasks stay on this Mac only; when it does, they name
the Dropbox folder. If the folder is moved or deleted while Luthor runs, the
same warning appears at the top of the window.

## Export and import as text

File → **Export to Text…** saves your contexts, tags, tasks and projects as one
YAML file (`format: 2`), readable in any editor: for every item its title,
notes, priority, estimate, kind, parent, day created, whether it is open,
completed or dropped, and its planned day, due date, repeat, delegation and
tags. It is a copy of what exists, not of how it came about: time logged,
daily and weekly reviews, the plan's manual order and settings are not in it.
File → **Import from Text…** adds the contexts, tags and items of such a file
that you do not have yet, with the same IDs, so importing the same file twice
changes nothing, and a file from another Mac merges. A file from a newer
version of the app (or an old one: see [Old files](developer-guide.md#old-files)), or one that is not an export, is refused and nothing is
changed. So is a file that is not safe to read: one over 32 MB, one that uses YAML anchors or aliases
(`&name`, `*name`; an export never has them), or one with a title or name over 1,000 characters or notes
over 100,000. The message says which.

## Importing a calendar

File → **Import Calendar…** reads an `.ics` file (Google Calendar, Outlook, Apple
Calendar and most others export one) into the context you are in, and Today draws
its events (see Today). Pick the file, then the first and last day to import. The
days offered are the ones the file holds, and never later than Settings → Calendar →
Furthest calendar import, 6 months from today unless you change it. Google
cannot export a single day, which is why the days are chosen here.

Times are put in this Mac's time zone. A zone name this Mac does not know is read
as your own time, and the sheet says how many events that happened to.

A repeating event becomes one event on each day it falls on, from a year back to
the furthest day allowed (a repeat that never ends stops there, so a later import
adds the days that have come into reach). Daily, weekly, monthly and yearly repeats
are read, with every N, a count or an end day, the days of the week (also "the
second Tuesday" or "the last Friday"), the days of the month and "the last weekday".
A day taken out of the series is left out, and an occurrence changed in the source
(moved or renamed) shows as changed, in place, rather than as a second event; one
cancelled there is not imported. The time of day keeps to the time zone the event
is written in, so a 09:00 meeting in Berlin stays at 09:00 Berlin time across the
change to summer time. A repeat Luthor does not read (every few hours, or by week
number or day of the year) is imported once, on its first day; the sheet says how
many there were. Extra dates a source adds to a repeat by hand (`RDATE`) are not
read.

The events are kept in the log, so they reach your other Macs and stay when the
file is gone. They are identified by the file's name (without `.ics`) and each
event's own ID: importing a file with the same name again updates changed
events and adds new ones, and writes nothing for the rest. If you rename the file,
Luthor sees a new calendar and imports every event again. Events that the file no
longer has in the days you chose are never removed by themselves: the sheet lists
them, ticked, and Remove takes the ticked ones off their days while Keep All
leaves them all. An event cancelled in the file is not imported.

### Subscribing to a calendar by its address

Google Calendar and Proton Calendar give each calendar a secret address (a link
ending in `.ics`) that anyone holding it can read. In Settings → Calendar, under
Add a calendar, give the calendar a **Name**, paste the **Secret address** (`https://`
or `webcal://`) and pick the **Context** its events go to, then press Add Calendar.
The calendar is listed under Subscribed calendars; **Refresh** fetches it and imports
it in one go, from today to the furthest day allowed, as the file import does. The
sheet that follows says how many events were added or updated and lists, ticked,
the events the calendar no longer has, to Remove or Keep All.

The address is kept in this Mac's Keychain and nowhere else: not in the log, not
in Dropbox, not in the list of calendars (which holds only names and contexts, on
this Mac), and it is never shown again or put in an error message. Remove (the
minus button) forgets the address; the events it brought stay on their days. To
change an address, remove the calendar and add it again.

The imported events are in the log, so your other Macs show them. A calendar is
identified by its name, like a file, so another Mac can refresh the same calendar
without adding twice if it adds it under the same name and address. Adding it there
is up to you: Luthor does not copy addresses between Macs. A Mac that lacks the
address cannot refresh, and says so.

**Refresh automatically.** Under each subscribed calendar is a **Refresh
automatically** switch, off to begin with, and the number of minutes between
refreshes beside it (60 to begin with, never fewer than 5). While it is on and
Luthor is open, the calendar is fetched and imported again once its minutes have
passed since it was last fetched, by the timer or by Refresh, the first time soon
after Luthor starts. It is the same import as pressing Refresh, so events that did
not change write nothing. A refresh never removes an event by itself: when the
calendar no longer has some, the calendar's row says "N event(s) are no longer in
this calendar" with a **Review…** button that opens the same list as a manual
refresh, to Remove or Keep All. Keep All leaves them on their days and clears the
note; a later refresh offers them again if the calendar still lacks them. A refresh
that fails (offline, an address that no longer works) shows nothing: it is written
to the diagnostics log and tried again after the next interval. The switch and the
minutes are kept on this Mac, like the address, so each Mac chooses for itself.

Matches are in the log too, so your other Macs show them.

### A damaged line in the log

If a crash or a power cut leaves half a line at the end of the log, or a line
in it is damaged some other way, the app still opens. It shows the readable
tasks and an orange bar saying how many lines were left out and where the
first one is. Nothing is deleted. **Repair Log** moves the damaged lines of
this Mac's own log into a `.rejected` file next to it and reloads. A damaged
line in another Mac's file is only reported; repair it on that Mac. Compact
Log refuses to run while a line is damaged. The next event always starts on a
fresh line, and every write is flushed to disk before the app carries on.

### Events the app ignored

Some events in a readable log change nothing, for instance an edit of a task
that was dropped or deleted, or tagging with a tag that is gone. The app sets
them aside and keeps them in the log. Settings → This Mac → **Ignored events**
lists how many there were for each reason; it is not shown when there are none.

An edit that reaches a task after it was completed still applies: a rename, a
note, a priority, an estimate, a tag or a due date. Planning or delegating a
completed task is set aside, and so is any edit to a dropped task.

### Backups, privacy and the diagnostics log

The log holds all your tasks, so Luthor keeps it, and every copy of it, private:
folders it makes are readable by you only (`0700`) and so are the files in them
(`0600`): the log, `.rejected` files, backups, the YAML copy, and the
`compaction-…` files. Each time the app starts, it also tightens what an older
version left readable by others.

Luthor backs up the log by itself. When you open the app and this Mac's last
automatic backup is a day old, it copies the log files into
`backups/auto-<date>@<mac>` next to the log. It keeps the newest 14 of this Mac's
backups and removes older ones; backups made by other Macs in the same shared
folder are left for those Macs to prune. To restore, quit Luthor and copy the
files of a backup folder over the log files.

What goes wrong is written to `~/.luthor/diagnostics.log` (on this Mac only,
never in the shared folder): a backup that failed, a compaction that stopped or
finished, a log that could not be read, damaged lines and where they are. A line
is a time and a message, never the text of a task. When the file passes half a
megabyte it is set aside as `diagnostics.log.1`, so two files at most are kept.

### Developer mode

Developer → **Developer Mode** (a menu in the menu bar, with a tick while it is on)
makes the diagnostics log verbose, for finding out why something happened. Turned
off it records what goes wrong, as above. Turned on it also writes lines marked
`debug:` in the same file: the app's version, build, Mac and log when it starts,
each command written (the type of event, its event ID, its Lamport counter and the
first eight characters of the ID of the task it is about), how long each reload took,
every step of a compaction (the events and files read, each check that the rebuilt log
holds the same library and the same plan and review, the backup, the swap and the
time taken), and why no backup was made. A check that fails names the first items that differ by the start of
their ID and the fields that differ, with what they were and are now, but never their
text. A line is never given the text of a task, a note or a calendar event.

Developer mode belongs to this Mac, is not kept in the log or synced, and switches
itself off 24 hours after it was turned on. While it is on the diagnostics log may
grow to 2 MB (half a megabyte otherwise) before it is set aside as
`diagnostics.log.1`.

The Developer menu also has:

- **Find Task by ID…** takes the first eight characters of an ID as the log writes
  it, or a whole ID, and shows that task or project in its context with it
  picked, including a completed or dropped one. It says so when nothing matches, or
  when several items start with what you typed.
- **Copy ID of Selected Item** copies the whole ID of the task selected, or of the
  project shown.
- **Reveal Diagnostics Log** shows `diagnostics.log` in the Finder.

### Compacting the log

The log only grows, because it keeps every change. Settings → This Mac →
**Compact Log…** rebuilds it: it copies the old log files and a YAML copy of
your tasks into a `backups/compact-<date>` folder next to the log, writes a
new log with one short run of events for each task and project, checks that it
holds the same library, and swaps it in. Tasks, projects, settings and the
weekly project reviews stay, and so do the plan of your days, the time you
logged and the days you reviewed. Only the history of how each change came
about is dropped. Compact Log refuses, and changes nothing, if the log holds
events written by a newer version of Luthor (update Luthor first; the message
names the file, line and event type) or if a log file changed while it worked.
Lines of the seven retired event types (see the event reference) are not such
events: they are left out of the new log, and the backup keeps them. Luthor keeps the newest five of these backups
and removes older ones. In a shared folder the other Macs' log files are not deleted but renamed to
`events-<mac>.jsonl.compacted-<date>`, so changes a Mac wrote after the checks are never lost.

With Dropbox the Macs do not have to be together. Compact Log first asks the
others, through small `compaction-…` files in the shared folder, to stop
writing. Settings shows "Waiting for …" until each Mac that Luthor is open on
has answered and its last changes have reached Dropbox; open Luthor there to
let it answer. Then **Compact Now** rebuilds the log and every Mac writes
again. If a Mac stays away you can **Cancel**, or **Compact Anyway**: the new
log then outranks anything older, but changes that Mac made offline may be
partly overridden when it comes back.

A request that is not finished within ten minutes (the app was quit, or a Mac
never came back), or whose time cannot be read, is given up on its own, so it cannot hold the Macs back for
good. While another Mac's request is open, Settings shows **Cancel Their
Compaction…**, which ends it at once.

If the new log does not check out, Luthor changes nothing, says what differed
(for example which task and which field), and cancels the request so every Mac
writes again.

### Connected devices

With Dropbox, Settings → This Mac → **Connected devices** lists each Mac that has a log
file in the shared folder: its name, how many events and files it has, and when it last
wrote. Your own Mac is marked. Use it to get rid of a Mac you no longer use, so its log
stops being read and kept.

**Disconnect…** on a row asks the other Macs to stop writing (the same request as Compact
Log, which names the Mac to disconnect), then rebuilds the log without waiting for that
Mac. Its tasks stay, since the rebuild folds everything in; its file is set aside as
`events-<mac>.jsonl.compacted-<date>`; the backup in `backups/compact-<date>` keeps
everything. A Mac that wrote in the last 30 days (or whose last write cannot be told) is
disconnected only after you type its name, as it is probably still in use.

If that Mac is open and in use it says "<Mac> is disconnecting this Mac" and has **Stay
Connected**, which ends the request and changes nothing. Your Mac then offers **Disconnect
Anyway**, which goes ahead without asking again. A Mac that does not answer cannot say no.
If two Macs disconnect each other at the same moment, one request wins (every Mac reads the
same one) and only that Mac's target is disconnected. This Mac cannot disconnect itself.

A disconnected Mac that opens Luthor writes nothing and says so. Its choices:

- **Rejoin**: its files count again; what it wrote while apart is merged in, and the newer
  rebuilt log wins where they overlap. Nothing is lost.
- **Start Fresh**: its own files are set aside as `.retired-<date>` (not deleted), and it
  starts as a new device the next time Luthor opens.
- **Use Home Folder**: leave the shared folder and keep the tasks on this Mac only.

The shared folder keeps a small `retired-<mac>.json` for each disconnected Mac. **Forget**
removes it from the list, and the Mac is read and may write again if its files are still
there.

## Starting fast

After many changes Luthor keeps a private copy of the state it worked out in `~/.luthor/state-snapshot.json`, on
this Mac only, so the next start reads just what was written since instead of the whole log. Nothing to do: it
is a cache. If it is damaged, out of date or from another log, Luthor ignores it and reads the log, and you can
delete it.

## The same tasks on several Macs

Choose Dropbox on every Mac. Each Mac writes only its own file in the folder,
`events-<device>.jsonl` (named after the Mac's host name and a short random ID
the app makes on first start, so Macs with the same host name stay apart; the
name is kept, so renaming the Mac later does not start a second file; once it
reaches 1 MiB it is sealed as `events-<device>+000001.jsonl` and a fresh one is begun,
so a Mac's history is its open file and its numbered segments), and
reads all of them, so a task captured on one Mac shows on
the other within a few seconds of Dropbox delivering it. Two Macs changing
things while apart both keep their changes: when the files meet, every Mac
shows the same result. If two Macs change the same thing, the later change
(by the events' order, not the clock) wins.

Luthor does not talk to Dropbox itself: the Dropbox app brings the files. Wait for it to finish
before you quit a Mac, or the other Mac sees your latest changes only when that Mac is on again.
Nothing is lost either way.

To name a Mac yourself, run `defaults write com.gotofritz.luthor LUTHOR_DEVICE_ID desk` and restart
the app. Give each Mac a different name.
