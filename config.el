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

(after! lsp-java
  ;; JVM used to launch JDTLS
  (setq lsp-java-java-path
        "/Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home/bin/java")
  ;; JVM I actually use in dev
  (setq lsp-java-configuration-runtimes
        '[(:name "JavaSE-17"
                 :path "/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home"
                 :default t)]))

(after! dap-mode
  (require 'dap-java)

  ;; Enable debugging UI
  (dap-auto-configure-mode 1)

  ;; Show variables and stack frames
  (setq dap-auto-configure-features
        '(sessions locals controls tooltip))

  ;; Show variable values on hover
(dap-tooltip-mode 1))

(after! dap-mode
  (map! :leader
        (:prefix ("d" . "debug")
         :desc "Toggle breakpoint" "b"
         #'dap-breakpoint-toggle
         :desc "Debug JUnit method" "t"
         #'dap-java-debug-test-method
         :desc "Debug JUnit class" "T"
         #'dap-java-debug-test-class
         :desc "Step over" "n"
         #'dap-next
         :desc "Step into" "i"
         #'dap-step-in
         :desc "Step out" "o"
         #'dap-step-out
         :desc "Continue" "c"
         #'dap-continue
         :desc "Inspect variable" "e"
         #'dap-eval-thing-at-point
         :desc "Disconnect" "q"
         #'dap-disconnect)))

(use-package! minuet
  :defer t
  :init
  ;; enable automatic ghost text suggestion in prog buffers
  (add-hook 'prog-mode-hook #'minuet-auto-suggestion-mode)
  (add-hook 'prog-mode-hook #'my/minuet--track-edits)

  :config
  (setq minuet-provider 'openai-fim-compatible
        minuet-n-completions 1
        minuet-context-window 8000 ; chars, ~2.5k tokens; model's num_ctx is 8192
        minuet-context-ratio 0.6   ; leave ~3.2k chars after point, e.g. a method body for javadoc
        minuet-request-timeout 10)
  ;; Connect to clocal ollama
(plist-put minuet-openai-fim-compatible-options
           :end-point "http://localhost:11434/v1/completions")
(plist-put minuet-openai-fim-compatible-options
           :name "Ollama")
;; No need for authentification
(plist-put minuet-openai-fim-compatible-options
           :api-key (lambda () "ollama"))

(plist-put minuet-openai-fim-compatible-options
           ;; qwen2.5-coder:3b with num_ctx 8192, built from a Modelfile
           :model "qwen2.5-coder-8k")
(minuet-set-optional-options
 minuet-openai-fim-compatible-options
 :max_tokens 240) ; we don't want generations too long. change this if we want to increaes it.

;; Ghost text controls in Evil insert mode
(map! :map minuet-active-mode-map
      :i "M-l" #'minuet-accept-suggestion
      :i "M-j" #'minuet-accept-suggestion-line
      :i "M-n" #'minuet-next-suggestion
      :i "M-l" #'minuet-accept-suggestion
      ;; Only active while a suggestion is showing, so TAB works as usual otherwise.
      ;; Bind both: GUI sends <tab>, the terminal sends TAB.
      :i "TAB" #'minuet-accept-suggestion
      :i [tab] #'minuet-accept-suggestion
      )
)

(defvar my/minuet-max-symbols 80
  "Maximum number of buffer symbols sent to the LLM as context.")
(defvar my/minuet-symbol-refresh-interval 5
  "Seconds before a modified buffer is re-scanned for symbols.")
(defvar my/minuet-instruction nil
  "Instruction for the current request, bound by `my/minuet-complete-with-instruction'.")
(defvar-local my/minuet--symbol-cache nil
  "List of (TICK TIME LINES) from the last symbol scan of this buffer.")
(defvar my/minuet-max-recent-edits 3
  "Maximum number of recent edit locations sent to the LLM as context.")
(defvar my/minuet-recent-edit-context-lines 1
  "Lines shown above and below each recent edit.")
(defvar-local my/minuet--recent-edits nil
  "Markers at this buffer's recent edits, most recent first, one per line.")

(defun my/minuet--comment (text)
  "Format TEXT as a single-line comment in the current major mode."
  (concat (string-trim-right (or comment-start "#")) " " text
          (if (and comment-end (not (string-empty-p comment-end)))
              (concat " " (string-trim comment-end))
            "")))

(defun my/minuet--imenu-positions (index)
  "Flatten the imenu INDEX into a list of buffer positions."
  (cl-loop for item in index
           append (if (imenu--subalist-p item)
                      (my/minuet--imenu-positions (cdr item))
                    (let ((pos (if (consp (cdr item)) (cadr item) (cdr item))))
                      (when (overlayp pos) (setq pos (overlay-start pos)))
                      (when (markerp pos) (setq pos (marker-position pos)))
                      ;; the *Rescan* entry has a negative position
                      (when (and (integerp pos) (> pos 0)) (list pos))))))

(defun my/minuet--scan-symbols ()
  "Return the definition line of every imenu symbol in the buffer."
  (let* ((index (condition-case nil
                    (save-excursion (imenu--make-index-alist t))
                  (error nil)))
         (positions (sort (delete-dups (my/minuet--imenu-positions index)) #'<)))
    (save-excursion
      (save-restriction
        (widen)
        (delete-dups
         (cl-loop for pos in positions
                  for line = (progn (goto-char pos)
                                    (string-trim (buffer-substring-no-properties
                                                  (line-beginning-position)
                                                  (line-end-position))))
                  unless (string-empty-p line)
                  collect (truncate-string-to-width line 120 nil nil "...")))))))

(defun my/minuet--buffer-symbols ()
  "Return the buffer's symbol lines, re-scanning at most every few seconds."
  (pcase-let ((`(,tick ,time ,lines) my/minuet--symbol-cache))
    (if (and my/minuet--symbol-cache
             (or (eq tick (buffer-chars-modified-tick))
                 (< (float-time (time-since time)) my/minuet-symbol-refresh-interval)))
        lines
      (let ((lines (my/minuet--scan-symbols)))
        (setq my/minuet--symbol-cache
              (list (buffer-chars-modified-tick) (current-time) lines))
        lines))))

(defun my/minuet--insert-instruction (before instruction)
  "Put INSTRUCTION as a comment on the line above the cursor in BEFORE."
  (let* ((bol (if (string-match "\n[^\n]*\\'" before) (1+ (match-beginning 0)) 0))
         (current-line (substring before bol))
         (indent (progn (string-match "\\`[ \t]*" current-line)
                        (match-string 0 current-line))))
    (concat (substring before 0 bol)
            indent (my/minuet--comment (concat "TODO: " instruction)) "\n"
            current-line)))

(defun my/minuet--record-edit (beg _end _len)
  "Remember BEG as the most recent edit, keeping one marker per line."
  (let ((bol (save-excursion (goto-char beg) (line-beginning-position))))
    (setq my/minuet--recent-edits
          (cl-remove-if (lambda (m)
                          (when (or (not (marker-buffer m))
                                    (= bol (save-excursion (goto-char m) (line-beginning-position))))
                            (set-marker m nil)
                            t))
                        my/minuet--recent-edits))
    (push (copy-marker beg) my/minuet--recent-edits)
    (when (> (length my/minuet--recent-edits) my/minuet-max-recent-edits)
      (mapc (lambda (m) (set-marker m nil))
            (nthcdr my/minuet-max-recent-edits my/minuet--recent-edits))
      (setcdr (nthcdr (1- my/minuet-max-recent-edits) my/minuet--recent-edits) nil))))

(defun my/minuet--track-edits ()
  "Track edit locations in this buffer for `my/minuet--recent-edit-lines'."
  (add-hook 'after-change-functions #'my/minuet--record-edit nil t))

(defun my/minuet--recent-edit-lines (ctx)
  "Comment lines showing recent edits that lie outside the context in CTX.
Edits inside the text already sent around point are left out, since the
model sees them anyway."
  (let ((visible-start (- (point) (length (plist-get ctx :before-cursor))))
        (visible-end (+ (point) (length (plist-get ctx :after-cursor))))
        (n my/minuet-recent-edit-context-lines)
        shown)
    (save-excursion
      (save-restriction
        (widen)
        (cl-loop for m in my/minuet--recent-edits
                 for pos = (marker-position m)
                 when (and pos (or (< pos visible-start) (> pos visible-end)))
                 append
                 (progn
                   (goto-char pos)
                   (let ((line (line-number-at-pos))
                         (start (line-beginning-position (- 1 n)))
                         (end (line-end-position (1+ n))))
                     ;; skip edits whose lines were already shown
                     (unless (cl-some (lambda (r) (and (<= start (cdr r)) (>= end (car r))))
                                      shown)
                       (push (cons start end) shown)
                       (cons (my/minuet--comment (format "  near line %d:" line))
                             (mapcar (lambda (l) (my/minuet--comment (concat "    " l)))
                                     (split-string (buffer-substring-no-properties start end)
                                                   "\n")))))))))))

(defun my/minuet-fim-prompt (ctx)
  "FIM prompt from CTX, with the buffer's symbols, recent edits and any instruction added."
  (let ((symbols (seq-take (my/minuet--buffer-symbols) my/minuet-max-symbols))
        (edits (my/minuet--recent-edit-lines ctx))
        (before (plist-get ctx :before-cursor)))
    (when my/minuet-instruction
      (setq before (my/minuet--insert-instruction before my/minuet-instruction)))
    (concat (plist-get ctx :language-and-tab) "\n"
            (my/minuet--comment (concat "file: " (buffer-name))) "\n"
            (when symbols
              (concat (my/minuet--comment "symbols defined in this file:") "\n"
                      (mapconcat (lambda (line) (my/minuet--comment (concat "  " line)))
                                 symbols "\n")
                      "\n\n"))
            (when edits
              (concat (my/minuet--comment "my recent edits elsewhere in this file, most recent first:") "\n"
                      (string-join edits "\n")
                      "\n\n"))
            before)))

(defun my/minuet--request ()
  "Request a suggestion at point without the auto-suggestion timer cancelling it."
  (setq minuet--auto-last-point (point)
        minuet--last-auto-suggestion-time (current-time))
  (minuet-show-suggestion))

(defun my/minuet-complete ()
  "Ask the LLM for a completion at point now."
  (interactive)
  (require 'minuet)
  (my/minuet--request))

(defun my/minuet-complete-with-instruction (instruction)
  "Ask the LLM for a completion at point that follows INSTRUCTION."
  (interactive (list (read-string "Tell the LLM: ")))
  (require 'minuet)
  ;; Instructed edits tend to be longer, so allow more time and tokens.
  (let ((my/minuet-instruction instruction)
        (minuet-request-timeout (max minuet-request-timeout 30))
        (minuet-openai-fim-compatible-options
         (copy-tree minuet-openai-fim-compatible-options)))
    (minuet-set-optional-options minuet-openai-fim-compatible-options :max_tokens 1024)
    (my/minuet--request)))


(defvar my/minuet-debug nil
  "When non-nil, log every prompt and response to the *minuet-debug* buffer.")

(defun my/minuet--debug-log (label text)
  "Append TEXT under LABEL to the *minuet-debug* buffer."
  (with-current-buffer (get-buffer-create "*minuet-debug*")
    (goto-char (point-max))
    (insert (format "\n===== %s %s =====\n%s\n"
                    label (format-time-string "%T") (or text "")))
    ;; keep any window showing the log scrolled to the newest entry
    (dolist (win (get-buffer-window-list (current-buffer) nil t))
      (set-window-point win (point-max)))))

(defun my/minuet--debug-request (request)
  "Log the prompt and suffix of REQUEST when `my/minuet-debug' is on."
  (when my/minuet-debug
    (let ((body (plist-get request :body)))
      (my/minuet--debug-log (format "PROMPT (%s)" (plist-get body :model))
                            (plist-get body :prompt))
      (my/minuet--debug-log "SUFFIX" (plist-get body :suffix))))
  request)

(defun my/minuet--debug-response (result)
  "Log the decoded model RESULT when `my/minuet-debug' is on."
  (when my/minuet-debug
    (my/minuet--debug-log "RESPONSE" result))
  result)

(defun my/minuet-toggle-debug ()
  "Toggle logging of LLM prompts and responses to *minuet-debug*."
  (interactive)
  (setq my/minuet-debug (not my/minuet-debug))
  (when my/minuet-debug
    (display-buffer (get-buffer-create "*minuet-debug*")))
  (message "Minuet debug logging %s" (if my/minuet-debug "on" "off")))

(after! minuet
  (plist-put (plist-get minuet-openai-fim-compatible-options :template)
             :prompt #'my/minuet-fim-prompt)
  (plist-put minuet-openai-fim-compatible-options
             :transform (list #'my/minuet--debug-request))
  (advice-add 'minuet--stream-decode :filter-return #'my/minuet--debug-response))

(map! :i "M-i" #'my/minuet-complete
      :i "M-I" #'my/minuet-complete-with-instruction
      :leader
      (:prefix ("l" . "llm")
       :desc "Complete at point" :n "c" #'my/minuet-complete
       :desc "Complete with instruction" :n "i" #'my/minuet-complete-with-instruction
       :desc "Toggle prompt/response log" :n "d" #'my/minuet-toggle-debug))

(setq projectile-enable-caching nil)
(setq projectile-indexing-method 'alien)

(add-to-list 'load-path "/opt/homebrew/Cellar/mu/1.14.3/share/emacs/site-lisp/mu/mu4e")
(require 'mu4e)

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

(use-package! org-auto-scheduler
  :preface (setq load-prefer-newer t)
  :demand t
  :config
  (setq org-auto-scheduler-start-time "10:00"
        org-auto-scheduler-end-time   "19:00")
  (map! :leader
        (:prefix "o"
                     (:prefix "a"
                              :desc "Scheduler auto-mode" "s" #'org-auto-scheduler-dispatch))))

(use-package! org-caldav
  :after org
  :preface
  ;; org-caldav checks for oauth2 when it loads, so load oauth2 first. Google
  ;; rejects oauth2's default out-of-band redirect; desktop clients may redirect to
  ;; localhost. That page won't load, so copy the code= value from its address bar.
  (require 'oauth2)
  (setq oauth2--default-redirect-uri "http://localhost"
        oauth2-token-file (expand-file-name "oauth2.plstore" doom-data-dir)
        ;; The token file is encrypted with a passphrase; ask for it in the
        ;; minibuffer, since the terminal pinentry can't prompt from GUI Emacs.
        epg-pinentry-mode 'loopback)
  :config
  (defun my/keychain-secret (service account)
    "Return the macOS keychain generic password for SERVICE and ACCOUNT, or nil."
    (let ((secret (string-trim
                   (shell-command-to-string
                    (format "security find-generic-password -s %s -a %s -w 2>/dev/null"
                            (shell-quote-argument service)
                            (shell-quote-argument account))))))
      (unless (string-empty-p secret) secret)))

  ;; One-way: wci.org is the source of truth, pushed to the work Google calendar,
  ;; so edits in Calendar never rewrite the org file. org-caldav only tracks events
  ;; it created, so the calendar's own events are never touched.
  (setq org-caldav-url 'google
        org-caldav-calendar-id "esimkin@westcoastinformatics.com"
        org-caldav-oauth2-client-id (my/keychain-secret "org-caldav-google" "client-id")
        org-caldav-oauth2-client-secret (my/keychain-secret "org-caldav-google" "client-secret")
        org-caldav-files '("~/org/wci.org")
        org-caldav-inbox nil              ; one-way sync never writes calendar events back
        org-caldav-sync-direction 'org->cal
        org-caldav-delete-calendar-entries 'always
        org-caldav-save-directory (expand-file-name "org-caldav/" doom-data-dir)
        ;; Recurring meetings come from invites already on the calendar; skip them
        ;; along with finished tasks. `todo' must come last: Org's skip check only
        ;; reads it when nothing follows it in the list.
        org-caldav-skip-conditions '(regexp "<[^>]*[.+]?\\+[0-9]+[hdwmy][^>]*>"
                                     todo done)
        org-icalendar-timezone "America/Chicago"
        org-icalendar-include-todo nil
        org-icalendar-use-scheduled '(event-if-todo event-if-not-todo)
        org-icalendar-use-deadline nil
        ;; Only SCHEDULED entries become events, not day headings or dated notes.
        org-icalendar-with-timestamps nil)

  ;; oauth2 0.19 dropped `oauth2-url-retrieve-synchronously', which org-caldav still
  ;; calls for every request. Recreate it: refresh the access token when it has
  ;; expired (oauth2 caches it per host), then send it as a bearer header.
  (unless (fboundp 'oauth2-url-retrieve-synchronously)
    (defun oauth2-url-retrieve-synchronously (token url &optional request-method
                                                    request-data request-extra-headers)
      "Retrieve URL with TOKEN's access token, refreshing the token when expired."
      (let* ((host (url-host (url-generic-parse-url url)))
             (fresh-token
              (or (oauth2-refresh-access token host)
                  (user-error "Google sign-in expired; run `org-caldav-sync' to sign in again")))
             (url-request-method request-method)
             (url-request-data request-data)
             (url-request-extra-headers
              (cons (cons "Authorization"
                          (concat "Bearer " (oauth2-token-access-token fresh-token)))
                    request-extra-headers)))
        (url-retrieve-synchronously url))))

  ;; `my/org-agenda-skip-cancelled' (the global agenda skip function) also makes
  ;; `org-map-entries' skip CANCELLED entries, so org-caldav neither gives them an
  ;; ID nor removes them, yet the export still includes them and the sync fails with
  ;; "Could not find UID". Turn the agenda filter off while org-caldav exports.
  (defun my/org-caldav-without-agenda-skip (export &rest args)
    "Call EXPORT with ARGS without the global agenda skip function."
    (let ((org-agenda-skip-function-global nil))
      (apply export args)))
  (advice-add 'org-caldav-generate-ics :around #'my/org-caldav-without-agenda-skip)

  (defun my/org-caldav-prepare-events (ics-buffer)
    "Mark every event in ICS-BUFFER free, so coworkers still see the time as open,
and drop the \"S: \" Org puts before titles of events made from SCHEDULED."
    (with-current-buffer ics-buffer
      (save-excursion
        (goto-char (point-min))
        (while (re-search-forward "^BEGIN:VEVENT\r?$" nil t)
          (insert "\nTRANSP:TRANSPARENT"))
        (goto-char (point-min))
        (while (re-search-forward "^SUMMARY:S: " nil t)
          (replace-match "SUMMARY:" t t))))
    ics-buffer)
  (advice-add 'org-caldav-generate-ics :filter-return #'my/org-caldav-prepare-events))

(setq org-todo-keywords
      '((sequence "TODO(t)" "IN-PROGRESS(i)" "WAITING(w/!)" "|" "DONE(d@/)" "CANCELLED(c)")))

(defun my/org-agenda-skip-cancelled ()
  "Skip agenda entries whose TODO state is CANCELLED."
  (when (equal (org-get-todo-state) "CANCELLED")
    (or (outline-next-heading) (point-max))))

(setq org-agenda-skip-function-global #'my/org-agenda-skip-cancelled)

(after! org-journal
                     (setq org-journal-dir "~/org/journal/"
                           org-journal-file-format "%Y_%m_%d.org"
                          org-journal-enable-agenda-integration t))

(map! :leader
      (:prefix ("o" . "org mode")
               (:prefix ("j" . "org-mode journal")
                        :desc "Open last journal entry" "o" #'org-journal-open-current-journal-file
                        :desc "Create new journal entry" "j" #'org-journal-new-entry)))

(setq org-clock-report-include-clocking-task t)

(map! :g "C-x x" #'org-capture)

(setq org-capture-templates
      '(("h" "Future Home" entry
         (file+headline "~/org/projects.org" "Home Improvement")
         "* ?\n  %U\n")

        ("p" "3D Print" entry
         (file+headline "~/org/projects.org" "3D Print")
         "* ?\n  %U\n")

        ("t" "Todo" entry
         (file+headline "~/org/todo.org")
         "* TODO ?\n %U\n")

        ("j" "Journal Entry" entry
         (file+headline "~/org/journal.org" "Journal")
         "* %<%Y-%m-%d %H:%M> \n%?")))

;;; Mail

(after! mu4e
  (setq mu4e-maildir (expand-file-name "~/.mail")
        mu4e-get-mail-command "mbsync gmail"
        sendmail-program (executable-find "msmtp")
        send-mail-function #'sendmail-send-it
        message-sendmail-f-is-evil t
        message-sendmail-extra-arguments '("--read-envelope-from")
        message-send-mail-function #'message-send-mail-with-sendmail)

  (set-email-account! "gmail"
    '((mu4e-sent-folder       . "/gmail/[Gmail]/Sent Mail")
      (mu4e-drafts-folder     . "/gmail/[Gmail]/Drafts")
      (mu4e-trash-folder      . "/gmail/[Gmail]/Trash")
      (mu4e-refile-folder     . "/gmail/[Gmail]/All Mail")
      (smtpmail-smtp-user     . "esimkin@westcoastinformatics.com")
      (user-mail-address      . "esimkin@westcoastinformatics.com")
      (user-full-name         . "elijahsimkin"))
    t))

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

(after! projectile
  (put 'projectile-project-compilation-cmd 'safe-local-variable #'stringp)
  (put 'projectile-project-test-cmd 'safe-local-variable #'stringp)
  (put 'projectile-project-run-cmd 'safe-local-variable #'stringp)
  (projectile-register-project-type
   'wci-gradle
   '("gradlew" "build.gradle")
   :project-file "build.gradle"
   :compile "GRADLE_USER_HOME=.gradle-home ./gradlew clean build -x zipFile"
   :test "GRADLE_USER_HOME=.gradle-home ./gradlew test"
   :run "GRADLE_USER_HOME=.gradle-home ./gradlew bootRun"))

(setq find-file-visit-truename t)

(add-hook! 'magit-status-mode-hook #'evil-normal-state)

(defun my/magit-diff-visit-file-other-window-aligned ()
  "Visit the file at point in another window, with its line on the same screen row as point."
  (interactive)
  (let ((diff-row (cdr (posn-col-row (posn-at-point)))))
    (call-interactively #'magit-diff-visit-file-other-window)
    (recenter diff-row)))

(after! magit
  (map! :map magit-diff-mode-map
        :n "TAB" #'my/magit-diff-visit-file-other-window-aligned
        :n "<tab>" #'my/magit-diff-visit-file-other-window-aligned))

(use-package! claude-code
  :config
  (setq claude-code-terminal-backend 'ghostel)
  (claude-code-mode)
  (map! :leader
        (:prefix ("C" . "Claude")
         :desc "Claude menu" "m" #'claude-code-transient
         :desc "Claude toggle" "t" #'claude-code-toggle
         :desc "Send region" "r" #'claude-code-send-region)))

(use-package! claude-code-ide
  :bind ("C-c C-'" . claude-code-ide-menu)
  :config
  (claude-code-ide-emacs-tools-setup)
  )
(setq claude-code-ide-terminal-backend 'ghostel)

(use-package! hunk-notes
  :after magit
  :config
  (require 'hunk-notes-git)
  (require 'hunk-notes-magit)

  (setq hunk-notes-auto-enable-in-diff-buffers t
        hunk-notes-prompt-diff-scope 'commented-hunks
        hunk-notes-default-agent 'copy
        hunk-notes-auto-submit-to-agent nil))
