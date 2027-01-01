# Working on forage

| Folder | Holds |
|---|---|
| `rack.toml.wstemplate` | The can's name, toolchain, description and needs. Each commit writes `rack.toml` from it, with the commit's version: change this file, not `rack.toml` |
| `rack.toml` | The can's manifest. `rack lock` writes `MODULE.bazel` and `BUILD.bazel` from it |
| `src/`, `specs/`, `proofs/` | The can's source, what its contracts say, and their proofs |
| `conformance/` | Cases of web-platform-tests, pinned by hash, and the program that runs them and times hard searches |
| `limits/` | A crate that proves that it only allocates, and calls every public function of forage |
| `tools/` | `bazel.sh`, which builds those two from this repository, and `mutants.sh`, which breaks the can in many places and checks that the test named for each fails |

`rack lock` also fetches the cans that forage needs, which `tools/bazel.sh` takes from `rack.lock`: run it first.

You need rack, the project tool of RattleRack, and its toolchain 0.33.440. Before a change is done:

```sh
rack lock && rack test        # every proof, and the tests
conformance/run.sh            # the standard's cases
(cd limits && ../tools/bazel.sh build //:limits)   # callers can prove their limits
tools/mutants.sh /tmp/forage-mutants               # the tests find defects
```

The can holds the first three rows, `README.md` and `LICENSE`: `rack can list` shows what is in it.

If you change what a function does, change the defect in `tools/mutants.sh` that breaks it. If you add a public function, call it in `limits/src/lib.rt`: the can's own
proofs pass even if its callers cannot prove what they do. The first example of `README.md` is in `src/tests.rt`: change both.
