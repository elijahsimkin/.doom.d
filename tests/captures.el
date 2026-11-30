;;; captures.el --- Capture group regression tests -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'ert)

(defconst my/capture-test-file (or load-file-name buffer-file-name))
(defconst my/capture-test-root
  (file-name-directory (directory-file-name
                        (file-name-directory my/capture-test-file))))
(defconst my/capture-test-doom-directory
  (file-name-as-directory
   (or (getenv "DOOM_EMACS_DIR")
       (getenv "EMACSDIR")
       (expand-file-name "~/.config/emacs"))))
(defconst my/capture-test-personal-keys '("t" "h" "p" "c" "k" "g" "i" "j"))

(defun my/read-test-forms (file)
  "Return the Lisp forms in FILE without evaluating them."
  (with-temp-buffer
    (insert-file-contents file)
    (goto-char (point-min))
    (let (forms)
      (condition-case nil
          (while t (push (read (current-buffer)) forms))
        (end-of-file (nreverse forms))))))

(defun my/get-test-definition (file name)
  "Return the definition of NAME from FILE."
  (or (cl-find-if (lambda (form)
                    (and (memq (car-safe form) '(defun defmacro defvar defconst))
                         (eq (cadr form) name)))
                  (my/read-test-forms file))
      (error "Missing definition of %s in %s" name file)))

(defun my/load-capture-test-doom-defaults ()
  "Install Doom's actual after! macro and capture defaults in this process."
  (let ((library (expand-file-name "lisp/doom-lib.el"
                                  my/capture-test-doom-directory)))
    (eval (my/get-test-definition library 'after!) t))

  (let* ((org-config (expand-file-name
                      "sources/doom+/modules/lang/org/config.el"
                      my/capture-test-doom-directory))
         (definition (my/get-test-definition
                      org-config '+org-init-capture-defaults-h))
         (defaults (nth 4 definition)))
    ;; Isolate the actual default-setting form from unrelated Doom UI hooks.
    (unless (eq (car-safe defaults) 'setq)
      (error "Doom's capture defaults changed; update this fixture"))
    (set 'org-directory "~/org/")
    (set '+org-capture-notes-file "notes.org")
    (set '+org-capture-journal-file "journal.org")
    (add-hook 'org-load-hook (eval `(lambda () ,defaults) t))))

(defun my/load-capture-test-registry ()
  "Load the capture registry definitions from the generated init.el."
  (let ((init-file (expand-file-name "init.el" my/capture-test-root)))
    (dolist (name '(my/capture-templates-by-group
                   my/set-capture-template-group
                   my/get-capture-templates))
      (eval (my/get-test-definition init-file name) t))))

(defun my/load-capture-test-module (group)
  "Load GROUP's capture definitions without running unrelated integrations."
  (let* ((file (expand-file-name (format "modules/my/%s/config.el" group)
                                 my/capture-test-root))
         (registrations (cl-remove-if-not
                         (lambda (form)
                           (eq (car-safe form) 'my/set-capture-template-group))
                         (my/read-test-forms file))))
    (should (= (length registrations) 1))
    (dolist (registration registrations)
      (let ((templates (nth 2 registration)))
        (when (symbolp templates)
          (eval (my/get-test-definition file templates) t)))
      (eval registration t))))

(defun my/load-capture-test-groups (groups)
  "Load the generated capture configuration for each group in GROUPS."
  (dolist (group groups)
    (my/load-capture-test-module group)))

(defun my/get-is-core-capture-form (form)
  "Return non-nil when FORM registers or applies core capture templates."
  (or (eq (car-safe form) 'my/set-capture-template-group)
      (and (eq (car-safe form) 'after!)
           (eq (cadr form) 'org)
           (memq 'my/get-capture-templates (flatten-tree form)))))

(defun my/load-capture-test-core ()
  "Evaluate the generated core capture forms in their original order."
  (let* ((config-file (expand-file-name "config.el" my/capture-test-root))
         (forms (cl-remove-if-not #'my/get-is-core-capture-form
                                  (my/read-test-forms config-file))))
    (should (= (length forms) 2))
    (dolist (form forms)
      (eval form t))))

(defun my/assert-capture-test-destinations (groups)
  "Check that GROUPS select only the intended templates and destinations."
  (let* ((has-personal (memq 'personal-captures groups))
         (has-tickets (memq 'ticket-captures groups))
         (has-daily (memq 'daily-captures groups))
         (expected-keys (append (when has-personal
                                 my/capture-test-personal-keys)
                                (when has-tickets '("w"))
                                (when has-daily '("d"))))
         (actual-keys (mapcar #'car org-capture-templates)))
    (should (equal (sort (copy-sequence actual-keys) #'string<)
                   (sort (copy-sequence expected-keys) #'string<)))
    (when has-tickets
      (should (equal (nth 3 (assoc "w" org-capture-templates))
                     '(file+headline "~/org/wci.org" "Tickets"))))
    (when has-daily
      (should (equal (nth 3 (assoc "d" org-capture-templates))
                     '(file+headline "~/org/wci.org" "Tasks"))))
    (when has-personal
      (should (equal (nth 3 (assoc "t" org-capture-templates))
                     '(file "~/org/todo.org")))
      (should (equal (nth 3 (assoc "p" org-capture-templates))
                     '(file+headline "~/org/projects.org" "3D Print")))
      (should (equal (nth 3 (assoc "j" org-capture-templates))
                     '(file+headline "~/org/journal.org" "Journal"))))))

(defun my/run-capture-test-scenario (groups has-preloaded-org should-reload)
  "Exercise GROUPS with Org's load order and optional configuration reload."
  (my/load-capture-test-doom-defaults)
  (my/load-capture-test-registry)
  (when has-preloaded-org
    (require 'org-capture))

  (my/load-capture-test-groups groups)
  (my/load-capture-test-core)
  (require 'org-capture)
  (my/assert-capture-test-destinations groups)

  (when should-reload
    (my/load-capture-test-groups groups)
    (my/load-capture-test-core)
    (my/assert-capture-test-destinations groups)))

(defun my/check-capture-test-scenario (groups has-preloaded-org &optional should-reload)
  "Run one scenario in a clean Emacs so Org cannot leak between tests."
  (let ((emacs (expand-file-name invocation-name invocation-directory))
        (scenario `(my/run-capture-test-scenario
                    ',groups ,has-preloaded-org ,should-reload)))
    (with-temp-buffer
      (let ((status (call-process emacs nil t nil "-Q" "--batch"
                                  "-l" my/capture-test-file
                                  "--eval" (prin1-to-string scenario))))
        (unless (eq status 0)
          (ert-fail (buffer-string)))))))

(ert-deftest captures-core-only-lazy-org-has-no-personal-templates ()
  (my/check-capture-test-scenario nil nil))

(ert-deftest captures-core-only-preloaded-org-has-no-personal-templates ()
  (my/check-capture-test-scenario nil t))

(ert-deftest captures-work-only-lazy-org-excludes-personal-destinations ()
  (my/check-capture-test-scenario '(ticket-captures daily-captures) nil))

(ert-deftest captures-work-only-preloaded-org-excludes-personal-destinations ()
  (my/check-capture-test-scenario '(ticket-captures daily-captures) t))

(ert-deftest captures-personal-only-lazy-org-excludes-work-destinations ()
  (my/check-capture-test-scenario '(personal-captures) nil))

(ert-deftest captures-personal-only-preloaded-org-excludes-work-destinations ()
  (my/check-capture-test-scenario '(personal-captures) t))

(ert-deftest captures-both-groups-lazy-org-keeps-each-destination ()
  (my/check-capture-test-scenario '(personal-captures ticket-captures daily-captures) nil))

(ert-deftest captures-both-groups-preloaded-org-keeps-each-destination ()
  (my/check-capture-test-scenario '(personal-captures ticket-captures daily-captures) t))

(ert-deftest captures-reloading-groups-keeps-unique-template-keys ()
  (my/check-capture-test-scenario '(personal-captures ticket-captures daily-captures) t t))


(ert-deftest captures-tickets-only-excludes-personal-and-daily-templates ()
  (my/check-capture-test-scenario '(ticket-captures) nil))

(ert-deftest captures-daily-only-excludes-personal-and-ticket-templates ()
  (my/check-capture-test-scenario '(daily-captures) nil))

(ert-deftest captures-reversed-group-order-keeps-each-destination ()
  (my/check-capture-test-scenario '(daily-captures ticket-captures personal-captures) nil))

(defun my/get-capture-test-prompt-answer (prompt &rest _)
  "Supply deterministic answers for the real ticket capture prompts."
  (cond ((string-match-p "Ticket title" prompt) "Captured ticket")
        ((string-match-p "Effort" prompt) "2:15")
        ((string-match-p "Ticket URL or ID" prompt) "TEST-123")
        (t (error "Unexpected capture prompt: %s" prompt))))

(defun my/create-test-capture (key file time)
  "Capture KEY into FILE using TIME without touching real task files."
  (let* ((org-capture-templates (copy-tree org-capture-templates))
         (template (assoc key org-capture-templates))
         (target (nth 3 template))
         (org-capture-after-finalize-hook nil)
         (org-capture-before-finalize-hook nil)
         (org-capture-prepare-finalize-hook nil)
         (org-capture-mode-hook nil))
    (setcar (cdr target) file)
    (cl-letf (((symbol-function 'read-string) #'my/get-capture-test-prompt-answer)
              ((symbol-function 'completing-read) #'my/get-capture-test-prompt-answer)
              ((symbol-function 'current-time) (lambda () time)))
      (org-capture nil key)
      (insert "Capture body")
      (org-capture-finalize))))

(defun my/assert-ticket-capture-properties (file)
  "Check the captured ticket's heading and scheduler metadata in FILE."
  (with-temp-buffer
    (insert-file-contents file)
    (org-mode)
    (goto-char (point-min))
    (re-search-forward "^\\*\\* TODO Captured ticket")
    (org-back-to-heading t)
    (should (equal (org-get-todo-state) "TODO"))
    (should (member "AUTOSCH" (org-get-tags)))
    (should (equal (org-entry-get nil "Effort") "2:15"))
    (should (equal (org-entry-get nil "Ticket") "TEST-123"))
    (org-up-heading-safe)
    (should (equal (org-get-heading t t t t) "Tickets"))))

(defun my/assert-daily-capture-deadline (file time)
  "Check FILE's deadline is the day of capture TIME, under Tasks."
  (with-temp-buffer
    (insert-file-contents file)
    (org-mode)
    (goto-char (point-min))
    (re-search-forward "^\\*\\* TODO Capture body")
    (org-back-to-heading t)
    (should (equal (org-entry-get nil "DEADLINE")
                   (format-time-string "<%Y-%m-%d %a>" time)))
    (should-not (member "AUTOSCH" (org-get-tags)))
    (org-up-heading-safe)
    (should (equal (org-get-heading t t t t) "Tasks"))))

(defun my/run-ticket-capture-expansion-test ()
  "Run a real Org ticket capture into an isolated temporary file."
  (my/run-capture-test-scenario '(ticket-captures) nil nil)
  (let ((directory (make-temp-file "doom-ticket-capture-" t)))
    (unwind-protect
        (let ((file (expand-file-name "tickets.org" directory)))
          (my/create-test-capture "w" file (current-time))
          (my/assert-ticket-capture-properties file))
      (delete-directory directory t))))

(defun my/run-daily-capture-expansion-test ()
  "Capture on two dates without retangling to prove the deadline is dynamic."
  (my/run-capture-test-scenario '(daily-captures) nil nil)
  (should (string-match-p (regexp-quote "%<%Y-%m-%d %a>")
                          (nth 4 (assoc "d" org-capture-templates))))
  (let ((directory (make-temp-file "doom-daily-capture-" t)))
    (unwind-protect
        (dolist (day '(1 2))
          (let ((time (encode-time 0 0 12 day 12 2030))
                (file (expand-file-name (format "day-%s.org" day) directory)))
            (my/create-test-capture "d" file time)
            (my/assert-daily-capture-deadline file time)))
      (delete-directory directory t))))

(defun my/check-capture-expansion-test (function)
  "Run FUNCTION in a clean Emacs process for isolated Org capture state."
  (let ((emacs (expand-file-name invocation-name invocation-directory)))
    (with-temp-buffer
      (let ((status (call-process emacs nil t nil "-Q" "--batch"
                                  "-l" my/capture-test-file
                                  "--eval" (prin1-to-string (list function)))))
        (unless (eq status 0)
          (ert-fail (buffer-string)))))))

(ert-deftest captures-ticket-creates-scheduler-metadata-under-tickets ()
  (my/check-capture-expansion-test #'my/run-ticket-capture-expansion-test))

(ert-deftest captures-daily-deadline-is-computed-on-each-capture ()
  (my/check-capture-expansion-test #'my/run-daily-capture-expansion-test))
