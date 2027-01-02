# forage

CSS selectors for programs that have a [nest](https://github.com/jowharshamshiri/nest) tree, such as [hatch](https://github.com/jowharshamshiri/hatch) makes of HTML: find the elements that a selector matches, ask whether one matches,
weigh selectors against each other, take them apart, and write them back.

```rattle
use forage::{Finder, Selectors};
use nest::node::{Dom, NodeId};

/// The links in the first column of tables.
fn links(dom: &Dom, document: NodeId) -> Option<Vec<NodeId>> {
    let selectors = Selectors::parse("td:first-child a[href], th:first-child a[href]").ok()?;
    Finder::new(&selectors, dom).all(document).ok()
}
```

The tree is nest's, so your program needs both: `rack add forage nest`.

- **It stays quick on hard input.** Whatever the selector and the tree, a search takes time that grows with the one times the other, `:has()`, `:nth-child(… of …)` and long chains included. [How](#time-and-memory), and what is not covered.
- **Proved:** every function ends, does not panic, stays in bounds and only allocates, whatever it is given. **Only tested:** that it matches what the standard says. See [What is proved](#what-is-proved).

## Interface

```rattle
pub struct Selectors;                        // Clone, Display: a list such as `a:hover, .b > c`
impl Selectors {
    pub fn parse(text: &str) -> Result<Selectors, SelectorError>;
    pub fn parse_with(text: &str, namespaces: &Namespaces) -> Result<Selectors, SelectorError>;
    pub fn from_css(css: &snip::Css, start: usize, end: usize, namespaces: &Namespaces) -> Result<Selectors, SelectorError>;
    pub fn len(&self) -> usize;
    pub fn get(&self, index: usize) -> Option<Selector<'_>>;
    pub fn iter(&self) -> Iter<'_>;          // Iterator of Selector
    pub fn has_forgiven(&self) -> bool;
}

pub struct Finder<'a>;
impl<'a> Finder<'a> {
    pub fn new(selectors: &'a Selectors, dom: &'a Dom) -> Finder<'a>;
    pub fn with_state(self, state: &'a State) -> Finder<'a>;
    pub fn with_scope(self, scope: NodeId) -> Finder<'a>;
    pub fn with_host(self, host: NodeId) -> Finder<'a>;
    pub fn with_max_steps(self, steps: u64) -> Finder<'a>;
    pub fn all(&mut self, root: NodeId) -> Result<Vec<NodeId>, FindError>;
    pub fn first(&mut self, root: NodeId) -> Result<Option<NodeId>, FindError>;
    pub fn closest(&mut self, element: NodeId) -> Result<Option<NodeId>, FindError>;
    pub fn matches(&mut self, element: NodeId) -> Result<bool, FindError>;
    pub fn matches_one(&mut self, selector: usize, element: NodeId) -> Result<bool, FindError>;
    pub fn matches_part(&mut self, part: Part<'_>, element: NodeId) -> Result<bool, FindError>;
    pub fn steps(&self) -> u64;
}

pub struct Namespaces;                       // Clone
impl Namespaces {
    pub fn new() -> Namespaces;
    pub fn with_default(self, url: &str) -> Namespaces;
    pub fn with(self, prefix: &str, url: &str) -> Namespaces;
}

pub struct State;                            // Clone, PartialEq
impl State {
    pub fn new() -> State;
    pub fn with_hover(self, element: NodeId) -> State;                    // and with_active, with_target
    pub fn with_focus(self, element: NodeId, is_shown: bool) -> State;
    pub fn set_checked(&mut self, element: NodeId, is_checked: bool);
    pub fn set_value_rtl(&mut self, element: NodeId, is_rtl: bool);
    pub fn with_custom_states(self, states: Rc<CustomStates>) -> State;   // CustomStates: BTreeMap<NodeId, BTreeSet<DomString>>
    pub fn has_custom_state(&self, element: NodeId, name: &[u16]) -> bool;
    pub fn hover(&self) -> Option<NodeId>;                                // and active, focus, target
    pub fn is_focus_shown(&self) -> bool;
    pub fn checked(&self, element: NodeId) -> Option<bool>;               // and value_rtl
    pub fn has_same_controls(&self, other: &State) -> bool;
}

pub struct Selector<'s>;                     // Copy. specificity(), pseudo_element(), compounds()
pub struct Compound<'s>;                     // Copy. combinator(), parts()
pub struct Part<'s>;                         // Copy. kind()
pub enum PartKind<'s> { Type(&'s str), Universal, Id(&'s str), Class(&'s str), Attribute { .. }, PseudoClass(..), Dir(..), Heading(..), State(&'s str), Nth { .. }, Selectors { .. }, PseudoElement(..) }
pub struct List<'s>;                         // Copy. selectors(): those in an argument
pub struct Specificity;                      // Copy, Ord. ids(), classes(), types()

pub struct SelectorError;                    // Copy, Display, std::error::Error. kind(), at(): a byte of the text
pub enum FindError { Tree(Exception), TooMuchWork }   // Copy, Display, std::error::Error

pub fn is_disabled(dom: &Dom, element: NodeId) -> Result<bool, Exception>;
pub fn is_rtl(dom: &Dom, state: &State, element: NodeId) -> Result<bool, Exception>;

pub const MAX_NESTING: usize = 32;
pub const MAX_STEPS: u64 = 268_435_456;
```

`:host()` is a `Selectors` of the kind `ListKind::Host`, whose list is its one compound. `::slotted()` is no part: its argument is the last compound of the selector, whose `combinator()` is
`Combinator::Slotted`, and the compound before it is the slot's.

## Selectors

| Kind | Which |
|---|---|
| Names | `a`, `*`, `ns\|a`, `\|a`, `*\|a`, `#a`, `.a` |
| Attributes | `[a]`, `[a=b]`, `[a~=b]`, `[a\|=b]`, `[a^=b]`, `[a$=b]`, `[a*=b]`, with `i` or `s` |
| Combinators | white space, `>`, `+`, `~` |
| Logic | `:is()`, `:where()`, `:not()`, `:has()` |
| Place | `:root`, `:empty`, `:first-child`, `:last-child`, `:only-child`, `:nth-child()` and `:nth-last-child()` with `of`, and the five for types |
| HTML | `:link`, `:any-link`, `:visited`, `:enabled`, `:disabled`, `:checked`, `:dir()`, `:heading`, `:heading()` |
| What you say | `:hover`, `:active`, `:focus`, `:focus-visible`, `:focus-within`, `:target`, `:scope` |
| Custom elements | `:defined`, `:state()` |
| Shadow trees | `:host`, `:host()`, `::slotted()` |
| Pseudo-elements | `::before`, `::after`, `::file-selector-button`, `:before`, `:after` |

**Everything else is an error,** `:lang()`, `&`, `||`, `:required`, `:host-context()` and `::part()` among them.

- **Mistakes.** One in a list refuses it all, but `:is()` and `:where()` leave the bad selector out and go on with the rest. It keeps its text for writing, and `has_forgiven` tells that there is one, or an `:is()` with nothing in it. CSS's
  `@supports selector()` holds if `len() == 1 && !has_forgiven()`.
- **`:host()` and `::slotted()`** take one compound, and so do `:is()`, `:where()` and `:not()` within them: `:host(:not(a b))` is an error, and `:host(:is(a b, c))` leaves `a b` out. `:has()` and `:nth-child(… of …)` take
  there what they take elsewhere. Only a pseudo-element may follow `::slotted()`.
- **Case.** In an HTML document the names of HTML elements and of their attributes have none, nor have the values of 46 attributes that HTML lists, such as `type`. In a document in quirks mode ids and classes have none. All else has.
- **Namespaces.** `Namespaces` says what prefixes stand for, as `@namespace` does. A default one holds for names without a prefix, and for compounds without a name: `.a` is then `*.a`. The standard leaves out the last compound within
  `:is()`, `:where()` and `:not()`, unless that has a name or a `*`.
- **`:empty`** allows white space, as Level 4 has it. Browsers still follow Level 3 there.
- **`:visited`** is valid and matches nothing, and each link is a `:link`: what a user has visited is not to be told.
- **From a style sheet:** `from_css` reads the tokens of a [snip](https://github.com/jowharshamshiri/snip) text between two numbers, such as `rule.prelude().indices()`. If the text has no such part, or a bracket is opened in it and closed
  behind it, the error is `BadRange`. Places in errors are bytes from the start of that text.
- **Taking apart:** `compounds` and `parts` go down to simple selectors, for programs that sort rules by what they ask for. One that was left out has no compounds. That a default namespace holds for a compound without a name is not among its parts: with one, `.a` matches
  an element of another namespace part by part, and not as a whole. Ask `matches_one` for the answer.
- **Specificity** compares as numbers do. `:is()`, `:not()` and `:has()` weigh as the heaviest in them, and `:where()` nothing.

## Finding

**`with_state`** says what the tree does not: which element has the pointer, is pressed, has the focus or is the document's target, which controls were checked or not by a user, and whether the value that a control has now reads from right to left. Without it no
element has the pointer or the focus, and attributes tell the rest.

**`with_host`** makes the selectors those of a shadow tree: of a style sheet in the shadow root of that element. A search stays in the tree that it is given, so it needs no host to find
something below a shadow root. With the host:

- `:host` is the host, and `:host(.a)` is it if it has the class. In its own shadow tree it has no other features: `div` and `.a` do not match it there, nor does `:not(.b)`. A
  `:not()` says something of it if one of its selectors could match a host, as in `:not(:host(.a))`, and not in `:not(:host.a)`. With a default namespace, `:host` and `:host()` match it alone and nothing beside them.
  What is in the `()` is asked of it as an element of its own tree: `:host(:has(p))` looks for a `p` among its own descendants. It is above the topmost elements, so `:host > p` finds those.
- `::slotted(.a)` is asked of the elements that the tree's slots are assigned, directly or through the slots of other trees: what stands before it speaks of the slot. So `matches_one` on a child of the host tells
  whether a rule of its shadow tree is for it.

Without it no element is a `:host` or `::slotted()`. The pointer and the focus go along the flat tree, as the standard says: `:hover` holds for the slot around an element too, and `:focus` for a host that has the focus
within. `:defined` is what nest says of the element, `:enabled` and `:disabled` are about form-associated custom elements too, which nest names, and `:state()` what you said by `with_custom_states`, which shares your sets and copies none.

What `:scope` is, unless `with_scope` says it for all calls:

| Function | `:scope` | Answers |
|---|---|---|
| `all`, `first` | The root given. For a document, its root element | Elements below that root, in tree order. What the selector says of other elements may be outside it: `html p` finds a `p` below any `div` |
| `matches`, `closest` | The element given | Of the element; of it and its ancestors, the nearest |
| `matches_one`, `matches_part` | The document's root element | Of one selector by its number; of one simple selector |

- **A fragment** as the scope is no element: `:scope > a` finds the topmost ones in it, and nothing else matches the fragment, not even `*` or `:not(a)`.
- **An element without a document** is not `:root`. `all` and `first` below it have it as `:scope` all the same.
- **Pseudo-elements:** `a::before` matches no element, so only `matches_one` and `matches_part` say something of it: whether the element is an `a`.
- **`matches_one`** answers no for a number that is too large. **`matches_part`** takes a part of any list, and gives the same answer whatever list the `Finder` is for.

| `FindError` | When |
|---|---|
| `Tree(Stale)` | The number names no node of the tree. A number of another `Dom` is not noticed, as in nest |
| `Tree(InvalidState)` | The node is no element. `all` and `first` take any node; below a text there is nothing |
| `TooMuchWork` | The calls of this `Finder` took more steps than it may, all together. Every later call says so too, and `all` gives no part of an answer |

**`SelectorErrorKind`** tells what is wrong with a selector: `Empty`, `Unexpected`, `UnknownPseudoClass`, `UnknownPseudoElement`, `MisplacedPseudoElement`, `UndeclaredPrefix`, `BadAttribute`, `BadArgument`, `NestedHas`, `TooDeep`, `BadRange`, `TooLong`. It is the first in the text.

**`is_disabled` and `is_rtl`** are `:disabled` and `:dir(rtl)` without a selector.

## Writing

`to_string` writes selectors as CSSOM says: `a>B:Hover` becomes `a > B:hover`. Read with the same `Namespaces` it is the same again. In one place it says more than CSSOM: within `:is()`, `:where()` and `:not()` a `*` is kept where a default namespace makes it count.

## Time and memory

A step is about one look at one element, by one simple selector or one combinator, or 16 characters of a name, an address or a value compared, 4 where `*=` looks for a part. It took 2 to 50 ns on one ordinary machine that had other work too.

- **All calls of one `Finder` together** take steps as the size of the tree times that of its selectors, comments, attributes and text included, and at most some 32 more for each selector in each question about an element. `closest` asks about up to 256. So keep one as long as the tree stays as it is; it borrows the tree, so it cannot outlive a change.
- **But for selectors with `:scope`** and without `with_scope`: there `matches` and `closest` mean something else for each element, and so the bound is for each call. It is so for `all` and `first` with another root, too.
- **Not covered: a new `Finder` for each question.** A style sheet asks each rule of each element. If that is done with a `Finder` for each, `li:nth-child(odd)` counts all of a list's items for each item, and `ul:last-child li` goes over the comments behind the list for each. `is_disabled` and `is_rtl` begin anew each time too, and look at up to 256 ancestors, the
  children of a `fieldset` and the text below a `dir=auto`. For many elements, ask a `Finder` with `:disabled` or `:dir(rtl)`.
- **Not covered: `matches_part`** for a part with selectors as its argument, such as `:has()` or `:nth-child(… of …)`. Each call takes steps as the whole tree times the selector that the part is in, and keeps nothing: asked of every element, that is a square. Any other
  part looks at the element, and as far beside, above or into it as the part says, anew each time. For many elements, read the part as a selector of its own and ask a `Finder` with that.
- **`:enabled` and `:disabled` on an `option` or `optgroup`** look at its ancestors up to the `select`, at most 256, for each one anew.
- **One question** about one element asks its last compound first, which refuses most. Then it walks from the element: to the siblings before it if there is a `+` or `~`, and to its ancestors, as far as a compound is still waited for. It never comes back to try another way, since it
  follows all of them at once. So it takes at most the elements that it walks over times the compounds that it waits for: a step for each node passed over, elements or not, and for each simple selector tried on an element, or more where that has text to compare or looks at other nodes itself. `li + li` looks at one sibling, however many there are.
  `:has()`, `of S`, and an `:is()`, `:where()` or `:not()` with combinators or lists in it need more: the ancestors with their siblings, or for `:has()` what it can reach.
- **The limit** is `MAX_STEPS` for each `Finder`, some seconds of work, or what `with_max_steps` says. `steps` tells how many it took.

100,000 elements, the best of three, for the slowest of three shapes of tree:

| Selector | Time |
|---|---|
| `.x`; `* > *`; `q * * * * * * * *` | 13 ms; 12 ms; 32 ms |
| `:nth-child(odd)`; `:nth-child(2n of .x)` | 21 ms; 37 ms |
| `:has(q)`; `:not(:has(q)) :not(:has(~ q))` | 36 ms; 23 ms |
| `:is(:is(:is(:is(* *) *) *) *) *`; `:not(:not(:not(q *) *) *)` | 39 ms; 57 ms |

- **Reading and writing** take time as the text is long: 10,000 compounds 2 ms.
- **Memory:** a `Finder` that has looked at a whole tree keeps about 100 bytes for each node and one bit for each selector that `matches_one` was asked about. While it works on a selector, each list within that takes a bit for each node too. A selector that is kept has no room to spare: `p` takes about 520 bytes, `.item > a:hover` 1,180, and a long one 144 for each simple one. `conformance/run.sh` measures it: by how much the memory of a process grows as it reads 100,000 of them, and one of 1,000,000 classes.
- **`MAX_NESTING`:** 32 lists of selectors in each other. One more is an error, which `:is()` forgives. nest's own limit on depth is 256.

## What is proved

`rack build` checks these claims, with Rattle toolchain 0.33.440.

- **Total:** every function, the `Display` of errors and of selectors among them, ends, does not panic and stays in bounds, whatever it is given, and does nothing beside its result but allocate. Allocation can still fail when memory runs out. Nothing in forage calls itself.

**Only tested:**

- **That what matches is what the standard says.** `conformance/` runs these files of [web-platform-tests](https://github.com/web-platform-tests/wpt) at `6b199f22`:

  | Files | Run | Left out or changed |
  |---|---|---|
  | `dom/nodes/selectors.js` with its page: 34 bad selectors, and 198 of 207 good ones, below a document, an element in it, one alone and a fragment, as HTML and as XHTML | 1,556 cases | 9 rows with names that forage refuses: `:lang`, `::first-line`, `::first-letter`. For 2 the standard has moved: `:empty` allows white space. The page's tree is made of its XHTML twin |
  | 20 of `css/selectors/parsing` | 335 | 13 lines with `::part()` or `:lang()`. The file on `::part()` is not here |
  | 4 of `css/selectors` that list what is found: `has-basic`, `has-relative-argument`, `has-argument-with-explicit-scope`, `is-where-basic` | 81 | The other pages need styles or a script |

- The same against a second matcher in the tests, which tries everything as the standard words it: 4,800 random selectors on 800 random trees, and 4,000 with all four combinators on 500 trees of equal siblings.
- That what is written reads back the same, and that time grows as said above.

`tools/mutants.sh` breaks forage in 220 places, one at a time, and a test fails for each.

Rattle is experimental research software: a proof is checked by that toolchain, under the assumptions that the toolchain's proof report
states. A program built with proofs off has only the tests.

## Standard

[Selectors Level 4](https://drafts.csswg.org/selectors-4/), the editor's draft in [csswg-drafts](https://github.com/w3c/csswg-drafts) at `fbcb8f4a4c3f7dbd37fece6253854d61ec59d34a`; for what HTML says of its elements the HTML Standard, and for writing CSSOM. Where it differs:

- The limits, and the names that it refuses.
- What `:is()`, `:where()` and `:not()` take within `:host()` and `::slotted()`, as said above and as browsers do.
- An item that `:is()` forgave is written as it was, as browsers do; the standard drops it.

## What it does not do

- **The cascade:** sorting rules by origin, layer and order, and finding the rules that may match an element. It has what that needs.
- **Telling what a change of the tree changes** for selectors.
- **Making a selector safe to run on someone else's page.** `:has()` and attribute selectors can tell much about it.

## Licence

Apache-2.0. The can has nothing else in it. In the repository, `conformance/wpt` is under the 3-Clause BSD License, which is beside it.
