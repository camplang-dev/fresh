# Maintaining the Camp language guide

Read the chapter you’re changing and its neighbors. Use Chapters 01 and 02 as
models for voice and pacing. Use `../semantics/index.md` to find the rules
for the topic. The guide teaches Camp. The semantic reference defines it.

## Write for a programmer

- Assume the reader knows a C-family language. Spend time on what Camp does
  differently, why it matters and what the reader should do about it. Skip
  tutorials on familiar syntax.
- Keep the conversational voice, personality and useful explanations already
  there. Fix a stale example without rewriting a good passage around it.
- Start with a practical question. Show a small change, predict what happens
  and explain why. Include a subtle rule when it changes the reader’s choice
  or prevents a likely mistake. Leave exhaustive cases and lowering details
  to the reference unless they’re the point of the lesson.
- Read the result in order without following links. Introduce prerequisites
  where needed. A forward link should offer optional detail. Check later
  chapters for examples, tables and advice that depend on what you changed.

## Choose examples that earn their space

- Prefer a small working program that evolves through the lesson. Show an
  observable result that proves the point. Print the sorted elements, for
  instance. The length would be the same even if the sort did nothing.
- A complete program runs as printed. For a fragment, say where it goes and
  which declarations to keep. Identify library excerpts and check real names,
  signatures and defaults in the matching library source. Include definitions
  for helpers the example needs. Never invent a library method.
- Show who owns storage, how long a borrow lasts and who cleans up, including
  on failure or early exit, when relevant. An escaped pointer alone says
  nothing about who should free it.
- Follow Camp conventions. Use `UPPER_SNAKE_CASE` for inline constants and
  enum values, the `Async` suffix for async methods and implicit `Std` where
  appropriate. Choose visibility deliberately.

## Verify before finishing

1. Test every new or affected example **from the final Markdown** with Fresh
   and its matching standard library. Supply only the stated context and a
   minimal caller for fragments. If a fix is needed, fix the page and retest.
2. Run programs, commands and suggested variations. Check diagnostics, output,
   exit status and relevant side effects, including cleanup. Run tests with
   the test runner. Exercise both configuration branches. For interop claims,
   inspect the generated header and build and run a consumer where applicable.
3. Put `**INVALID EXAMPLE:**` and the reason immediately above a failing
   fence. Verify the intended diagnostic in isolation and test the repair.
   A missing declaration can mask the error you meant to teach.
4. If Fresh disagrees with the reference, keep the language rule clear. Prefer
   a working example and add a short **Compiler note** when readers need the
   warning. Never run unsafe code to demonstrate a missed diagnostic. Report
   the discrepancy, compiler revision, platform, checks and any unverified
   cases in the handoff. Never claim a skipped check passed.

## Preserve publication and navigation

Edit Markdown directly. Keep the short landing page, numbered filenames,
`nav_title` front matter and existing relative links within the guide. The
site supplies the sidebar and previous/next controls. Leave links to the
semantic reference out of published pages for now. Check rendered tables,
nested fences, heading anchors and navigation. Keep test files and build
output outside the guide and follow the workspace cleanup instructions.
