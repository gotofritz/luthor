# Design

## Context

`LibraryViewModel.scheduleFromEntry` writes the block and the plan changes under the grid, which keeps whatever scroll it
had. The grid scrolls only by itself (`DayGrid.focus`: on today the time now, on another day the day start), when it
appears and when `planDate` changes.

## Goals / Non-Goals

**Goals:** after the click, the new block is in the middle of the grid, on its day.

**Non-Goals:** revealing blocks made any other way (drawing, Add Another Block, the candidates); switching from another
view to Today; animating.

## Decisions

- **The view model asks, the grid scrolls.** `scheduleFromEntry`, once it has written, sets the day shown to the block's day
  (`showDay`) and records a reveal request: the minute at the middle of the block and a counter, so that two clicks on the
  same block ask twice. The request is screen state held by the view model (in `DayModel`, with the day shown): it is never an event and nothing of it is written to the log or kept between launches. Scrolling stays in the app, as the grid's zoom does. The request is what the tests check.
- **The grid's own focus gives way to a request.** `focus` runs when the day changes and would put the grid at the day start
  or the time now just after the request; it scrolls to the request instead, and the request is taken (cleared) once used.
  An invisible anchor at the middle minute, like the one at the time now, is what `scrollTo` brings to the centre.
- **Nothing is asked when nothing is written.** The request is made only when the entry gained a block.

## Risks / Trade-offs

- The anchor is laid out with the grid, which on a day change has just changed its first hour; the scroll is done after
  that layout, as the existing focus is, and checked by running the app.
