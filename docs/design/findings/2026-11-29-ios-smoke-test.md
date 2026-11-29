# iOS smoke test hangs

Issue [#12](https://github.com/schtibal/paperless-satchel/issues/12), pull request
[#13](https://github.com/schtibal/paperless-satchel/pull/13). GitHub's macOS runners.

- Three of the first six runs hung until the 30-minute job limit, after the Xcode build.
- With verbose output, a hang stopped at "Waiting for VM Service port". A race in how
  Flutter reads the simulator's log would explain it. **The cause is not confirmed.**
- A limit of 8 minutes for each attempt, and one retry on an erased and restarted
  simulator, works around it. Three runs in a row then passed, one of them after
  recovering from a real hang.
- One run took 14 minutes, while the Android build took about 2 and a half. The iOS jobs
  were paused for that reason
  ([#16](https://github.com/schtibal/paperless-satchel/issues/16)).

The check had been made required after a single pass. A check should pass several times
first.

## Not tested

Starting the paused jobs by hand from the Actions page. A physical device.
