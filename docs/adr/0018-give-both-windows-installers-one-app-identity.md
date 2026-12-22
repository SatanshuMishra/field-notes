# Give both Windows installers one app identity

Status: accepted

Every release carries two Windows installers, one for x64 PCs and one for ARM PCs. Both share the same app identity and folder, so the ARM installer replaces an x64 installation in place, keeps its journal, and ARM PCs move over through the normal update. The app asks Windows for the PC's own processor instead of its own build, because an x64 build running under emulation on an ARM PC sees an x64 machine.

## Considered options

- A separate identity for the ARM version: rejected because people would end up with two copies of the app and two journals.
- One installer that carries both builds: rejected because it doubles every download for a small group of PCs.
- Keep the x64 version on ARM PCs and only offer the ARM one by hand: rejected because nobody would find it.

## Consequences

The identity can never differ between the two installers again without leaving old installations behind. A release waits for both builds.
