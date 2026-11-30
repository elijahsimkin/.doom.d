(defun my/ghostty-p ()
  (and (not (display-graphic-p)) ; returns true if using gui
       (or (equal (getenv "TERM_PROGRAM") "ghostty")
           (equal (getenv "TERM_PROGRAM") "xterm-ghostty"))))
(defun my/gui-p ()
  (display-graphic-p))

(defun my/ghostty-p ()
  (and (not (display-graphic-p)) ; returns true if using gui
       (or (equal (getenv "TERM_PROGRAM") "ghostty")
           (equal (getenv "TERM_PROGRAM") "xterm-ghostty"))))
(defun my/gui-p ()
  (display-graphic-p))

(setq display-line-numbers-type 'relative)

(map! :leader :desc "Open code action menu" :n "c a" #'lsp-execute-code-action)

(defvar-local my/hidden-comment-overlays nil
  "Overlays hiding this buffer's comments while `my/hide-comments-mode' is on.")

(defun my/get-has-lines-to-itself (comment-start comment-end)
  "Return non-nil when only whitespace shares lines with the comment from COMMENT-START to COMMENT-END."
  (save-excursion
    (goto-char comment-start)
    (skip-chars-backward " \t")
    (and (bolp)
         (progn (goto-char comment-end)
                (or (bolp)
                    (progn (skip-chars-forward " \t") (eolp)))))))

(defun my/get-comment-region (comment-start)
  "Return (START . END) of the comment at COMMENT-START.
A comment with its lines to itself is widened to whole lines so hiding it
leaves no blank line behind; a trailing comment keeps the code before it."
  (save-excursion
    (goto-char comment-start)
    (unless (forward-comment 1)
      (goto-char (point-max)))
    (let ((comment-end (point)))
      (if (not (my/get-has-lines-to-itself comment-start comment-end))
          ;; A line comment ends past its newline; keep that newline for the code
          (cons comment-start (if (bolp) (1- comment-end) comment-end))
        (unless (bolp)
          (forward-line 1))
        (cons (save-excursion (goto-char comment-start) (line-beginning-position))
              (point))))))

(defun my/make-hiding-overlay (region)
  "Return an overlay making REGION, a (START . END) pair, invisible."
  (let ((overlay (make-overlay (car region) (cdr region) nil t nil)))
    (overlay-put overlay 'invisible t)
    (overlay-put overlay 'evaporate t)
    overlay))

(defun my/hide-comments ()
  "Hide every comment in the buffer, Javadoc included."
  (save-excursion
    (goto-char (point-min))
    (let (comment-start)
      (while (setq comment-start (comment-search-forward (point-max) t))
        (let ((region (my/get-comment-region comment-start)))
          (push (my/make-hiding-overlay region) my/hidden-comment-overlays)
          (goto-char (cdr region)))))))

(define-minor-mode my/hide-comments-mode
  "Hide comments, Javadoc included, so only code shows.
Comments written while the mode is on stay visible until it is toggled again."
  :lighter " NoComments"
  (mapc #'delete-overlay my/hidden-comment-overlays)
  (setq my/hidden-comment-overlays nil)
  (when my/hide-comments-mode
    (let ((has-comment-syntax (and comment-start t)))
      (unless has-comment-syntax
        (my/hide-comments-mode -1)
        (user-error "This buffer's mode has no comment syntax")))
    (comment-normalize-vars)
    (my/hide-comments)))

(map! :leader :desc "Hide comments" "t /" #'my/hide-comments-mode)

(setq projectile-enable-caching nil)
(setq projectile-indexing-method 'alien)

(map! :nv (kbd "C-w s-n") #'make-frame-command)
(map! :nv (kbd "C-w RET") #'make-frame-command)
(map! :nv (kbd "C-w s-`") #'other-frame)

;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")


;; If you use org' and don't want your org files in the default location below,
;; change org-directory'. It must be set before org loads!


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; with-eval-after-load' block, otherwise Doom's defaults may override your
;; settings. E.g.
;;
;;   (with-eval-after-load 'PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look them up).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - load!' for loading external *.el files relative to this one
;; - add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the load-path' when you load packages with
;;   require' or `use-package'.
;; - map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.

(when (my/ghostty-p) (add-to-list 'term-file-aliases '("xterm-ghostty" . "xterm")))

(when (my/ghostty-p)
  (use-package! clipetty :hook (after-init . global-clipetty-mode)))

(when (my/ghostty-p) (after! evil
  (setq select-enable-clipboard t
        save-interprogram-paste-before-kill t
        evil-default-register ?+)))

(defun my/ghostel-new ()
  "Open a new ghostel terminal in the current window."
  (interactive)
  ;; A non-numeric prefix makes `ghostel' create the next free instance.
  (ghostel '(4)))

(map! :leader
      :desc "New ghostel here" "o t" #'my/ghostel-new)

;; We want wrapped lines to be indicated as a single line (to avoid j double jumping on a wrap)
(setq display-line-numbers-visual-text-conversion nil)
;; We want to only see visual lines to respect folding
(setq-default display-line-numbers-type 'visual)

(use-package! org-modern
  :after org
  :config
  (setq org-modern-star 'replace
        org-modern-replace-stars "◉○◈◇✳")
  (global-org-modern-mode 1))

(after! org
    (setq org-directory "~/org/"
        org-agenda-files (append
                          (let ((org-path "~/org"))
                            (when (file-directory-p org-path)
                              (directory-files-recursively
                               (expand-file-name org-path) "\\.org$")))

                          (let ((org-path "~/wci"))
                            (when (file-directory-p org-path)
                              (directory-files-recursively
                               (expand-file-name org-path) "\\.org$")))
                          (let ((org-path "~/simkincpa"))
                            (when (file-directory-p org-path)
                              (directory-files-recursively
                               (expand-file-name org-path) "\\.org$")))
                        )
    )
)

(map! :g "C-c d" (cmd! (dired org-directory)))

(setq org-clock-report-include-clocking-task t)

(map! :g "C-x x" #'org-capture)

(setq org-capture-templates
      '(("t" "Todo" entry
         (file "~/org/todo.org")
         "* TODO %?\n %U\n")))

(define-key minibuffer-local-map (kbd "C-f") 'evil-command-window)

(map! :nv (kbd "s") #'evil-substitute)

(map! :n (kbd "-") #'dired-jump)

(setq +workspaces-switch-project-function #'dired)

(add-hook 'dired-mode-hook #'display-line-numbers-mode)

(defun my/set-underscore-as-word-char ()
  (modify-syntax-entry ?_ "w"))
(add-hook 'after-change-major-mode-hook #'my/set-underscore-as-word-char)

(map! :nivomorg (kbd "C-c C-\\") #'evil-normal-state)

(setq doom-theme 'doom-one)

(setq find-file-visit-truename t)

(add-hook! 'magit-status-mode-hook #'evil-normal-state)
