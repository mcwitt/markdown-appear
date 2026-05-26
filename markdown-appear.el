;;; markdown-appear.el --- Reveal Markdown markup at point, like org-appear  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Matt Wittmann

;; Author: Matt Wittmann <mcwitt@gmail.com>
;; Maintainer: Matt Wittmann <mcwitt@gmail.com>
;; Version: 0.1.0
;; Package-Requires: ((emacs "28.1") (markdown-mode "2.5"))
;; Keywords: convenience, markdown, faces
;; URL: https://github.com/mcwitt/markdown-appear

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.
;;
;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.
;;
;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; `markdown-appear-mode' reveals hidden Markdown markup on the line
;; containing point, and re-hides it when point leaves -- the `org-appear'
;; equivalent for `markdown-mode'.
;;
;; It is only useful when markup hiding is enabled (see `markdown-hide-markup'
;; and `markdown-toggle-markup-hiding'): that is what hides the markup in the
;; first place.  Enable it from `markdown-mode':
;;
;;     (add-hook 'markdown-mode-hook #'markdown-appear-mode)
;;
;; markdown-mode hides markup two ways, both handled here:
;;
;;   - inline markers (**, *, `, link brackets) and code-fence lines carry an
;;     `invisible' text property of `markdown-markup';
;;   - heading prefixes ("# ") carry a `display' property of "".
;;
;; Revealing is done with overlays, which take precedence over text properties
;; in `get-char-property' (which redisplay consults).  An `invisible' run is
;; revealed with an overlay whose `invisible' value is a private symbol absent
;; from the invisibility spec; a `display' run is revealed with an overlay
;; whose `display' value is the underlying text (copied with its faces).
;; Overlays do not modify the buffer, so teardown is just `delete-overlay'.
;;
;; Limitations:
;;
;;   - Relies on markdown-mode using a list-valued `buffer-invisibility-spec'
;;     (it always does); the reveal technique would not work against a spec of
;;     t.
;;   - Line-scoped, not element-scoped: a line with several emphasis spans
;;     reveals all of them while point is on that line.
;;   - After an undo inside a code block, revealed fences can momentarily
;;     re-hide until the next command, because `post-command-hook' runs before
;;     the post-undo refontification settles.  Cosmetic and self-correcting.

;;; Code:

(require 'markdown-mode)

(defgroup markdown-appear nil
  "Reveal Markdown markup at point."
  :group 'markdown
  :prefix "markdown-appear-")

(defcustom markdown-appear-reveal-fenced-blocks t
  "Whether to reveal a fenced code block's fences when point is inside it.
The opening and closing fence lines sit on their own lines, so a
line-scoped reveal would miss them while point is on the code in
between.  When non-nil, reveal both fence lines whenever point is
anywhere within the block."
  :type 'boolean)

(defconst markdown-appear--show 'markdown-appear--show
  "Private `invisible' value used to reveal hidden text.
It is never added to `buffer-invisibility-spec', so redisplay treats
text carrying it as visible.")

(defvar-local markdown-appear--overlays nil
  "Reveal overlays currently active in this buffer.")

(defun markdown-appear--clear ()
  "Delete all active reveal overlays in the current buffer."
  (mapc #'delete-overlay markdown-appear--overlays)
  (setq markdown-appear--overlays nil))

(defun markdown-appear--add (beg end prop value)
  "Create a reveal overlay over the region BEG to END setting PROP to VALUE."
  (let ((ov (make-overlay beg end)))
    (overlay-put ov prop value)
    (overlay-put ov 'markdown-appear t)
    (push ov markdown-appear--overlays)))

(defun markdown-appear--reveal-display (beg end)
  "Reveal a `display'-hidden run between BEG and END.
Show the underlying text with its faces preserved, by copying it and
stripping only the `display' property from the copy."
  (let ((text (buffer-substring beg end)))
    (remove-text-properties 0 (length text) '(display nil) text)
    (markdown-appear--add beg end 'display text)))

(defun markdown-appear--reveal-region (beg end)
  "Reveal every hidden-markup run between BEG and END.
Scan with `get-text-property' (text properties only) so the mode's own
overlays do not perturb the scan."
  (let ((pos beg))
    (while (< pos end)
      (cond
       ((eq (get-text-property pos 'invisible) 'markdown-markup)
        (let ((run-end (next-single-property-change pos 'invisible nil end)))
          (markdown-appear--add pos run-end 'invisible markdown-appear--show)
          (setq pos run-end)))
       ((equal (get-text-property pos 'display) "")
        (let ((run-end (next-single-property-change pos 'display nil end)))
          (markdown-appear--reveal-display pos run-end)
          (setq pos run-end)))
       (t (setq pos (1+ pos)))))))

(defun markdown-appear--reveal-line-at (pos)
  "Reveal hidden markup on the line containing POS.
The range includes the trailing newline: markdown-mode folds a fence
line's newline into the same invisible run as the backticks, so stopping
at `line-end-position' would reveal the fence text but leave the line
break hidden, merging the fence into the adjacent line.  A non-fence
line's newline is not hidden, so including it there is a no-op."
  (save-excursion
    (goto-char pos)
    (markdown-appear--reveal-region
     (line-beginning-position)
     (min (point-max) (1+ (line-end-position))))))

(defun markdown-appear--update ()
  "Reveal hidden markup at point; re-hide everything else.
Reveal the current line, and -- when point is inside a fenced code block
and `markdown-appear-reveal-fenced-blocks' is non-nil -- the block's
opening and closing fence lines."
  (markdown-appear--clear)
  (when (bound-and-true-p markdown-hide-markup)
    (markdown-appear--reveal-line-at (point))
    (when markdown-appear-reveal-fenced-blocks
      (let ((block (markdown-code-block-at-point-p)))
        (when block
          (let ((beg (car block))
                (end (cadr block)))
            (when (and (integerp beg) (integerp end))
              (markdown-appear--reveal-line-at beg)
              (markdown-appear--reveal-line-at (1- end)))))))))

;;;###autoload
(define-minor-mode markdown-appear-mode
  "Toggle revealing of Markdown markup at point.
When enabled, hidden markup (see `markdown-hide-markup') on the line
containing point -- and the fences of an enclosing fenced code block --
is revealed, and re-hidden when point moves away."
  :lighter " md-appear"
  (if markdown-appear-mode
      (add-hook 'post-command-hook #'markdown-appear--update nil t)
    (remove-hook 'post-command-hook #'markdown-appear--update t)
    (markdown-appear--clear)))

(provide 'markdown-appear)
;;; markdown-appear.el ends here
