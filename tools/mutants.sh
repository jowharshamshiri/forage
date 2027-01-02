#!/bin/bash
# Copyright 2026 The forage contributors
# SPDX-License-Identifier: Apache-2.0

# Shows that forage's tests find defects: breaks one thing in each of many copies of the can, and checks that the test named for it fails.
# The copies are packages of one build, which runs JOBS actions at a time (default 4).
#
#   tools/mutants.sh WORK [NAME...]
#
# WORK, which must not exist, gets the copies and the logs. NAMEs run only those defects. The tests run with proofs off, since no contract
# says what a selector matches.

set -euo pipefail
# Bytes and not characters: bash finds text in a large file many times faster so.
export LC_ALL=C
root=$(dirname "$(dirname "$(realpath "$0")")")
[ $# -ge 1 ] || { echo "usage: $0 WORK [NAME...]" >&2; exit 2; }
[ ! -e "$1" ] || { echo "error: $1 exists" >&2; exit 1; }
mkdir -p "$1"
work=$(realpath "$1")
shift
only=" $* "
names=()
finders=()

# copy NAME: a package with the can's code, whose proofs are off.
copy() {
  mkdir "$work/$1"
  cp -r "$root/src" "$root/specs" "$root/proofs" "$work/$1/"
  sed -E 's/^(rattle_library|rattle_test)\($/&\n    proved = False,/' "$root/BUILD.bazel" > "$work/$1/BUILD.bazel"
}

# mutant NAME TEST FILE OLD NEW: OLD must be in FILE exactly once.
mutant() {
  local name=$1 test=$2 file=$3 old=$4 new=$5 source none
  source=$(cat "$root/src/$file"; echo .)
  source=${source%.}
  none=${source//"$old"/}
  [ "$none" != "$source" ] || { echo "error: $name: $file has no such text" >&2; exit 1; }
  [ ${#none} = $((${#source} - ${#old})) ] || { echo "error: $name: $file has that text more than once" >&2; exit 1; }
  grep -F "fn $test()" "$root/src/tests.rt" > /dev/null || { echo "error: $name: there is no test $test" >&2; exit 1; }
  [ "$only" = "  " ] || [[ $only == *" $name "* ]] || return 0
  names+=("$name")
  finders+=("$test")
  copy "$name"
  printf '%s' "${source/"$old"/"$new"}" > "$work/$name/src/$file"
}

cp "$root/MODULE.bazel" "$work/"
copy unbroken

mutant word-escapes selectors_are_written_as_cssom_says parse.rt 'Word { text: String::from(token.value().as_ref()) }' 'Word { text: token.text().to_string() }'
mutant two-combinators what_is_no_selector_is_refused_with_its_place parse.rt 'if is_waiting || (self.out.compounds.len() == first && !is_relative) {' 'if self.out.compounds.len() == first && !is_relative {'
mutant first-combinator what_is_no_selector_is_refused_with_its_place parse.rt 'if is_waiting || (self.out.compounds.len() == first && !is_relative) {' 'if is_waiting {'
mutant relative-combinator has_looks_down_and_ahead parse.rt '(self.out.compounds.len() == first && !is_relative)' '(self.out.compounds.len() == first)'
mutant last-combinator what_is_no_selector_is_refused_with_its_place parse.rt 'if is_waiting || self.out.compounds.len() == first {' 'if self.out.compounds.len() == first {'
mutant combinator-again combinators_and_logic_match parse.rt '                combinator = Combinator::Descendant;
                is_waiting' '                is_waiting'
mutant after-element-combinator what_is_no_selector_is_refused_with_its_place parse.rt '                if is_closed || is_slotted {
                    return' '                if is_slotted {
                    return'
mutant after-element what_is_no_selector_is_refused_with_its_place parse.rt '            if is_closed {
                return Err(error_at(SelectorErrorKind::MisplacedPseudoElement, token));
            }
            if let Some(argument) = slotted' '            if let Some(argument) = slotted'
mutant element-inside what_is_no_selector_is_refused_with_its_place parse.rt '        };
        if job.role != Role::Whole {' '        };
        if false {'
mutant type-later what_is_no_selector_is_refused_with_its_place parse.rt 'if begins && (is_name_at(tokens, at) || token.is_delim('"'"'|'"'"')) {' 'if is_name_at(tokens, at) || token.is_delim('"'"'|'"'"') {'
mutant hash-no-id what_is_no_selector_is_refused_with_its_place parse.rt 'Kind::Hash if token.is_id() =>' 'Kind::Hash =>'
mutant empty-prefix selectors_are_written_as_cssom_says parse.rt 'Ok(Some((Space::Of(Known::none()), Shown::Empty, one)))' 'Ok(Some((Space::Any, Shown::Any, one)))'
mutant prefix-last names_are_of_their_namespaces namespaces.rt '        self.prefixes.insert(prefix.to_string(), known);' '        if self.find(prefix).is_none() {
            self.prefixes.insert(prefix.to_string(), known);
        }'
mutant prefix-default names_are_of_their_namespaces parse.rt '(Space::Of(namespace), Some(default)) => namespace.number == default.number,' '(Space::Of(_), Some(_)) => false,'
mutant default-name names_are_of_their_namespaces parse.rt '                    Some(namespace) => Space::Of(namespace.clone()),
                    None => Space::Any,' '                    Some(_) => Space::Any,
                    None => Space::Any,'
mutant default-compound names_are_of_their_namespaces parse.rt 'compound.default = Some(namespace.clone());' 'compound.default = None;'
mutant default-in-is names_are_of_their_namespaces parse.rt 'matches!(role, Role::Of(ListKind::Is | ListKind::Where | ListKind::Not))' 'false'
mutant default-in-not names_are_of_their_namespaces parse.rt 'matches!(role, Role::Of(ListKind::Is | ListKind::Where | ListKind::Not))' 'matches!(role, Role::Of(ListKind::Is | ListKind::Where))'
mutant default-in-has names_are_of_their_namespaces parse.rt 'matches!(role, Role::Of(ListKind::Is | ListKind::Where | ListKind::Not))' 'matches!(role, Role::Of(_))'
mutant default-in-of names_are_of_their_namespaces parse.rt 'matches!(role, Role::Of(ListKind::Is | ListKind::Where | ListKind::Not))' '!matches!(role, Role::Whole | Role::Of(ListKind::Has))'
mutant default-any-compound names_are_of_their_namespaces parse.rt 'is_of_any_namespace(role) && index == end - 1' 'is_of_any_namespace(role)'
mutant default-star names_are_of_their_namespaces parse.rt '                        part.is_implied = false;' '                        part.is_implied = true;'
mutant attribute-joined what_is_no_selector_is_refused_with_its_place parse.rt 'if !is_delim_at(tokens, equals, '"'"'='"'"') || !is_joined(equals) {' 'if !is_delim_at(tokens, equals, '"'"'='"'"') {'
mutant attribute-prefix-joined what_is_no_selector_is_refused_with_its_place parse.rt '{ is_joined(1) } else { is_joined(1) && is_joined(2) }' '{ true } else { true }'
mutant attribute-more what_is_no_selector_is_refused_with_its_place parse.rt 'if tokens.len() > place.saturating_add(2) {' 'if false {'
mutant attribute-flag case_counts_as_the_document_says parse.rt 'Some(flag) if flag.is_ident("s") => Some(false),' 'Some(flag) if flag.is_ident("s") => None,'
mutant legacy-element selectors_are_written_as_cssom_says parse.rt 'Kind::Ident if name.is_ident("before") => (PseudoElement::Before, two),' 'Kind::Ident if name.is_ident("befores") => (PseudoElement::Before, two),'
mutant nested-has what_is_no_selector_is_refused_with_its_place parse.rt 'if kind == ListKind::Has && job.is_in_has {' 'if false {'
mutant nested-has-deep what_is_no_selector_is_refused_with_its_place parse.rt 'let is_in_has = job.is_in_has || role' 'let is_in_has = role'
mutant any-value mistakes_are_forgiven_where_the_standard_says parse.rt 'if is_forgiving(Role::Of(kind)) && !is_any_value(argument) {' 'if false {'
mutant any-value-loose mistakes_are_forgiven_where_the_standard_says parse.rt 'matches!(token.kind(), Kind::Semicolon | Kind::Whitespace) || token.is_delim('"'"'!'"'"')' 'matches!(token.kind(), Kind::Whitespace)'
mutant of-space what_is_no_selector_is_refused_with_its_place parse.rt '                if !is_after_space {' '                if false {'
mutant of-type-of what_is_no_selector_is_refused_with_its_place parse.rt 'if kind == NthKind::OfType || kind == NthKind::LastOfType {' 'if false {'
mutant too-deep lists_can_be_in_each_other_to_a_limit parse.rt 'if job.depth >= MAX_NESTING {' 'if job.depth > MAX_NESTING {'
mutant first-error what_is_no_selector_is_refused_with_its_place parse.rt 'if y.at() < x.at() { Some(y) } else { Some(x) }' 'Some(x)'
mutant carry-not mistakes_are_forgiven_where_the_standard_says parse.rt 'if wrong.is_some() && !is_forgiving(list.role) {' 'if false {'
mutant carry-forgiven mistakes_are_forgiven_where_the_standard_says parse.rt 'if wrong.is_some() && !is_forgiving(list.role) {' 'if wrong.is_some() {'
mutant forgive-not what_is_no_selector_is_refused_with_its_place parse.rt '    matches!(role, Role::Of(ListKind::Is | ListKind::Where))
' '    matches!(role, Role::Of(ListKind::Is | ListKind::Where | ListKind::Not))
'
mutant forgiven-empty mistakes_are_forgiven_where_the_standard_says parse.rt '            self.out.has_forgiven = true;
        } else {' '        } else {'
mutant forgiven-flag mistakes_are_forgiven_where_the_standard_says parse.rt '                    self.out.has_forgiven = true;
                    let text' '                    let text'
mutant forgiven-text what_the_end_left_open_is_written_closed parse.rt 'String::from(item.closed_text().as_ref())' 'item.text().to_string()'
mutant heading-comma what_is_no_selector_is_refused_with_its_place parse.rt 'if tokens.len() != 1 || token.kind() != Kind::Number || !number.is_integer() {' 'if token.kind() != Kind::Number || !number.is_integer() {'
mutant heading-float what_is_no_selector_is_refused_with_its_place parse.rt 'if tokens.len() != 1 || token.kind() != Kind::Number || !number.is_integer() {' 'if tokens.len() != 1 || token.kind() != Kind::Number {'
mutant reach-later has_looks_down_and_ahead parse.rt 'later = later || is_has;' 'later = false;'
mutant reach-below has_looks_down_and_ahead parse.rt 'Combinator::Child => depth = depth.saturating_add(1),' 'Combinator::Child => {}'
mutant reach-all has_looks_down_and_ahead parse.rt 'data.needs.all = data.needs.all || !is_here;' 'data.needs.all = false;'
mutant reach-siblings random_selectors_match_what_the_standard_says parse.rt 'complex.needs.siblings = complex.needs.siblings || siblings;' ''
mutant reach-nth places_among_siblings_match parse.rt ' || matches!(list.role, Role::Nth { .. });' ';'
mutant lists-order random_selectors_match_what_the_standard_says parse.rt 'for &list in complex.lists.iter().rev() {' 'for &list in complex.lists.iter() {'
mutant weight-where selectors_are_weighed parse.rt 'Simple::List { kind: ListKind::Where, .. } => Specificity::ZERO,' 'Simple::List { kind: ListKind::Where, list } => of_list(*list),'
mutant weight-star selectors_are_weighed parse.rt 'if part.name.is_some() { 1 } else { 0 }' '1'
mutant weight-nth selectors_are_weighed parse.rt 'Some(list) => Specificity::new(0, 1, 0).plus(of_list(*list)),' 'Some(list) => of_list(*list),'
mutant weight-heaviest selectors_are_weighed selector.rt 'if self.is_less(other) { other } else { self }' 'if other.ids > 0 { other } else { self }'
mutant weight-forgiven selectors_are_weighed parse.rt '                if error.is_some() {
                    wrong = first_of(wrong, error);
                    continue;
                }' '                if error.is_some() {
                    wrong = first_of(wrong, error);
                }'
mutant write-implied selectors_are_written_as_cssom_says write.rt 'if part.is_implied && !is_alone {' 'if false {'
mutant write-alone selectors_are_written_as_cssom_says write.rt 'if part.is_implied && !is_alone {' 'if part.is_implied {'
mutant write-relative selectors_are_written_as_cssom_says write.rt '            if !is_first && !is_slotted {
                out.push('"'"' '"'"');
            }
            // Only' '            out.push('"'"' '"'"');
            // Only'
mutant write-case selectors_are_written_as_cssom_says write.rt 'Some(false) => out.push_str(" s"),' 'Some(false) => {}'
mutant write-nth-minus selectors_are_written_as_cssom_says write.rt '    if a == -1 {
        out.push('"'"'-'"'"');
    } else if a != 1 {' '    if a != 1 {'
mutant write-nth-zero selectors_are_written_as_cssom_says write.rt '    if b != 0 {' '    if true {'
mutant write-escape selectors_are_written_as_cssom_says write.rt '            out.push('"'"'.'"'"');
            out.push_str(escape_ident(name.text.as_str()).as_str());' '            out.push('"'"'.'"'"');
            out.push_str(name.text.as_str());'
mutant lower-name case_counts_as_the_document_says facts.rt 'if element.namespace.is_html() && is_html_document(dom, id)? {' 'if is_html_document(dom, id)? {'
mutant lower-name-xml case_counts_as_the_document_says facts.rt 'if element.namespace.is_html() && is_html_document(dom, id)? {' 'if element.namespace.is_html() {'
mutant lower-attribute case_counts_as_the_document_says facts.rt 'let has_name = if is_html { is_lower_of(' 'let has_name = if false { is_lower_of('
mutant quirks case_counts_as_the_document_says facts.rt 'Kind::Document(document) => Ok(document.mode == Mode::Quirks),' 'Kind::Document(_) => Ok(false),'
mutant value-case case_counts_as_the_document_says facts.rt 'None => is_html && found.namespace.is_none() && has_any_case(found.local.as_slice()),' 'None => false,'
mutant dash-only names_ids_classes_and_attributes_match facts.rt 'Some(end) => end == value.len() || value.get(end) == Some(&0x2D),' 'Some(_) => true,'
mutant prefix-empty names_ids_classes_and_attributes_match facts.rt 'AttributeTest::Prefix => !part.is_empty() &&' 'AttributeTest::Prefix =>'
mutant suffix-empty names_ids_classes_and_attributes_match facts.rt 'AttributeTest::Suffix => !part.is_empty() &&' 'AttributeTest::Suffix =>'
mutant substring-empty names_ids_classes_and_attributes_match facts.rt 'AttributeTest::Substring => !part.is_empty() &&' 'AttributeTest::Substring =>'
mutant substring-end names_ids_classes_and_attributes_match text.rt '        if length == part.len() {
            return true;
        }
    }
    part.is_empty()' '        if length == part.len().saturating_add(1) {
            return true;
        }
    }
    part.is_empty()'
