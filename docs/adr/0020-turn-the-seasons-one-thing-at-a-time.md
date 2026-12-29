# Turn the seasons one thing at a time

Status: accepted

The meadow shows four seasons, and the owner made one rule binding: a season never arrives as one sheet, because real trees do not all turn on the same day. Each change of season is a turn of 21 days in which every tree, ridge and patch of ground has its own start and takes about 5 days, with snow the one exception, laying within the middle 7 days of the turn into winter after snowfall has begun and melting at the ordinary pace. A fade of the whole picture between two season images was rejected, although it is the cheapest to draw and is what the approved prototype did, because it is exactly the snap the owner ruled out.

## Consequences

The rule lives in one set of pure functions that the calendar, the year replay and a picked season all use, so a picked season plays the same staggered turn over 8 seconds and no path can skip it. Tests hold a half-turned frame to be a mix of things in the old season and things in the new one, which an even fade fails.
