# Contributing to SCAD Workshop

SCAD Workshop is licensed under the Mozilla Public License 2.0. Improvements to the addon stay open under the license's file-level copyleft, while games built with it remain unaffected.

## Licensing of contributions

Submitting a pull request or otherwise contributing code means you license your contribution under MPL-2.0 and confirm you have the right to submit it. There is no separate CLA. Keep the SPDX header on files you touch and add it to files you create:

```gdscript
# SPDX-FileCopyrightText: <year> <your name> <your email>
# SPDX-License-Identifier: MPL-2.0
```

You keep copyright of your contribution. Files you substantially rewrite may list both the original and your copyright lines. Do not remove existing notices.

## Making changes

1. Branch from the current main and keep each change focused.
2. Follow the existing code style: terse GDScript, comments only where they earn their place.
3. Run the checks from the repository root before opening a pull request:

```sh
godot --headless --editor --import
godot --headless -s tests/smoke.gd
godot --headless --quit-after 10
```

4. Add or extend a test in tests/ when behaviour changes, and update README.md when user-visible behaviour or the model format changes.

Bug reports and feature requests are welcome as issues. Small fixes can come straight as pull requests. For larger work, open an issue first to agree on the direction.