mutant nth-negative places_among_siblings_match facts.rt 'left == 0 && n >= 0' 'left == 0'
mutant nth-zero places_among_siblings_match facts.rt '        return rest == 0;' '        return true;'
mutant spot-text places_among_siblings_match facts.rt '            spots.push(ALONE);
            types.push(usize::MAX);' '            count = count.saturating_add(1);
            spots.push(ALONE);
            types.push(usize::MAX);'
mutant spot-type-space places_among_siblings_match facts.rt 'Namespace::Svg => (3, &[]),' 'Namespace::Svg => (2, &[]),'
mutant spot-type-address types_of_siblings_are_told_apart_without_a_copy_of_their_names facts.rt 'Namespace::Other(url) => (8, url.as_slice()),' 'Namespace::Other(_) => (8, &[]),'
mutant spot-type-copied types_of_siblings_are_told_apart_without_a_copy_of_their_names facts.rt 'type Type<'\''a> = (u8, &'\''a [u16], &'\''a [u16]);

pub(crate) fn type_of(element: &Element) -> Type<'\''_> {
    let (number, address): (u8, &[u16]) = match &element.namespace {
        Namespace::None => (1, &[]),
        Namespace::Html => (2, &[]),
        Namespace::Svg => (3, &[]),
        Namespace::MathMl => (4, &[]),
        Namespace::XLink => (5, &[]),
        Namespace::Xml => (6, &[]),
        Namespace::Xmlns => (7, &[]),
        Namespace::Other(url) => (8, url.as_slice()),
    };
    (number, address, element.local.as_slice())' 'type Type<'\''a> = (u8, &'\''a [u16], Vec<u16>);

pub(crate) fn type_of(element: &Element) -> Type<'\''_> {
    let (number, address): (u8, &[u16]) = match &element.namespace {
        Namespace::None => (1, &[]),
        Namespace::Html => (2, &[]),
        Namespace::Svg => (3, &[]),
        Namespace::MathMl => (4, &[]),
        Namespace::XLink => (5, &[]),
        Namespace::Xml => (6, &[]),
        Namespace::Xmlns => (7, &[]),
        Namespace::Other(url) => (8, url.as_slice()),
    };
    (number, address, element.local.clone())'
mutant count-type types_of_siblings_are_told_apart_without_a_copy_of_their_names facts.rt '        meter.spend(units_steps(key.1.len().saturating_add(key.2.len())))?;
' ''
mutant spot-last places_among_siblings_match facts.rt 'spot.last = count.saturating_sub(spot.first).saturating_add(1);' 'spot.last = count.saturating_sub(spot.first);'
mutant empty-space what_is_empty_has_no_text_and_no_elements facts.rt '                    if !name::is_ascii_whitespace(unit) {
                        return Ok(false);' '                    if unit != 0 {
                        return Ok(false);'
mutant path-ancestors what_only_the_program_knows_is_in_the_state facts.rt 'Ok(is_on_path(&mut facts.focus, dom, state.focus(), id))' 'Ok(state.focus() == Some(id))'
mutant focus-shown what_only_the_program_knows_is_in_the_state facts.rt 'state.is_focus_shown() && has_focus(' 'has_focus('
mutant legend controls_match_as_html_says facts.rt '                    && first_legend(facts, meter, dom, parent)? != Some(element);' ';'
mutant legend-any controls_match_as_html_says facts.rt '            found = Some(child);
            break;' '            found = Some(child);'
mutant group controls_match_as_html_says facts.rt '            if has_disabled(facts, meter, dom, above)? {
                return Ok(true);
            }
            may_have' '            may_have'
mutant select controls_match_as_html_says facts.rt 'return Ok(has_disabled(facts, meter, dom, above)? || is_barred(facts, meter, dom, above)?);' 'return Ok(false);'
mutant box controls_match_as_html_says facts.rt 'is_word(kind, b"checkbox") || is_word(kind, b"radio")' 'is_word(kind, b"checkbox")'
mutant said-checked controls_match_as_html_says facts.rt '        if let Some(said) = state.checked(id) {' '        if let Some(said) = state.value_rtl(id) {'
mutant link-href controls_match_as_html_says facts.rt 'Ok((element.is_html(b"a") || element.is_html(b"area")) && attribute(element, meter, b"href")?.is_some())' 'Ok(element.is_html(b"a") || element.is_html(b"area"))'
mutant dir-foo directions_match_as_html_says facts.rt '                is_right_to_left(facts, meter, sight, id)
            } else {
                Ok(false)' '                is_right_to_left(facts, meter, sight, id)
            } else {
                Ok(true)'
mutant dir-bdi directions_match_as_html_says facts.rt '                if element.is_html(b"bdi") {' '                if false {'
mutant dir-bdi-text directions_match_as_html_says facts.rt '                    || inner.is_html(b"bdi")
' ''
mutant dir-own directions_match_as_html_says facts.rt '                    || direction(meter, inner)?.is_some();' ';'
mutant dir-tel directions_match_as_html_says facts.rt '                            is_rtl = false;' '                            is_rtl = true;'
mutant dir-said directions_match_as_html_says facts.rt '            if let Some(said) = state.value_rtl(id) {
                return Ok(said);
            }' ''
mutant dir-box directions_match_as_html_says facts.rt '        if is_word(kind, other) {
            return Ok(false);' '        if is_word(kind, other) {
            return Ok(true);'
mutant dir-pair directions_match_as_html_says facts.rt '.wrapping_mul(0x400)' '.wrapping_mul(0x200)'
mutant dir-half half_a_surrogate_pair_is_left_to_right facts.rt '            Some(_) => return Ok(Some(false)),
            None => unit' '            Some(_) => unit as u32,
            None => unit'
mutant offset-reset headings_match_with_their_offsets facts.rt '                offset = 0;' ''
mutant offset-most headings_match_with_their_offsets facts.rt '.min(9) as i64' '.min(99) as i64'
mutant offset-minus headings_match_with_their_offsets facts.rt 'if is_minus && value != Some(0) { None } else { value }' 'value'
mutant child-as-descendant random_selectors_match_what_the_standard_says region.rt 'Combinator::Child => column.has(entry.parent),' 'Combinator::Child | Combinator::Slotted => column.has(entry.parent) || out.has(entry.parent),'
mutant descendant-as-child random_selectors_match_what_the_standard_says region.rt 'Combinator::Descendant => column.has(entry.parent) || out.has(entry.parent),' 'Combinator::Descendant => column.has(entry.parent),'
mutant subsequent-as-next siblings_far_apart_are_found region.rt 'Combinator::SubsequentSibling => column.has(entry.previous) || out.has(entry.previous),' 'Combinator::SubsequentSibling => column.has(entry.previous),'
mutant has-child-deep has_looks_down_and_ahead region.rt 'Combinator::Child => (entry.parent, false),' 'Combinator::Child | Combinator::Slotted => (entry.parent, true),'
mutant has-deep-child has_looks_down_and_ahead region.rt 'Combinator::Descendant => (entry.parent, true),' 'Combinator::Descendant => (entry.parent, false),'
mutant has-next-all has_looks_down_and_ahead region.rt 'Combinator::NextSibling => (entry.previous, false),' 'Combinator::NextSibling => (entry.previous, true),'
mutant previous-top a_fragment_as_the_scope_is_no_element region.rt '            None => self.last_top = at,' '            None => previous = NONE,'
mutant near-depth has_looks_down_and_ahead region.rt '            open.push((child, parent, depth - 1));' '            open.push((child, parent, 0));'
mutant near-behind places_among_siblings_match find.rt '                    if is_behind {' '                    if false {'
mutant near-later has_looks_down_and_ahead find.rt 'if id == element && needs.later {' 'if false {'
mutant nth-last-count places_among_siblings_match find.rt '    if kind == NthKind::LastChild {' '    if false {'
mutant nth-of-all places_among_siblings_match find.rt '        let mut count = counts.get(entry.previous).copied().unwrap_or(0);
        if column.has(at) {
            count' '        let mut count = counts.get(entry.previous).copied().unwrap_or(0);
        if column.has(at) || count > 0 {
            count'
mutant not combinators_and_logic_match find.rt '                    if !any.has(at) {' '                    if any.has(at) {'
mutant notes-scope notes_do_not_outlive_their_scope find.rt 'if self.selectors.has_scope && self.noted_scope != scope {' 'if false {'
mutant notes-scope-noted notes_do_not_outlive_their_scope find.rt '        self.noted_scope = scope;
' ''
mutant notes-has-scope notes_do_not_outlive_their_scope parse.rt '                        self.out.has_scope = true;' ''
mutant notes-one random_selectors_match_what_the_standard_says find.rt '                        if !is_own {
                            return' '                        if true {
                            return'
mutant notes-any random_selectors_match_what_the_standard_says find.rt '                any.join(&found);' ''
mutant notes-never work_grows_with_the_tree_and_no_more find.rt 'if spent <= nodes {' 'if true {'
mutant notes-spent work_grows_with_the_tree_and_no_more find.rt '                    self.notes().spent.insert(selector, spent.saturating_add(steps));' ''
mutant scope-matches scope_is_what_each_function_says find.rt '        let scope = self.scope_or(Scope::Element(element))?;
        self.is_any(element, scope)' '        let scope = self.scope_or(Scope::Root)?;
        self.is_any(element, scope)'
mutant scope-closest scope_is_what_each_function_says find.rt '        let scope = self.scope_or(Scope::Element(element))?;
        let mut at' '        let scope = self.scope_or(Scope::Root)?;
        let mut at'
mutant scope-one scope_is_what_each_function_says find.rt '        let scope = self.scope_or(Scope::Root)?;
        self.meter.spend(1)?;
        self.dom.element(element)?;
        if selector' '        let scope = self.scope_or(Scope::Element(element))?;
        self.meter.spend(1)?;
        self.dom.element(element)?;
        if selector'
mutant scope-document scope_is_what_each_function_says find.rt 'Kind::Document(_) => Scope::Root,' 'Kind::Document(_) => Scope::Virtual(node),'
mutant scope-said scope_is_what_each_function_says find.rt 'Some(node) => self.scope_of(node),' 'Some(_) => Ok(other),'
mutant scope-virtual a_fragment_as_the_scope_is_no_element find.rt 'Some(root) if scope == Scope::Virtual(root) => region.add_virtual(root),' 'Some(root) if false => region.add_virtual(root),'
mutant scope-virtual-whole a_fragment_as_the_scope_is_no_element find.rt 'let above = if scope == Scope::Virtual(root) {' 'let above = if false {'
mutant scope-featureless a_fragment_as_the_scope_is_no_element find.rt '            _ => return Ok(false),
        }
    }
    Ok(is_named)' '            _ => {}
        }
    }
    Ok(is_named)'
mutant scope-has-alone a_fragment_as_the_scope_is_no_element find.rt '            _ => return Ok(false),
        }
    }
    Ok(is_named)' '            _ => return Ok(false),
        }
    }
    Ok(true)'
