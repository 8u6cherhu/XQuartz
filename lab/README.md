# XQuartzLab · Rootless latency preview

Experimental community build for Apple silicon on macOS 26 or later. Install the official XQuartz 2.8.7 first to provide /opt/X11. This package contains a separate server and a foreground launcher. It is ad-hoc signed and has no Apple notarization. macOS may block downloaded builds.

Run from the extracted directory in Terminal.

```bash
./launch /opt/X11/bin/xdpyinfo
./launch ssh -XC user@host
XQUARTZ_REDISPLAY_MS=10 ./launch ssh -XC user@host
```

Run remote X11 apps within that SSH session. Exiting the foreground command stops this test server. Use one Lab instance at a time. The launcher defaults to 24-bit color. Set XQL_DEPTH=8 for legacy indexed visuals. The server uses a distinct display, authentication cookie and preferences domain.

The launcher selects a 4 ms first deadline after idle and a 10 ms repeating deadline. A value of 10 selects the stock scheduling policy for comparison. XQUARTZ_BATCH_DAMAGE=1 also merges adjacent equal-width dirty bands within a locked window. This is opt-in. Test single clicks and sustained scrolling separately. Report the app, display depth, network latency, median and tail latency, and any stale drawing or flicker.

The archive includes the source patch, build identifiers and upstream licensing notices. To rebuild, initialize the two submodules listed in the workflow, apply the patch inside the X server submodule, then run bash lab/build.sh. Delete the extracted folder to remove the lab binaries.
