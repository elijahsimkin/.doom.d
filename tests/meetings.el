;;; meetings.el --- Agenda-based meeting capture tests -*- lexical-binding: t; -*-
(require 'cl-lib)
(require 'ert)
(require 'org-agenda)
(require 'org-capture)

(defconst my/meeting-test-root
  (file-name-directory (directory-file-name
                        (file-name-directory (or load-file-name buffer-file-name)))))
(defvar my/meeting-test-template nil)
(cl-letf (((symbol-function 'my/set-capture-template-group)
           (lambda (_group templates) (setq my/meeting-test-template templates))))
  (load (expand-file-name "modules/my/meeting-captures/config.el" my/meeting-test-root)
        nil t))

(defconst my/meeting-test-now (encode-time 0 45 11 30 11 2026))

(defmacro my/with-meeting-test-file (content now &rest body)
  "Run BODY against CONTENT in an isolated agenda file at NOW."
  (declare (indent 2))
  `(let* ((directory (make-temp-file "meeting-capture-test-" t))
          (file (expand-file-name "agenda.org" directory))
          (my/meeting-notes-file file)
          (org-agenda-files (list file))
          (org-agenda-skip-function-global nil)
          (org-agenda-use-tag-inheritance nil)
          (org-capture-templates my/meeting-test-template)
          (org-overriding-default-time ,now)
          (org-capture-after-finalize-hook nil)
          (org-capture-before-finalize-hook nil)
          (org-capture-mode-hook nil)
          (org-agenda-buffer nil))
     (unwind-protect
         (progn
           (write-region ,content nil file nil 'silent)
           (cl-letf (((symbol-function 'current-time) (lambda () ,now))
                     ((symbol-function 'org-today) (lambda () (time-to-days ,now))))
             ,@body))
       (when (bound-and-true-p org-capture-mode) (org-capture-kill))
       (dolist (buffer (buffer-list))
         (when (and (buffer-file-name buffer)
                    (string-prefix-p directory (buffer-file-name buffer)))
           (with-current-buffer buffer (set-buffer-modified-p nil))
           (kill-buffer buffer)))
       (delete-directory directory t))))

(defun my/get-meeting-test-titles ()
  (mapcar (lambda (meeting) (plist-get meeting :title)) (my/get-current-meetings)))

(ert-deftest meetings-recurring-scheduled-entry-matches-current-week ()
  (my/with-meeting-test-file
      "* Meetings\n** Standup\nSCHEDULED: <2026-11-23 Mon 11:30 +1w>\n:PROPERTIES:\n:Effort: 30\n:END:\n"
      my/meeting-test-now
    (should (equal (my/get-meeting-test-titles) '("Standup")))))

(ert-deftest meetings-nonoccurrence-day-does-not-match-overdue-meeting ()
  (my/with-meeting-test-file
      "* Meetings\n** Standup\nSCHEDULED: <2026-11-25 Wed 11:30 +1w>\n:PROPERTIES:\n:Effort: 30\n:END:\n"
      my/meeting-test-now
    (should-not (my/get-current-meetings))))

(ert-deftest meetings-explicit-range-takes-precedence-over-effort ()
  (my/with-meeting-test-file
      "* Meetings\n** Short\n<2026-11-30 Mon 11:00-11:30>\n:PROPERTIES:\n:Effort: 120\n:END:\n"
      my/meeting-test-now
    (should-not (my/get-current-meetings))))

(ert-deftest meetings-end-time-is-exclusive ()
  (my/with-meeting-test-file
      "* Meetings\n** Ending\nSCHEDULED: <2026-11-30 Mon 11:15>\n:PROPERTIES:\n:Effort: 30\n:END:\n"
      my/meeting-test-now
    (should-not (my/get-current-meetings))))

(ert-deftest meetings-start-time-is-inclusive ()
  (my/with-meeting-test-file
      "* Meetings\n** Starting\n<2026-11-30 Mon 11:45-12:00>\n"
      my/meeting-test-now
    (should (equal (my/get-meeting-test-titles) '("Starting")))))

(ert-deftest meetings-untimed-and-unrelated-tasks-are-excluded ()
  (my/with-meeting-test-file
      "* Meetings\n** Untimed\nSCHEDULED: <2026-11-30 Mon>\n* TODO Ticket\nSCHEDULED: <2026-11-30 Mon 11:30>\n"
      my/meeting-test-now
    (should-not (my/get-current-meetings))))

(ert-deftest meetings-action-item-under-meeting-is-excluded ()
  (my/with-meeting-test-file
      "* Meetings\n** Future meeting :meeting:\n<2026-12-01 Tue 11:30>\n*** TODO Action\nSCHEDULED: <2026-11-30 Mon 11:30>\n"
      my/meeting-test-now
    (should-not (my/get-current-meetings))))

(ert-deftest meetings-tagged-entry-is-recognized-outside-meetings-tree ()
  (my/with-meeting-test-file
      "* External call :meeting:\n<2026-11-30 Mon 11:30>\n"
      my/meeting-test-now
    (should (equal (my/get-meeting-test-titles) '("External call")))))

(ert-deftest meetings-overnight-range-is-current-after-midnight ()
  (my/with-meeting-test-file
      "* Meetings\n** Late call\n<2026-11-29 Sun 23:30-00:30>\n"
      (encode-time 0 15 0 30 11 2026)
    (should (equal (my/get-meeting-test-titles) '("Late call")))))

(ert-deftest meetings-duplicate-agenda-entries-offer-one-meeting ()
  (my/with-meeting-test-file
      "* Meetings\n** Duplicated\nSCHEDULED: <2026-11-30 Mon 11:30>\n<2026-11-30 Mon 11:30-12:00>\n"
      my/meeting-test-now
    (should (equal (my/get-meeting-test-titles) '("Duplicated")))))

(ert-deftest meetings-overlap-prompts-for-correct-source-heading ()
  (my/with-meeting-test-file
      "* Meetings\n** First\n<2026-11-30 Mon 11:30-12:00>\n** Second\n<2026-11-30 Mon 11:30-12:00>\n"
      my/meeting-test-now
    (let ((was-prompted nil))
      (cl-letf (((symbol-function 'completing-read)
                 (lambda (_prompt choices &rest _)
                   (setq was-prompted t)
                   (car (cl-find-if (lambda (choice)
                                     (equal (plist-get (cdr choice) :title) "Second"))
                                   choices)))))
        (should (equal (plist-get (my/get-selected-meeting (my/get-current-meetings)) :title)
                       "Second")))
      (should was-prompted))))

(ert-deftest meetings-capture-appends-dated-child-and-preserves-schedule ()
  (my/with-meeting-test-file
      "* Meetings\n** Standup\nSCHEDULED: <2026-11-23 Mon 11:30 +1w>\n:PROPERTIES:\n:Effort: 30\n:END:\n"
      my/meeting-test-now
    (org-capture nil "m")
    (insert "Discussion notes")
    (org-capture-finalize)
    (with-current-buffer (find-file-noselect file)
      (should (string-match-p (regexp-quote "SCHEDULED: <2026-11-23 Mon 11:30 +1w>") (buffer-string)))
      (should (string-match-p "\\*\\*\\* 2026-11-30 Mon 11:45 — Standup" (buffer-string)))
      (should (string-match-p "Discussion notes" (buffer-string))))))

(ert-deftest meetings-no-current-entry-prompts-and-files-ad-hoc-notes ()
  (my/with-meeting-test-file "* Work\n" my/meeting-test-now
    (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Quick discussion")))
      (org-capture nil "m")
      (insert "Follow-up")
      (org-capture-finalize))
    (with-current-buffer (find-file-noselect file)
      (goto-char (org-find-olp '("Meetings" "Ad hoc") t))
      (org-narrow-to-subtree)
      (should (string-match-p "\\*\\*\\* 2026-11-30 Mon 11:45 — Quick discussion" (buffer-string)))
      (should (string-match-p "Follow-up" (buffer-string))))))
