# Conformance

`run.sh` runs forage on the cases of these files and fails if one gives another result, or if there are not as many as there should be. Then it times forage on three shapes of tree
and 42 selectors that make work grow, at 10,000 and 100,000 elements, and on long selectors, and fails if the steps are more than so many for each element and simple selector, or if reading, and finding with long selectors, takes much more than ten times as long for ten times as much. It needs an installed Rattle
toolchain 0.33.440.

| Files | Cases | From |
|---|---|---|
| `wpt/selectors.js`, `wpt/ParentNode-querySelector-All-content.xht` | 34 and 1,522 | [web-platform-tests](https://github.com/web-platform-tests/wpt) at `6b199f22bf686136202e5c769181b37d5eff4fea`, `dom/nodes/` |
| `wpt/parsing/` | 335 | The same, `css/selectors/parsing/` |
| `wpt/matching/` | 81 | The same, `css/selectors/` |

- **Left out:** 9 rows with names that forage does not know, which it is checked to refuse, and 13 lines with such names. The third table of `selectors.js` is for `find()`, which no page runs.
- **Changed:** for two rows with `:empty` a paragraph with white space is expected too, as Selectors Level 4 has it.
- **The trees** are read by a small reader of markup in `src/tree.rt`. The page is read twice, with the names of HTML and with those of XHTML.

`SHA256SUMS` pins each file. They are under the 3-Clause BSD License, `wpt/LICENSE.md`. None of this folder is part of the can.
