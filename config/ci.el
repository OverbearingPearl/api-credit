;;; ci.el --- Project policy for the check suite  -*- lexical-binding: t; -*-

;;; Commentary:

;; Written by ci/bootstrap.sh and owned by this repository: the suite in ci/
;; is shared and gets replaced, this file does not. It is loaded after
;; ci/config.el, so anything set here wins.
;;
;; Only the keys a project usually differs in are listed; the rest come from
;; ci/config.el. Delete a form to take the default back.

;;; Code:

;; Declared by ci/config.el; declared here as well so this file can be
;; byte-compiled on its own without a free-variable warning, which is what a
;; reviewer's byte-compile step would otherwise report.
(defvar p/config)

;; The Emacs floor belongs to the suite, not to this file: a package that
;; declares an older Emacs than the suite runs on fails the check rather than
;; lowering the floor. Nothing here has to be set to start.

;; api-credit keeps its whole implementation in the entry point at the root:
;; there is no lisp/ to walk and no business module to place on a layer. The
;; reports that default to the submodule directory are pointed at the root
;; instead, where the only source file is.
(setq p/config (plist-put p/config :layers nil))
(setq p/config
      (plist-put p/config :size
                 '(:directories (".")
                   :window 4
                   :large 300
                   :shown 20
                   :skip ("\\`;" "\\`(require" "\\`(provide"))))
(setq p/config
      (plist-put p/config :coverage
                 '(:directories ("."))))

;; User options carry the package prefix, not the module prefix: a user writes
;; `api-credit-refresh-interval'.  The entry point is the module, so its own
;; prefix is indistinguishable from the package prefix and the rule holds
;; either way; `defcustom' is still dropped from the checked kinds so that a
;; future options module can name its options the way a user reads them.
(setq p/config
      (plist-put p/config :def-kinds
                 (delq 'defcustom
                       (copy-sequence (plist-get p/config :def-kinds)))))

;; The tests tell their stories with `ert-gwt', which is a test-only
;; dependency: the package itself does not require it, so it belongs here
;; rather than in Package-Requires.  It comes from MELPA like any other
;; dependency, into the project cache, so the version the suite compiles
;; against does not depend on what the machine happened to install.
(setq p/config
      (plist-put p/config :test-packages '(ert-gwt)))

(provide 'ci)

;;; ci.el ends here
