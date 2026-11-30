(defun my/ghostty-p ()
  (and (not (display-graphic-p)) ; returns true if using gui
       (or (equal (getenv "TERM_PROGRAM") "ghostty")
           (equal (getenv "TERM_PROGRAM") "xterm-ghostty"))))
(defun my/gui-p ()
  (display-graphic-p))

(package! minuet
  :recipe (:host github :repo "milanglacier/minuet-ai.el"))

;;; $DOOMDIR/packages.el -*- lexical-binding: t; no-byte-compile: t -*-

;; To install a package:
;;
;;   1. Declare them here in a package!' statement,
;;   2. Run 'doom sync' in the shell,
;;   3. Restart Emacs.

;; Use 'C-h f package\!' to look up documentation for the package!' macro.

;; To install SOME-PACKAGE from MELPA, ELPA or emacsmirror:
;; (package! some-package)

;; To install a package directly from a remote git repo, you must specify a
;; :recipe'. You'll find documentation on what `:recipe' accepts here:
;; https://github.com/radian-software/straight.el#the-recipe-format
;; (package! another-package
;;   :recipe (:host github :repo "username/repo"))

;; If the package you are trying to install does not contain a PACKAGENAME.el
;; file, or is located in a subdirectory of the repo, you'll need to specify
;; :files' in the `:recipe':
;; (package! this-package
;;   :recipe (:host github :repo "username/repo"
;;            :files ("some-file.el" "src/lisp/*.el")))

;; If you'd like to disable a package included with Doom, you can do so here
;; with the :disable' property:
;; (package! builtin-package :disable t)

;; You can override the recipe of a built in package without having to specify
;; all the properties for :recipe'. These will inherit the rest of its recipe
;; from Doom or MELPA/ELPA/Emacsmirror:
;; (package! builtin-package :recipe (:nonrecursive t))
;; (package! builtin-package-2 :recipe (:repo "myfork/package"))

;; Specify a :branch' to install a package from a particular branch or tag.
;; This is required for some packages whose default branch isn't 'master' (which
;; our package manager can't deal with; see radian-software/straight.el#279)
;; (package! builtin-package :recipe (:branch "develop"))

;; Use :pin' to specify a particular commit to install.
;; (package! builtin-package :pin "1a2b3c4d5e")


;; Doom's packages are pinned to a specific commit and updated from release to
;; release. The unpin!' macro allows you to unpin single packages...
;; (unpin! pinned-package)
;; ...or multiple packages
;; (unpin! pinned-package another-pinned-package)
;; ...Or *all* packages (NOT RECOMMENDED; will likely break things)
;; (unpin! t)

(package! clipetty)

(package! org-auto-scheduler
  :recipe (:host github
           :repo "elijahsimkin/org-auto-scheduler"
           ;; Upstream main + my open PRs (#4, #6); drop back to SSD2019 once they merge
           :branch "personal"
           :files ("*.el")
           ;; Its evil keybindings are a macro it never requires, so byte-compiling
           ;; turns them into function calls that crash Doom on startup
           :build (:not compile)))
(package! log4e)

(package! org-caldav)
(package! oauth2)

(package! org-journal)

(package! evil-snipe :disable t)

(package! claude-code
  :recipe (:host github
           :repo "stevemolitor/claude-code.el"))

(package! claude-code-ide
  :recipe (:host github :repo "manzaltu/claude-code-ide.el"))

(package! hunk-notes
  :recipe (:host github
           :repo "ArthurHeymans/emacs-hunk-notes"
           :files ("*.el")))
