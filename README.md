# markdown-appear

Reveal hidden Markdown markup at point — the [`org-appear`](https://github.com/awth13/org-appear)
equivalent for [`markdown-mode`](https://jblevins.org/projects/markdown-mode/).

When `markdown-mode` markup hiding is on, markup is normally hidden: heading
`#` prefixes, `**`/`*`/`` ` `` emphasis markers, link syntax, and code-fence
lines. `markdown-appear-mode` temporarily reveals the markup wherever the
cursor is, and re-hides it when the cursor leaves.

<!-- TODO: add a demo GIF -->

## Requirements

- Emacs 28.1+
- `markdown-mode` 2.5+
- Markup hiding must be enabled — that is what hides the markup in the first
  place. Enable it per buffer with `M-x markdown-toggle-markup-hiding`, or
  globally with `(setq markdown-hide-markup t)` (then refontify).

## Installation

Not yet on MELPA. For now, clone and load manually, e.g. with `use-package`:

```elisp
(use-package markdown-appear
  :load-path "/path/to/markdown-appear"
  :hook (markdown-mode . markdown-appear-mode))
```

## Usage

```elisp
(add-hook 'markdown-mode-hook #'markdown-appear-mode)
```

Then move the cursor onto a heading, an emphasized span, or into a fenced code
block — the markup appears while point is there and hides again when it leaves.

## Customization

- `markdown-appear-reveal-fenced-blocks` (default `t`): reveal a fenced code
  block's opening and closing fence lines whenever point is anywhere inside the
  block.

## Limitations

- **Line-scoped**, not element-scoped: a line with several emphasis spans
  reveals all of them while point is on that line. Fenced code blocks are
  handled specially (see above).
- After an **undo** inside a code block, revealed fences can momentarily
  re-hide until the next command (e.g. a cursor movement). Cosmetic and
  self-correcting.

## Credits

Inspired by [`org-appear`](https://github.com/awth13/org-appear).

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