mutant pseudo-element pseudo_elements_match_only_one_by_one find.rt 'if !has_pseudo_element && self.ask(' 'if self.ask('
mutant one-too-large pseudo_elements_match_only_one_by_one find.rt '            return Ok(false);
        }
        self.note_scope(scope);
        self.ask(selector, element, scope, true)' '            return Ok(true);
        }
        self.note_scope(scope);
        self.ask(selector, element, scope, true)'
mutant part-own a_part_of_other_selectors_has_its_own_answer find.rt 'let verdicts = self.verdicts(part.selectors, lists, &region, scope)?;' 'let verdicts = self.verdicts(self.selectors, lists, &region, scope)?;'
mutant default-asked names_are_of_their_namespaces find.rt 'Some(namespace) => facts::is_namespace(&mut self.meter, namespace, &self.dom.element(element)?.namespace),' 'Some(_) => Ok(true),'
mutant default-column names_are_of_their_namespaces find.rt 'is_match = facts::is_namespace(meter, namespace, &sight.dom.element(entry.id)?.namespace)?;' 'is_match = namespace.number > 0;'
mutant limit-once too_much_work_ends_a_finder facts.rt 'if self.spent > self.limit { Err(FindError::TooMuchWork) } else { Ok(()) }' 'if self.spent > self.limit { self.spent = 0; Err(FindError::TooMuchWork) } else { Ok(()) }'
mutant not-element numbers_of_no_element_are_errors find.rt '    fn is_any(&mut self, element: NodeId, scope: Scope) -> Result<bool, FindError> {
        self.meter.spend(1)?;
        self.dom.element(element)?;' '    fn is_any(&mut self, element: NodeId, scope: Scope) -> Result<bool, FindError> {
        self.meter.spend(1)?;
        if self.dom.element(element).is_err() {
            return Ok(false);
        }'
mutant state-value what_only_the_program_knows_is_in_the_state state.rt 'self.target == other.target && is_equal(&self.checked, &other.checked) && is_equal(&self.rtl_values, &other.rtl_values)' 'self.target == other.target && is_equal(&self.checked, &other.checked)'
mutant view-of a_selector_can_be_taken_apart selector.rt 'Some(index) => Some(List { selectors: self.selectors, index: *index }),' 'Some(_) => None,'
mutant view-forgiven a_selector_can_be_taken_apart parse.rt '                        data.end = data.start;' ''
mutant from-css-end tokens_of_a_sheet_are_read_where_they_are parse.rt 'let values = css.between(start, end);' 'let values = css.between(start, css.len());'
mutant from-css-order tokens_of_a_sheet_are_read_where_they_are parse.rt 'if start > end || end > css.len() {' 'if end > css.len() {'
mutant from-css-past tokens_of_a_sheet_are_read_where_they_are parse.rt 'if start > end || end > css.len() {' 'if start > end {'
mutant from-css-bracket tokens_of_a_sheet_are_read_where_they_are parse.rt 'if token.whole().indices().1 > end {' 'if false {'
mutant count-items all_work_is_counted_and_no_more find.rt '        for place in list.start..list.end {
            meter.spend(1)?;' '        for place in list.start..list.end {'
mutant count-lists all_work_is_counted_and_no_more find.rt '        meter.spend((region.len() / 8).saturating_add(1))?;
' ''
mutant count-address all_work_is_counted_and_no_more facts.rt '        if one.len() == other.len() {
            meter.spend(units_steps(one.len()))?;
        }' '        let _ = (one, other);'
mutant count-attribute all_work_is_counted_and_no_more facts.rt '                meter.spend(units_steps(found.local.len()))?;
                let has_name' '                let has_name'
mutant count-search all_work_is_counted_and_no_more facts.rt 'let is_search = *test == AttributeTest::Substring && is_no_longer(value.text.as_str(), found.value.len());' 'let is_search = *test == AttributeTest::Substring;'
mutant count-before all_work_is_counted_and_no_more facts.rt '    for &sibling in before.iter().rev() {
        meter.spend(1)?;' '    for &sibling in before.iter().rev() {'
mutant count-behind all_work_is_counted_and_no_more facts.rt '    for &sibling in behind.iter() {
        meter.spend(1)?;' '    for &sibling in behind.iter() {'
mutant count-children all_work_is_counted_and_no_more find.rt '                self.meter.spend(self.dom.children(parent)?.len())?;
' ''
mutant count-below all_work_is_counted_and_no_more find.rt '        self.meter.spend(nodes.len())?;
' ''
mutant long-by-element what_is_no_element_is_not_passed_over_for_each_question find.rt 'if steps > SHORT {' 'if false {'
mutant search-borders parts_are_found_in_a_text_as_by_trying_everything text.rt '        borders.push(length);' '        borders.push(0);'
mutant search-case parts_are_found_in_a_text_as_by_trying_everything text.rt '(any_case && lower_unit(wanted) == lower_unit(unit))' 'false'
mutant address-once a_long_address_is_kept_once parse.rt 'compound.default = Some(namespace.clone());' 'compound.default = Some(Known { number: namespace.number, namespace: std::sync::Arc::new((*namespace.namespace).clone()) });'
mutant address-number names_are_of_their_namespaces namespaces.rt 'number: self.addresses.len().saturating_add(1),' 'number: 1,'
mutant part-top a_part_of_other_selectors_has_its_own_answer parse.rt '                data.top = top;' '                data.top = 0;'
mutant walk-nearest-up combinators_of_all_kinds_match_among_equal_siblings find.rt '                    matched = matched | (1u64 << (index % 64));' '                    matched = matched | (1u64 << (index % 64));
                    up_any = up_any & !matched;'
mutant walk-nearest-left combinators_of_all_kinds_match_among_equal_siblings find.rt '                    matched = matched | (1u64 << (index % 64));' '                    matched = matched | (1u64 << (index % 64));
                    left_any = left_any & !matched;'
mutant walk-next-stays combinators_of_all_kinds_match_among_equal_siblings find.rt '            left_next = 0;
' ''
mutant walk-parent-stays combinators_of_all_kinds_match_among_equal_siblings find.rt '                up_next = 0;
' ''
mutant walk-left-above combinators_of_all_kinds_match_among_equal_siblings find.rt '                left_any = 0;
' ''
mutant walk-never one_question_looks_no_further_than_it_has_to find.rt 'if complex.is_walkable && !matches' 'if false && !matches'
mutant walk-uncounted what_walks_leave_out_is_noted_once_they_are_long find.rt 'if self.long <= nodes {' 'if true {'
mutant walk-fragment a_fragment_as_the_scope_is_no_element find.rt 'if complex.is_walkable && !matches!(scope, Scope::Virtual(_)) {' 'if complex.is_walkable {'
mutant plain-not combinators_and_logic_match find.rt 'self.is_any_of(selectors, *list, element, scope)? != (*kind == ListKind::Not),' 'self.is_any_of(selectors, *list, element, scope)? != false,'
mutant plain-compounds random_selectors_match_what_the_standard_says parse.rt 'if complex.end.saturating_sub(complex.start) > 1 {' 'if false {'
mutant plain-lists random_selectors_match_what_the_standard_says parse.rt 'if let Simple::List { .. } | Simple::Nth { list: Some(_), .. } = simple {' 'if let Simple::PseudoElement(_) = simple {'
mutant neighbour-text places_among_siblings_match facts.rt '        if dom.node(sibling)?.is_element() {
            return Ok(Some(sibling));
        }' '        return Ok(Some(sibling));'
mutant neighbour-last scope_is_what_each_function_says facts.rt '    let Some(parent) = dom.parent(id)? else { return Ok(true) };' '    let Some(parent) = dom.parent(id)? else { return Ok(false) };'
mutant first-by-table one_question_looks_no_further_than_it_has_to facts.rt 'PseudoClass::FirstChild => Ok(previous(meter, dom, id)?.is_none()),' 'PseudoClass::FirstChild => Ok(spot(facts, meter, dom, id)?.first == 1),'
mutant room-lists a_selector_has_no_room_to_spare selector.rt '        self.lists.shrink_to_fit();
' ''
mutant room-complexes a_selector_has_no_room_to_spare selector.rt '        self.complexes.shrink_to_fit();
' ''
mutant room-compounds a_selector_has_no_room_to_spare selector.rt '        self.compounds.shrink_to_fit();
' ''
mutant room-simples a_selector_has_no_room_to_spare selector.rt '        self.simples.shrink_to_fit();
' ''
mutant room-within a_selector_has_no_room_to_spare parse.rt '        lists.shrink_to_fit();
' ''
mutant room-levels a_selector_has_no_room_to_spare parse.rt '    found.shrink_to_fit();
' ''
mutant room-text a_selector_has_no_room_to_spare parse.rt 'Word { text: String::from(token.value().as_ref()) }' 'Word { text: token.value().into_owned() }'
mutant name-wide names_are_compared_with_texts_as_their_units_are text.rt '            at = at.saturating_add(2);' '            at = at.saturating_add(1);'
mutant name-end names_are_compared_with_texts_as_their_units_are text.rt 'beginning(a, b, any_case) == Some(a.len())' 'beginning(a, b, any_case).is_some()'
mutant name-capital names_are_compared_with_texts_as_their_units_are text.rt 'is_same(actual, written, true) && !actual.iter().any(|&unit| lower_unit(unit) != unit)' 'is_same(actual, written, true)'
mutant name-long names_are_compared_with_texts_as_their_units_are text.rt 'if (c as u32) < 0x1_0000 { 1 } else { 2 }' '1'

# Shadow trees and custom elements.
mutant host-features a_host_is_matched_in_its_shadow_tree_by_what_names_it find.rt "                // \`:host::before\`
                Simple::PseudoElement(_) => {}
                _ => return Ok(false)," "                // \`:host::before\`
                Simple::PseudoElement(_) => {}
                _ => {}"
mutant host-above a_host_is_matched_in_its_shadow_tree_by_what_names_it find.rt 'Ok(if self.dom.host(parent)? == Some(host) { Some(host) } else { None })' 'Ok(None)'
mutant slotted-slot what_slots_are_assigned_is_matched_from_the_shadow_tree find.rt 'if self.dom.is_slot(element)? && self.dom.containing_shadow_root(element)?.is_some() {' 'if false {'
mutant host-virtual a_host_is_matched_in_its_shadow_tree_by_what_names_it find.rt 'Simple::PseudoClass(PseudoClass::Host) if host.is_some() => is_named = true,' 'Simple::PseudoClass(PseudoClass::Host) if false => is_named = true,'
mutant slotted-host what_slots_are_assigned_is_matched_from_the_shadow_tree find.rt '                if self.dom.host(root)? == Some(host) {
                    return Ok(Some(slot));' '                if true {
                    return Ok(Some(slot));'
mutant slotted-through what_slots_are_assigned_is_matched_from_the_shadow_tree find.rt '            at = slot;' '            break;'
mutant host-search a_search_from_a_shadow_root_knows_its_host_if_it_is_told find.rt '        } else if host.is_some() && host == self.host {' '        } else if false {'
mutant hover-flat the_pointer_and_the_focus_are_seen_along_the_flat_tree facts.rt 'dom.flat_parent(element)' 'dom.parent(element)'
mutant focus-hosts the_pointer_and_the_focus_are_seen_along_the_flat_tree facts.rt 'Ok(Some(root)) => dom.host(root).unwrap_or(None),' 'Ok(Some(_)) => None,'
mutant defined custom_elements_are_defined_once_the_program_says_so facts.rt 'PseudoClass::Defined => Ok(dom.element(id)?.is_defined()),' 'PseudoClass::Defined => Ok(true),'
mutant custom-state custom_elements_are_defined_once_the_program_says_so facts.rt 'Ok(state.has_custom_state(id, &wanted))' 'Ok(true)'
mutant shared-state custom_elements_are_defined_once_the_program_says_so state.rt 'Rc::ptr_eq(a, b) || **a == **b' 'true'
mutant form-associated a_form_associated_custom_element_is_disabled_as_a_control_is facts.rt '        || dom.element(id)?.is_form_associated)' ')'
mutant slotted-after selectors_of_shadow_trees_are_read_and_written parse.rt 'if is_slotted && !is_pseudo_element_at(tokens.as_slice(), at) {' 'if false {'
mutant host-one selectors_of_shadow_trees_are_read_and_written parse.rt '        if !is_one {' '        if false {'
mutant host-argument a_host_is_matched_in_its_shadow_tree_by_what_names_it find.rt 'facts.hosts.get(&list).copied().unwrap_or(false)' 'facts.hosts.contains_key(&list)'
mutant host-not a_not_says_something_of_the_host_only_if_its_argument_could_match_it find.rt 'if !may_be_host(selectors, *list) || self.has_host(selectors, *list)? {' 'if self.has_host(selectors, *list)? {'
mutant host-not-virtual a_not_says_something_of_the_host_only_if_its_argument_could_match_it find.rt 'has_verdict(selectors, *list, verdicts, at) && may_be_host(selectors, *list) =>' 'has_verdict(selectors, *list, verdicts, at) =>'
mutant host-bare a_not_says_something_of_the_host_only_if_its_argument_could_match_it parse.rt '            if is_named && is_bare {' '            if is_named {'
mutant host-named a_not_says_something_of_the_host_only_if_its_argument_could_match_it parse.rt '            if is_named && is_bare {' '            if is_bare {'
mutant host-last a_not_says_something_of_the_host_only_if_its_argument_could_match_it parse.rt 'self.out.compound_simples(complex.end.saturating_sub(1)) {' 'self.out.compound_simples(complex.start) {'
mutant host-in-lists a_not_says_something_of_the_host_only_if_its_argument_could_match_it parse.rt 'Some(inner) if inner.may_be_host => is_named = true,' 'Some(inner) if false && inner.may_be_host => is_named = true,'
mutant host-default a_default_namespace_holds_for_a_host_unless_it_is_named_alone find.rt '        if is_in_foreign_default(selectors, index) {' '        if false {'
mutant host-default-virtual a_default_namespace_holds_for_a_host_unless_it_is_named_alone find.rt 'if host.is_some() && !is_scope && is_in_foreign_default(selectors, compound) {' 'if false {'
mutant host-alone a_default_namespace_holds_for_a_host_unless_it_is_named_alone find.rt 'Simple::List { kind: ListKind::Host, .. } | Simple::PseudoElement(_));' 'Simple::PseudoElement(_));'
mutant host-own-tree lists_within_host_and_slotted_ask_of_the_elements_own_tree find.rt '            self.host = None;
' ''
mutant host-whole lists_within_host_and_slotted_ask_of_the_elements_own_tree parse.rt 'if index == 0 || is_host { Some(complex) }' 'if index == 0 { Some(complex) }'
mutant slotted-slot-half lists_within_host_and_slotted_ask_of_the_elements_own_tree parse.rt 'Some(slot) if behind < complex.end => (Some(slot),' 'Some(slot) if behind < complex.end => (Some(slot.saturating_add(1)),'
mutant slotted-argument-half lists_within_host_and_slotted_ask_of_the_elements_own_tree parse.rt 'Some(slot) => (Some(slot.saturating_add(1)), true),' 'Some(slot) => (Some(slot), true),'
mutant slotted-long what_is_slotted_is_found_however_long_it_was_asked find.rt 'Some(found) => self.ask_in_tree(slot, found, scope, true),' 'Some(_) => self.ask_in_tree(slot, element, scope, true),'
mutant slotted-argument what_slots_are_assigned_is_matched_from_the_shadow_tree find.rt 'if !self.ask_in_tree(slot.saturating_add(1), element, scope, true)? {' 'if false {'
mutant host-compounds selectors_of_shadow_trees_are_read_and_written parse.rt 'if job.is_compound && self.out.compounds.len() > first.saturating_add(1) {' 'if false {'
mutant host-compounds-inner selectors_of_shadow_trees_are_read_and_written parse.rt ' || (job.is_compound && is_of_any_namespace(role));' ';'
mutant slotted-compounds selectors_of_shadow_trees_are_read_and_written parse.rt '        inner.is_compound = true;
' ''
mutant host-place a_host_is_not_taken_for_an_element_of_its_own_tree_once_that_is_noted find.rt 'if self.host == Some(element) { notes.host } else { notes.places.get(&element).copied() }' 'notes.places.get(&element).copied()'
mutant slotted-weight selectors_are_weighed parse.rt 'total = total.plus(Specificity::new(0, 0, 1));' ''

status=0
(cd "$work" && "$root/tools/bazel.sh" test --keep_going --jobs="${JOBS:-4}" --test_output=errors //...) > "$work/build.log" 2>&1 || status=$?
(cd "$work" && "$root/tools/bazel.sh" shutdown)
log_of() { echo "$work/bazel-testlogs/$1/forage_test/test.log"; }

# Bazel's status is 3 when only tests fail.
[ "$status" = 3 ] || { echo "error: the build ended with $status: see $work/build.log" >&2; exit 1; }
grep -E '^//unbroken:forage_test .*PASSED' "$work/build.log" > /dev/null ||
  { echo "error: the tests do not pass on the code as it is: see $work/build.log" >&2; exit 1; }

missed=0
for i in "${!names[@]}"; do
  name=${names[i]}
  finder=${finders[i]}
  if grep -E "$finder.*(FAILED|failed)|(FAILED|failed).*$finder" "$(log_of "$name")" > /dev/null; then
    echo "found   $name: the test $finder fails"
  else
    echo "MISSED  $name: the test $finder does not fail: see $(log_of "$name")"
    missed=1
  fi
done
[ $missed = 0 ] || exit 1
echo "every defect was found: ${#names[@]}"
