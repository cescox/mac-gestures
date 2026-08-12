# Trackpad Gestures

A macOS utility that turns deliberate taps on a trackpad into actions — tap three fingers, run the thing you mapped to it.

**Status: in design. No product code yet.**

## The hard problem

A tap is made of *some* of the contacts on the pad. A palm resting on the glass, a thumb parked at the edge, a finger that was already down — deciding which contacts the user meant as one deliberate act is the whole difficulty, and it is why this is not a weekend project.

The failure that matters is a **false fire**: doing something the user did not ask for. A missed tap costs a retap. A false fire costs trust.
