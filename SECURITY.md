# Security policy

## Reporting a vulnerability

Please do not report security problems in public issues.

Use GitHub's **private vulnerability reporting** for this repository (Security tab →
"Report a vulnerability"). Include what you found, how to reproduce it and the version
(About › version) you tested.

We will acknowledge the report, keep you updated while we work on a fix, and credit you in the
release notes if you wish.

## Scope

Of particular interest:

- ways for a TON Site to load or reach clearnet content inside the app, or to escape the
  proxy's TON-only rule;
- ways for a page to read another site's data, the user's history or bookmarks;
- ways to make the app show a page from a server other than the one a `.ton` name points to in
  TON DNS;
- crashes or memory-safety problems in the Go library triggered by network input.

Problems in the TON network itself, or in a particular TON Site, are out of scope; report
them to the people who run them.
