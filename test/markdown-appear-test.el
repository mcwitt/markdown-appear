;;; markdown-appear-test.el --- Tests for markdown-appear  -*- lexical-binding: t; -*-

;;; Commentary:
;; ERT tests for markdown-appear.  Each test builds a temporary
;; `markdown-mode' buffer with markup hiding enabled, fontifies it, then
;; drives `markdown-appear--update' at chosen positions and asserts via the
;; predicates redisplay actually consults (`invisible-p',
;; `get-char-property').

;;; Code:

(require 'ert)
(require 'markdown-mode)
(require 'markdown-appear)

(defmacro markdown-appear-test--with-buffer (content &rest body)
  "Run BODY in a temp `markdown-mode' buffer containing CONTENT.
Markup hiding is enabled, the buffer is syntax-propertized and
fontified, and `markdown-appear-mode' is turned on.  Point starts at
`point-min'."
  (declare (indent 1) (debug (form body)))
  `(with-temp-buffer
     (insert ,content)
     (markdown-mode)
     (setq-local markdown-hide-markup t)
     (add-to-invisibility-spec 'markdown-markup)
     (syntax-propertize (point-max))
     (font-lock-ensure)
     (markdown-appear-mode 1)
     (goto-char (point-min))
     ,@body))

(defun markdown-appear-test--goto (regexp)
  "Move point to the start of REGEXP's first match, then run an update."
  (goto-char (point-min))
  (re-search-forward regexp)
  (goto-char (match-beginning 0))
  (markdown-appear--update))

(defun markdown-appear-test--invisible-at (regexp)
  "Return non-nil if the char at the start of REGEXP's match is invisible."
  (save-excursion
    (goto-char (point-min))
    (re-search-forward regexp)
    (invisible-p (match-beginning 0))))

(ert-deftest markdown-appear-test-heading-revealed-on-line ()
  (markdown-appear-test--with-buffer "# Heading\n\nbody\n"
    (markdown-appear-test--goto "Heading")
    (should (equal (get-char-property 1 'display) "# "))))

(ert-deftest markdown-appear-test-heading-hidden-off-line ()
  (markdown-appear-test--with-buffer "# Heading\n\nbody\n"
    (markdown-appear-test--goto "body")
    (should (equal (get-char-property 1 'display) ""))))

(ert-deftest markdown-appear-test-inline-revealed-on-line ()
  (markdown-appear-test--with-buffer "para\n\nSome **bold** text.\n"
    (markdown-appear-test--goto "bold")
    (should-not (markdown-appear-test--invisible-at "\\*\\*bold"))))

(ert-deftest markdown-appear-test-inline-hidden-off-line ()
  (markdown-appear-test--with-buffer "para\n\nSome **bold** text.\n"
    (markdown-appear-test--goto "para")
    (should (markdown-appear-test--invisible-at "\\*\\*bold"))))

(ert-deftest markdown-appear-test-fence-revealed-from-code-line ()
  (markdown-appear-test--with-buffer
      "intro\n\n```python\nx = 1\ny = 2\n```\n\nout\n"
    (markdown-appear-test--goto "x = 1")
    (should-not (markdown-appear-test--invisible-at "```python"))
    (should-not (markdown-appear-test--invisible-at "```\n\nout"))))

(ert-deftest markdown-appear-test-fence-hidden-outside-block ()
  (markdown-appear-test--with-buffer
      "intro\n\n```python\nx = 1\n```\n\nout\n"
    (markdown-appear-test--goto "out")
    (should (markdown-appear-test--invisible-at "```python"))))

(ert-deftest markdown-appear-test-fence-trailing-newline-revealed ()
  ;; The newline ending the opening fence is part of the invisible run;
  ;; revealing the fence must restore it so the fence is its own line.
  (markdown-appear-test--with-buffer
      "intro\n\n```bash\nuv sync\n```\n\nout\n"
    (markdown-appear-test--goto "uv sync")
    (save-excursion
      (goto-char (point-min))
      (re-search-forward "```bash")
      ;; match-end is the position of the newline after "```bash".
      (should-not (invisible-p (match-end 0))))))

(ert-deftest markdown-appear-test-fence-respects-defcustom ()
  (let ((markdown-appear-reveal-fenced-blocks nil))
    (markdown-appear-test--with-buffer
        "intro\n\n```python\nx = 1\n```\n\nout\n"
      (markdown-appear-test--goto "x = 1")
      (should (markdown-appear-test--invisible-at "```python")))))

(ert-deftest markdown-appear-test-display-reveal-preserves-faces ()
  ;; The revealed "# " must carry the heading markup face, not be bare,
  ;; and must not itself carry the display property we stripped.
  (markdown-appear-test--with-buffer "# Heading\n\nbody\n"
    (markdown-appear-test--goto "Heading")
    (let ((disp (get-char-property 1 'display)))
      (should (stringp disp))
      (should (eq (get-text-property 0 'face disp)
                  'markdown-header-delimiter-face))
      (should-not (get-text-property 0 'display disp)))))

(ert-deftest markdown-appear-test-no-error-on-block-variants ()
  ;; Indented (pre), unclosed, tilde-fenced, and empty-body blocks must not
  ;; cause `markdown-appear--update' to signal.
  (dolist (content '("p\n\n    indented code\n    more\n\nq\n"
                     "p\n\n```python\nx = 1\n"
                     "p\n\n~~~\ncode\n~~~\n\nq\n"
                     "p\n\n```\n```\n\nq\n"))
    (markdown-appear-test--with-buffer content
      (goto-char (point-min))
      (re-search-forward "code\\|x = 1\\|^```$" nil t)
      (should (progn (markdown-appear--update) t)))))

(provide 'markdown-appear-test)
;;; markdown-appear-test.el ends here
