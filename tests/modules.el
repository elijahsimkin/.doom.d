;;; modules.el --- Machine module regression tests -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'ert)

(defconst my/module-test-root
  (file-name-directory
   (directory-file-name (file-name-directory (or load-file-name buffer-file-name)))))
(defvar my/module-test-declarations nil)
(defvar doom-modules nil)

(defun my/read-module-test-forms (relative-file)
  "Return the generated forms in RELATIVE-FILE without evaluating them."
  (with-temp-buffer
    (insert-file-contents (expand-file-name relative-file my/module-test-root))
    (goto-char (point-min))
    (let (forms)
      (condition-case nil
          (while t (push (read (current-buffer)) forms))
        (end-of-file (nreverse forms))))))

(defun my/get-module-test-dependencies (groups &optional has-module-table)
  "Evaluate the actual dependency declarations with GROUPS enabled.
Record Doom declarations instead of running Doom's package manager. When
HAS-MODULE-TABLE is nil, use Doom's interactive startup state."
  (let* ((doom-modules (when has-module-table (make-hash-table)))
         (my/module-test-declarations nil)
         (forms (my/read-module-test-forms "init.el"))
         (definition (cl-find-if
                      (lambda (form)
                        (and (eq (car-safe form) 'defun)
                             (eq (cadr form) 'my/getIs-personal-module-enabled)))
                      forms)))
    (should definition)
    (eval definition t)

    (cl-letf (((symbol-function 'doom!)
               (cons 'macro
                     (lambda (&rest modules)
                       `(push ',modules my/module-test-declarations))))
              ((symbol-function 'doom-module-active-p)
               (lambda (category group &optional _flags)
                 (and (eq category :my) (memq group groups)))))
      (dolist (form forms)
        (when (and (eq (car-safe form) 'when)
                   (eq (car-safe (cadr form)) 'my/getIs-personal-module-enabled))
          (eval form t))))

    my/module-test-declarations))

(ert-deftest my/mail-group-enables-mu4e-with-org-and-gmail ()
  (should (member '(:email (mu4e +org +gmail))
                  (my/get-module-test-dependencies '(mail) t))))

(ert-deftest my/disabled-mail-group-does-not-enable-mu4e ()
  (should-not (member '(:email (mu4e +org +gmail))
                      (my/get-module-test-dependencies '(java typescript) t))))

(ert-deftest my/java-group-enables-java-lsp ()
  (should (member '(:lang (java +lsp))
                  (my/get-module-test-dependencies '(java) t))))

(ert-deftest my/disabled-java-group-does-not-enable-java-lsp ()
  (should-not (member '(:lang (java +lsp))
                      (my/get-module-test-dependencies '(mail typescript) t))))

(ert-deftest my/typescript-group-enables-javascript-lsp ()
  (should (member '(:lang (javascript +lsp))
                  (my/get-module-test-dependencies '(typescript) t))))

(ert-deftest my/disabled-typescript-group-does-not-enable-javascript-lsp ()
  (should-not (member '(:lang (javascript +lsp))
                      (my/get-module-test-dependencies '(java mail) t))))

(ert-deftest my/startup-without-module-table-does-not-add-dependencies ()
  (should-not (my/get-module-test-dependencies '(java typescript mail))))

(defun my/get-module-test-package-names (relative-file)
  "Return packages declared in RELATIVE-FILE, if the generated file exists."
  (when (file-exists-p (expand-file-name relative-file my/module-test-root))
    (mapcar #'cadr
            (cl-remove-if-not
             (lambda (form) (eq (car-safe form) 'package!))
             (my/read-module-test-forms relative-file)))))

(defun my/get-module-test-selected-packages (groups)
  "Return packages requested by the core and selected GROUPS."
  (append (my/get-module-test-package-names "packages.el")
          (apply #'append
                 (mapcar
                  (lambda (group)
                    (my/get-module-test-package-names
                     (format "modules/my/%s/packages.el" group)))
                  groups))))

(defun my/assert-module-test-optional-packages (group expected-packages)
  "Verify GROUP contributes exactly EXPECTED-PACKAGES beyond the core."
  (let* ((core-packages (my/get-module-test-selected-packages nil))
         (selected-packages (my/get-module-test-selected-packages (list group)))
         (optional-packages (cl-set-difference selected-packages core-packages)))
    (should (equal (sort optional-packages #'string-lessp)
                   (sort (copy-sequence expected-packages) #'string-lessp)))))

(ert-deftest my/wci-group-selects-calendar-packages ()
  (my/assert-module-test-optional-packages 'wci '(org-caldav oauth2)))

(ert-deftest my/personal-captures-do-not-select-work-calendar-packages ()
  (let ((packages (my/get-module-test-selected-packages '(personal-captures))))
    (should-not (memq 'org-caldav packages))
    (should-not (memq 'oauth2 packages))))

(ert-deftest my/completion-group-selects-minuet ()
  (my/assert-module-test-optional-packages 'llm-completion '(minuet)))

(ert-deftest my/claude-group-selects-its-integrations ()
  (my/assert-module-test-optional-packages
   'claude '(claude-code claude-code-ide hunk-notes)))

(ert-deftest my/scheduler-group-selects-scheduler-dependencies ()
  (my/assert-module-test-optional-packages 'org-scheduler '(org-auto-scheduler log4e)))

(ert-deftest my/journal-group-selects-org-journal ()
  (my/assert-module-test-optional-packages 'org-journal '(org-journal)))

(ert-deftest my/core-does-not-request-optional-packages ()
  (let ((packages (my/get-module-test-selected-packages nil)))
    (should-not (cl-intersection
                 packages '(minuet claude-code claude-code-ide hunk-notes
                            org-auto-scheduler log4e org-journal org-caldav oauth2)))))

(ert-deftest my/music-does-not-bind-unimplemented-transcription-command ()
  (should-not
   (memq 'my/handle-music-transcription
         (flatten-tree (my/read-module-test-forms "modules/my/music/config.el")))))

(ert-deftest my/music-keeps-unfinished-transposition-helpers-out-of-generated-code ()
  (let ((forms (my/read-module-test-forms "modules/my/music/config.el")))
    (should-not
     (cl-find-if
      (lambda (form)
        (and (eq (car-safe form) 'defun)
             (memq (cadr form) '(my/incr-note my/get-note-numerical-value
                                my/extract-note my/oct-num-to-oct))))
      forms))))

(ert-deftest my/music-remains-disabled-without-lilypond ()
  ;; Force the absence case regardless of the host's optional system packages.
  (cl-letf (((symbol-function 'file-executable-p) (lambda (_file) nil)))
    (load (expand-file-name "modules/my/music/config.el" my/module-test-root) nil t)
    (should-not my/lilypond-support-mode)))

;;; modules.el ends here
