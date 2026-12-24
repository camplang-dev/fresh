<a id="appendix"></a>

# 1. Appendix

This appendix explains how to write, verify and maintain the Camp language reference. It covers sources of authority, terminology, examples and navigation.

## Contents

- [1.1 Purpose and audience](#purpose-audience)
- [1.2 Scope of the language semantics](#scope-language-semantics)
- [1.3 Sources of authority](#sources-authority)
- [1.4 Part and section numbering, filenames and navigation](#numbering-filenames-navigation)
- [1.5 Terminology and notation](#terminology-notation)
- [1.6 Writing style](#writing-style)
  - [1.6.1 Keep each section focused](#keeping-sections-focused)
  - [1.6.2 History and rationale](#history-rationale)
- [1.7 Describing language requirements](#describing-language-requirements)
  - [1.7.1 Describing diagnostics](#describing-diagnostics)
- [1.8 Implementation-defined and unspecified behavior](#implementation-defined-unspecified-behavior)
- [1.9 Code examples and verification](#code-examples-verification)
- [1.10 Published index anchors, internal reference-style links and ownership of rules](#anchors-links-rule-ownership)
  - [1.10.1 Give each rule one home](#rule-ownership)
  - [1.10.2 Assign and preserve identifiers](#assigning-topic-identifiers)
  - [1.10.3 Choose the link destination](#choosing-link-destinations)
- [1.11 Handling conflicting evidence](#handling-conflicting-evidence)
- [1.12 Maintaining indexes and references with `node doctool.mjs check` and `node doctool.mjs update`](#maintaining-indexes-references)

<a id="purpose-audience"></a>

## 1.1 Purpose and audience

Assume the reader understands basic programming concepts and is new to Camp. A programmer should be able to predict what a program will do. An implementer should be able to use the same text to decide whether an implementation conforms.

Assume that a reader may arrive at a single subsection by following a link. Name the construct, say when the rule applies and explain what the reader can rely on. Link to any prerequisite that a reader might otherwise have to guess.

Organize the text around questions a reader brings to the language. For example, a reader looking up an assignment wants to know which value changes, when it changes and what happens if the assignment fails.

<a id="scope-language-semantics"></a>

## 1.2 Scope of the language semantics

Include decisions that affect which programs are valid, what they do and how they interact with other code. Cover required diagnostics, compatibility between modules, public representations and native calling conventions wherever the language makes a guarantee.

Use the observable effect to decide where a detail belongs.

| Include in the reference | Leave to other documentation |
|---|---|
| Which conditions require an error or a warning | Exact diagnostic wording, formatting and compiler pass order |
| Which [target flags][target-flags] are available, what they mean and how they relate | Tool names and command-line options for selecting a target |
| Which declarations another module can use | Package publishing and output directory layouts |
| Which declarations participate in testing | Test runner commands and report formats |
| Layout or naming that native code can rely on | Internal helper names and code generation strategies |

Apply the same test to proposals about tools and libraries. Extract any adopted language rules and leave the rest with the tool or library.

<a id="sources-authority"></a>

## 1.3 Sources of authority

This reference is the canonical source for Camp’s language rules. During the rewrite, the retired Bootstrap compiler’s semantic supplements and accepted proposals provide historical evidence frozen at `v0.15.0-preview.1`. Read both when reconstructing the adopted rules. A proposal may explain a case a supplement omits, and a later decision may replace just one part of an accepted proposal. Record subsequent language decisions in this reference.

Trace each rule through subsequent decisions. Check the relevant compiler source and conformance tests, and use a small program to investigate the behavior when possible. These checks show what an implementation does. A language guarantee also needs evidence that the behavior was adopted.

Keep unadopted features, rejected alternatives and superseded decisions out of the current rules. Where an earlier design helps explain a decision, distinguish what was proposed from what was adopted in a [non-normative explanation](#history-rationale). Do not use the language guide as a source or fill gaps by analogy with another language.

During the rewrite, keep a temporary working inventory alongside the reference. Account for every semantic supplement and accepted proposal. For each substantive decision, record its source, its destination where applicable and one of the following outcomes.

| Outcome | What to record |
|---|---|
| Retained | Where the reference states the rule |
| Clarified | Which ambiguity the evidence resolves |
| Superseded | Which later decision replaced it |
| Implementation-specific | Which detail belongs to an implementation alone |
| Outside the language semantics | Why the material falls outside the [scope](#scope-language-semantics) |
| Requires investigation | Which question remains and what evidence bears on it |

Use the inventory to check coverage before completing each section. Follow [Handling conflicting evidence](#handling-conflicting-evidence) when the sources disagree.

<a id="numbering-filenames-navigation"></a>

## 1.4 Part and section numbering, filenames and navigation

Keep one Markdown file per section. Parts I through V contain the language rules. Part VI contains this appendix and follows the same conventions.

Name each file `P-SS-topic.md`. Use the part number, a two-digit section number and a short description in lowercase words separated by hyphens. Start each part at `01` and reserve `00` for a possible part introduction. The filenames sort in reading order.

Begin with the section anchor and title. Write the first paragraph as a self-contained summary. It appears in both the section and the central index. If it links to a heading below the first subsection level, the index keeps the link text alone. The link still works in the section. Use further paragraphs for context or related reading that belongs only in the section. Follow the overview with `## Contents`, then the body.

The utility derives section numbers from filenames and subsection numbers from heading order. Numbering restarts under each parent. For example, `3-02-members-methods-properties.md` appears under Part III.

| Level | Example | Central index | Local contents |
|---|---|---|---|
| Part | Part III — Functions and type declarations | Yes | No |
| Section (`#`) | 2. Members, methods and properties | Yes | No |
| First-level subsection (`##`) | 2.9 Property assignment and updates | Yes | Yes |
| Second-level subsection (`###`) | 2.9.1 Compound assignment | No | Yes, indented |
| Deeper heading | Unnumbered | No | No |

The Contents heading itself is unnumbered and appears in neither list. If you cite a number outside its part, include the part, as in *Part III, Section 2.9*. Prefer [links by topic](#anchors-links-rule-ownership) in prose so that a move does not leave a stale number in the text.

<a id="terminology-notation"></a>

## 1.5 Terminology and notation

Use one term for each concept throughout the reference. Introduce a Camp-specific term when the reader first needs it. Give its definition in the section that owns the concept and link back to it from other sections.

Keep distinctions visible in the wording. A *parameter* belongs to a declaration. An *argument* is supplied at a call. When discussing an expression, distinguish the text the programmer wrote from the value the expression produces. When discussing assignment, name both the value and the storage it affects.

Write every inline constant in the reference in `UPPER_SNAKE_CASE`, including declarations, uses in prose and names in tables. This is an editorial convention. Camp strongly recommends it because the [emitted name is reserved][inline-constant-reservations], but does not require a particular case. Preserve any namespace or owner prefix when showing the ABI name.

Give asynchronous functions and methods the suffix `Async` in examples and use it consistently at call sites. An ordinary function that returns an async callable can keep an ordinary name. Distinguish the [naming convention][asynchronous-declarations] from the [metadata rule for callback APIs][awaiting-result].

Use Markdown backticks for all inline code, including keywords, operators, type names and identifiers. If an operator such as `||` conflicts with a Markdown table, put the expression in a sentence or list outside the table.

If a letter stands for an arbitrary type or value, explain what it represents before using it. Use a concrete type such as `int` when the choice of type is incidental.

<a id="writing-style"></a>

## 1.6 Writing style

State the ordinary rule first. Explain its effect, then introduce exceptions and boundary cases. Put each condition close to the result it controls. If two similar constructs behave differently, show the difference where a reader is likely to confuse them.

Use short, direct sentences. Name who acts and what changes. Replace words such as “normally” and “usually” with the conditions that make the statement true.

For example, consider a description of the documentation utility. “The links are handled automatically” leaves two questions unanswered. Which links change, and when? A more useful sentence answers both.

> When you move a topic to another file, the next update changes the links that point to it.

Use a table when the reader needs to compare the same facts across several cases. Use a numbered list when the order matters.

<a id="keeping-sections-focused"></a>

### 1.6.1 Keep each section focused

Read the title and overview together. What should readers be able to decide after reading this section? Ask the same question of each subsection. Give enough context to answer it even when a reader arrives by a direct link.

Keep a detail from another topic when it changes the answer, explains an example or prevents a likely misunderstanding. State just the consequence that matters here. Link to the [home of the rule](#rule-ownership) when readers need its conditions or exceptions. A shared word or symbol alone is a poor reason to add a link.

For example, moving a file into a library can make a call to an `internal` function invalid. That consequence explains what a module boundary means. The reader can follow a link for the other visibility levels. A list of reserved words includes `_` because it cannot introduce a name. Explaining how to discard a value there would answer a different question.

Before publishing, try removing each aside, cross-reference and repeated rule. If readers can still predict the result and find the rule they need, leave it out. Check the converse too. If the example depends on a fact supplied only by an earlier subsection, state the needed fact locally or link directly to it.

<a id="history-rationale"></a>

### 1.6.2 History and rationale

When a feature has changed substantially or a rule is likely to surprise readers, consider adding a short explanatory subsection after the rule. Label it **Rationale (non-normative)** or **History (non-normative)**. A non-normative passage explains a decision without adding requirements, exceptions or guarantees. The rule should remain complete if a reader skips the explanation.

Start with the question a reader is likely to ask. What problem did the design solve? Why did an apparently simpler approach fall short? If the design changed, explain what changed and why it matters today. Include enough context for readers to understand the decision without having to find the original proposal.

Verify the explanation against the proposals and subsequent decisions. Omit a history note that would only list a former spelling or rule. If the record gives no reason for a change, explain its effect on a question readers have today or leave it out. Never guess at the motivation.

<a id="describing-language-requirements"></a>

## 1.7 Describing language requirements

Use the present tense for guaranteed behavior. Use the following terms when the distinction between an obligation, a choice and an error matters.

| Wording | Meaning | Include in the sentence |
|---|---|---|
| **Must** | The language imposes a requirement. | Who or what must satisfy it |
| **May** | The language permits a choice. | Who chooses and which choices are allowed |
| **Is an error** | A conforming implementation must reject the construct. | The precise condition that makes it invalid |

Avoid “should” for a requirement. If a program can encounter a failure during execution, describe when it occurs and how the program observes it. Reserve “is an error” for a construct that requires rejection.

<a id="describing-diagnostics"></a>

### 1.7.1 Describing diagnostics

Identify the precise construct and circumstances that require a diagnostic. State whether the implementation must report an error or a warning. Leave the wording of the message to the implementation.

Usually the condition and severity are enough. Include an example message or suggest what the diagnostic might mention only when it helps the reader understand a difficult case. Make clear that the suggestion is illustrative. For example, “A diagnostic could point to both declarations so the programmer can see where the conflicting names were introduced.”

<a id="implementation-defined-unspecified-behavior"></a>

## 1.8 Implementation-defined and unspecified behavior

State what the language guarantees before identifying the part that can vary. Be precise about the extent of that freedom.

| Term | When to use it | What to explain |
|---|---|---|
| **Implementation-defined** | The implementation chooses and documents the behavior. | What it chooses, the limits on that choice and what it must document |
| **Unspecified** | The language deliberately makes no guarantee about a particular outcome. | Exactly which outcome a program cannot rely on and which guarantees still hold |
| **Not yet specified** | A language decision is still outstanding. | The open question and the rules that are already settled |

For example, if a decision leaves the order of two operations unspecified, describe the uncertainty about their order separately from any guarantees about how often each operation occurs.

Use **not yet specified** only when there is evidence that the decision is open. A missing explanation, a failing test or a difference between compilers calls for [investigation](#handling-conflicting-evidence).

<a id="code-examples-verification"></a>

## 1.9 Code examples and verification

Place a short example next to the rule it illustrates. Use a fenced code block marked `camp`. Give enough context to understand the names and types involved. Follow the code with the result and explain which part of the rule accounts for it.

When a small change makes a valid program invalid, show the two cases together. State the assumptions they share and identify the change that matters. A one-line correction can be enough when the rest of the program stays the same.

Prefer a fenced `camp` block for a rejected example. Immediately above the fence, write a separate paragraph beginning with `**INVALID EXAMPLE:**` followed on the same line by the specific reason for rejection. State any shared assumptions before that paragraph. Reserve this marker for a fence showing invalid code. When a short variation of an example needs no separate block, begin the explanation with `**INVALID:**` and describe the invalid use and its cause on the same line. Ordinary statements of a rule need no marker.

Verify every example with the compiler, including examples intended to fail. For a fragment, put the exact text in a small program that supplies the missing context. Keep that context consistent with what the reader sees. If a declaration or target setting changes the result, make it visible in the example or the surrounding prose.

| Claim in the text | How to check it |
|---|---|
| The code is valid. | Compile it successfully. |
| The construct is an error. | Mark the example as invalid before the code block. Confirm that the compiler rejects it for the stated reason. Correct the offending construct and check that the rest compiles. |
| The program produces a particular result. | Compile and run it. Check the values, effects or order of events described in the text. |
| The result depends on a target or configuration. | Check the relevant cases and identify the conditions for each result. |

Verify the published version again after editing an example or changing the claim it illustrates. If the observed result conflicts with the rule, follow [Handling conflicting evidence](#handling-conflicting-evidence). A successful run alone cannot establish a guarantee.

<a id="anchors-links-rule-ownership"></a>

## 1.10 Published index anchors, internal reference-style links and ownership of rules

<a id="rule-ownership"></a>

### 1.10.1 Give each rule one home

State a rule in full where readers would look for its general form. Elsewhere, explain the consequence for the case at hand and link to the rule.

For example, put the general rules for escaping a scoped value in [Lifetimes and escaping values][lifetimes-escaping-values]. In the discussion of [array views][array-views], explain how those rules apply to a view and link to the relevant passage. When the general rule changes, review each application.

<a id="assigning-topic-identifiers"></a>

### 1.10.2 Assign and preserve identifiers

Give every section title and every heading in its local contents an explicit HTML anchor. Give a deeper heading one when another passage needs to link to it. Put the anchor on its own line and leave a blank line before the heading.

```markdown
<a id="property-assignment"></a>

## 2.9 Property assignment and updates
```

Choose a descriptive identifier using lowercase ASCII letters, digits and single hyphens between words. Omit section numbers and standard prefixes. Use each identifier only once across the authored files. The central index repeats published identifiers by design. A renderer may also give the immediately following heading the same identifier as its anchor.

Section titles and first-level subsections have **published identifiers**. Keep them through renames, moves, splits and merges.

- When renaming or moving a topic, move its anchor with it.
- When splitting a topic, keep the original identifier at the entry that best answers the original question. Give the other entries new identifiers.
- When merging topics, place their anchors on consecutive lines above the surviving heading. Put the primary identifier first. The index retains the others as aliases at the same entry.
- If a published topic becomes a detail within a broader discussion, retain its identifier on the section or first-level subsection that now covers it.

Deeper identifiers serve internal links only. Omit them from the central index, even as hidden aliases. You can change or remove them when reorganizing the text if you also update every incoming link.

<a id="choosing-link-destinations"></a>

### 1.10.3 Choose the link destination

From outside the reference, link to `index.md#identifier`. Choose the closest published topic. For example, cite `index.md#property-assignment` for a detail of compound assignment. The reader follows the index entry to the current file. The external link survives a change to the filename or section number.

Inside the reference, link directly to the relevant passage at any depth. Choose link text that fits the sentence.

| Destination | Markdown to write |
|---|---|
| Same file | `[writing style](#writing-style)` |
| Another section file | `[property assignment][property-assignment]` |

Link to a relevant later topic as soon as its anchor exists, even if the destination is still a skeleton. Use the intended section or subsection directly. Check incoming links again when drafting the destination and confirm it answers the question that led readers there.

For a cross-file link, the second pair of brackets contains the destination identifier. The utility finds the file that owns it and adds a definition at the end of the referring file.

```markdown
<!-- references -->

[property-assignment]: 3-02-members-methods-properties.md#property-assignment

<!-- /references -->
```

The comments delimit the generated block. Keep authored text above it. Each document carries just the definitions it uses, so a Markdown viewer can resolve its links independently.

<a id="handling-conflicting-evidence"></a>

## 1.11 Handling conflicting evidence

First check whether the sources describe the same case. Two statements may concern different kinds of storage, different targets or different versions of a feature.

1. Write down the smallest question that separates the competing interpretations. Record the sources and the outcome each predicts.
2. Trace the decision through later proposals and revisions. Check which parts of the original decision survived.
3. Reduce the case to a small program. Compare the relevant implementations under equivalent conditions. Check the tests and compiler source for evidence of intent, missing support or a defect.
4. If the adopted rule is clear, document it and track any implementation discrepancy separately. If the evidence is inconclusive, mark the item **Requires investigation** in the [working inventory](#sources-authority) and bring the precise question to the language maintainers.

Keep verified portions of the rule even when one case remains in dispute. Do not turn a disputed observation into a guarantee, permission for implementations to differ or a claim that the language has yet to decide.

<a id="maintaining-indexes-references"></a>

## 1.12 Maintaining indexes and references with `node doctool.mjs check` and `node doctool.mjs update`

Edit the numbered Markdown files directly. Keep them beside `index.md` and `doctool.mjs`. Use UTF-8, match filename case exactly and use forward slashes in relative links. The utility supports LF and CRLF line endings.

Run the following commands from that directory with Node.js 24 or later. Use the same commands on Windows, Linux and macOS. They require no network access or additional packages.

```text
node doctool.mjs update
node doctool.mjs check
```

**Update** derives the numbering, refreshes local contents and rebuilds `index.md` from the sections. It resolves links against the current anchors, converts links between local and cross-file form when a topic moves and writes the used reference definitions in alphabetical order.

**Check** reports problems without changing files. It checks filenames, numbering, anchors, links, definitions and both kinds of index. A failing exit status means there are problems to resolve. Run it on its own to inspect the current state before making changes.

Keep the existing `index.md` in place while restructuring. It is the record of published identifiers. The first update can create a missing index, but without the previous copy the utility cannot detect a lost public identifier. If you accidentally delete the index, restore it before updating.

After a move, split or merge, the utility stops before writing if a published identifier would disappear or a link has a missing or ambiguous destination. Resolve the problem in the authored files and rerun both commands. Review the changes. A second update should leave every file untouched.

Finally, follow the affected links in Gitea and the other Markdown viewers readers use. Check that external links reach the right index entry and that local and cross-file links lead to a passage that still answers the reader's question. Verify [Camp examples](#code-examples-verification) separately.

<!-- references -->

[array-views]: 2-04-arrays-fixed-storage-slices.md#array-views
[asynchronous-declarations]: 4-05-asynchronous-functions.md#asynchronous-declarations
[awaiting-result]: 4-05-asynchronous-functions.md#awaiting-result
[inline-constant-reservations]: 2-02-expressions-operators-inference.md#inline-constant-reservations
[lifetimes-escaping-values]: 3-04-lifetimes-escaping-values.md#lifetimes-escaping-values
[target-flags]: 1-04-target-flags.md#target-flags

<!-- /references -->
